-- S25 (A1 a A3): creación y configuración de roles para el esquema salas.
-- Contraseñas de desarrollo para el laboratorio; no usar en producción.
-- Requiere haber ejecutado antes scripts/S25-salas.sql.
--
-- Equivalente al script S25-permisos.sql de la solución de referencia,
-- adaptado para ser idempotente incluso si existen otras bases en el servidor
-- que referencien estos roles (por ejemplo, una base de restauración).

\set ON_ERROR_STOP on
SET search_path TO salas;

BEGIN;

-- Crear los roles si todavía no existen
DO $$
DECLARE
    r text;
BEGIN
    FOREACH r IN ARRAY ARRAY[
        's25_estudiante', 's25_coordinacion', 's25_auditor',
        's25_monitores', 's25_juan', 's25_sofia'
    ]
    LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('CREATE ROLE %I', r);
        END IF;
    END LOOP;
END;
$$;

-- A1. Roles, atributos mínimos y contraseñas de desarrollo
ALTER ROLE s25_estudiante
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS
    PASSWORD 'estudiante2026';

ALTER ROLE s25_coordinacion
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS
    PASSWORD 'coordinacion2026';

ALTER ROLE s25_auditor
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS
    PASSWORD 'auditor2026';

ALTER ROLE s25_monitores
    WITH NOLOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS
    PASSWORD NULL;

ALTER ROLE s25_juan
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS
    PASSWORD 'juan2026';

ALTER ROLE s25_sofia
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS
    PASSWORD 'sofia2026';

-- Limpiar permisos previos sobre el esquema salas para asegurar idempotencia
REVOKE ALL ON SCHEMA salas FROM PUBLIC,
    s25_estudiante, s25_coordinacion, s25_auditor,
    s25_monitores, s25_juan, s25_sofia;
REVOKE ALL ON ALL TABLES IN SCHEMA salas FROM PUBLIC,
    s25_estudiante, s25_coordinacion, s25_auditor,
    s25_monitores, s25_juan, s25_sofia;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA salas FROM PUBLIC,
    s25_estudiante, s25_coordinacion, s25_auditor,
    s25_monitores, s25_juan, s25_sofia;
REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA salas FROM PUBLIC,
    s25_estudiante, s25_coordinacion, s25_auditor,
    s25_monitores, s25_juan, s25_sofia;

GRANT USAGE ON SCHEMA salas TO s25_estudiante, s25_coordinacion, s25_auditor;

-- A2. Los procedimientos, única puerta a reserva
ALTER PROCEDURE salas.reservar(varchar, integer, timestamp, timestamp, integer)
    SECURITY DEFINER SET search_path = salas, pg_temp;
ALTER PROCEDURE salas.cancelar(integer)
    SECURITY DEFINER SET search_path = salas, pg_temp;

-- Estudiante
GRANT SELECT ON salas.sala, salas.sala_recurso, salas.agenda TO s25_estudiante;
GRANT EXECUTE ON PROCEDURE salas.reservar(varchar, integer, timestamp, timestamp, integer),
                           salas.cancelar(integer) TO s25_estudiante;
GRANT EXECUTE ON FUNCTION salas.dia(integer), salas.horas_semana(varchar, date) TO s25_estudiante;

-- Coordinación
GRANT SELECT, INSERT, UPDATE ON salas.sala TO s25_coordinacion;
GRANT SELECT, INSERT, DELETE ON salas.sala_recurso TO s25_coordinacion;
GRANT SELECT ON salas.estudiante, salas.reserva, salas.agenda, salas.uso_salas TO s25_coordinacion;
GRANT UPDATE (estado) ON salas.reserva TO s25_coordinacion;
GRANT UPDATE (sancionado_hasta) ON salas.estudiante TO s25_coordinacion;
GRANT EXECUTE ON PROCEDURE salas.reservar(varchar, integer, timestamp, timestamp, integer),
                           salas.cancelar(integer) TO s25_coordinacion;
GRANT EXECUTE ON FUNCTION salas.dia(integer),
                          salas.sala_libre(integer, timestamp, timestamp, integer),
                          salas.horas_semana(varchar, date) TO s25_coordinacion;

-- Auditor
GRANT SELECT ON salas.uso_salas TO s25_auditor;

-- A3. Monitores: un grupo y dos personas
GRANT USAGE ON SCHEMA salas TO s25_monitores;
GRANT SELECT ON salas.agenda TO s25_monitores;
GRANT s25_monitores TO s25_juan, s25_sofia;

COMMIT;
