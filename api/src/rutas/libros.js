// Recurso /libros: catálogo (lector y bibliotecario) y gestión (bibliotecario).
import { Router } from 'express';
import { requiere } from '../auth.js';

export const rutasLibros = Router();

/**
 * @openapi
 * /libros:
 *   get:
 *     tags: [Libros]
 *     summary: Consultar el catálogo
 *     description: Lista libros con su disponibilidad. Perfiles lector y bibliotecario.
 *     parameters:
 *       - in: query
 *         name: q
 *         schema: { type: string }
 *         description: Texto a buscar en el título, el autor o el ISBN
 *         example: cien
 *     responses:
 *       200:
 *         description: Lista de libros
 *         content:
 *           application/json:
 *             schema:
 *               type: array
 *               items: { $ref: '#/components/schemas/Libro' }
 *       401: { $ref: '#/components/responses/NoAutenticado' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 */
rutasLibros.get('/libros', requiere('lector', 'bibliotecario'), async (req, res) => {
  const q = req.query.q ?? '';
  const { rows } = await req.db.query(
    `SELECT "PK_id_libro" AS id, isbn, titulo, autor, editorial,
            anio_publicacion, categoria, ejemplares_disponibles
     FROM libro
     WHERE titulo ILIKE '%' || $1 || '%'
        OR autor ILIKE '%' || $1 || '%'
        OR isbn ILIKE '%' || $1 || '%'
     ORDER BY titulo`,
    [q]);
  res.json(rows);
});

/**
 * @openapi
 * /libros/{isbn}:
 *   get:
 *     tags: [Libros]
 *     summary: Consultar un libro por ISBN
 *     parameters:
 *       - $ref: '#/components/parameters/Isbn'
 *     responses:
 *       200:
 *         description: El libro
 *         content:
 *           application/json:
 *             schema: { $ref: '#/components/schemas/Libro' }
 *       401: { $ref: '#/components/responses/NoAutenticado' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       404: { $ref: '#/components/responses/NoEncontrado' }
 */
rutasLibros.get('/libros/:isbn', requiere('lector', 'bibliotecario'), async (req, res) => {
  const { rows } = await req.db.query(
    `SELECT "PK_id_libro" AS id, isbn, titulo, autor, editorial,
            anio_publicacion, categoria, ejemplares_disponibles
     FROM libro WHERE isbn = $1`,
    [req.params.isbn]);
  if (rows.length === 0) {
    return res.status(404).json({ error: 'No existe un libro con ese ISBN' });
  }
  res.json(rows[0]);
});

/**
 * @openapi
 * /libros:
 *   post:
 *     tags: [Libros]
 *     summary: Registrar un libro
 *     description: >
 *       Solo bibliotecario. Si se envía el campo opcional `ejemplares`, registra esa
 *       cantidad en `ejemplares` y el trigger actualiza `ejemplares_disponibles`.
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema: { $ref: '#/components/schemas/Libro' }
 *     responses:
 *       201:
 *         description: Libro creado
 *         headers:
 *           Location: { schema: { type: string }, description: URL del libro creado }
 *         content:
 *           application/json:
 *             schema: { $ref: '#/components/schemas/Libro' }
 *       400: { $ref: '#/components/responses/Invalido' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       409: { $ref: '#/components/responses/Conflicto' }
 */
rutasLibros.post('/libros', requiere('bibliotecario'), async (req, res) => {
  const { isbn, titulo, autor, editorial, anio_publicacion, categoria, ejemplares } = req.body ?? {};
  if (ejemplares !== undefined && (!Number.isInteger(ejemplares) || ejemplares < 0)) {
    return res.status(400).json({ error: 'ejemplares debe ser un entero mayor o igual a 0' });
  }
  const { rows } = await req.db.query(
    `INSERT INTO libro (isbn, titulo, autor, editorial, anio_publicacion, categoria)
     VALUES ($1, $2, $3, $4, $5, $6)
     RETURNING "PK_id_libro" AS id, isbn, titulo, autor, editorial,
               anio_publicacion, categoria, ejemplares_disponibles`,
    [isbn, titulo, autor, editorial ?? null, anio_publicacion ?? null, categoria ?? null]);

  let libro = rows[0];
  if (ejemplares > 0) {
    await req.db.query(
      `INSERT INTO ejemplares ("FK_id_libro", estado)
       SELECT $1, 'disponible' FROM generate_series(1, $2)`,
      [libro.id, ejemplares]);
    const actualizado = await req.db.query(
      `SELECT "PK_id_libro" AS id, isbn, titulo, autor, editorial,
              anio_publicacion, categoria, ejemplares_disponibles
       FROM libro WHERE "PK_id_libro" = $1`,
      [libro.id]);
    libro = actualizado.rows[0];
  }
  res.status(201).location(`/libros/${libro.isbn}`).json(libro);
});

/**
 * @openapi
 * /libros/{isbn}:
 *   put:
 *     tags: [Libros]
 *     summary: Modificar un libro
 *     description: Actualiza los metadatos del libro (no toca el contador derivado). Solo bibliotecario.
 *     parameters:
 *       - $ref: '#/components/parameters/Isbn'
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema: { $ref: '#/components/schemas/Libro' }
 *     responses:
 *       200:
 *         description: Libro modificado
 *         content:
 *           application/json:
 *             schema: { $ref: '#/components/schemas/Libro' }
 *       400: { $ref: '#/components/responses/Invalido' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       404: { $ref: '#/components/responses/NoEncontrado' }
 */
rutasLibros.put('/libros/:isbn', requiere('bibliotecario'), async (req, res) => {
  const { titulo, autor, editorial, anio_publicacion, categoria } = req.body ?? {};
  const { rows } = await req.db.query(
    `UPDATE libro
     SET titulo = $2, autor = $3, editorial = $4, anio_publicacion = $5, categoria = $6
     WHERE isbn = $1
     RETURNING "PK_id_libro" AS id, isbn, titulo, autor, editorial,
               anio_publicacion, categoria, ejemplares_disponibles`,
    [req.params.isbn, titulo, autor, editorial ?? null, anio_publicacion ?? null, categoria ?? null]);
  if (rows.length === 0) {
    return res.status(404).json({ error: 'No existe un libro con ese ISBN' });
  }
  res.json(rows[0]);
});

/**
 * @openapi
 * /libros/{isbn}:
 *   delete:
 *     tags: [Libros]
 *     summary: Dar de baja un libro (retirar ejemplares de circulación)
 *     description: >
 *       No borra el libro para conservar el historial de préstamos. Retira sus
 *       ejemplares disponibles pasándolos a `mantenimiento`, lo que dispara el trigger
 *       que deja `ejemplares_disponibles = 0`. Rechaza con 422 si tiene préstamos abiertos.
 *     parameters:
 *       - $ref: '#/components/parameters/Isbn'
 *     responses:
 *       204: { description: Libro dado de baja }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       404: { $ref: '#/components/responses/NoEncontrado' }
 *       422: { $ref: '#/components/responses/ReglaNegocio' }
 */
rutasLibros.delete('/libros/:isbn', requiere('bibliotecario'), async (req, res) => {
  const { rows } = await req.db.query(
    'SELECT "PK_id_libro" AS id FROM libro WHERE isbn = $1', [req.params.isbn]);
  if (rows.length === 0) {
    return res.status(404).json({ error: 'No existe un libro con ese ISBN' });
  }
  const idLibro = rows[0].id;

  const abiertos = await req.db.query(
    `SELECT 1 FROM prestamo p
     WHERE p."FK_id_libro" = $1
       AND NOT EXISTS (SELECT 1 FROM devolucion d WHERE d."FK_id_prestamo" = p."PK_id_prestamo")
     LIMIT 1`,
    [idLibro]);
  if (abiertos.rowCount > 0) {
    return res.status(422).json({ error: 'El libro tiene préstamos abiertos y no puede darse de baja' });
  }

  const { rowCount } = await req.db.query(
    `UPDATE ejemplares SET estado = 'mantenimiento'
     WHERE "FK_id_libro" = $1 AND estado = 'disponible'`,
    [idLibro]);
  if (rowCount === 0) {
    return res.status(404).json({ error: 'El libro no tiene ejemplares disponibles para dar de baja' });
  }
  res.status(204).end();
});
