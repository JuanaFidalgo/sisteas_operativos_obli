#!/bin/bash

ARCHIVO_USUARIOS="usuarios.csv"
ARCHIVO_FLOTA="flota.csv"

inicializar_usuarios(){
    if [ ! -f "$ARCHIVO_USUARIOS" ]; then
        echo "admin,admin" > "$ARCHIVO_USUARIOS"
        echo "Archivo de usuarios creado correctamente."
    fi
}

inicializar_flota(){
    if [ ! -f "$ARCHIVO_FLOTA" ]; then
        echo "ID,Categoria,Modelo,Bateria,Disponible" > "$ARCHIVO_FLOTA"
    fi
}

registrar_usuario(){
    local USUARIO
    local CONTRASENIA

    read -r -p "Ingrese usuario: " USUARIO
    read -r -p "Ingrese contraseña: " CONTRASENIA

    if [ -z "$USUARIO" ] || [ -z "$CONTRASENIA" ]; then
        echo "El usuario y la contraseña son obligatorios."
        return
    fi

    if [[ "$USUARIO" == *,* || "$CONTRASENIA" == *,* ]]; then
        echo "No se permiten comas."
        return
    fi

    if cut -d ',' -f 1 "$ARCHIVO_USUARIOS" | grep -Fxq -- "$USUARIO"; then
        echo "El usuario ya existe."
        return
    fi

    echo "$USUARIO,$CONTRASENIA" >> "$ARCHIVO_USUARIOS"
    echo "Usuario registrado correctamente."
}

iniciar_sesion(){
    local USUARIO
    local CONTRASENIA

    read -r -p "Ingrese usuario: " USUARIO
    read -r -p "Ingrese contraseña: " CONTRASENIA

    if [ -z "$USUARIO" ] || [ -z "$CONTRASENIA" ]; then
        echo "El usuario y la contraseña son obligatorios."
        return
    fi

    if [[ "$USUARIO" == *,* || "$CONTRASENIA" == *,* ]]; then
        echo "No se permiten comas."
        return
    fi

    if grep -Fxq -- "$USUARIO,$CONTRASENIA" "$ARCHIVO_USUARIOS"; then
        echo "Sesión iniciada correctamente."
        menu_principal
    else
        echo "Usuario o contraseña incorrectos."
    fi
}

generar_id_dron(){
    local CATEGORIA="$1"
    local PREFIJO
    local NUMERO=1
    local ID
    local ID_DRON
    local NUMERO_DRON
    local RESTO

    PREFIJO=$(echo "$CATEGORIA" | cut -c 1-3 | tr '[:lower:]' '[:upper:]')

    while IFS=',' read -r ID_DRON RESTO; do

        if [[ "$ID_DRON" == "$PREFIJO"-* ]]; then

            NUMERO_DRON=$(echo "$ID_DRON" | cut -d '-' -f 2)

            if [ "$NUMERO_DRON" -ge "$NUMERO" ]; then
                NUMERO=$((10#$NUMERO_DRON + 1))
            fi

        fi

    done < "$ARCHIVO_FLOTA"
    ID=$(printf "%s-%03d" "$PREFIJO" "$NUMERO")
    echo "$ID"
}

existe_dron(){
    local ID="$1"
    tail -n +2 "$ARCHIVO_FLOTA" | cut -d ',' -f 1 | grep -Fxq -- "$ID"
}

validar_bateria(){
    local BATERIA="$1"

    [[ "$BATERIA" =~ ^(0|[1-9][0-9]?|100)$ ]]
}

validar_disponibilidad(){
    local DISPONIBLE="$1"

    [ "$DISPONIBLE" = "Si" ] || [ "$DISPONIBLE" = "No" ]
}

mostrar_dron(){
    local ID="$1"
    local CATEGORIA="$2"
    local MODELO="$3"
    local BATERIA="$4"
    local DISPONIBLE="$5"

    if [ "$DISPONIBLE" = "Si" ]; then
        echo "$ID - $CATEGORIA - $MODELO - $BATERIA% - Disponible"
    else
        echo "$ID - $CATEGORIA - $MODELO - $BATERIA% - No disponible"
    fi
}

ingresar_dron(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE

    echo "----- INGRESAR DRON -----"
    echo "Categorías disponibles:"
    echo "Scout, Cargo, Heavy, Cooler, Racer"

    read -r -p "Ingrese categoría: " CATEGORIA

    case "$CATEGORIA" in
        Scout|Cargo|Heavy|Cooler|Racer)
            ;;
        *)
            echo "Categoría inválida."
            return
            ;;
    esac

    read -r -p "Ingrese modelo: " MODELO

    if [[ -z "$MODELO" || "$MODELO" == *,* ]]; then
        echo "Modelo inválido."
        return
    fi

    read -r -p "Ingrese porcentaje de batería: " BATERIA

    if ! validar_bateria "$BATERIA"; then
        echo "La batería debe ser un entero entre 0 y 100."
        return
    fi

    read -r -p "Disponible (Si/No): " DISPONIBLE

    if ! validar_disponibilidad "$DISPONIBLE"; then
        echo "Disponibilidad inválida."
        return
    fi

    ID=$(generar_id_dron "$CATEGORIA")

    echo "$ID,$CATEGORIA,$MODELO,$BATERIA,$DISPONIBLE" >> "$ARCHIVO_FLOTA"

    echo "Dron ingresado correctamente."

    mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
}

asignar_dron(){
    local ID
    local ID_DRON
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local ARCHIVO_TEMPORAL
    local ASIGNADO=0

    echo "----- ASIGNAR DRON A REPARTO -----"

    read -r -p "Ingrese ID del dron: " ID

    if ! existe_dron "$ID"; then
        echo "El dron no existe."
        return
    fi

    ARCHIVO_TEMPORAL=$(mktemp) || return 1

    while IFS=',' read -r ID_DRON CATEGORIA MODELO BATERIA DISPONIBLE; do

        if [ "$ID_DRON" = "$ID" ]; then

            if [ "$DISPONIBLE" != "Si" ]; then
                echo "El dron no está disponible."

            elif [ "$BATERIA" -lt 20 ]; then
                echo "El dron tiene batería crítica."
                echo "No puede asignarse a un reparto."

            else
                DISPONIBLE="No"
                ASIGNADO=1
            fi

        fi

        echo "$ID_DRON,$CATEGORIA,$MODELO,$BATERIA,$DISPONIBLE" >> "$ARCHIVO_TEMPORAL"

    done < "$ARCHIVO_FLOTA"

    if [ "$ASIGNADO" -eq 1 ]; then
        if mv "$ARCHIVO_TEMPORAL" "$ARCHIVO_FLOTA"; then
            echo "Dron asignado correctamente al reparto."
        else
            echo "No se pudo actualizar el archivo."
            rm -f "$ARCHIVO_TEMPORAL"
        fi
    else
        rm -f "$ARCHIVO_TEMPORAL"
    fi
}

actualizar_dron(){
    local ID
    local ID_DRON
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local NUEVA_BATERIA
    local NUEVA_DISPONIBILIDAD
    local ARCHIVO_TEMPORAL

    echo "----- ACTUALIZAR DRON -----"

    read -r -p "Ingrese ID del dron: " ID

    if ! existe_dron "$ID"; then
        echo "El dron no existe."
        return
    fi

    read -r -p "Ingrese batería actual: " NUEVA_BATERIA

    if ! validar_bateria "$NUEVA_BATERIA"; then
        echo "La batería debe ser un entero entre 0 y 100."
        return
    fi

    read -r -p "Disponible (Si/No): " NUEVA_DISPONIBILIDAD

    if ! validar_disponibilidad "$NUEVA_DISPONIBILIDAD"; then
        echo "Disponibilidad inválida."
        return
    fi

    ARCHIVO_TEMPORAL=$(mktemp) || return 1

    while IFS=',' read -r ID_DRON CATEGORIA MODELO BATERIA DISPONIBLE; do

        if [ "$ID_DRON" = "$ID" ]; then
            BATERIA="$NUEVA_BATERIA"
            DISPONIBLE="$NUEVA_DISPONIBILIDAD"
        fi

        echo "$ID_DRON,$CATEGORIA,$MODELO,$BATERIA,$DISPONIBLE" >> "$ARCHIVO_TEMPORAL"

    done < "$ARCHIVO_FLOTA"

    if mv "$ARCHIVO_TEMPORAL" "$ARCHIVO_FLOTA"; then
        echo "Dron actualizado correctamente."
    else
        echo "No se pudo actualizar el archivo."
        rm -f "$ARCHIVO_TEMPORAL"
    fi
}

reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}

reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}
reporte_flota(){
    local ID
    local CATEGORIA
    local MODELO
    local BATERIA
    local DISPONIBLE
    local CONTADOR=0
    local encabezado

    echo "----- REPORTE DE ESTADO DE FLOTA -----"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                CONTADOR=$((CONTADOR + 1))
            fi

        done

    } < "$ARCHIVO_FLOTA"

    echo "Drones con batería crítica: $CONTADOR"

    {
        read -r encabezado

        while IFS=',' read -r ID CATEGORIA MODELO BATERIA DISPONIBLE; do

            if [ "$BATERIA" -lt 20 ]; then
                mostrar_dron "$ID" "$CATEGORIA" "$MODELO" "$BATERIA" "$DISPONIBLE"
            fi

        done

    } < "$ARCHIVO_FLOTA"
}

menu_sesion(){
    local OPCION=0

    while [ "$OPCION" != "3" ]; do

        echo ""
        echo "----- MENÚ DE SESIÓN -----"
        echo "1. Registrarse"
        echo "2. Iniciar sesión"
        echo "3. Salir"

        read -r -p "Seleccione una opción: " OPCION || return

        case "$OPCION" in
            1)
                registrar_usuario
                ;;
            2)
                iniciar_sesion
                ;;
            3)
                echo "Saliendo del sistema..."
                ;;
            *)
                echo "Opción inválida."
                ;;
        esac

    done
}

menu_principal(){
    local OPCION

    while true; do

        echo ""
        echo "----- MENÚ PRINCIPAL -----"
        echo "4. Agregar dron"
        echo "5. Asignar dron a reparto"
        echo "6. Actualizar dron"
        echo "7. Reporte de estado de flota"
        echo "8. Salir"
        echo "9. Cerrar sesión"

        read -r -p "Seleccione una opción: " OPCION || return

        case "$OPCION" in
            4)
                ingresar_dron
                ;;
            5)
                asignar_dron
                ;;
            6)
                actualizar_dron
                ;;
            7)
                reporte_flota
                ;;
            8)
                echo "Saliendo del sistema..."
                exit 0
                ;;
            9)
                echo "Cerrando sesión..."
                return
                ;;
            *)
                echo "Opción inválida."
                ;;
        esac

    done
}

inicializar_usuarios
inicializar_flota
menu_sesion