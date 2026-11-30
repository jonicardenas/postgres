-- S22 - Parte B (Hito 4): batería de pruebas de procedimientos, funciones y triggers
--
-- Se ejecuta sobre la base con los libros, lectores y datos-prueba.sql de S16 ya cargados.
-- Los errores de la batería son intencionales; usamos ON_ERROR_STOP off para que psql
-- continúe con todas las pruebas y muestre tanto los casos que fallan como los que pasan.
-- Las inserciones y actualizaciones válidas van dentro de BEGIN ... ROLLBACK para dejar
-- intactos los 31 préstamos y 14 devoluciones de prueba al terminar.

\set ON_ERROR_STOP off

SET search_path TO biblioteca, public;
SET TIME ZONE 'America/Bogota';


-- 1. Verificación inicial de las vistas de descuadre de S20 (antes de probar)
SELECT * FROM biblioteca.v_descuadre_disponibles;
-- Esperado: 0 filas.

SELECT * FROM biblioteca.v_descuadre_estado_prestamo;
-- Esperado: 0 filas.


-- 2. Función de apoyo: en_mora(p_id_usuario)
-- En datos-prueba.sql tienen préstamos vencidos sin devolver:
-- - Usuario 1 (Mariana): préstamos 1005 y 1006 vencidos.
-- - Usuario 4 (Juan David): préstamos 1016 y 1017 vencidos.
-- - Usuario 8 (Andrés Felipe): préstamo 1022 vencido.
-- El usuario 2 (Santiago) tiene todos sus préstamos devueltos.
SELECT u."PK_id_usuario" AS id_usuario,
       u."nombres",
       biblioteca.en_mora(u."PK_id_usuario") AS tiene_mora
FROM biblioteca.usuario u
WHERE u."PK_id_usuario" IN (1, 2, 4, 8)
ORDER BY u."PK_id_usuario";
-- Esperado: 1 = true, 2 = false, 4 = true, 8 = true.


-- 3. Procedimiento registrar_prestamo: casos que deben fallar

-- 3a. Usuario inexistente
CALL biblioteca.registrar_prestamo(999, 1, CURRENT_DATE + 14);
-- Esperado: ERROR: No existe el usuario con ID 999

-- 3b. Usuario inactivo
BEGIN;
UPDATE biblioteca.usuario SET "estado" = 'inactivo' WHERE "PK_id_usuario" = 2;
CALL biblioteca.registrar_prestamo(2, 1, CURRENT_DATE + 14);
-- Esperado: ERROR: El usuario 2 no está activo (estado: inactivo)
ROLLBACK;

-- 3c. Usuario con préstamos en mora (Mariana, ID 1)
CALL biblioteca.registrar_prestamo(1, 1, CURRENT_DATE + 14);
-- Esperado: ERROR: El usuario 1 tiene préstamos en mora

-- 3d. Libro inexistente
CALL biblioteca.registrar_prestamo(2, 999, CURRENT_DATE + 14);
-- Esperado: ERROR: No existe el libro con ID 999

-- 3e. Libro sin ejemplares disponibles (libro 23 "El origen de las especies" tiene 1 sola copia;
-- primero se la prestamos al usuario 2 para dejarlo en 0 disponibles y luego el usuario 3 intenta pedirlo)
BEGIN;
CALL biblioteca.registrar_prestamo(2, 23, CURRENT_DATE + 14);
CALL biblioteca.registrar_prestamo(3, 23, CURRENT_DATE + 14);
-- Esperado en la segunda llamada: ERROR: El libro 23 no tiene ejemplares disponibles
ROLLBACK;

-- 3f. Fecha de vencimiento anterior a hoy
CALL biblioteca.registrar_prestamo(2, 1, CURRENT_DATE - 1);
-- Esperado: ERROR: La fecha de vencimiento debe ser igual o posterior a hoy


-- 4. Procedimiento registrar_prestamo y trigger de ejemplares_disponibles: caso que pasa
-- Antes del préstamo: el libro 1 ("Cien años de soledad") tiene 4 copias y 2 préstamos abiertos -> 2 disponibles.
BEGIN;

SELECT "PK_id_libro", "titulo", "ejemplares_disponibles" AS disponibles_antes
FROM biblioteca.libro
WHERE "PK_id_libro" = 1;
-- Esperado: disponibles_antes = 2.

CALL biblioteca.registrar_prestamo(2, 1, CURRENT_DATE + 14);
-- Esperado: NOTICE: Préstamo ... registrado para el usuario 2 y el libro 1

SELECT "PK_id_libro", "titulo", "ejemplares_disponibles" AS disponibles_despues
FROM biblioteca.libro
WHERE "PK_id_libro" = 1;
-- Esperado: disponibles_despues = 1 (el trigger AFTER en prestamo descontó 1).

SELECT * FROM biblioteca.v_descuadre_disponibles;
-- Esperado: 0 filas.

SELECT * FROM biblioteca.v_descuadre_estado_prestamo;
-- Esperado: 0 filas.

ROLLBACK;


-- 5. Trigger BEFORE trg_prestamo_validar: impide saltarse las reglas con INSERT directo

-- 5a. INSERT directo para un lector en mora (usuario 4, Juan David)
INSERT INTO biblioteca.prestamo ("FK_id_usuario", "FK_id_libro", "fecha_vencimiento")
VALUES (4, 1, CURRENT_DATE + 14);
-- Esperado: ERROR: El usuario 4 tiene préstamos en mora

-- 5b. INSERT directo de un libro sin ejemplares libres (prestamos la única copia del libro 23 y probamos INSERT directo)
BEGIN;
CALL biblioteca.registrar_prestamo(2, 23, CURRENT_DATE + 14);
INSERT INTO biblioteca.prestamo ("FK_id_usuario", "FK_id_libro", "fecha_vencimiento")
VALUES (3, 23, CURRENT_DATE + 14);
-- Esperado: ERROR: El libro 23 no tiene ejemplares disponibles
ROLLBACK;

-- 5c. INSERT directo válido sin indicar fecha_vencimiento: el trigger BEFORE completa hoy + 14
BEGIN;
INSERT INTO biblioteca.prestamo ("FK_id_usuario", "FK_id_libro")
VALUES (2, 1)
RETURNING "PK_id_prestamo", "FK_id_usuario", "FK_id_libro",
          "fecha_prestamo", "fecha_vencimiento",
          ("fecha_vencimiento" - "fecha_prestamo") AS dias_plazo,
          "estado_prestamo";
-- Esperado: 1 fila con dias_plazo = 14 y estado_prestamo = 'activo'.
ROLLBACK;


-- 6. Procedimiento registrar_devolucion y triggers AFTER (disponibles y estado_prestamo)

-- 6a. Préstamo inexistente
CALL biblioteca.registrar_devolucion(9999);
-- Esperado: ERROR: No existe el préstamo 9999

-- 6b. Préstamo que ya fue devuelto (préstamo 1001)
CALL biblioteca.registrar_devolucion(1001);
-- Esperado: ERROR: El préstamo 1001 ya fue devuelto

-- 6c. Ejemplar que no pertenece al libro del préstamo (préstamo 1012 es del libro 1; el ejemplar 5 es del libro 2)
CALL biblioteca.registrar_devolucion(1012, 5);
-- Esperado: ERROR: El ejemplar 5 no pertenece al libro 1 del préstamo 1012

-- 6d. Devolución válida de un préstamo activo (préstamo 1012, libro 1)
-- Verifica antes y después tanto libro.ejemplares_disponibles como prestamo.estado_prestamo
BEGIN;

SELECT l."PK_id_libro", l."ejemplares_disponibles" AS disponibles_antes,
       p."PK_id_prestamo", p."estado_prestamo" AS estado_antes
FROM biblioteca.prestamo p
JOIN biblioteca.libro l ON l."PK_id_libro" = p."FK_id_libro"
WHERE p."PK_id_prestamo" = 1012;
-- Esperado: disponibles_antes = 2, estado_antes = 'activo'.

CALL biblioteca.registrar_devolucion(1012);
-- Esperado: NOTICE: Devolución registrada para el préstamo 1012 (..., estado: a_tiempo)

SELECT l."PK_id_libro", l."ejemplares_disponibles" AS disponibles_despues,
       p."PK_id_prestamo", p."estado_prestamo" AS estado_despues
FROM biblioteca.prestamo p
JOIN biblioteca.libro l ON l."PK_id_libro" = p."FK_id_libro"
WHERE p."PK_id_prestamo" = 1012;
-- Esperado: disponibles_despues = 3, estado_despues = 'devuelto'.

SELECT * FROM biblioteca.v_descuadre_disponibles;
-- Esperado: 0 filas.

SELECT * FROM biblioteca.v_descuadre_estado_prestamo;
-- Esperado: 0 filas.

ROLLBACK;


-- 7. Triggers AFTER ante cambios en ejemplares y fecha_vencimiento
BEGIN;

-- 7a. Agregar una nueva copia física al libro 23 (pasa de 1 a 2 disponibles)
INSERT INTO biblioteca.ejemplares ("FK_id_libro", "estado")
VALUES (23, 'disponible');

SELECT "PK_id_libro", "titulo", "ejemplares_disponibles" AS disponibles_con_nueva_copia
FROM biblioteca.libro
WHERE "PK_id_libro" = 23;
-- Esperado: disponibles_con_nueva_copia = 2.

-- 7b. Ampliar la fecha de vencimiento de un préstamo vencido (préstamo 1022 pasa de 'vencido' a 'activo')
UPDATE biblioteca.prestamo
SET "fecha_vencimiento" = CURRENT_DATE + 5
WHERE "PK_id_prestamo" = 1022;

SELECT "PK_id_prestamo", "fecha_vencimiento", "estado_prestamo"
FROM biblioteca.prestamo
WHERE "PK_id_prestamo" = 1022;
-- Esperado: estado_prestamo = 'activo'.

SELECT * FROM biblioteca.v_descuadre_disponibles;
-- Esperado: 0 filas.

SELECT * FROM biblioteca.v_descuadre_estado_prestamo;
-- Esperado: 0 filas.

ROLLBACK;
