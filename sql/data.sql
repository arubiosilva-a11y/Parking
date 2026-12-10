-- Datos ficticios para una base de desarrollo. Ejecutar después de parking.sql.
BEGIN;
SET LOCAL search_path TO parking, pg_catalog;

-- Actualiza la tabla de tarifas si el esquema se creó antes de incorporar la activación manual.
ALTER TABLE parking.tarifa
    ADD COLUMN IF NOT EXISTS fecha_activacion_manual timestamp without time zone,
    ADD COLUMN IF NOT EXISTS horas_maximas integer;

-- Garantiza que dos altas simultáneas no repitan el número dentro de una planta.
CREATE UNIQUE INDEX IF NOT EXISTS plaza_planta_numero_unicos ON parking.plaza (planta, num);

-- Evita mezclar la muestra con datos existentes o cargarla dos veces.
LOCK TABLE plaza, tarifa, abonado, promocion, ticket, descuento, usuario IN SHARE ROW EXCLUSIVE MODE;

DO $$
DECLARE
    hoy timestamp := date_trunc('day', LOCALTIMESTAMP);
BEGIN
    IF EXISTS (SELECT 1 FROM plaza UNION ALL SELECT 1 FROM tarifa
               UNION ALL SELECT 1 FROM abonado UNION ALL SELECT 1 FROM promocion
               UNION ALL SELECT 1 FROM ticket UNION ALL SELECT 1 FROM descuento
               UNION ALL SELECT 1 FROM usuario) THEN
        RAISE NOTICE 'El esquema parking contiene datos. Se omite la carga de la muestra.';
        RETURN;
    END IF;

    INSERT INTO plaza (num, planta, tipo, estado)
    SELECT numero, -nivel,
           CASE WHEN numero <= 2 THEN 'PMR'
                WHEN numero <= 4 THEN 'ELECTRICA'
                ELSE 'NORMAL' END,
           CASE WHEN numero IN (2, 4, 5, 6, 8, 10) THEN 'Ocupada'
                WHEN numero = 15 THEN 'Mantenimiento'
                ELSE 'Libre' END
    FROM generate_series(1, 3) AS niveles(nivel)
    CROSS JOIN generate_series(1, 15) AS plazas(numero);

    INSERT INTO tarifa (precio_min, min_cortesia, horas_maximas, fecha_aplicacion)
    SELECT 0.035 - antiguedad * 0.001, 5, 8,
           hoy - interval '15 days' - antiguedad * interval '6 months'
    FROM generate_series(0, 9) AS periodos(antiguedad);

    INSERT INTO promocion (nombre, tipo, min_descuento)
    VALUES ('Entrenamiento FitZone', 'GIMNASIO', 60),
           ('Entrada CineTown', 'CINE', 120),
           ('Incidencia en el cajero', 'MANUAL', 20);

    INSERT INTO abonado (nombre, email, matricula, fecha_ini, fecha_fin)
    SELECT nombre, 'abonado' || numero || '@example.test', (4200 + numero) || 'KTR',
           CASE WHEN numero <= 9 THEN hoy - interval '20 days'
                ELSE hoy - interval '40 days' END,
           CASE WHEN numero <= 9 THEN hoy + interval '10 days'
                ELSE hoy - interval '10 days' END
    FROM unnest(ARRAY['Lucía Martín', 'Álvaro Romero', 'Nuria Serrano', 'Diego Vega',
                     'Elena Ríos', 'Pablo Santos', 'Sara Navarro', 'Rubén Molina',
                     'Clara Vidal', 'Hugo León', 'Andrea Gil', 'Javier Soler'])
         WITH ORDINALITY AS personas(nombre, numero);

    -- Cuatro estancias por día para probar filtros y recaudación en fechas distintas.
    WITH estancias AS (
        SELECT p.id_plaza,
               hoy - dia * interval '1 day' + (8 + turno * 3) * interval '1 hour' AS entrada,
               CASE WHEN turno = 0 AND dia % 7 = 0 THEN 4
                    ELSE 29 + (dia * 19 + turno * 23) % 172 END AS duracion,
               (5000 + dia * 4 + turno) || 'LPR' AS matricula_visitante,
               CASE WHEN turno = 3 THEN (4201 + dia % 12) || 'KTR' END AS matricula_abonado,
               CASE WHEN turno = 0 AND dia % 7 <> 0 THEN 'GIMNASIO'
                    WHEN turno = 2 THEN 'CINE'
                    WHEN turno = 1 AND dia % 4 = 0 THEN 'MANUAL' END AS tipo_promocion
        FROM generate_series(1, 30) AS dias(dia)
        CROSS JOIN generate_series(0, 3) AS turnos(turno)
        JOIN plaza p ON p.planta = -1 - (dia + turno) % 3
                    AND p.num = 5 + (dia * 3 + turno) % 10
    ), pagados AS (
        INSERT INTO ticket (matricula, hora_entrada, hora_salida, minutos, descuento,
                            importe, importe_descuento, estado, id_plaza, id_abonado, id_tarifa)
        SELECT coalesce(e.matricula_abonado, e.matricula_visitante),
               e.entrada, e.entrada + e.duracion * interval '1 minute', e.duracion,
               coalesce(pr.min_descuento, 0),
               CASE WHEN a.id_abonado IS NOT NULL OR e.duracion <= t.min_cortesia THEN 0
                    ELSE round(t.precio_min * greatest(e.duracion - coalesce(pr.min_descuento, 0), 0), 2) END,
               CASE WHEN a.id_abonado IS NOT NULL OR e.duracion <= t.min_cortesia THEN 0
                    ELSE round(t.precio_min * e.duracion, 2)
                         - round(t.precio_min * greatest(e.duracion - coalesce(pr.min_descuento, 0), 0), 2) END,
               'Pagado', e.id_plaza, a.id_abonado, t.id_tarifa
        FROM estancias e
        CROSS JOIN LATERAL (
            SELECT id_tarifa, precio_min, min_cortesia
            FROM tarifa WHERE fecha_aplicacion <= e.entrada
            ORDER BY fecha_aplicacion DESC LIMIT 1
        ) t
        LEFT JOIN abonado a ON a.matricula = e.matricula_abonado
                           AND e.entrada BETWEEN a.fecha_ini AND a.fecha_fin
        LEFT JOIN promocion pr ON pr.tipo = e.tipo_promocion
        RETURNING id_ticket, id_plaza, hora_entrada, hora_salida, descuento
    )
    INSERT INTO descuento (id_ticket, id_promocion, minutos, aplicado_en)
    SELECT t.id_ticket, p.id_promocion, t.descuento, t.hora_salida - interval '1 minute'
    FROM pagados t
    JOIN estancias e ON e.id_plaza = t.id_plaza AND e.entrada = t.hora_entrada
    JOIN promocion p ON p.tipo = e.tipo_promocion;

    INSERT INTO ticket (matricula, hora_entrada, descuento, importe, importe_descuento,
                        estado, id_plaza, id_abonado, id_tarifa)
    SELECT coalesce(a.matricula, (7000 + abs(p.planta) * 100 + p.num) || 'MRT'),
           LOCALTIMESTAMP - (20 + abs(p.planta) * 15 + p.num * 7) * interval '1 minute',
           0, 0, 0, 'Activo', p.id_plaza, a.id_abonado, t.id_tarifa
    FROM plaza p
    CROSS JOIN (
        SELECT id_tarifa FROM tarifa WHERE fecha_aplicacion <= LOCALTIMESTAMP
        ORDER BY fecha_aplicacion DESC LIMIT 1
    ) t
    LEFT JOIN abonado a ON p.num = 10 AND a.matricula = (4200 + abs(p.planta)) || 'KTR'
    WHERE p.estado = 'Ocupada';
END $$;

COMMIT;
