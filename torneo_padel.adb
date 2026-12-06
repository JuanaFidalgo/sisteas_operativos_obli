with Ada.Text_IO;
use Ada.Text_IO;
with Ada.Numerics.Discrete_Random;

procedure Torneo_Padel is
    Cantidad_Partidos : constant Integer := 8;
    Cantidad_Canchas : constant Integer := 3;

    subtype Tiempo is Integer range 1 .. 4;
    subtype Ganador is Integer range 1 .. 2;

    package Aleatorio_Tiempo is new Ada.Numerics.Discrete_Random (Tiempo);
    package Aleatorio_Ganador is new Ada.Numerics.Discrete_Random (Ganador);

    task Coordinador is
        entry Solicitar_Partido (Id_Cancha : in Integer;
                                Id_Partido : out Integer);
        entry Informar_Resultado (Id_Cancha : in Integer;
                                 Id_Partido : in Integer;
                                 Pareja_Ganadora : in Integer);
    end Coordinador;

    task body Coordinador is
        Siguiente_Partido : Integer := 1;
        Partidos_Finalizados : Integer := 0;
        Canchas_Finalizadas : Integer := 0;
    begin
        while Canchas_Finalizadas < Cantidad_Canchas
          or Partidos_Finalizados < Cantidad_Partidos
        loop
            select
                accept Solicitar_Partido (Id_Cancha : in Integer;
                                          Id_Partido : out Integer) do
                    if Siguiente_Partido <= Cantidad_Partidos then
                        Id_Partido := Siguiente_Partido;
                        Siguiente_Partido := Siguiente_Partido + 1;

                        Put_Line ("Coordinador: Partido" &
                                  Integer'Image (Id_Partido) &
                                  " asignado a Cancha" &
                                  Integer'Image (Id_Cancha));
                        Put_Line ("Pareja" & Integer'Image (Id_Partido * 2 - 1) &
                                  " vs Pareja" & Integer'Image (Id_Partido * 2));
                    else
                        Id_Partido := 0;
                        Canchas_Finalizadas := Canchas_Finalizadas + 1;
                    end if;
                end Solicitar_Partido;
            or
                accept Informar_Resultado (Id_Cancha : in Integer;
                                           Id_Partido : in Integer;
                                           Pareja_Ganadora : in Integer) do
                    Partidos_Finalizados := Partidos_Finalizados + 1;
                    Put_Line ("Coordinador recibio el resultado de Cancha" &
                              Integer'Image (Id_Cancha) & " - Partido" &
                              Integer'Image (Id_Partido) & " - Ganador: Pareja" &
                              Integer'Image (Pareja_Ganadora));
                end Informar_Resultado;
            end select;
        end loop;

        Put_Line ("Todos los partidos han finalizado.");
    end Coordinador;

    task type Cancha (Id : Integer);

    task body Cancha is
        Id_Partido : Integer;
        Pareja_Ganadora : Integer;
        Duracion_Partido : Integer;
        Generador_Tiempo : Aleatorio_Tiempo.Generator;
        Generador_Ganador : Aleatorio_Ganador.Generator;
    begin
        Aleatorio_Tiempo.Reset (Generador_Tiempo);
        Aleatorio_Ganador.Reset (Generador_Ganador);

        loop
            Put_Line ("Cancha" & Integer'Image (Id) & " solicita un partido.");
            Coordinador.Solicitar_Partido (Id, Id_Partido);
            exit when Id_Partido = 0;

            Put_Line ("Cancha" & Integer'Image (Id) &
                      " esta disputando el partido" & Integer'Image (Id_Partido));
            Duracion_Partido := Aleatorio_Tiempo.Random (Generador_Tiempo);
            delay Duration (Duracion_Partido);

            if Aleatorio_Ganador.Random (Generador_Ganador) = 1 then
                Pareja_Ganadora := Id_Partido * 2 - 1;
            else
                Pareja_Ganadora := Id_Partido * 2;
            end if;

            Put_Line ("Cancha" & Integer'Image (Id) &
                      " finalizo el partido. Ganador: Pareja" &
                      Integer'Image (Pareja_Ganadora));
            Coordinador.Informar_Resultado (Id, Id_Partido, Pareja_Ganadora);
        end loop;

        Put_Line ("Cancha" & Integer'Image (Id) & " finalizo su ejecucion.");
    end Cancha;

begin
    declare
        Cancha_1 : Cancha (1);
        Cancha_2 : Cancha (2);
        Cancha_3 : Cancha (3);
    begin
        null;
    end;
    Put_Line ("Torneo terminado.");
end Torneo_Padel;
