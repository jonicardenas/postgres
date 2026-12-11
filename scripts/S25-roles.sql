-- S25: creación y configuración de roles para el esquema salas.
-- Contraseñas de desarrollo para el laboratorio; no usar en producción.
-- Requiere haber ejecutado antes scripts/S25-salas.sql.

BEGIN;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 's25_estudiante') THEN
        CREATE ROLE s25_estudiante LOGIN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 's25_coordinacion') THEN
        CREATE ROLE s25_coordinacion LOGIN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 's25_auditor') THEN
        CREATE ROLE s25_auditor LOGIN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 's25_monitores') THEN
        CREATE ROLE s25_monitores NOLOGIN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 's25_juan') THEN
        CREATE ROLE s25_juan LOGIN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 's25_sofia') THEN
        CREATE ROLE s25_sofia LOGIN;
    END IF;
END
$$;

ALTER ROLE s25_estudiante LOGIN PASSWORD 'estudiante2026';
ALTER ROLE s25_coordinacion LOGIN PASSWORD 'coordinacion2026';
ALTER ROLE s25_auditor LOGIN PASSWORD 'auditor2026';
ALTER ROLE s25_monitores NOLOGIN;
ALTER ROLE s25_juan LOGIN PASSWORD 'juan2026';
ALTER ROLE s25_sofia LOGIN PASSWORD 'sofia2026';

REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA salas FROM PUBLIC;

ALTER PROCEDURE salas.reservar(varchar, integer, timestamp, timestamp, integer)
    SECURITY DEFINER
    SET search_path = salas, pg_temp;

ALTER PROCEDURE salas.cancelar(integer)
    SECURITY DEFINER
    SET search_path = salas, pg_temp;

GRANT USAGE ON SCHEMA salas
TO s25_estudiante, s25_coordinacion, s25_auditor, s25_monitores;

GRANT SELECT ON salas.sala, salas.sala_recurso, salas.agenda
TO s25_estudiante;

GRANT EXECUTE ON PROCEDURE salas.reservar(varchar, integer, timestamp, timestamp, integer)
TO s25_estudiante;

GRANT EXECUTE ON PROCEDURE salas.cancelar(integer)
TO s25_estudiante;

GRANT EXECUTE ON FUNCTION salas.dia(integer)
TO s25_estudiante;

GRANT EXECUTE ON FUNCTION salas.horas_semana(varchar, date)
TO s25_estudiante;

GRANT SELECT, INSERT, UPDATE ON salas.sala
TO s25_coordinacion;

GRANT SELECT, INSERT, DELETE ON salas.sala_recurso
TO s25_coordinacion;

GRANT SELECT ON salas.estudiante, salas.reserva, salas.agenda, salas.uso_salas
TO s25_coordinacion;

GRANT UPDATE(estado) ON salas.reserva
TO s25_coordinacion;

GRANT UPDATE(sancionado_hasta) ON salas.estudiante
TO s25_coordinacion;

GRANT EXECUTE ON PROCEDURE salas.reservar(varchar, integer, timestamp, timestamp, integer)
TO s25_coordinacion;

GRANT EXECUTE ON PROCEDURE salas.cancelar(integer)
TO s25_coordinacion;

GRANT EXECUTE ON FUNCTION salas.dia(integer)
TO s25_coordinacion;

GRANT EXECUTE ON FUNCTION salas.horas_semana(varchar, date)
TO s25_coordinacion;

GRANT EXECUTE ON FUNCTION salas.sala_libre(integer, timestamp, timestamp, integer)
TO s25_coordinacion;

GRANT SELECT ON salas.uso_salas
TO s25_auditor;

GRANT USAGE ON SCHEMA salas TO s25_monitores;
GRANT SELECT ON salas.agenda TO s25_monitores;

GRANT s25_monitores TO s25_juan;
GRANT s25_monitores TO s25_sofia;

COMMIT;
