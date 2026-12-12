// Recursos /prestamos y /mis-prestamos.
// Préstamos y devoluciones pasan siempre por los procedimientos del Hito 4.
import { Router } from 'express';
import { requiere } from '../auth.js';

export const rutasPrestamos = Router();

/**
 * @openapi
 * /prestamos:
 *   get:
 *     tags: [Préstamos]
 *     summary: Listar préstamos
 *     description: Solo bibliotecario.
 *     parameters:
 *       - in: query
 *         name: abiertos
 *         schema: { type: boolean }
 *         description: Si es true, solo los préstamos sin devolver
 *     responses:
 *       200:
 *         description: Lista de préstamos
 *         content:
 *           application/json:
 *             schema:
 *               type: array
 *               items: { $ref: '#/components/schemas/Prestamo' }
 *       401: { $ref: '#/components/responses/NoAutenticado' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 */
rutasPrestamos.get('/prestamos', requiere('bibliotecario'), async (req, res) => {
  const soloAbiertos = req.query.abiertos === 'true';
  const { rows } = await req.db.query(
    `SELECT p."PK_id_prestamo" AS id,
            p."FK_id_usuario" AS id_usuario,
            u.documento,
            p."FK_id_libro" AS id_libro,
            l.titulo,
            p.fecha_prestamo,
            p.fecha_vencimiento,
            p.estado_prestamo,
            d.fecha_devolucion,
            d.estado_devolucion
     FROM prestamo p
     JOIN usuario u ON u."PK_id_usuario" = p."FK_id_usuario"
     JOIN libro l ON l."PK_id_libro" = p."FK_id_libro"
     LEFT JOIN devolucion d ON d."FK_id_prestamo" = p."PK_id_prestamo"
     WHERE NOT $1 OR d."FK_id_prestamo" IS NULL
     ORDER BY p."PK_id_prestamo" DESC`,
    [soloAbiertos]);
  res.json(rows);
});

/**
 * @openapi
 * /prestamos:
 *   post:
 *     tags: [Préstamos]
 *     summary: Registrar un préstamo
 *     description: >
 *       Llama al procedimiento `registrar_prestamo` (Hito 4). Solo bibliotecario.
 *       Responde 422 si viola una regla de negocio (usuario inactivo o en mora,
 *       libro sin ejemplares disponibles o fecha de vencimiento anterior a hoy).
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [id_usuario, id_libro]
 *             properties:
 *               id_usuario: { type: integer, example: 2 }
 *               id_libro: { type: integer, example: 22 }
 *               fecha_vencimiento: { type: string, format: date, nullable: true }
 *     responses:
 *       201:
 *         description: Préstamo registrado
 *         content:
 *           application/json:
 *             schema: { $ref: '#/components/schemas/Prestamo' }
 *       400: { $ref: '#/components/responses/Invalido' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       409: { $ref: '#/components/responses/Conflicto' }
 *       422: { $ref: '#/components/responses/ReglaNegocio' }
 */
rutasPrestamos.post('/prestamos', requiere('bibliotecario'), async (req, res) => {
  const { id_usuario, id_libro, fecha_vencimiento } = req.body ?? {};
  await req.db.query(
    'CALL registrar_prestamo($1, $2, $3)',
    [id_usuario ?? null, id_libro ?? null, fecha_vencimiento ?? null]);

  const { rows } = await req.db.query(
    `SELECT "PK_id_prestamo" AS id, "FK_id_usuario" AS id_usuario,
            "FK_id_libro" AS id_libro, fecha_prestamo, fecha_vencimiento, estado_prestamo
     FROM prestamo
     WHERE "FK_id_usuario" = $1 AND "FK_id_libro" = $2
     ORDER BY "PK_id_prestamo" DESC
     LIMIT 1`,
    [id_usuario, id_libro]);
  res.status(201).location(`/prestamos/${rows[0].id}`).json(rows[0]);
});

/**
 * @openapi
 * /prestamos/{id}/devolucion:
 *   post:
 *     tags: [Préstamos]
 *     summary: Registrar la devolución de un préstamo
 *     description: >
 *       Llama al procedimiento `registrar_devolucion` (Hito 4). Solo bibliotecario.
 *       El cuerpo JSON es opcional.
 *     parameters:
 *       - { in: path, name: id, required: true, schema: { type: integer }, example: 1012 }
 *     requestBody:
 *       required: false
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               id_ejemplar: { type: integer, nullable: true }
 *               estado_devolucion: { type: string, enum: [a_tiempo, tardia, danado], nullable: true }
 *     responses:
 *       200:
 *         description: Préstamo devuelto
 *         content:
 *           application/json:
 *             schema: { $ref: '#/components/schemas/Prestamo' }
 *       400: { $ref: '#/components/responses/Invalido' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       422: { $ref: '#/components/responses/ReglaNegocio' }
 */
rutasPrestamos.post('/prestamos/:id/devolucion', requiere('bibliotecario'), async (req, res) => {
  const { id_ejemplar, estado_devolucion } = req.body ?? {};
  await req.db.query(
    'CALL registrar_devolucion($1, $2, $3)',
    [req.params.id, id_ejemplar ?? null, estado_devolucion ?? null]);

  const { rows } = await req.db.query(
    `SELECT p."PK_id_prestamo" AS id, p."FK_id_usuario" AS id_usuario,
            p."FK_id_libro" AS id_libro, p.fecha_prestamo, p.fecha_vencimiento,
            p.estado_prestamo, d.fecha_devolucion, d.estado_devolucion
     FROM prestamo p
     LEFT JOIN devolucion d ON d."FK_id_prestamo" = p."PK_id_prestamo"
     WHERE p."PK_id_prestamo" = $1`,
    [req.params.id]);
  res.json(rows[0]);
});

/**
 * @openapi
 * /mis-prestamos:
 *   get:
 *     tags: [Préstamos]
 *     summary: Historial del lector autenticado
 *     description: Solo lector. El identificador del usuario sale siempre de la sesión.
 *     responses:
 *       200: { description: Préstamos del lector }
 *       401: { $ref: '#/components/responses/NoAutenticado' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 */
rutasPrestamos.get('/mis-prestamos', requiere('lector'), async (req, res) => {
  const { rows } = await req.db.query(
    'SELECT * FROM historial_lector($1)', [req.sesion.id_usuario]);
  res.json(rows);
});
