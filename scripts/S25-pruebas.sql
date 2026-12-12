-- ============================================================
-- S25 - Parte A4: batería completa de pruebas de permisos y triggers
-- Ejecutar conectado como curso (rol con capacidad de SET ROLE).
-- Alineado con la batería de referencia de S25 (A4).
-- Toda la batería corre en una transacción que termina en ROLLBACK
-- para dejar intactos los datos iniciales de salas.
-- ============================================================

\set ON_ERROR_STOP on
SET search_path TO salas;

BEGIN;

-- ------------------------------------------------------------
-- 1. ESTUDIANTE
-- ------------------------------------------------------------
SET LOCAL ROLE s25_estudiante;

DO $$
BEGIN
    -- Permitidas
    PERFORM * FROM salas.agenda;
    RAISE NOTICE 'OK: estudiante consulta agenda';

    -- Ana (2610001) reserva 1 h en Sala C el viernes siguiente (llega a 6 h)
    CALL salas.reservar(
        '2610001', 3,
        salas.dia(5)::timestamp + time '08:00',
        salas.dia(5)::timestamp + time '09:00',
        4
    );
    RAISE NOTICE 'OK: estudiante reserva por procedimiento (reserva 10)';

    -- Diego (2610004) reserva Sala B miércoles 08:00-10:00 (horario de la reserva 5 cancelada)
    CALL salas.reservar(
        '2610004', 2,
        salas.dia(3)::timestamp + time '08:00',
        salas.dia(3)::timestamp + time '10:00',
        4
    );
    RAISE NOTICE 'OK: estudiante reserva slot de reserva 5 (reserva 11)';

    -- Cancelar una reserva futura
    CALL salas.cancelar(2);
    RAISE NOTICE 'OK: estudiante cancela reserva 2 por procedimiento';

    -- Denegadas por permisos (42501) y reglas de negocio (P0001)
    BEGIN
        EXECUTE 'SELECT * FROM salas.estudiante LIMIT 1';
        RAISE EXCEPTION 'FALLO: estudiante pudo consultar estudiante';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: estudiante no puede leer tabla estudiante (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'INSERT INTO salas.reserva
                 (id, id_sala, codigo, inicio, fin, asistentes, estado)
                 VALUES (1000, 1, ''2610001'',
                 salas.dia(5)::timestamp + time ''10:00'',
                 salas.dia(5)::timestamp + time ''11:00'', 2, ''activa'')';
        RAISE EXCEPTION 'FALLO: estudiante pudo insertar directamente en reserva';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: estudiante no puede insertar en reserva (%)', SQLERRM;
    END;

    BEGIN
        CALL salas.reservar(
            '2610005', 1,
            salas.dia(4)::timestamp + time '08:00',
            salas.dia(4)::timestamp + time '09:00',
            2
        );
        RAISE EXCEPTION 'FALLO: estudiante sancionado pudo reservar';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM NOT LIKE 'El estudiante 2610005 está sancionado hasta el %' THEN
            RAISE EXCEPTION 'FALLO: mensaje inesperado para estudiante sancionado: %', SQLERRM;
        END IF;
        RAISE NOTICE 'OK: regla de sanción aplicada (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'UPDATE salas.sala SET capacidad = 5 WHERE id_sala = 1';
        RAISE EXCEPTION 'FALLO: estudiante pudo modificar sala';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: estudiante no puede modificar sala (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'SELECT * FROM salas.uso_salas';
        RAISE EXCEPTION 'FALLO: estudiante pudo consultar uso_salas';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: estudiante no puede ver uso_salas (%)', SQLERRM;
    END;
END;
$$;

-- ------------------------------------------------------------
-- 2. COORDINACIÓN
-- ------------------------------------------------------------
SET LOCAL ROLE s25_coordinacion;

DO $$
DECLARE
    v_sancion date;
BEGIN
    -- Permitidas
    UPDATE salas.sala SET capacidad = capacidad WHERE id_sala = 1;
    RAISE NOTICE 'OK: coordinación puede actualizar sala';

    -- Marcar inasistencia: dispara trigger sancionar_inasistencia (pregunta A4(a))
    UPDATE salas.reserva SET estado = 'no_asistio' WHERE id = 9;

    SELECT sancionado_hasta INTO v_sancion
    FROM salas.estudiante WHERE codigo = '2610003';

    IF v_sancion IS DISTINCT FROM CURRENT_DATE + 7 THEN
        RAISE EXCEPTION 'FALLO: el trigger no aplicó sanción a 2610003 (valor: %)', v_sancion;
    END IF;
    RAISE NOTICE 'OK: trigger sancionar_inasistencia ejecutado por coordinación';

    -- Reactivar reserva 5: dispara trigger validar_reserva -> sala_libre (pregunta A4(b))
    -- Debe fallar por cruce con la reserva 11 hecha por el estudiante, NO por permisos
    BEGIN
        UPDATE salas.reserva SET estado = 'activa' WHERE id = 5;
        RAISE EXCEPTION 'FALLO: coordinación pudo reactivar reserva 5 con cruce';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'La sala 2 ya está reservada en ese horario' THEN
            RAISE EXCEPTION 'FALLO: mensaje inesperado al reactivar reserva 5: %', SQLERRM;
        END IF;
        RAISE NOTICE 'OK: trigger validar_reserva + sala_libre ejecutado (%)', SQLERRM;
    END;

    -- Denegadas por permisos (42501)
    BEGIN
        EXECUTE 'DELETE FROM salas.sala WHERE id_sala = 4';
        RAISE EXCEPTION 'FALLO: coordinación pudo borrar sala';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: coordinación no puede borrar sala (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'DELETE FROM salas.reserva WHERE id = 5';
        RAISE EXCEPTION 'FALLO: coordinación pudo borrar reserva';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: coordinación no puede borrar reserva (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'UPDATE salas.reserva SET inicio = inicio + interval ''1 hour'' WHERE id = 9';
        RAISE EXCEPTION 'FALLO: coordinación pudo modificar inicio de reserva';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: coordinación no puede modificar inicio (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'UPDATE salas.estudiante SET correo = ''otro@ejemplo.edu.co'' WHERE codigo = ''2610001''';
        RAISE EXCEPTION 'FALLO: coordinación pudo modificar correo de estudiante';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: coordinación no puede modificar correo (%)', SQLERRM;
    END;
END;
$$;

-- ------------------------------------------------------------
-- 3. AUDITOR
-- ------------------------------------------------------------
SET LOCAL ROLE s25_auditor;

DO $$
BEGIN
    -- Permitida
    PERFORM * FROM salas.uso_salas;
    RAISE NOTICE 'OK: auditor consulta uso_salas';

    -- Denegadas
    BEGIN
        EXECUTE 'SELECT * FROM salas.agenda';
        RAISE EXCEPTION 'FALLO: auditor pudo consultar agenda';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: auditor no puede ver agenda (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'SELECT * FROM salas.reserva LIMIT 1';
        RAISE EXCEPTION 'FALLO: auditor pudo consultar reserva';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: auditor no puede ver reserva (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'SELECT * FROM salas.estudiante LIMIT 1';
        RAISE EXCEPTION 'FALLO: auditor pudo consultar estudiante';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: auditor no puede ver estudiante (%)', SQLERRM;
    END;

    BEGIN
        CALL salas.reservar(
            '2610001', 1,
            salas.dia(5)::timestamp + time '10:00',
            salas.dia(5)::timestamp + time '11:00',
            2
        );
        RAISE EXCEPTION 'FALLO: auditor pudo llamar reservar (faltó REVOKE FROM PUBLIC)';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: auditor no puede ejecutar reservar (%)', SQLERRM;
    END;
END;
$$;

-- ------------------------------------------------------------
-- 4. MONITORES (s25_juan y s25_sofia heredan de s25_monitores)
-- ------------------------------------------------------------
SET LOCAL ROLE s25_juan;

DO $$
BEGIN
    PERFORM * FROM salas.agenda;
    RAISE NOTICE 'OK: s25_juan consulta agenda';

    BEGIN
        EXECUTE 'SELECT * FROM salas.sala';
        RAISE EXCEPTION 'FALLO: s25_juan pudo consultar sala';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: s25_juan no puede ver sala (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'SELECT * FROM salas.reserva LIMIT 1';
        RAISE EXCEPTION 'FALLO: s25_juan pudo consultar reserva';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: s25_juan no puede ver reserva (%)', SQLERRM;
    END;
END;
$$;

SET LOCAL ROLE s25_sofia;

DO $$
BEGIN
    PERFORM * FROM salas.agenda;
    RAISE NOTICE 'OK: s25_sofia consulta agenda';

    BEGIN
        EXECUTE 'SELECT * FROM salas.sala';
        RAISE EXCEPTION 'FALLO: s25_sofia pudo consultar sala';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: s25_sofia no puede ver sala (%)', SQLERRM;
    END;

    BEGIN
        EXECUTE 'SELECT * FROM salas.reserva LIMIT 1';
        RAISE EXCEPTION 'FALLO: s25_sofia pudo consultar reserva';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK: s25_sofia no puede ver reserva (%)', SQLERRM;
    END;
END;
$$;

ROLLBACK;
RESET ROLE;

\echo 'Fin de las pruebas S25 A4 (batería completa superada; cambios revertidos).'
