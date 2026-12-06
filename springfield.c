#include <stdio.h>
#include <stdlib.h>
#include <pthread.h>
#include <semaphore.h>
#include <unistd.h>
#include <time.h>

#define TOTAL_PAQUETES 300
#define RECEPTORES 4
#define ESCANERES 4
#define CLASIFICADORES 4
#define DESPACHADORES 3
#define CAPACIDAD_ZONA1 15
#define CAPACIDAD_ZONA2 15
#define CAPACIDAD_PRIORIDAD 10
#define CAPACIDAD_NORMAL 15
#define MAX_PRIORITARIOS 3

typedef struct {
    int id;
    int peso;
    int prioridad;
    int costo;
} Paquete;

typedef struct {
    Paquete paquetes[15];
    int p_a_e;
    int p_a_i;
    int cantidad;
    int capacidad;
} Buffer;

Buffer zona1, zona2, colaPrioridad, colaNormal;
sem_t mutexZona1, espaciosZona1, paquetesZona1;
sem_t mutexZona2, espaciosZona2, paquetesZona2;
sem_t mutexColas, espaciosPrioridad, espaciosNormal, paquetesDespacho;
sem_t mutexId, mutexRandom;
sem_t turnoDespacho[DESPACHADORES];
sem_t turnosLibres;
int siguienteId = 1;
int prioritariosConsecutivos = 0;
int siguienteTurno = 0;

void P(sem_t *s) {
    if (sem_wait(s) == -1) {
        perror("sem_wait");
        exit(EXIT_FAILURE);
    }
}

void V(sem_t *s) {
    if (sem_post(s) == -1) {
        perror("sem_post");
        exit(EXIT_FAILURE);
    }
}

void iniciarSemaforo(sem_t *s, unsigned int valor) {
    if (sem_init(s, 0, valor) == -1) {
        perror("sem_init");
        exit(EXIT_FAILURE);
    }
}

void inicializarBuffer(Buffer *buffer, int capacidad) {
    buffer->p_a_e = 0;
    buffer->p_a_i = 0;
    buffer->cantidad = 0;
    buffer->capacidad = capacidad;
}

void insertarPaquete(Buffer *buffer, Paquete paquete) {
    buffer->paquetes[buffer->p_a_i] = paquete;
    buffer->p_a_i = (buffer->p_a_i + 1) % buffer->capacidad;
    buffer->cantidad++;
}

Paquete extraerPaquete(Buffer *buffer) {
    Paquete paquete = buffer->paquetes[buffer->p_a_e];
    buffer->p_a_e = (buffer->p_a_e + 1) % buffer->capacidad;
    buffer->cantidad--;
    return paquete;
}

int aleatorio(int minimo, int maximo) {
    P(&mutexRandom);
    int numero = minimo + rand() % (maximo - minimo + 1);
    V(&mutexRandom);
    return numero;
}

void producir(Buffer *buffer, sem_t *mutex, sem_t *espacios,
              sem_t *paquetes, Paquete paquete) {
    P(espacios);
    P(mutex);
    insertarPaquete(buffer, paquete);
    V(mutex);
    V(paquetes);
}

Paquete consumir(Buffer *buffer, sem_t *mutex, sem_t *espacios,
                 sem_t *paquetes) {
    P(paquetes);
    P(mutex);
    Paquete paquete = extraerPaquete(buffer);
    V(mutex);
    V(espacios);
    return paquete;
}

void *receptor(void *arg) {
    int id = *(int *)arg;
    for (int i = 0; i < TOTAL_PAQUETES / RECEPTORES; i++) {
        sleep(aleatorio(1, 2));
        Paquete paquete;
        paquete.peso = aleatorio(1, 20);
        paquete.prioridad = 0;
        paquete.costo = 0;
        P(&mutexId);
        paquete.id = siguienteId++;
        V(&mutexId);
        printf("Receptor %d genero paquete %d con peso %d\n", id, paquete.id, paquete.peso);
        producir(&zona1, &mutexZona1, &espaciosZona1, &paquetesZona1, paquete);
    }
    return NULL;
}

void *escaner(void *arg) {
    int id = *(int *)arg;
    for (int i = 0; i < TOTAL_PAQUETES / ESCANERES; i++) {
        Paquete paquete = consumir(&zona1, &mutexZona1, &espaciosZona1, &paquetesZona1);
        sleep(aleatorio(1, 3));
        if (paquete.peso > 10) {
            paquete.prioridad = 1;
        } else {
            paquete.prioridad = 0;
        }
        paquete.costo = paquete.peso * 100;
        printf("Escaner %d proceso paquete %d\n", id, paquete.id);
        producir(&zona2, &mutexZona2, &espaciosZona2, &paquetesZona2, paquete);
    }
    return NULL;
}

void *clasificador(void *arg) {
    int id = *(int *)arg;
    for (int i = 0; i < TOTAL_PAQUETES / CLASIFICADORES; i++) {
        Paquete paquete = consumir(&zona2, &mutexZona2, &espaciosZona2, &paquetesZona2);
        sleep(aleatorio(1, 2));
        if (paquete.prioridad == 1) {
            P(&espaciosPrioridad);
            P(&mutexColas);
            insertarPaquete(&colaPrioridad, paquete);
            printf("Clasificador %d envio paquete %d a cola PRIORIDAD\n", id, paquete.id);
        } else {
            P(&espaciosNormal);
            P(&mutexColas);
            insertarPaquete(&colaNormal, paquete);
            printf("Clasificador %d envio paquete %d a cola NORMAL\n", id, paquete.id);
        }
        V(&mutexColas);
        V(&paquetesDespacho);
    }
    return NULL;
}

void *despachador(void *arg) {
    int id = *(int *)arg;
    for (int i = 0; i < TOTAL_PAQUETES / DESPACHADORES; i++) {
        P(&turnosLibres);
        P(&paquetesDespacho);
        P(&mutexColas);
        Paquete paquete;
        if (colaPrioridad.cantidad > 0 &&
            (colaNormal.cantidad == 0 || prioritariosConsecutivos < MAX_PRIORITARIOS)) {
            paquete = extraerPaquete(&colaPrioridad);
            if (prioritariosConsecutivos < MAX_PRIORITARIOS) {
                prioritariosConsecutivos++;
            }
        } else {
            paquete = extraerPaquete(&colaNormal);
            prioritariosConsecutivos = 0;
        }
        int turno = siguienteTurno;
        siguienteTurno = (siguienteTurno + 1) % DESPACHADORES;
        V(&mutexColas);
        const char *prioridad;
        if (paquete.prioridad == 1) {
            V(&espaciosPrioridad);
            prioridad = "ALTA";
        } else {
            V(&espaciosNormal);
            prioridad = "NORMAL";
        }
        sleep(aleatorio(1, 2));
        P(&turnoDespacho[turno]);
        printf("Despachador %d despacho paquete %d - peso %d - prioridad %s - costo %d\n",
               id, paquete.id, paquete.peso, prioridad, paquete.costo);
        V(&turnoDespacho[(turno + 1) % DESPACHADORES]);
        V(&turnosLibres);
    }
    return NULL;
}

int main(void) {
    srand((unsigned int)time(NULL));
    inicializarBuffer(&zona1, CAPACIDAD_ZONA1);
    inicializarBuffer(&zona2, CAPACIDAD_ZONA2);
    inicializarBuffer(&colaPrioridad, CAPACIDAD_PRIORIDAD);
    inicializarBuffer(&colaNormal, CAPACIDAD_NORMAL);
    iniciarSemaforo(&mutexZona1, 1);
    iniciarSemaforo(&espaciosZona1, CAPACIDAD_ZONA1);
    iniciarSemaforo(&paquetesZona1, 0);
    iniciarSemaforo(&mutexZona2, 1);
    iniciarSemaforo(&espaciosZona2, CAPACIDAD_ZONA2);
    iniciarSemaforo(&paquetesZona2, 0);
    iniciarSemaforo(&mutexColas, 1);
    iniciarSemaforo(&espaciosPrioridad, CAPACIDAD_PRIORIDAD);
    iniciarSemaforo(&espaciosNormal, CAPACIDAD_NORMAL);
    iniciarSemaforo(&paquetesDespacho, 0);
    iniciarSemaforo(&mutexId, 1);
    iniciarSemaforo(&mutexRandom, 1);
    iniciarSemaforo(&turnosLibres, DESPACHADORES);
    iniciarSemaforo(&turnoDespacho[0], 1);
    for (int i = 1; i < DESPACHADORES; i++) {
        iniciarSemaforo(&turnoDespacho[i], 0);
    }

    pthread_t receptores[RECEPTORES], escaneres[ESCANERES];
    pthread_t clasificadores[CLASIFICADORES], despachadores[DESPACHADORES];
    int idsReceptores[RECEPTORES], idsEscaneres[ESCANERES];
    int idsClasificadores[CLASIFICADORES], idsDespachadores[DESPACHADORES];
    for (int i = 0; i < RECEPTORES; i++) {
        idsReceptores[i] = i + 1;
        if (pthread_create(&receptores[i], NULL, receptor, &idsReceptores[i]) != 0) {
            fprintf(stderr, "Error al crear hilo\n");
            return EXIT_FAILURE;
        }
    }
    for (int i = 0; i < ESCANERES; i++) {
        idsEscaneres[i] = i + 1;
        if (pthread_create(&escaneres[i], NULL, escaner, &idsEscaneres[i]) != 0) {
            fprintf(stderr, "Error al crear hilo\n");
            return EXIT_FAILURE;
        }
    }
    for (int i = 0; i < CLASIFICADORES; i++) {
        idsClasificadores[i] = i + 1;
        if (pthread_create(&clasificadores[i], NULL, clasificador, &idsClasificadores[i]) != 0) {
            fprintf(stderr, "Error al crear hilo\n");
            return EXIT_FAILURE;
        }
    }
    for (int i = 0; i < DESPACHADORES; i++) {
        idsDespachadores[i] = i + 1;
        if (pthread_create(&despachadores[i], NULL, despachador, &idsDespachadores[i]) != 0) {
            fprintf(stderr, "Error al crear hilo\n");
            return EXIT_FAILURE;
        }
    }
    for (int i = 0; i < RECEPTORES; i++) {
        if (pthread_join(receptores[i], NULL) != 0) {
            fprintf(stderr, "Error al esperar hilo\n");
            return EXIT_FAILURE;
        }
    }
    for (int i = 0; i < ESCANERES; i++) {
        if (pthread_join(escaneres[i], NULL) != 0) {
            fprintf(stderr, "Error al esperar hilo\n");
            return EXIT_FAILURE;
        }
    }
    for (int i = 0; i < CLASIFICADORES; i++) {
        if (pthread_join(clasificadores[i], NULL) != 0) {
            fprintf(stderr, "Error al esperar hilo\n");
            return EXIT_FAILURE;
        }
    }
    for (int i = 0; i < DESPACHADORES; i++) {
        if (pthread_join(despachadores[i], NULL) != 0) {
            fprintf(stderr, "Error al esperar hilo\n");
            return EXIT_FAILURE;
        }
    }
    printf("Todos los %d paquetes fueron despachados.\n", TOTAL_PAQUETES);
    sem_destroy(&mutexZona1);
    sem_destroy(&espaciosZona1);
    sem_destroy(&paquetesZona1);
    sem_destroy(&mutexZona2);
    sem_destroy(&espaciosZona2);
    sem_destroy(&paquetesZona2);
    sem_destroy(&mutexColas);
    sem_destroy(&espaciosPrioridad);
    sem_destroy(&espaciosNormal);
    sem_destroy(&paquetesDespacho);
    sem_destroy(&mutexId);
    sem_destroy(&mutexRandom);
    sem_destroy(&turnosLibres);
    for (int i = 0; i < DESPACHADORES; i++) {
        sem_destroy(&turnoDespacho[i]);
    }
    return 0;
}
