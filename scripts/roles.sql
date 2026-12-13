-- ============================================================
-- S25 - Hito 5: roles y permisos del esquema biblioteca
-- Ejecutar como propietario del esquema o superusuario.
-- Prefijo exclusivo: biblio_
-- Documento de referencia: scripts/matriz-permisos.md
--
-- Contraseñas incluidas: SOLO DESARROLLO.
-- En producción deben sustituirse por credenciales seguras.
--
-- Roles:
--   biblio_lector
--   biblio_bibliotecario
--   biblio_administrador
--   biblio_auditor
--   biblio_api
--   biblio_owner (NOLOGIN: propietario interno de rutinas y vistas)
--
-- El script es repetible: crea los roles que falten y actualiza
-- la configuración y los permisos de los que ya existan.
-- ============================================================

\set ON_ERROR_STOP on

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Por defecto se conserva el comportamiento de una instalacion nueva.
-- Usar -v configurar_roles_globales=off para actualizar solo la base.
\if :{?configurar_roles_globales}
\else
    \set configurar_roles_globales on
\endif

\if :configurar_roles_globales
    \echo Configurando roles globales de PostgreSQL...

-- 1. Crear los roles si todavía no existen.
-- Matriz, secciones 2 y 9: creacion y reutilizacion de los seis roles.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'biblio_lector') THEN
        EXECUTE 'CREATE ROLE biblio_lector';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'biblio_bibliotecario') THEN
        EXECUTE 'CREATE ROLE biblio_bibliotecario';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'biblio_administrador') THEN
        EXECUTE 'CREATE ROLE biblio_administrador';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'biblio_auditor') THEN
        EXECUTE 'CREATE ROLE biblio_auditor';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'biblio_api') THEN
        EXECUTE 'CREATE ROLE biblio_api';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'biblio_owner') THEN
        EXECUTE 'CREATE ROLE biblio_owner';
    END IF;
END
$$;

-- 2. Configuración de los roles.
-- Matriz, secciones 2, 9 y 10: atributos y credenciales de desarrollo.
-- Contraseñas temporales de desarrollo; no reutilizar en producción.
ALTER ROLE biblio_lector
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE
    NOREPLICATION NOBYPASSRLS PASSWORD 'dev_lector_2026';

ALTER ROLE biblio_bibliotecario
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE
    NOREPLICATION NOBYPASSRLS PASSWORD 'dev_bibliotecario_2026';

ALTER ROLE biblio_administrador
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE
    NOREPLICATION NOBYPASSRLS PASSWORD 'dev_administrador_2026';

ALTER ROLE biblio_auditor
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE
    NOREPLICATION NOBYPASSRLS PASSWORD 'dev_auditor_2026';

ALTER ROLE biblio_api
    WITH LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE
    NOREPLICATION NOBYPASSRLS PASSWORD 'dev_api_2026';

-- Propietario interno: nunca inicia sesión ni recibe privilegios administrativos.
ALTER ROLE biblio_owner
    WITH NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE
    NOREPLICATION NOBYPASSRLS PASSWORD NULL;


\else
    \echo Omitiendo configuracion global de roles.
\endif

-- 3. Permisos base: retirar privilegios anteriores de estos roles.
-- Matriz, secciones 3 a 7: restricciones comunes a todos los roles.
-- No se eliminan roles ni objetos.
REVOKE ALL ON SCHEMA biblioteca FROM PUBLIC;

REVOKE ALL ON ALL TABLES IN SCHEMA biblioteca FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA biblioteca FROM PUBLIC;

-- Revocar tambien los privilegios concedidos por columna.
DO $$
DECLARE
    objeto record;
BEGIN
    FOR objeto IN
        SELECT
            n.nspname AS esquema,
            c.relname AS tabla,
            a.attname AS columna
        FROM pg_catalog.pg_attribute a
        JOIN pg_catalog.pg_class c ON c.oid = a.attrelid
        JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'biblioteca'
          AND c.relkind IN ('r', 'p', 'v', 'm', 'f')
          AND a.attnum > 0
          AND NOT a.attisdropped
          AND a.attacl IS NOT NULL
    LOOP
        EXECUTE format(
            'REVOKE ALL PRIVILEGES (%I) ON TABLE %I.%I FROM PUBLIC, biblio_lector, biblio_bibliotecario, biblio_administrador, biblio_auditor, biblio_api',
            objeto.columna,
            objeto.esquema,
            objeto.tabla
        );
    END LOOP;
END
$$;

REVOKE ALL ON ALL TABLES IN SCHEMA biblioteca
    FROM biblio_lector, biblio_bibliotecario,
         biblio_administrador, biblio_auditor, biblio_api;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA biblioteca
    FROM biblio_lector, biblio_bibliotecario,
         biblio_administrador, biblio_auditor, biblio_api;

REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA biblioteca
    FROM PUBLIC, biblio_lector, biblio_bibliotecario,
         biblio_administrador, biblio_auditor, biblio_api;

GRANT USAGE ON SCHEMA biblioteca
    TO biblio_lector, biblio_bibliotecario,
       biblio_administrador, biblio_auditor, biblio_api;

-- Permisos internos mínimos del propietario de las rutinas y vistas.
-- Matriz, seccion 4, fila biblio_owner: permisos internos sobre tablas.
-- No se conceden estos permisos a los perfiles funcionales.
GRANT USAGE ON SCHEMA biblioteca TO biblio_owner;

GRANT SELECT ON
    biblioteca.rol,
    biblioteca.usuario,
    biblioteca.libro,
    biblioteca.ejemplares,
    biblioteca.prestamo,
    biblioteca.devolucion
TO biblio_owner;

GRANT INSERT ON
    biblioteca.usuario,
    biblioteca.prestamo,
    biblioteca.devolucion
TO biblio_owner;

GRANT UPDATE ON
    biblioteca.usuario,
    biblioteca.libro,
    biblioteca.ejemplares,
    biblioteca.prestamo
TO biblio_owner;

GRANT USAGE, SELECT ON SEQUENCE
    biblioteca."usuario_PK_id_usuario_seq",
    biblioteca."prestamo_PK_id_prestamo_seq"
TO biblio_owner;


-- Registrar los perfiles funcionales faltantes si todavía no existen.
-- El perfil lector ya se inserta en 01_esquema.sql.
INSERT INTO biblioteca.rol ("nombre_rol")
SELECT nombre
FROM (VALUES ('bibliotecario'), ('administrador'), ('auditor')) AS v(nombre)
WHERE NOT EXISTS (
    SELECT 1
    FROM biblioteca.rol r
    WHERE lower(r."nombre_rol") = v.nombre
);

-- Cuentas de prueba (contraseña de desarrollo: biblioteca2026, hash bcrypt).
-- Los 20 lectores semilla ya existen desde 03_carga_lectores.sql.
INSERT INTO biblioteca.usuario (
    "FK_id_rol", "correo", "estado", "contrasena",
    "nombres", "documento", "apellidos", "telefono"
)
SELECT
    r."PK_id_rol", v.correo, 'activo',
    public.crypt('biblioteca2026', public.gen_salt('bf')),
    v.nombres, v.documento, v.apellidos, v.telefono
FROM (
    VALUES
        ('bibliotecario', 'bibliotecario@biblioteca.edu.co', 'Marta', '2000000001', 'Pérez Gómez', '3002000001'),
        ('administrador', 'admin@biblioteca.edu.co',         'Jorge', '2000000002', 'Castro Díaz', '3002000002'),
        ('auditor',       'auditor@biblioteca.edu.co',       'Lucía', '2000000003', 'Ruiz Mora',   '3002000003')
) AS v(rol, correo, nombres, documento, apellidos, telefono)
JOIN biblioteca.rol r
  ON lower(r."nombre_rol") = v.rol
WHERE NOT EXISTS (
    SELECT 1
    FROM biblioteca.usuario u
    WHERE lower(u."correo") = v.correo
);

-- 4. Función controlada para crear cuentas.
-- Matriz, seccion 6, fila biblio_administrador: funcion F3.
-- El administrador solo puede crear lectores y bibliotecarios.
-- La contraseña se almacena con el mismo mecanismo que la carga inicial.
CREATE OR REPLACE FUNCTION biblioteca.crear_cuenta(
    p_correo varchar,
    p_contrasena varchar,
    p_nombres varchar,
    p_documento varchar,
    p_apellidos varchar,
    p_telefono varchar,
    p_nombre_rol varchar
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
DECLARE
    v_id_rol integer;
    v_id_usuario integer;
    v_nombre_rol varchar(50);
BEGIN
    v_nombre_rol := lower(btrim(p_nombre_rol));

    IF v_nombre_rol NOT IN ('lector', 'bibliotecario') THEN
        RAISE EXCEPTION 'Solo se pueden crear cuentas de lector o bibliotecario.'
            USING ERRCODE = '22023';
    END IF;

    IF p_correo IS NULL OR btrim(p_correo) = ''
       OR p_contrasena IS NULL OR length(p_contrasena) < 8
       OR p_nombres IS NULL OR btrim(p_nombres) = ''
       OR p_documento IS NULL OR btrim(p_documento) = ''
       OR p_apellidos IS NULL OR btrim(p_apellidos) = '' THEN
        RAISE EXCEPTION 'Faltan datos obligatorios o la contraseña tiene menos de 8 caracteres.'
            USING ERRCODE = '22023';
    END IF;

    SELECT r."PK_id_rol"
    INTO v_id_rol
    FROM biblioteca.rol AS r
    WHERE lower(r."nombre_rol") = v_nombre_rol;

    IF v_id_rol IS NULL THEN
        RAISE EXCEPTION 'No existe el rol funcional: %', v_nombre_rol
            USING ERRCODE = '22023';
    END IF;

    INSERT INTO biblioteca.usuario (
        "FK_id_rol",
        "correo",
        "estado",
        "contrasena",
        "nombres",
        "documento",
        "apellidos",
        "telefono"
    )
    VALUES (
        v_id_rol,
        lower(btrim(p_correo)),
        'activo',
        CASE
            WHEN p_contrasena ~ '^\$2[aby]\$[0-9]{2}\$.{53}$' THEN p_contrasena
            ELSE public.crypt(p_contrasena, public.gen_salt('bf'))
        END,
        btrim(p_nombres),
        btrim(p_documento),
        btrim(p_apellidos),
        NULLIF(btrim(p_telefono), '')
    )
    RETURNING "PK_id_usuario" INTO v_id_usuario;

    RETURN v_id_usuario;
END;
$$;


-- 5. Función controlada para cambiar el estado de una cuenta.
-- Matriz, seccion 6, fila biblio_administrador: funcion F2.
-- No permite modificar cuentas con perfiles distintos de lector
-- o bibliotecario.
CREATE OR REPLACE FUNCTION biblioteca.cambiar_estado_cuenta(
    p_id_usuario integer,
    p_estado varchar
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
DECLARE
    v_actualizado integer;
BEGIN
    IF p_estado NOT IN ('activo', 'inactivo', 'suspendido') THEN
        RAISE EXCEPTION 'Estado de cuenta no permitido: %', p_estado
            USING ERRCODE = '22023';
    END IF;

    UPDATE biblioteca.usuario AS u
    SET "estado" = p_estado
    FROM biblioteca.rol AS r
    WHERE u."PK_id_usuario" = p_id_usuario
      AND r."PK_id_rol" = u."FK_id_rol"
      AND lower(r."nombre_rol") IN ('lector', 'bibliotecario');

    GET DIAGNOSTICS v_actualizado = ROW_COUNT;

    IF v_actualizado = 0 THEN
        RAISE EXCEPTION 'Cuenta inexistente o perfil no administrable.'
            USING ERRCODE = 'P0002';
    END IF;

    RETURN true;
END;
$$;


-- 6. Funcion de autenticacion para la API.
-- Matriz, seccion 6, fila biblio_api: funcion F1.
-- La contrasena se verifica dentro de PostgreSQL.
-- No se devuelve el hash al rol de conexion de la API.

DROP FUNCTION IF EXISTS biblioteca.cuenta_para_login(varchar);

CREATE OR REPLACE FUNCTION biblioteca.autenticar_lector(
    p_correo varchar,
    p_contrasena varchar
)
RETURNS TABLE (
    id_usuario integer,
    nombre_rol varchar,
    estado varchar,
    clave_valida boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
    SELECT
        u."PK_id_usuario",
        r."nombre_rol",
        u."estado",
        COALESCE(
            u."contrasena" = public.crypt(
                p_contrasena,
                u."contrasena"
            ),
            false
        )
    FROM biblioteca.usuario AS u
    JOIN biblioteca.rol AS r
      ON r."PK_id_rol" = u."FK_id_rol"
    WHERE lower(u."correo") = lower(p_correo)
      AND lower(r."nombre_rol") = 'lector';
$$;


-- 6b. Función de login para todos los perfiles (solo biblio_api).
-- Devuelve el hash bcrypt únicamente al rol autenticador para que la API
-- verifique con bcrypt.compare; ningún perfil funcional puede leer hashes.
CREATE OR REPLACE FUNCTION biblioteca.obtener_cuenta_login(
    p_correo varchar
)
RETURNS TABLE (
    id_usuario integer,
    correo varchar,
    hash varchar,
    perfil varchar,
    documento varchar
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
    SELECT
        u."PK_id_usuario",
        u."correo",
        u."contrasena",
        lower(r."nombre_rol")::varchar,
        u."documento"
    FROM biblioteca.usuario AS u
    JOIN biblioteca.rol AS r
      ON r."PK_id_rol" = u."FK_id_rol"
    WHERE lower(u."correo") = lower(btrim(p_correo))
      AND u."estado" = 'activo';
$$;

-- 6c. Funciones controladas para gestión de lectores por el bibliotecario.
CREATE OR REPLACE FUNCTION biblioteca.registrar_lector(
    p_documento varchar,
    p_nombres varchar,
    p_apellidos varchar,
    p_correo varchar,
    p_telefono varchar,
    p_hash varchar
)
RETURNS TABLE (
    id integer,
    documento varchar,
    nombres varchar,
    apellidos varchar,
    correo varchar,
    telefono varchar,
    estado varchar
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
DECLARE
    v_id_rol integer;
BEGIN
    SELECT r."PK_id_rol" INTO v_id_rol
    FROM biblioteca.rol AS r
    WHERE lower(r."nombre_rol") = 'lector';

    RETURN QUERY
    INSERT INTO biblioteca.usuario AS u (
        "FK_id_rol", "correo", "estado", "contrasena",
        "nombres", "documento", "apellidos", "telefono"
    )
    VALUES (
        v_id_rol,
        NULLIF(lower(btrim(p_correo)), ''),
        'activo',
        p_hash,
        NULLIF(btrim(p_nombres), ''),
        NULLIF(btrim(p_documento), ''),
        NULLIF(btrim(p_apellidos), ''),
        NULLIF(btrim(p_telefono), '')
    )
    RETURNING
        u."PK_id_usuario", u."documento", u."nombres", u."apellidos",
        u."correo", u."telefono", u."estado";
END;
$$;

CREATE OR REPLACE FUNCTION biblioteca.actualizar_lector(
    p_documento varchar,
    p_nombres varchar,
    p_apellidos varchar,
    p_correo varchar,
    p_telefono varchar
)
RETURNS TABLE (
    id integer,
    documento varchar,
    nombres varchar,
    apellidos varchar,
    correo varchar,
    telefono varchar,
    estado varchar
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
    UPDATE biblioteca.usuario AS u
    SET "nombres" = NULLIF(btrim(p_nombres), ''),
        "apellidos" = NULLIF(btrim(p_apellidos), ''),
        "correo" = NULLIF(lower(btrim(p_correo)), ''),
        "telefono" = NULLIF(btrim(p_telefono), '')
    FROM biblioteca.rol AS r
    WHERE u."FK_id_rol" = r."PK_id_rol"
      AND lower(r."nombre_rol") = 'lector'
      AND u."documento" = btrim(p_documento)
    RETURNING
        u."PK_id_usuario", u."documento", u."nombres", u."apellidos",
        u."correo", u."telefono", u."estado";
$$;

CREATE OR REPLACE FUNCTION biblioteca.inactivar_lector(
    p_documento varchar
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
DECLARE
    v_actualizados integer;
BEGIN
    UPDATE biblioteca.usuario AS u
    SET "estado" = 'inactivo'
    FROM biblioteca.rol AS r
    WHERE u."FK_id_rol" = r."PK_id_rol"
      AND lower(r."nombre_rol") = 'lector'
      AND u."documento" = btrim(p_documento)
      AND u."estado" = 'activo';

    GET DIAGNOSTICS v_actualizados = ROW_COUNT;
    RETURN v_actualizados > 0;
END;
$$;

-- 7. Función de historial para la API.
-- Matriz, seccion 6, fila biblio_api: funcion F9.
-- La API debe pasar exclusivamente el ID de la sesión autenticada.
CREATE OR REPLACE FUNCTION biblioteca.historial_lector(
    p_id_usuario integer
)
RETURNS TABLE (
    id_prestamo integer,
    titulo varchar,
    fecha_prestamo date,
    fecha_vencimiento date,
    estado_prestamo varchar,
    fecha_devolucion date,
    estado_devolucion varchar
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
    SELECT
        p."PK_id_prestamo",
        l."titulo",
        p."fecha_prestamo",
        p."fecha_vencimiento",
        p."estado_prestamo",
        d."fecha_devolucion",
        d."estado_devolucion"
    FROM biblioteca.prestamo AS p
    JOIN biblioteca.usuario AS u
      ON u."PK_id_usuario" = p."FK_id_usuario"
    JOIN biblioteca.rol AS r
      ON r."PK_id_rol" = u."FK_id_rol"
    JOIN biblioteca.libro AS l
      ON l."PK_id_libro" = p."FK_id_libro"
    LEFT JOIN biblioteca.devolucion AS d
      ON d."FK_id_prestamo" = p."PK_id_prestamo"
    WHERE u."PK_id_usuario" = p_id_usuario
      AND lower(r."nombre_rol") = 'lector'
      AND u."estado" = 'activo'
    ORDER BY p."fecha_prestamo" DESC, p."PK_id_prestamo" DESC;
$$;


-- Comprobar que la cuenta de una sesion sigue habilitada.
-- Matriz, seccion 6, fila biblio_api: funcion F10.
CREATE OR REPLACE FUNCTION biblioteca.lector_activo(
    p_id_usuario integer
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, biblioteca, pg_temp
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM biblioteca.usuario AS u
        JOIN biblioteca.rol AS r
          ON r."PK_id_rol" = u."FK_id_rol"
        WHERE u."PK_id_usuario" = p_id_usuario
          AND lower(r."nombre_rol") = 'lector'
          AND u."estado" = 'activo'
    );
$$;

REVOKE ALL ON FUNCTION biblioteca.lector_activo(integer)
    FROM PUBLIC;

GRANT EXECUTE ON FUNCTION biblioteca.lector_activo(integer)
    TO biblio_api;


-- 8. Revocar EXECUTE público de las funciones nuevas.
-- Matriz, secciones 6 y 7: impedir la ejecucion publica de rutinas.
REVOKE ALL ON FUNCTION biblioteca.crear_cuenta(
    varchar, varchar, varchar, varchar, varchar, varchar, varchar
) FROM PUBLIC;

REVOKE ALL ON FUNCTION biblioteca.cambiar_estado_cuenta(
    integer, varchar
) FROM PUBLIC;

REVOKE ALL ON FUNCTION biblioteca.autenticar_lector(varchar, varchar)
    FROM PUBLIC;

REVOKE ALL ON FUNCTION biblioteca.historial_lector(integer)
    FROM PUBLIC;

REVOKE ALL ON FUNCTION biblioteca.obtener_cuenta_login(varchar)
    FROM PUBLIC;

REVOKE ALL ON FUNCTION biblioteca.registrar_lector(
    varchar, varchar, varchar, varchar, varchar, varchar
) FROM PUBLIC;

REVOKE ALL ON FUNCTION biblioteca.actualizar_lector(
    varchar, varchar, varchar, varchar, varchar
) FROM PUBLIC;

REVOKE ALL ON FUNCTION biblioteca.inactivar_lector(varchar)
    FROM PUBLIC;


-- 9. LECTOR: consulta únicamente las columnas públicas del catálogo y su historial.
-- Matriz, secciones 4 y 6, fila biblio_lector: SELECT(C1) sobre libro y EXECUTE F9.
-- Matriz: lector -> libro: SELECT de columnas no sensibles; historial_lector: EXECUTE.
GRANT SELECT (
    "PK_id_libro", "titulo", "autor", "editorial",
    "ejemplares_disponibles", "anio_publicacion", "categoria", "isbn"
) ON biblioteca.libro TO biblio_lector;

GRANT EXECUTE ON FUNCTION biblioteca.historial_lector(integer)
    TO biblio_lector;


-- 10. BIBLIOTECARIO: consulta de operación.
-- Matriz, secciones 4, 6 y 7, fila biblio_bibliotecario: consultas, escritura C3/C4, EXECUTE F4/F13/F14/F15 y P1/P2.
-- Matriz: bibliotecario -> usuario: SELECT de datos no sensibles.
GRANT SELECT (
    "PK_id_usuario", "FK_id_rol", "correo", "estado",
    "nombres", "documento", "apellidos", "telefono"
) ON biblioteca.usuario TO biblio_bibliotecario;

GRANT SELECT ON biblioteca.rol,
    biblioteca.libro,
    biblioteca.ejemplares,
    biblioteca.prestamo,
    biblioteca.devolucion
TO biblio_bibliotecario;

-- Puede registrar y actualizar libros sin modificar el contador derivado.
GRANT INSERT (
    "titulo", "autor", "editorial", "anio_publicacion", "categoria", "isbn"
) ON biblioteca.libro TO biblio_bibliotecario;

GRANT UPDATE (
    "titulo", "autor", "editorial", "anio_publicacion", "categoria", "isbn"
) ON biblioteca.libro TO biblio_bibliotecario;

-- Puede registrar ejemplares y actualizar su condición física.
GRANT INSERT ("FK_id_libro", "estado")
    ON biblioteca.ejemplares TO biblio_bibliotecario;

GRANT UPDATE ("FK_id_libro", "estado")
    ON biblioteca.ejemplares TO biblio_bibliotecario;

-- Secuencias necesarias para las columnas identity que inserta.
GRANT USAGE, SELECT ON SEQUENCE
    biblioteca."libro_PK_id_libro_seq",
    biblioteca."ejemplares_PK_id_ejemplar_seq"
TO biblio_bibliotecario;

-- Los préstamos y las devoluciones solo se gestionan mediante CALL.
GRANT EXECUTE ON PROCEDURE biblioteca.registrar_prestamo(
    integer, integer, date
) TO biblio_bibliotecario;

GRANT EXECUTE ON PROCEDURE biblioteca.registrar_devolucion(
    integer, integer, varchar
) TO biblio_bibliotecario;

GRANT EXECUTE ON FUNCTION biblioteca.en_mora(integer)
    TO biblio_bibliotecario;

GRANT EXECUTE ON FUNCTION biblioteca.registrar_lector(
    varchar, varchar, varchar, varchar, varchar, varchar
) TO biblio_bibliotecario;

GRANT EXECUTE ON FUNCTION biblioteca.actualizar_lector(
    varchar, varchar, varchar, varchar, varchar
) TO biblio_bibliotecario;

GRANT EXECUTE ON FUNCTION biblioteca.inactivar_lector(varchar)
    TO biblio_bibliotecario;


-- 11. ADMINISTRADOR: consulta de cuentas sin contraseña.
-- Matriz, secciones 4, 5 y 6, fila biblio_administrador: SELECT(C2), rol, V1/V2 y EXECUTE F2/F3.
-- Matriz: administrador -> usuario: SELECT de columnas no sensibles.
GRANT SELECT (
    "PK_id_usuario", "FK_id_rol", "correo", "estado",
    "nombres", "documento", "apellidos", "telefono"
) ON biblioteca.usuario TO biblio_administrador;

GRANT SELECT ON biblioteca.rol TO biblio_administrador;

-- Altas y cambios de estado exclusivamente mediante funciones.
GRANT EXECUTE ON FUNCTION biblioteca.crear_cuenta(
    varchar, varchar, varchar, varchar, varchar, varchar, varchar
) TO biblio_administrador;

GRANT EXECUTE ON FUNCTION biblioteca.cambiar_estado_cuenta(
    integer, varchar
) TO biblio_administrador;

-- Puede consultar las vistas de diagnóstico, no modificar sus datos.
GRANT SELECT ON
    biblioteca.v_descuadre_disponibles,
    biblioteca.v_descuadre_estado_prestamo
TO biblio_administrador;


-- 12. AUDITOR: solo los cuatro reportes.
-- Matriz, seccion 5, fila biblio_auditor: SELECT sobre V3, V4, V5 y V6.
-- Matriz: auditor -> vistas de reportes: SELECT.
GRANT SELECT ON
    biblioteca.v_reporte_libros_mas_prestados,
    biblioteca.v_reporte_lectores_que_mas_han_leido,
    biblioteca.v_reporte_lectores_morosos,
    biblioteca.v_reporte_prestamos_en_mora
TO biblio_auditor;


-- 13. API: catálogo y funciones controladas.
-- Matriz, secciones 4 y 6, fila biblio_api: SELECT(C1) y EXECUTE F1, F9, F10 y F12.
-- No tiene SELECT directo sobre usuario, prestamo ni devolucion.
GRANT SELECT (
    "PK_id_libro", "titulo", "autor", "editorial",
    "ejemplares_disponibles", "anio_publicacion", "categoria", "isbn"
) ON biblioteca.libro TO biblio_api;

GRANT EXECUTE ON FUNCTION biblioteca.autenticar_lector(varchar, varchar)
    TO biblio_api;

GRANT EXECUTE ON FUNCTION biblioteca.historial_lector(integer)
    TO biblio_api;

GRANT EXECUTE ON FUNCTION biblioteca.obtener_cuenta_login(varchar)
    TO biblio_api;


-- 14. Propiedad segura de las rutinas y vistas.
-- Matriz, secciones 5, 6 y 7, fila biblio_owner: propiedad de vistas y rutinas.
-- curso es superusuario; ninguna rutina SECURITY DEFINER debe ejecutarse
-- con sus privilegios. biblio_owner tiene únicamente permisos internos.

-- CREATE es temporalmente necesario para transferir la propiedad.
GRANT CREATE ON SCHEMA biblioteca TO biblio_owner;

-- Funciones y procedimientos de init/05_programacion.sql.
ALTER FUNCTION biblioteca.en_mora(integer) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.validar_prestamo() OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.fn_recalcular_disponibles(integer) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.fn_trg_recalcular_disponibles() OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.fn_actualizar_estado_prestamo(integer) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.fn_trg_sincronizar_estado() OWNER TO biblio_owner;

ALTER PROCEDURE biblioteca.registrar_prestamo(integer, integer, date) OWNER TO biblio_owner;
ALTER PROCEDURE biblioteca.registrar_devolucion(integer, integer, varchar) OWNER TO biblio_owner;

-- Funciones de administración y API definidas en este archivo.
ALTER FUNCTION biblioteca.crear_cuenta(varchar, varchar, varchar, varchar, varchar, varchar, varchar) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.cambiar_estado_cuenta(integer, varchar) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.autenticar_lector(varchar, varchar) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.historial_lector(integer) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.lector_activo(integer) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.obtener_cuenta_login(varchar) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.registrar_lector(varchar, varchar, varchar, varchar, varchar, varchar) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.actualizar_lector(varchar, varchar, varchar, varchar, varchar) OWNER TO biblio_owner;
ALTER FUNCTION biblioteca.inactivar_lector(varchar) OWNER TO biblio_owner;

-- Vistas de diagnóstico y reportes.
ALTER VIEW biblioteca.v_descuadre_disponibles OWNER TO biblio_owner;
ALTER VIEW biblioteca.v_descuadre_estado_prestamo OWNER TO biblio_owner;
ALTER VIEW biblioteca.v_reporte_libros_mas_prestados OWNER TO biblio_owner;
ALTER VIEW biblioteca.v_reporte_lectores_que_mas_han_leido OWNER TO biblio_owner;
ALTER VIEW biblioteca.v_reporte_lectores_morosos OWNER TO biblio_owner;
ALTER VIEW biblioteca.v_reporte_prestamos_en_mora OWNER TO biblio_owner;

-- El propietario conserva la propiedad, pero no necesita CREATE en el esquema.
REVOKE CREATE ON SCHEMA biblioteca FROM biblio_owner;

-- 15. Comprobación informativa de roles y atributos.
-- Matriz, secciones 2 y 11: comprobacion de los roles configurados.
SELECT
    rolname,
    rolsuper,
    rolcreatedb,
    rolcreaterole,
    rolcanlogin
FROM pg_catalog.pg_roles
WHERE rolname IN (
    'biblio_lector',
    'biblio_bibliotecario',
    'biblio_administrador',
    'biblio_auditor',
    'biblio_api',
    'biblio_owner'
)
ORDER BY rolname;

-- Fin de roles.sql.
