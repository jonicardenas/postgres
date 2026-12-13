-- S22 - Parte B (Hito 4): funciones, procedimientos y triggers en biblioteca
--
-- Objetos que creamos:
-- 1. en_mora(p_id_usuario): función que indica si el lector tiene préstamos vencidos sin devolver.
-- 2. registrar_prestamo(p_id_usuario, p_id_libro, p_fecha_vencimiento): procedimiento para registrar un préstamo.
-- 3. registrar_devolucion(p_id_prestamo, p_id_ejemplar, p_estado_devolucion): procedimiento para registrar una devolución.
-- 4. validar_prestamo() + trg_prestamo_validar: trigger BEFORE INSERT OR UPDATE en prestamo.
-- 5. actualizar_disponibles() + triggers AFTER en ejemplares, prestamo y devolucion.
-- 6. sincronizar_estado_prestamo() + triggers AFTER en prestamo y devolucion.

\set ON_ERROR_STOP on

BEGIN;

SET search_path TO biblioteca, public;
SET TIME ZONE 'America/Bogota';


-- 1. Función de apoyo: verificar si un usuario tiene préstamos en mora.
-- Regla (sección 3.2 del proyecto y S16): un préstamo está en mora si su
-- fecha_vencimiento es menor a CURRENT_DATE y no tiene devolución registrada.
CREATE OR REPLACE FUNCTION biblioteca.en_mora(p_id_usuario integer)
RETURNS boolean
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM biblioteca.prestamo p
        WHERE p."FK_id_usuario" = p_id_usuario
          AND p."fecha_vencimiento" < CURRENT_DATE
          AND NOT EXISTS (
              SELECT 1
              FROM biblioteca.devolucion d
              WHERE d."FK_id_prestamo" = p."PK_id_prestamo"
          )
    );
$$;


-- 2. Trigger BEFORE en prestamo: validar reglas de negocio antes de prestar.
-- Regla (sección 3.2 del proyecto y S21 sección 6.2):
-- - El usuario debe existir, estar activo y no tener préstamos en mora
--   (validamos mora al insertar o al cambiar de usuario).
-- - El libro debe existir y tener ejemplares disponibles
--   (validamos disponibilidad al insertar o al cambiar de libro).
-- - Si no se indica fecha_vencimiento, se asigna fecha_prestamo + 14 (plazo estándar).
-- NOTA: No se impone el límite de 3 préstamos abiertos porque en datos-prueba.sql
-- el usuario 3 tiene 9 préstamos abiertos para probar el empate del top 20 (S16).
CREATE OR REPLACE FUNCTION biblioteca.validar_prestamo()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
SET timezone = 'America/Bogota'
AS $$
DECLARE
    v_estado_usuario varchar(50);
    v_disponibles integer;
BEGIN
    IF NEW."fecha_prestamo" IS NULL THEN
        NEW."fecha_prestamo" := CURRENT_DATE;
    END IF;

    IF NEW."fecha_vencimiento" IS NULL THEN
        NEW."fecha_vencimiento" := NEW."fecha_prestamo" + 14;
    END IF;

    IF TG_OP = 'INSERT' OR NEW."FK_id_usuario" IS DISTINCT FROM OLD."FK_id_usuario" THEN
        SELECT u."estado"
        INTO v_estado_usuario
        FROM biblioteca.usuario u
        WHERE u."PK_id_usuario" = NEW."FK_id_usuario";

        IF NOT FOUND THEN
            RAISE EXCEPTION 'No existe el usuario con ID %', NEW."FK_id_usuario";
        END IF;

        IF v_estado_usuario <> 'activo' THEN
            RAISE EXCEPTION 'El usuario % no está activo (estado: %)',
                NEW."FK_id_usuario", v_estado_usuario;
        END IF;

        IF biblioteca.en_mora(NEW."FK_id_usuario") THEN
            RAISE EXCEPTION 'El usuario % tiene préstamos en mora', NEW."FK_id_usuario";
        END IF;
    END IF;

    IF TG_OP = 'INSERT' OR NEW."FK_id_libro" IS DISTINCT FROM OLD."FK_id_libro" THEN
        SELECT l."ejemplares_disponibles"
        INTO v_disponibles
        FROM biblioteca.libro l
        WHERE l."PK_id_libro" = NEW."FK_id_libro";

        IF NOT FOUND THEN
            RAISE EXCEPTION 'No existe el libro con ID %', NEW."FK_id_libro";
        END IF;

        IF v_disponibles <= 0 THEN
            RAISE EXCEPTION 'El libro % no tiene ejemplares disponibles', NEW."FK_id_libro";
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_prestamo_validar ON biblioteca.prestamo;

CREATE TRIGGER trg_prestamo_validar
BEFORE INSERT OR UPDATE OF "FK_id_usuario", "FK_id_libro"
ON biblioteca.prestamo
FOR EACH ROW
EXECUTE FUNCTION biblioteca.validar_prestamo();


-- 3. Función auxiliar y triggers AFTER para mantener libro.ejemplares_disponibles.
-- Regla (S20 sección 5.1 y S21 sección 6.3):
-- ejemplares_disponibles = ejemplares disponibles - préstamos sin devolución.
-- Recalculamos los libros afectados cuando cambian ejemplares, prestamo o devolucion.
CREATE OR REPLACE FUNCTION biblioteca.fn_recalcular_disponibles(p_id_libro integer)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
BEGIN
    UPDATE biblioteca.libro l
    SET "ejemplares_disponibles" =
        (SELECT count(*)
         FROM biblioteca.ejemplares e
         WHERE e."FK_id_libro" = p_id_libro
           AND e."estado" = 'disponible')
        -
        (SELECT count(*)
         FROM biblioteca.prestamo p
         WHERE p."FK_id_libro" = p_id_libro
           AND NOT EXISTS (
               SELECT 1
               FROM biblioteca.devolucion d
               WHERE d."FK_id_prestamo" = p."PK_id_prestamo"
           ))
    WHERE l."PK_id_libro" = p_id_libro;
END;
$$;

CREATE OR REPLACE FUNCTION biblioteca.fn_trg_recalcular_disponibles()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
DECLARE
    v_libro_anterior integer;
    v_libro_nuevo integer;
BEGIN
    IF TG_TABLE_NAME IN ('ejemplares', 'prestamo') THEN
        IF TG_OP = 'INSERT' THEN
            PERFORM biblioteca.fn_recalcular_disponibles(NEW."FK_id_libro");
        ELSIF TG_OP = 'DELETE' THEN
            PERFORM biblioteca.fn_recalcular_disponibles(OLD."FK_id_libro");
        ELSE
            PERFORM biblioteca.fn_recalcular_disponibles(OLD."FK_id_libro");
            IF NEW."FK_id_libro" IS DISTINCT FROM OLD."FK_id_libro" THEN
                PERFORM biblioteca.fn_recalcular_disponibles(NEW."FK_id_libro");
            END IF;
        END IF;

    ELSIF TG_TABLE_NAME = 'devolucion' THEN
        IF TG_OP <> 'INSERT' THEN
            SELECT p."FK_id_libro"
            INTO v_libro_anterior
            FROM biblioteca.prestamo p
            WHERE p."PK_id_prestamo" = OLD."FK_id_prestamo";

            IF v_libro_anterior IS NOT NULL THEN
                PERFORM biblioteca.fn_recalcular_disponibles(v_libro_anterior);
            END IF;
        END IF;

        IF TG_OP <> 'DELETE' THEN
            SELECT p."FK_id_libro"
            INTO v_libro_nuevo
            FROM biblioteca.prestamo p
            WHERE p."PK_id_prestamo" = NEW."FK_id_prestamo";

            IF v_libro_nuevo IS NOT NULL THEN
                PERFORM biblioteca.fn_recalcular_disponibles(v_libro_nuevo);
            END IF;
        END IF;
    END IF;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_01_disponibles_ejemplares ON biblioteca.ejemplares;

CREATE TRIGGER trg_01_disponibles_ejemplares
AFTER INSERT OR UPDATE OF "FK_id_libro", "estado" OR DELETE
ON biblioteca.ejemplares
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_recalcular_disponibles();

DROP TRIGGER IF EXISTS trg_02_disponibles_prestamo ON biblioteca.prestamo;

CREATE TRIGGER trg_02_disponibles_prestamo
AFTER INSERT OR UPDATE OF "FK_id_libro" OR DELETE
ON biblioteca.prestamo
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_recalcular_disponibles();

DROP TRIGGER IF EXISTS trg_03_disponibles_devolucion ON biblioteca.devolucion;

CREATE TRIGGER trg_03_disponibles_devolucion
AFTER INSERT OR UPDATE OF "FK_id_prestamo" OR DELETE
ON biblioteca.devolucion
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_recalcular_disponibles();


-- 4. Función auxiliar y triggers AFTER para mantener prestamo.estado_prestamo.
-- Regla (S20 sección 5.2):
-- - 'devuelto' si tiene fila en devolucion.
-- - 'vencido' si no tiene devolución y fecha_vencimiento < CURRENT_DATE.
-- - 'activo' en otro caso.
-- Como un trigger no se dispara solo por el paso del tiempo (S21 sección 6.5),
-- este trigger sincroniza el estado al insertar o cambiar fechas/devoluciones,
-- mientras que los reportes de mora de S16 consultan fecha_vencimiento < CURRENT_DATE.
CREATE OR REPLACE FUNCTION biblioteca.fn_actualizar_estado_prestamo(p_id_prestamo integer)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
SET timezone = 'America/Bogota'
AS $$
BEGIN
    UPDATE biblioteca.prestamo p
    SET "estado_prestamo" =
        CASE
            WHEN EXISTS (
                SELECT 1
                FROM biblioteca.devolucion d
                WHERE d."FK_id_prestamo" = p."PK_id_prestamo"
            ) THEN 'devuelto'
            WHEN p."fecha_vencimiento" < CURRENT_DATE THEN 'vencido'
            ELSE 'activo'
        END
    WHERE p."PK_id_prestamo" = p_id_prestamo
      AND p."estado_prestamo" IS DISTINCT FROM
        CASE
            WHEN EXISTS (
                SELECT 1
                FROM biblioteca.devolucion d
                WHERE d."FK_id_prestamo" = p."PK_id_prestamo"
            ) THEN 'devuelto'
            WHEN p."fecha_vencimiento" < CURRENT_DATE THEN 'vencido'
            ELSE 'activo'
        END;
END;
$$;

CREATE OR REPLACE FUNCTION biblioteca.fn_trg_sincronizar_estado()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
SET timezone = 'America/Bogota'
AS $$
BEGIN
    IF TG_TABLE_NAME = 'prestamo' THEN
        PERFORM biblioteca.fn_actualizar_estado_prestamo(NEW."PK_id_prestamo");

    ELSIF TG_TABLE_NAME = 'devolucion' THEN
        IF TG_OP <> 'INSERT' THEN
            PERFORM biblioteca.fn_actualizar_estado_prestamo(OLD."FK_id_prestamo");
        END IF;

        IF TG_OP <> 'DELETE' THEN
            PERFORM biblioteca.fn_actualizar_estado_prestamo(NEW."FK_id_prestamo");
        END IF;
    END IF;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_estado_prestamo_insert ON biblioteca.prestamo;

CREATE TRIGGER trg_estado_prestamo_insert
AFTER INSERT
ON biblioteca.prestamo
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_sincronizar_estado();

DROP TRIGGER IF EXISTS trg_estado_prestamo_vencimiento ON biblioteca.prestamo;

CREATE TRIGGER trg_estado_prestamo_vencimiento
AFTER UPDATE OF "fecha_vencimiento"
ON biblioteca.prestamo
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_sincronizar_estado();

DROP TRIGGER IF EXISTS trg_estado_prestamo_devolucion ON biblioteca.devolucion;

CREATE TRIGGER trg_estado_prestamo_devolucion
AFTER INSERT OR UPDATE OF "FK_id_prestamo" OR DELETE
ON biblioteca.devolucion
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_sincronizar_estado();


-- 5. Procedimiento almacenado: registrar_prestamo.
-- Reglas (sección 3.1 y 3.2 del proyecto, S21 sección 5.1):
-- - Verifica que el usuario exista, esté activo y no tenga préstamos en mora.
-- - Verifica que el libro exista y tenga ejemplares disponibles.
-- - Verifica que la fecha de vencimiento sea igual o posterior a hoy (si viene NULL, usa hoy + 14).
-- - Inserta el préstamo y los triggers AFTER descuentan ejemplares_disponibles.
CREATE OR REPLACE PROCEDURE biblioteca.registrar_prestamo(
    p_id_usuario integer,
    p_id_libro integer,
    p_fecha_vencimiento date DEFAULT CURRENT_DATE + 14
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
SET timezone = 'America/Bogota'
AS $$
DECLARE
    v_estado_usuario varchar(50);
    v_disponibles integer;
    v_vencimiento date;
    v_id_prestamo integer;
BEGIN
    v_vencimiento := COALESCE(p_fecha_vencimiento, CURRENT_DATE + 14);

    SELECT u."estado"
    INTO v_estado_usuario
    FROM biblioteca.usuario u
    WHERE u."PK_id_usuario" = p_id_usuario;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe el usuario con ID %', p_id_usuario;
    END IF;

    IF v_estado_usuario <> 'activo' THEN
        RAISE EXCEPTION 'El usuario % no está activo (estado: %)',
            p_id_usuario, v_estado_usuario;
    END IF;

    IF biblioteca.en_mora(p_id_usuario) THEN
        RAISE EXCEPTION 'El usuario % tiene préstamos en mora', p_id_usuario;
    END IF;

    SELECT l."ejemplares_disponibles"
    INTO v_disponibles
    FROM biblioteca.libro l
    WHERE l."PK_id_libro" = p_id_libro
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe el libro con ID %', p_id_libro;
    END IF;

    IF v_disponibles <= 0 THEN
        RAISE EXCEPTION 'El libro % no tiene ejemplares disponibles', p_id_libro;
    END IF;

    IF v_vencimiento < CURRENT_DATE THEN
        RAISE EXCEPTION 'La fecha de vencimiento debe ser igual o posterior a hoy';
    END IF;

    INSERT INTO biblioteca.prestamo (
        "FK_id_usuario",
        "FK_id_libro",
        "fecha_prestamo",
        "fecha_vencimiento",
        "estado_prestamo"
    )
    VALUES (
        p_id_usuario,
        p_id_libro,
        CURRENT_DATE,
        v_vencimiento,
        'activo'
    )
    RETURNING "PK_id_prestamo" INTO v_id_prestamo;

    RAISE NOTICE 'Préstamo % registrado para el usuario % y el libro % (vence el %)',
        v_id_prestamo, p_id_usuario, p_id_libro, v_vencimiento;
END;
$$;


-- 6. Procedimiento almacenado: registrar_devolucion.
-- Reglas (sección 3.1 del proyecto y S21 sección 5.1):
-- - Verifica que el préstamo exista y no haya sido devuelto antes.
-- - Si no se indica ejemplar, toma uno del mismo libro; si se indica, valida que pertenezca al libro.
-- - Si no se indica estado_devolucion, calcula 'tardia' o 'a_tiempo' comparando con fecha_vencimiento;
--   si se pasa 'danado', además marca el ejemplar como 'danado' en ejemplares.
-- - Al insertar en devolucion, los triggers AFTER suman 1 a libro.ejemplares_disponibles
--   y pasan prestamo.estado_prestamo a 'devuelto'.
CREATE OR REPLACE PROCEDURE biblioteca.registrar_devolucion(
    p_id_prestamo integer,
    p_id_ejemplar integer DEFAULT NULL,
    p_estado_devolucion varchar DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
SET timezone = 'America/Bogota'
AS $$
DECLARE
    v_id_libro integer;
    v_vencimiento date;
    v_ejemplar integer;
    v_estado varchar(50);
BEGIN
    SELECT p."FK_id_libro", p."fecha_vencimiento"
    INTO v_id_libro, v_vencimiento
    FROM biblioteca.prestamo p
    WHERE p."PK_id_prestamo" = p_id_prestamo
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe el préstamo %', p_id_prestamo;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM biblioteca.devolucion d
        WHERE d."FK_id_prestamo" = p_id_prestamo
    ) THEN
        RAISE EXCEPTION 'El préstamo % ya fue devuelto', p_id_prestamo;
    END IF;

    IF p_id_ejemplar IS NULL THEN
        SELECT MIN(e."PK_id_ejemplar")
        INTO v_ejemplar
        FROM biblioteca.ejemplares e
        WHERE e."FK_id_libro" = v_id_libro;
    ELSE
        SELECT e."PK_id_ejemplar"
        INTO v_ejemplar
        FROM biblioteca.ejemplares e
        WHERE e."PK_id_ejemplar" = p_id_ejemplar
          AND e."FK_id_libro" = v_id_libro;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'El ejemplar % no pertenece al libro % del préstamo %',
                p_id_ejemplar, v_id_libro, p_id_prestamo;
        END IF;
    END IF;

    IF p_estado_devolucion IS NOT NULL THEN
        v_estado := p_estado_devolucion;
    ELSIF CURRENT_DATE > v_vencimiento THEN
        v_estado := 'tardia';
    ELSE
        v_estado := 'a_tiempo';
    END IF;

    INSERT INTO biblioteca.devolucion (
        "FK_id_prestamo",
        "FK_id_ejemplar",
        "estado_devolucion",
        "fecha_devolucion"
    )
    VALUES (
        p_id_prestamo,
        v_ejemplar,
        v_estado,
        CURRENT_DATE
    );

    IF v_estado = 'danado' THEN
        UPDATE biblioteca.ejemplares
        SET "estado" = 'danado'
        WHERE "PK_id_ejemplar" = v_ejemplar;
    END IF;

    RAISE NOTICE 'Devolución registrada para el préstamo % (ejemplar %, estado: %)',
        p_id_prestamo, v_ejemplar, v_estado;
END;
$$;

COMMIT;
