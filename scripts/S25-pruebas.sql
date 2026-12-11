-- ============================================================
-- S25 - Parte A4: pruebas de permisos y comportamiento
-- Ejecutar conectado como curso (rol con capacidad de SET ROLE).
-- Las transacciones terminan en ROLLBACK: no dejan cambios.
-- ============================================================

\set ON_ERROR_STOP on

-- ------------------------------------------------------------
-- 1. ESTUDIANTE
-- Puede consultar agenda y reservar/cancelar mediante
-- procedimientos. No puede leer correos ni escribir directamente.
-- ------------------------------------------------------------

BEGIN;
SET LOCAL ROLE s25_estudiante;

DO $$
BEGIN
    -- Éxito: consultar agenda.
    PERFORM * FROM salas.agenda;
    RAISE NOTICE 'OK: estudiante consulta agenda';

    -- Éxito: reservar una hora en Sala C el viernes siguiente.
    -- Ana ya tiene 5 horas esa semana; esta reserva la lleva a 6.
    CALL salas.reservar(
        '2610001',
        3,
        salas.dia(5)::timestamp + time '08:00',
        salas.dia(5)::timestamp + time '09:00',
        4
    );
    RAISE NOTICE 'OK: estudiante reserva mediante procedimiento';

    -- Éxito: cancelar una reserva futura.
    CALL salas.cancelar(2);
    RAISE NOTICE 'OK: estudiante cancela mediante procedimiento';
END
$$;

DO $$
BEGIN
    BEGIN
        EXECUTE 'SELECT correo FROM salas.estudiante LIMIT 1';
        RAISE EXCEPTION 'FALLO: estudiante pudo consultar correos';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: estudiante no puede consultar correos';
    END;

    BEGIN
        EXECUTE 'INSERT INTO salas.reserva
                 (id, id_sala, codigo, inicio, fin, asistentes, estado)
                 VALUES (1000, 1, ''2610001'',
                 timestamp ''2026-12-18 08:00'',
                 timestamp ''2026-12-18 09:00'', 2, ''activa'')';
        RAISE EXCEPTION 'FALLO: estudiante pudo insertar directamente';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: estudiante no puede insertar reservas directamente';
    END;

    BEGIN
        EXECUTE 'UPDATE salas.sala SET capacidad = 5 WHERE id_sala = 1';
        RAISE EXCEPTION 'FALLO: estudiante pudo modificar salas';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: estudiante no puede modificar salas';
    END;
END
$$;

ROLLBACK;


-- ------------------------------------------------------------
-- 2. COORDINACIÓN
-- Puede actualizar el estado de una reserva y administrar salas,
-- pero no cambiar directamente la programación de una reserva.
-- ------------------------------------------------------------

BEGIN;
SET LOCAL ROLE s25_coordinacion;

DO $$
DECLARE
    v_sancion date;
BEGIN
    -- Éxito: modificar una sala.
    UPDATE salas.sala
    SET capacidad = capacidad
    WHERE id_sala = 1;

    RAISE NOTICE 'OK: coordinación puede actualizar salas';

    -- Éxito: cambiar estado. Debe disparar el trigger de sanción.
    UPDATE salas.reserva
    SET estado = 'no_asistio'
    WHERE id = 9;

    SELECT sancionado_hasta
    INTO v_sancion
    FROM salas.estudiante
    WHERE codigo = '2610003';

    IF v_sancion IS DISTINCT FROM CURRENT_DATE + 7 THEN
        RAISE EXCEPTION
            'FALLO: el trigger no aplicó la sanción esperada. Valor: %',
            v_sancion;
    END IF;

    RAISE NOTICE 'OK: trigger sancionar_inasistencia ejecutado por coordinación';
END
$$;

DO $$
BEGIN
    BEGIN
        EXECUTE 'UPDATE salas.reserva
                 SET inicio = inicio + interval ''1 hour''
                 WHERE id = 9';
        RAISE EXCEPTION 'FALLO: coordinación pudo modificar el horario';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: coordinación no puede modificar el horario';
    END;

    BEGIN
        EXECUTE 'DELETE FROM salas.sala WHERE id_sala = 4';
        RAISE EXCEPTION 'FALLO: coordinación pudo eliminar una sala';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: coordinación no puede eliminar salas';
    END;
END
$$;

ROLLBACK;


-- ------------------------------------------------------------
-- 3. AUDITORÍA
-- Solo puede consultar la vista agregada uso_salas.
-- ------------------------------------------------------------

BEGIN;
SET LOCAL ROLE s25_auditor;

DO $$
BEGIN
    PERFORM * FROM salas.uso_salas;
    RAISE NOTICE 'OK: auditor consulta uso_salas';
END
$$;

DO $$
BEGIN
    BEGIN
        EXECUTE 'SELECT * FROM salas.reserva LIMIT 1';
        RAISE EXCEPTION 'FALLO: auditor pudo consultar reservas';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: auditor no puede consultar reservas';
    END;

    BEGIN
        EXECUTE 'SELECT * FROM salas.estudiante LIMIT 1';
        RAISE EXCEPTION 'FALLO: auditor pudo consultar estudiantes';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: auditor no puede consultar estudiantes';
    END;
END
$$;

ROLLBACK;


-- ------------------------------------------------------------
-- 4. MONITORES
-- Los dos usuarios heredan los permisos del rol grupal.
-- ------------------------------------------------------------

BEGIN;
SET LOCAL ROLE s25_juan;

DO $$
BEGIN
    PERFORM * FROM salas.agenda;
    RAISE NOTICE 'OK: s25_juan consulta agenda';
END
$$;

DO $$
BEGIN
    BEGIN
        EXECUTE 'SELECT * FROM salas.reserva LIMIT 1';
        RAISE EXCEPTION 'FALLO: s25_juan pudo consultar reservas';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: s25_juan no puede consultar reservas';
    END;
END
$$;

ROLLBACK;


BEGIN;
SET LOCAL ROLE s25_sofia;

DO $$
BEGIN
    PERFORM * FROM salas.agenda;
    RAISE NOTICE 'OK: s25_sofia consulta agenda';
END
$$;

DO $$
BEGIN
    BEGIN
        EXECUTE 'SELECT * FROM salas.reserva LIMIT 1';
        RAISE EXCEPTION 'FALLO: s25_sofia pudo consultar reservas';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: s25_sofia no puede consultar reservas';
    END;
END
$$;

ROLLBACK;

RESET ROLE;

\echo 'Fin de las pruebas S25 A4.'
