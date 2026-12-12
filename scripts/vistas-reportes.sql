-- Vistas de los cuatro reportes del proyecto.
-- Se crean después de cargar los datos y antes de configurar los roles.
-- El propietario de estas vistas debe ser curso, propietario de biblioteca.

CREATE OR REPLACE VIEW biblioteca.v_reporte_libros_mas_prestados AS
WITH prestamos_por_libro AS (
    SELECT
        l."PK_id_libro" AS id_libro,
        l."titulo" AS titulo,
        l."autor" AS autor,
        COUNT(p."PK_id_prestamo") AS prestamos
    FROM biblioteca.libro l
    LEFT JOIN biblioteca.prestamo p
        ON p."FK_id_libro" = l."PK_id_libro"
    GROUP BY
        l."PK_id_libro",
        l."titulo",
        l."autor"
),
top_20 AS (
    SELECT *
    FROM prestamos_por_libro
    ORDER BY prestamos DESC
    FETCH FIRST 20 ROWS WITH TIES
)
SELECT
    id_libro,
    titulo,
    autor,
    prestamos
FROM top_20;


CREATE OR REPLACE VIEW biblioteca.v_reporte_lectores_que_mas_han_leido AS
WITH leidos AS (
    SELECT
        p."FK_id_usuario" AS id_usuario,
        COUNT(DISTINCT p."PK_id_prestamo") AS devueltos
    FROM biblioteca.prestamo p
    JOIN biblioteca.devolucion d
        ON d."FK_id_prestamo" = p."PK_id_prestamo"
    JOIN biblioteca.usuario u
        ON u."PK_id_usuario" = p."FK_id_usuario"
    JOIN biblioteca.rol r
        ON r."PK_id_rol" = u."FK_id_rol"
    WHERE lower(r."nombre_rol") = 'lector'
    GROUP BY p."FK_id_usuario"
),
maximo AS (
    SELECT MAX(devueltos) AS devueltos
    FROM leidos
)
SELECT
    u."PK_id_usuario" AS id_usuario,
    u."nombres",
    u."apellidos",
    x.devueltos AS total_libros_leidos
FROM leidos x
JOIN maximo m
    ON m.devueltos = x.devueltos
JOIN biblioteca.usuario u
    ON u."PK_id_usuario" = x.id_usuario
ORDER BY u."apellidos", u."nombres", u."PK_id_usuario";


CREATE OR REPLACE VIEW biblioteca.v_reporte_lectores_morosos AS
SELECT
    u."documento",
    u."nombres",
    u."apellidos",
    u."correo",
    u."telefono"
FROM biblioteca.usuario u
JOIN biblioteca.rol r
    ON r."PK_id_rol" = u."FK_id_rol"
WHERE lower(r."nombre_rol") = 'lector'
  AND EXISTS (
      SELECT 1
      FROM biblioteca.prestamo p
      WHERE p."FK_id_usuario" = u."PK_id_usuario"
        AND p."fecha_vencimiento" <
            (CURRENT_TIMESTAMP AT TIME ZONE 'America/Bogota')::date
        AND NOT EXISTS (
            SELECT 1
            FROM biblioteca.devolucion d
            WHERE d."FK_id_prestamo" = p."PK_id_prestamo"
        )
  );


CREATE OR REPLACE VIEW biblioteca.v_reporte_prestamos_en_mora AS
SELECT
    u."nombres" || ' ' || u."apellidos" AS lector,
    u."correo",
    u."telefono",
    l."titulo",
    p."fecha_vencimiento",
    (CURRENT_TIMESTAMP AT TIME ZONE 'America/Bogota')::date
        - p."fecha_vencimiento" AS dias_mora
FROM biblioteca.prestamo p
JOIN biblioteca.usuario u
    ON u."PK_id_usuario" = p."FK_id_usuario"
JOIN biblioteca.rol r
    ON r."PK_id_rol" = u."FK_id_rol"
JOIN biblioteca.libro l
    ON l."PK_id_libro" = p."FK_id_libro"
WHERE lower(r."nombre_rol") = 'lector'
  AND p."fecha_vencimiento" <
      (CURRENT_TIMESTAMP AT TIME ZONE 'America/Bogota')::date
  AND NOT EXISTS (
      SELECT 1
      FROM biblioteca.devolucion d
      WHERE d."FK_id_prestamo" = p."PK_id_prestamo"
  );