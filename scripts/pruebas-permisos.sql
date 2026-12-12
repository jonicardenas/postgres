-- ============================================================
-- S25 - Parte B (Hito 5): bateria de pruebas de permisos
-- Proyecto: biblioteca
--
-- Matriz de referencia: scripts/matriz-permisos.md
-- Configuracion de referencia: scripts/roles.sql
--
-- Ejecutar como curso en una base independiente de pruebas.
-- No ejecutar sobre la base principal.
--
-- 39 pruebas:
--   20 operaciones permitidas.
--   19 operaciones denegadas.
--
-- Las operaciones denegadas deben producir SQLSTATE 42501.
-- Cualquier resultado inesperado cancela la ejecucion.
--
-- Los registros temporales se revierten mediante ROLLBACK.
-- Las secuencias pueden avanzar aunque se reviertan los datos.
-- ============================================================

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL TIME ZONE 'America/Bogota';

-- ============================================================
-- 0. Proteccion del entorno
-- ============================================================

DO $$
BEGIN
    IF current_database() NOT IN (
        'curso_s25_pruebas',
        'curso_s25_restore',
        'copia'
    ) THEN
        RAISE EXCEPTION
            'Base no autorizada para las pruebas: %',
            current_database();
    END IF;

    IF current_user <> 'curso' THEN
        RAISE EXCEPTION
            'La bateria debe iniciarse como curso.';
    END IF;

    RAISE NOTICE 'Base autorizada: %', current_database();
END
$$;

-- Identificador exclusivo para los registros temporales.

SELECT
    substr(
        md5(clock_timestamp()::text || pg_backend_pid()::text),
        1,
        10
    ) AS sufijo
\gset

SELECT
    set_config(
        'pruebas_s25.correo',
        's25_' || :'sufijo' || '@pruebas.edu.co',
        true
    ) AS correo_prueba,
    set_config(
        'pruebas_s25.documento',
        'S25' || :'sufijo',
        true
    ) AS documento_prueba,
    set_config(
        'pruebas_s25.isbn',
        'S25' || :'sufijo',
        true
    ) AS isbn_prueba
\gset

-- ============================================================
-- 1. LECTOR
-- Matriz: biblio_lector
-- 3 permitidas y 4 denegadas
-- ============================================================

\echo ========== 1. LECTOR ==========

SET LOCAL ROLE biblio_lector;

DO $$
BEGIN
    -- L01. Esperado: consulta del catalogo permitida.
    PERFORM isbn, titulo, autor
    FROM biblioteca.libro
    LIMIT 1;

    RAISE NOTICE 'OK L01: consulta del catalogo';

    -- L02. Esperado: consulta de disponibilidad permitida.
    PERFORM "PK_id_libro", ejemplares_disponibles
    FROM biblioteca.libro
    WHERE ejemplares_disponibles > 0;

    RAISE NOTICE 'OK L02: consulta de disponibilidad';

    -- L03. Esperado: lectura de hashes denegada.
    BEGIN
        PERFORM contrasena
        FROM biblioteca.usuario
        LIMIT 1;

        RAISE EXCEPTION 'FALLO L03: lectura de hash permitida';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK L03: lectura de hash denegada';
    END;

    -- L04. Esperado: escritura del catalogo denegada.
    BEGIN
        UPDATE biblioteca.libro
        SET titulo = titulo
        WHERE false;

        RAISE EXCEPTION 'FALLO L04: UPDATE permitido';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK L04: UPDATE denegado';
    END;

    -- L05. Esperado: lectura directa de prestamos denegada.
    BEGIN
        PERFORM "PK_id_prestamo"
        FROM biblioteca.prestamo
        LIMIT 1;

        RAISE EXCEPTION 'FALLO L05: prestamos accesibles';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK L05: lectura de prestamos denegada';
    END;

    -- L06. Esperado: consulta controlada de su historial (GET /mis-prestamos).
    PERFORM *
    FROM biblioteca.historial_lector(2);

    RAISE NOTICE 'OK L06: historial_lector permitido';

    -- L07. Esperado: funcion de login (hashes) denegada al lector.
    BEGIN
        PERFORM *
        FROM biblioteca.obtener_cuenta_login('bibliotecario@biblioteca.edu.co');

        RAISE EXCEPTION 'FALLO L07: obtener_cuenta_login permitida';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK L07: obtener_cuenta_login denegada';
    END;
END
$$;

RESET ROLE;

-- ============================================================
-- 2. ADMINISTRADOR
-- Matriz: biblio_administrador
-- 4 permitidas y 4 denegadas
--
-- Se ejecuta antes del bibliotecario para crear el lector
-- temporal que se utilizara en las pruebas posteriores.
-- ============================================================

\echo ========== 2. ADMINISTRADOR ==========

SET LOCAL ROLE biblio_administrador;

DO $$
DECLARE
    v_id_usuario integer;
    v_estado varchar;
BEGIN
    -- A01. Esperado: consulta de cuentas sin hash permitida.
    PERFORM "PK_id_usuario", correo, estado
    FROM biblioteca.usuario
    LIMIT 1;

    RAISE NOTICE 'OK A01: consulta de cuentas';

    -- A02. Esperado: consulta de diagnostico permitida.
    PERFORM *
    FROM biblioteca.v_descuadre_disponibles;

    PERFORM *
    FROM biblioteca.v_descuadre_estado_prestamo;

    RAISE NOTICE 'OK A02: vistas de diagnostico';

    -- A03. Esperado: creacion controlada de un lector.
    v_id_usuario := biblioteca.crear_cuenta(
        current_setting('pruebas_s25.correo')::varchar,
        'PruebaS25_2026',
        'Lector',
        current_setting('pruebas_s25.documento')::varchar,
        'Temporal',
        NULL::varchar,
        'lector'
    );

    IF v_id_usuario IS NULL THEN
        RAISE EXCEPTION 'FALLO A03: cuenta no creada';
    END IF;

    PERFORM set_config(
        'pruebas_s25.id_usuario',
        v_id_usuario::text,
        true
    );

    RAISE NOTICE 'OK A03: cuenta temporal creada';

    -- A04. Esperado: cambio de estado mediante funcion.
    IF biblioteca.cambiar_estado_cuenta(
        v_id_usuario,
        'suspendido'
    ) IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'FALLO A04: suspension';
    END IF;

    SELECT estado
    INTO v_estado
    FROM biblioteca.usuario
    WHERE "PK_id_usuario" = v_id_usuario;

    IF v_estado IS DISTINCT FROM 'suspendido' THEN
        RAISE EXCEPTION 'FALLO A04: estado incorrecto';
    END IF;

    IF biblioteca.cambiar_estado_cuenta(
        v_id_usuario,
        'activo'
    ) IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'FALLO A04: reactivacion';
    END IF;

    SELECT estado
    INTO v_estado
    FROM biblioteca.usuario
    WHERE "PK_id_usuario" = v_id_usuario;

    IF v_estado IS DISTINCT FROM 'activo' THEN
        RAISE EXCEPTION 'FALLO A04: reactivacion incorrecta';
    END IF;

    RAISE NOTICE 'OK A04: suspension y reactivacion';

    -- A05. Esperado: lectura de hashes denegada.
    BEGIN
        PERFORM contrasena
        FROM biblioteca.usuario
        LIMIT 1;

        RAISE EXCEPTION 'FALLO A05: hash accesible';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK A05: lectura de hash denegada';
    END;

    -- A06. Esperado: cambio directo de estado denegado.
    BEGIN
        UPDATE biblioteca.usuario
        SET estado = 'inactivo'
        WHERE "PK_id_usuario" = v_id_usuario;

        RAISE EXCEPTION 'FALLO A06: UPDATE directo permitido';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK A06: UPDATE directo denegado';
    END;

    -- A07. Esperado: registro de prestamos denegado.
    BEGIN
        CALL biblioteca.registrar_prestamo(
            v_id_usuario,
            1,
            CURRENT_DATE + 14
        );

        RAISE EXCEPTION 'FALLO A07: CALL permitido';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK A07: CALL denegado';
    END;

    -- A08. Esperado: funcion de login (hashes) denegada al administrador.
    BEGIN
        PERFORM *
        FROM biblioteca.obtener_cuenta_login('admin@biblioteca.edu.co');

        RAISE EXCEPTION 'FALLO A08: obtener_cuenta_login permitida';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK A08: obtener_cuenta_login denegada';
    END;
END
$$;

RESET ROLE;

-- ============================================================
-- 3. BIBLIOTECARIO
-- Matriz: biblio_bibliotecario
-- 6 permitidas y 5 denegadas
-- ============================================================

\echo ========== 3. BIBLIOTECARIO ==========

SET LOCAL ROLE biblio_bibliotecario;

DO $$
DECLARE
    v_id_usuario integer :=
        current_setting('pruebas_s25.id_usuario')::integer;

    v_id_libro integer;
    v_id_ejemplar integer;
    v_id_prestamo integer;
    v_disponibles integer;
    v_estado varchar;
BEGIN
    -- B01. Esperado: consulta operativa permitida.
    PERFORM "PK_id_usuario", nombres, estado
    FROM biblioteca.usuario
    LIMIT 1;

    PERFORM "PK_id_prestamo"
    FROM biblioteca.prestamo
    LIMIT 1;

    RAISE NOTICE 'OK B01: consultas operativas';

    -- B02. Esperado: insertar y actualizar metadatos de libro.
    INSERT INTO biblioteca.libro (
        isbn,
        titulo,
        autor,
        editorial,
        anio_publicacion,
        categoria
    )
    VALUES (
        current_setting('pruebas_s25.isbn'),
        'Libro temporal S25',
        'Autor de prueba',
        'Editorial de prueba',
        2026,
        'Pruebas'
    )
    RETURNING "PK_id_libro"
    INTO v_id_libro;

    UPDATE biblioteca.libro
    SET titulo = 'Libro temporal S25 actualizado'
    WHERE "PK_id_libro" = v_id_libro;

    PERFORM set_config(
        'pruebas_s25.id_libro',
        v_id_libro::text,
        true
    );

    SELECT ejemplares_disponibles
    INTO v_disponibles
    FROM biblioteca.libro
    WHERE "PK_id_libro" = v_id_libro;

    IF v_disponibles IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'FALLO B02: disponibilidad inicial';
    END IF;

    RAISE NOTICE 'OK B02: escritura autorizada de libro';

    -- B03. Esperado: insertar ejemplar y disparar trigger.
    --
    -- Trigger del Hito 4:
    -- trg_01_disponibles_ejemplares.
    --
    -- El bibliotecario no puede modificar directamente
    -- libro.ejemplares_disponibles.
    -- El trigger debe actualizarlo mediante SECURITY DEFINER.

    IF current_user <> 'biblio_bibliotecario' THEN
        RAISE EXCEPTION 'FALLO B03: rol incorrecto';
    END IF;

    IF has_column_privilege(
        current_user,
        'biblioteca.libro',
        'ejemplares_disponibles',
        'UPDATE'
    ) THEN
        RAISE EXCEPTION 'FALLO B03: UPDATE directo concedido';
    END IF;

    INSERT INTO biblioteca.ejemplares (
        "FK_id_libro",
        estado
    )
    VALUES (
        v_id_libro,
        'disponible'
    )
    RETURNING "PK_id_ejemplar"
    INTO v_id_ejemplar;

    SELECT ejemplares_disponibles
    INTO v_disponibles
    FROM biblioteca.libro
    WHERE "PK_id_libro" = v_id_libro;

    IF v_disponibles IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'FALLO B03: trigger de insercion';
    END IF;

    UPDATE biblioteca.ejemplares
    SET estado = 'mantenimiento'
    WHERE "PK_id_ejemplar" = v_id_ejemplar;

    SELECT ejemplares_disponibles
    INTO v_disponibles
    FROM biblioteca.libro
    WHERE "PK_id_libro" = v_id_libro;

    IF v_disponibles IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'FALLO B03: trigger de mantenimiento';
    END IF;

    UPDATE biblioteca.ejemplares
    SET estado = 'disponible'
    WHERE "PK_id_ejemplar" = v_id_ejemplar;

    SELECT ejemplares_disponibles
    INTO v_disponibles
    FROM biblioteca.libro
    WHERE "PK_id_libro" = v_id_libro;

    IF v_disponibles IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'FALLO B03: trigger de disponibilidad';
    END IF;

    RAISE NOTICE
        'OK B03: trigger ejecutado por %, disponibilidad 0 -> 1 -> 0 -> 1',
        current_user;

    -- B04. Esperado: registrar prestamo mediante procedimiento.
    CALL biblioteca.registrar_prestamo(
        v_id_usuario,
        v_id_libro,
        CURRENT_DATE + 14
    );

    SELECT "PK_id_prestamo", estado_prestamo
    INTO v_id_prestamo, v_estado
    FROM biblioteca.prestamo
    WHERE "FK_id_usuario" = v_id_usuario
      AND "FK_id_libro" = v_id_libro;

    IF v_id_prestamo IS NULL
       OR v_estado IS DISTINCT FROM 'activo' THEN
        RAISE EXCEPTION 'FALLO B04: prestamo no registrado';
    END IF;

    SELECT ejemplares_disponibles
    INTO v_disponibles
    FROM biblioteca.libro
    WHERE "PK_id_libro" = v_id_libro;

    IF v_disponibles IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'FALLO B04: disponibilidad incorrecta';
    END IF;

    PERFORM set_config(
        'pruebas_s25.id_prestamo',
        v_id_prestamo::text,
        true
    );

    RAISE NOTICE 'OK B04: prestamo y disponibilidad';

    -- B05. Esperado: registrar devolucion mediante procedimiento.
    CALL biblioteca.registrar_devolucion(
        v_id_prestamo,
        v_id_ejemplar,
        NULL::varchar
    );

    SELECT estado_prestamo
    INTO v_estado
    FROM biblioteca.prestamo
    WHERE "PK_id_prestamo" = v_id_prestamo;

    IF v_estado IS DISTINCT FROM 'devuelto' THEN
        RAISE EXCEPTION 'FALLO B05: estado del prestamo';
    END IF;

    SELECT estado_devolucion
    INTO v_estado
    FROM biblioteca.devolucion
    WHERE "FK_id_prestamo" = v_id_prestamo;

    IF v_estado IS DISTINCT FROM 'a_tiempo' THEN
        RAISE EXCEPTION 'FALLO B05: estado de devolucion';
    END IF;

    SELECT ejemplares_disponibles
    INTO v_disponibles
    FROM biblioteca.libro
    WHERE "PK_id_libro" = v_id_libro;

    IF v_disponibles IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'FALLO B05: disponibilidad incorrecta';
    END IF;

    RAISE NOTICE 'OK B05: devolucion y sincronizacion';

    -- B06. Esperado: INSERT directo en prestamo denegado.
    BEGIN
        INSERT INTO biblioteca.prestamo (
            "FK_id_usuario",
            "FK_id_libro",
            fecha_vencimiento
        )
        VALUES (
            v_id_usuario,
            v_id_libro,
            CURRENT_DATE + 14
        );

        RAISE EXCEPTION 'FALLO B06: INSERT directo permitido';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK B06: INSERT en prestamo denegado';
    END;

    -- B07. Esperado: INSERT directo en devolucion denegado.
    BEGIN
        INSERT INTO biblioteca.devolucion (
            "FK_id_prestamo",
            "FK_id_ejemplar",
            estado_devolucion
        )
        VALUES (
            v_id_prestamo,
            v_id_ejemplar,
            'a_tiempo'
        );

        RAISE EXCEPTION 'FALLO B07: INSERT directo permitido';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK B07: INSERT en devolucion denegado';
    END;

    -- B08. Esperado: modificar contador derivado denegado.
    BEGIN
        UPDATE biblioteca.libro
        SET ejemplares_disponibles = 999
        WHERE "PK_id_libro" = v_id_libro;

        RAISE EXCEPTION 'FALLO B08: contador modificable';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK B08: UPDATE de contador denegado';
    END;

    -- B09. Esperado: lectura de hashes denegada.
    BEGIN
        PERFORM contrasena
        FROM biblioteca.usuario
        LIMIT 1;

        RAISE EXCEPTION 'FALLO B09: hash accesible';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK B09: lectura de hash denegada';
    END;

    -- B10. Esperado: gestion controlada de lectores y funcion en_mora (API S26).
    PERFORM biblioteca.en_mora(v_id_usuario);

    PERFORM *
    FROM biblioteca.registrar_lector(
        'B' || current_setting('pruebas_s25.documento'),
        'Lector',
        'Bibliotecario',
        'b_' || current_setting('pruebas_s25.correo'),
        '3009999999',
        '$2a$10$abcdefghijklmnopqrstuv1234567890123456789012345678901'
    );

    PERFORM *
    FROM biblioteca.actualizar_lector(
        'B' || current_setting('pruebas_s25.documento'),
        'Lector Editado',
        'Bibliotecario',
        'b_' || current_setting('pruebas_s25.correo'),
        '3008888888'
    );

    IF biblioteca.inactivar_lector(
        'B' || current_setting('pruebas_s25.documento')
    ) IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'FALLO B10: inactivar_lector no inactivo la cuenta';
    END IF;

    RAISE NOTICE 'OK B10: en_mora y funciones de gestion de lectores permitidas';

    -- B11. Esperado: funcion de login (hashes) denegada al bibliotecario.
    BEGIN
        PERFORM *
        FROM biblioteca.obtener_cuenta_login('bibliotecario@biblioteca.edu.co');

        RAISE EXCEPTION 'FALLO B11: obtener_cuenta_login permitida';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK B11: obtener_cuenta_login denegada';
    END;
END
$$;

RESET ROLE;

-- ============================================================
-- 4. AUDITOR
-- Matriz: biblio_auditor
-- 4 permitidas y 3 denegadas
-- ============================================================

\echo ========== 4. AUDITOR ==========

SET LOCAL ROLE biblio_auditor;

DO $$
BEGIN
    -- AU01. Esperado: reporte de lectores morosos permitido.
    PERFORM *
    FROM biblioteca.v_reporte_lectores_morosos;

    RAISE NOTICE 'OK AU01: reporte de lectores morosos';

    -- AU02. Esperado: reporte de lectores que mas leen.
    PERFORM *
    FROM biblioteca.v_reporte_lectores_que_mas_han_leido;

    RAISE NOTICE 'OK AU02: reporte de lectores que mas leen';

    -- AU03. Esperado: reporte de libros mas prestados.
    PERFORM *
    FROM biblioteca.v_reporte_libros_mas_prestados;

    RAISE NOTICE 'OK AU03: reporte de libros mas prestados';

    -- AU04. Esperado: reporte de prestamos en mora.
    PERFORM *
    FROM biblioteca.v_reporte_prestamos_en_mora;

    RAISE NOTICE 'OK AU04: reporte de prestamos en mora';

    -- AU05. Esperado: lectura directa de prestamos denegada.
    BEGIN
        PERFORM "PK_id_prestamo"
        FROM biblioteca.prestamo
        LIMIT 1;

        RAISE EXCEPTION 'FALLO AU05: tabla accesible';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK AU05: lectura de prestamos denegada';
    END;

    -- AU06. Esperado: lectura de hashes denegada.
    BEGIN
        PERFORM contrasena
        FROM biblioteca.usuario
        LIMIT 1;

        RAISE EXCEPTION 'FALLO AU06: hash accesible';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK AU06: lectura de hash denegada';
    END;

    -- AU07. Esperado: funcion de login (hashes) denegada al auditor.
    BEGIN
        PERFORM *
        FROM biblioteca.obtener_cuenta_login('auditor@biblioteca.edu.co');

        RAISE EXCEPTION 'FALLO AU07: obtener_cuenta_login permitida';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK AU07: obtener_cuenta_login denegada';
    END;
END
$$;

RESET ROLE;

-- ============================================================
-- 5. API
-- Matriz: biblio_api
-- 3 permitidas y 3 denegadas
-- ============================================================

\echo ========== 5. API ==========

SET LOCAL ROLE biblio_api;

DO $$
DECLARE
    v_id_usuario integer :=
        current_setting('pruebas_s25.id_usuario')::integer;

    v_id_prestamo integer :=
        current_setting('pruebas_s25.id_prestamo')::integer;

    v_id_autenticado integer;
    v_rol varchar;
    v_estado varchar;
    v_clave_valida boolean;
    v_total integer;
BEGIN
    -- API01. Esperado: catalogo y autenticacion controlada.
    PERFORM isbn, titulo, ejemplares_disponibles
    FROM biblioteca.libro
    LIMIT 1;

    SELECT id_usuario, nombre_rol, estado, clave_valida
    INTO v_id_autenticado, v_rol, v_estado, v_clave_valida
    FROM biblioteca.autenticar_lector(
        current_setting('pruebas_s25.correo')::varchar,
        'PruebaS25_2026'
    );

    IF v_id_autenticado IS DISTINCT FROM v_id_usuario
       OR v_rol IS DISTINCT FROM 'lector'
       OR v_estado IS DISTINCT FROM 'activo'
       OR v_clave_valida IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'FALLO API01: autenticacion correcta';
    END IF;

    SELECT clave_valida
    INTO v_clave_valida
    FROM biblioteca.autenticar_lector(
        current_setting('pruebas_s25.correo')::varchar,
        'ClaveIncorrecta'
    );

    IF v_clave_valida IS DISTINCT FROM false THEN
        RAISE EXCEPTION 'FALLO API01: clave incorrecta aceptada';
    END IF;

    RAISE NOTICE 'OK API01: catalogo y autenticacion';

    -- API02. Esperado: consulta controlada del historial.
    IF biblioteca.lector_activo(v_id_usuario)
       IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'FALLO API02: cuenta no reconocida';
    END IF;

    SELECT count(*)
    INTO v_total
    FROM biblioteca.historial_lector(v_id_usuario);

    IF v_total IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'FALLO API02: cantidad de prestamos';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM biblioteca.historial_lector(v_id_usuario)
        WHERE id_prestamo = v_id_prestamo
          AND estado_prestamo = 'devuelto'
          AND estado_devolucion = 'a_tiempo'
    ) THEN
        RAISE EXCEPTION 'FALLO API02: historial incorrecto';
    END IF;

    RAISE NOTICE 'OK API02: historial y cuenta activa';

    -- API03. Esperado: lectura directa de hashes denegada.
    BEGIN
        PERFORM contrasena
        FROM biblioteca.usuario
        LIMIT 1;

        RAISE EXCEPTION 'FALLO API03: hash accesible';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK API03: lectura de hash denegada';
    END;

    -- API04. Esperado: lectura directa de prestamos denegada.
    BEGIN
        PERFORM "PK_id_prestamo"
        FROM biblioteca.prestamo
        LIMIT 1;

        RAISE EXCEPTION 'FALLO API04: tabla accesible';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK API04: lectura de prestamos denegada';
    END;

    -- API05. Esperado: lectura directa de devoluciones denegada.
    BEGIN
        PERFORM "FK_id_prestamo"
        FROM biblioteca.devolucion
        LIMIT 1;

        RAISE EXCEPTION 'FALLO API05: tabla accesible';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'OK API05: lectura de devoluciones denegada';
    END;

    -- API06. Esperado: obtener_cuenta_login permitida solo al autenticador (POST /login).
    IF NOT EXISTS (
        SELECT 1
        FROM biblioteca.obtener_cuenta_login(
            current_setting('pruebas_s25.correo')::varchar
        )
        WHERE id_usuario = v_id_usuario
          AND perfil = 'lector'
          AND hash LIKE '$2%'
    ) THEN
        RAISE EXCEPTION 'FALLO API06: obtener_cuenta_login no devolvio la cuenta esperada';
    END IF;

    RAISE NOTICE 'OK API06: obtener_cuenta_login permitida para biblio_api';
END
$$;

RESET ROLE;

-- ============================================================
-- 6. Verificacion del propietario tecnico
-- Comprobacion adicional, no incluida en las 39 pruebas.
-- ============================================================

\echo ========== 6. PROPIETARIO TECNICO ==========

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = 'biblio_owner'
          AND NOT rolcanlogin
          AND NOT rolsuper
          AND NOT rolcreatedb
          AND NOT rolcreaterole
          AND NOT rolreplication
          AND NOT rolbypassrls
    ) THEN
        RAISE EXCEPTION 'FALLO: atributos de biblio_owner';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n
            ON n.oid = p.pronamespace
        WHERE n.nspname = 'biblioteca'
          AND (
              NOT p.prosecdef
              OR pg_get_userbyid(p.proowner) <> 'biblio_owner'
          )
    ) THEN
        RAISE EXCEPTION 'FALLO: propiedad o seguridad de rutinas';
    END IF;

    RAISE NOTICE 'OK: propietario tecnico y SECURITY DEFINER';
END
$$;

-- ============================================================
-- 7. Revertir los registros temporales
-- ============================================================

ROLLBACK;

-- Comprobar que los registros temporales no permanecen.

SELECT
    NOT EXISTS (
        SELECT 1
        FROM biblioteca.usuario
        WHERE correo = :'correo_prueba'
    )
    AND NOT EXISTS (
        SELECT 1
        FROM biblioteca.libro
        WHERE isbn = :'isbn_prueba'
    ) AS rollback_correcto
\gset

\if :rollback_correcto
    \echo CORRECTO: registros temporales revertidos.
\else
    DO $$
    BEGIN
        RAISE EXCEPTION 'FALLO: registros temporales persistentes';
    END
    $$;
\endif

\echo ============================================================
\echo RESULTADO FINAL: 39 DE 39 PRUEBAS SUPERADAS
\echo Lector:          7 de 7
\echo Administrador:   8 de 8
\echo Bibliotecario:  11 de 11
\echo Auditor:         7 de 7
\echo API:             6 de 6
\echo Permitidas:     20 de 20
\echo Denegadas:      19 de 19
\echo Trigger Hito 4: verificado
\echo Propietario tecnico: verificado
\echo Registros temporales: revertidos
\echo ============================================================

-- Fin de pruebas-permisos.sql.