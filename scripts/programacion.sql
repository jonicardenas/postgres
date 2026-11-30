
-- ============================================================
-- S22 - Parte B
-- Programación de lógica en la base de datos
-- Esquema: biblioteca
--
-- Objetos:
-- 1. Procedimiento para registrar préstamos.
-- 2. Trigger para mantener ejemplares_disponibles.
-- 3. Trigger para mantener estado_prestamo.
--
-- Se conservan las reglas y fórmulas de S20.
-- No se establece un máximo de préstamos por usuario.
-- ============================================================

BEGIN;

SET search_path TO biblioteca, public;
SET TIME ZONE 'America/Bogota';


-- ============================================================
-- 1. FUNCION AUXILIAR: RECALCULAR EJEMPLARES DISPONIBLES
--
-- Regla de S20:
-- Ejemplares físicos - préstamos que no tienen devolución.
--
-- Se conserva la fórmula original, sin cambiar su semántica.
-- ============================================================

CREATE OR REPLACE FUNCTION biblioteca.fn_recalcular_disponibles(
    p_id_libro integer
)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE biblioteca.libro l
    SET "ejemplares_disponibles" =
        (SELECT count(*)
         FROM biblioteca.ejemplares e
         WHERE e."FK_id_libro" = p_id_libro)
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


-- ============================================================
-- 2. FUNCION PARA EL TRIGGER DE EJEMPLARES DISPONIBLES
--
-- Atiende cambios en:
-- - ejemplares: inserción, actualización o eliminación.
-- - prestamo: inserción, actualización o eliminación.
-- - devolucion: inserción, actualización o eliminación.
--
-- Recalcula los libros afectados por cada operación.
-- ============================================================

CREATE OR REPLACE FUNCTION biblioteca.fn_trg_recalcular_disponibles()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_libro_anterior integer;
    v_libro_nuevo integer;
BEGIN

    IF TG_TABLE_NAME = 'ejemplares' THEN

        IF TG_OP = 'INSERT' THEN
            PERFORM biblioteca.fn_recalcular_disponibles(
                NEW."FK_id_libro"
            );

        ELSIF TG_OP = 'DELETE' THEN
            PERFORM biblioteca.fn_recalcular_disponibles(
                OLD."FK_id_libro"
            );

        ELSE
            PERFORM biblioteca.fn_recalcular_disponibles(
                OLD."FK_id_libro"
            );

            IF NEW."FK_id_libro" IS DISTINCT FROM OLD."FK_id_libro" THEN
                PERFORM biblioteca.fn_recalcular_disponibles(
                    NEW."FK_id_libro"
                );
            END IF;
        END IF;


    ELSIF TG_TABLE_NAME = 'prestamo' THEN

        IF TG_OP = 'INSERT' THEN
            PERFORM biblioteca.fn_recalcular_disponibles(
                NEW."FK_id_libro"
            );

        ELSIF TG_OP = 'DELETE' THEN
            PERFORM biblioteca.fn_recalcular_disponibles(
                OLD."FK_id_libro"
            );

        ELSE
            PERFORM biblioteca.fn_recalcular_disponibles(
                OLD."FK_id_libro"
            );

            IF NEW."FK_id_libro" IS DISTINCT FROM OLD."FK_id_libro" THEN
                PERFORM biblioteca.fn_recalcular_disponibles(
                    NEW."FK_id_libro"
                );
            END IF;
        END IF;


    ELSIF TG_TABLE_NAME = 'devolucion' THEN

        IF TG_OP <> 'INSERT' THEN
            SELECT p."FK_id_libro"
            INTO v_libro_anterior
            FROM biblioteca.prestamo p
            WHERE p."PK_id_prestamo" = OLD."FK_id_prestamo";

            IF v_libro_anterior IS NOT NULL THEN
                PERFORM biblioteca.fn_recalcular_disponibles(
                    v_libro_anterior
                );
            END IF;
        END IF;

        IF TG_OP <> 'DELETE' THEN
            SELECT p."FK_id_libro"
            INTO v_libro_nuevo
            FROM biblioteca.prestamo p
            WHERE p."PK_id_prestamo" = NEW."FK_id_prestamo";

            IF v_libro_nuevo IS NOT NULL THEN
                PERFORM biblioteca.fn_recalcular_disponibles(
                    v_libro_nuevo
                );
            END IF;
        END IF;

    END IF;

    RETURN NULL;
END;
$$;


-- ============================================================
-- 3. TRIGGERS PARA EJEMPLARES DISPONIBLES
-- ============================================================

DROP TRIGGER IF EXISTS trg_01_disponibles_ejemplares
ON biblioteca.ejemplares;

CREATE TRIGGER trg_01_disponibles_ejemplares
AFTER INSERT OR UPDATE OR DELETE
ON biblioteca.ejemplares
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_recalcular_disponibles();


DROP TRIGGER IF EXISTS trg_02_disponibles_prestamo
ON biblioteca.prestamo;

CREATE TRIGGER trg_02_disponibles_prestamo
AFTER INSERT OR UPDATE OR DELETE
ON biblioteca.prestamo
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_recalcular_disponibles();


DROP TRIGGER IF EXISTS trg_03_disponibles_devolucion
ON biblioteca.devolucion;

CREATE TRIGGER trg_03_disponibles_devolucion
AFTER INSERT OR UPDATE OR DELETE
ON biblioteca.devolucion
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_recalcular_disponibles();


-- ============================================================
-- 4. FUNCION AUXILIAR: ACTUALIZAR ESTADO DEL PRESTAMO
--
-- Regla de S20:
-- - Si tiene devolución: devuelto.
-- - Si no tiene devolución y venció: vencido.
-- - En otro caso: activo.
--
-- La fecha se interpreta en la zona horaria de Colombia.
-- ============================================================

CREATE OR REPLACE FUNCTION biblioteca.fn_actualizar_estado_prestamo(
    p_id_prestamo integer
)
RETURNS void
LANGUAGE plpgsql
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

            WHEN p."fecha_vencimiento" < CURRENT_DATE
                THEN 'vencido'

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

            WHEN p."fecha_vencimiento" < CURRENT_DATE
                THEN 'vencido'

            ELSE 'activo'
        END;

END;
$$;


-- ============================================================
-- 5. FUNCION PARA EL TRIGGER DE ESTADO DEL PRESTAMO
--
-- Se ejecuta por cambios en prestamos y devoluciones.
-- ============================================================

CREATE OR REPLACE FUNCTION biblioteca.fn_trg_sincronizar_estado()
RETURNS trigger
LANGUAGE plpgsql
SET timezone = 'America/Bogota'
AS $$
BEGIN

    IF TG_TABLE_NAME = 'prestamo' THEN

        PERFORM biblioteca.fn_actualizar_estado_prestamo(
            NEW."PK_id_prestamo"
        );

    ELSIF TG_TABLE_NAME = 'devolucion' THEN

        IF TG_OP <> 'INSERT' THEN
            PERFORM biblioteca.fn_actualizar_estado_prestamo(
                OLD."FK_id_prestamo"
            );
        END IF;

        IF TG_OP <> 'DELETE' THEN
            PERFORM biblioteca.fn_actualizar_estado_prestamo(
                NEW."FK_id_prestamo"
            );
        END IF;

    END IF;

    RETURN NULL;
END;
$$;


-- ============================================================
-- 6. TRIGGERS PARA SINCRONIZAR EL ESTADO DEL PRESTAMO
-- ============================================================

DROP TRIGGER IF EXISTS trg_estado_prestamo_insert
ON biblioteca.prestamo;

CREATE TRIGGER trg_estado_prestamo_insert
AFTER INSERT
ON biblioteca.prestamo
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_sincronizar_estado();


DROP TRIGGER IF EXISTS trg_estado_prestamo_vencimiento
ON biblioteca.prestamo;

CREATE TRIGGER trg_estado_prestamo_vencimiento
AFTER UPDATE OF "fecha_vencimiento"
ON biblioteca.prestamo
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_sincronizar_estado();


DROP TRIGGER IF EXISTS trg_estado_prestamo_devolucion
ON biblioteca.devolucion;

CREATE TRIGGER trg_estado_prestamo_devolucion
AFTER INSERT OR UPDATE OR DELETE
ON biblioteca.devolucion
FOR EACH ROW
EXECUTE FUNCTION biblioteca.fn_trg_sincronizar_estado();


-- ============================================================
-- 7. PROCEDIMIENTO: REGISTRAR PRESTAMO
--
-- Reglas propuestas:
-- - El usuario debe existir y estar activo.
-- - El libro debe existir.
-- - Debe tener ejemplares disponibles según el dato de S20.
-- - La fecha de vencimiento no puede ser anterior a hoy.
--
-- No se establece un máximo de préstamos por usuario.
-- ============================================================

CREATE OR REPLACE PROCEDURE biblioteca.registrar_prestamo(
    p_id_usuario integer,
    p_id_libro integer,
    p_fecha_vencimiento date
)
LANGUAGE plpgsql
SET timezone = 'America/Bogota'
AS $$
DECLARE
    v_estado_usuario varchar(50);
    v_disponibles integer;
BEGIN

    -- Verificar que el usuario exista y esté activo.
    SELECT u."estado"
    INTO v_estado_usuario
    FROM biblioteca.usuario u
    WHERE u."PK_id_usuario" = p_id_usuario
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'No existe el usuario con ID %',
            p_id_usuario;
    END IF;

    IF v_estado_usuario <> 'activo' THEN
        RAISE EXCEPTION
            'El usuario % no está activo. Estado actual: %',
            p_id_usuario,
            v_estado_usuario;
    END IF;


    -- Verificar que el libro exista y bloquear su fila
    -- para evitar registros simultáneos sobre su disponibilidad.
    SELECT l."ejemplares_disponibles"
    INTO v_disponibles
    FROM biblioteca.libro l
    WHERE l."PK_id_libro" = p_id_libro
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'No existe el libro con ID %',
            p_id_libro;
    END IF;

    IF v_disponibles <= 0 THEN
        RAISE EXCEPTION
            'El libro % no tiene ejemplares disponibles',
            p_id_libro;
    END IF;


    -- Validar fecha de vencimiento.
    IF p_fecha_vencimiento IS NULL
       OR p_fecha_vencimiento < CURRENT_DATE THEN

        RAISE EXCEPTION
            'La fecha de vencimiento debe ser igual o posterior a hoy';
    END IF;


    -- Registrar el préstamo.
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
        p_fecha_vencimiento,
        'activo'
    );

    RAISE NOTICE
        'Préstamo registrado para el usuario % y el libro %',
        p_id_usuario,
        p_id_libro;

END;
$$;


COMMIT;
