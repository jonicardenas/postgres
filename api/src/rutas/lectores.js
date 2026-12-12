// Recurso /lectores: CRUD y baja de lectores (bibliotecario).
import { Router } from 'express';
import bcrypt from 'bcryptjs';
import { requiere } from '../auth.js';

export const rutasLectores = Router();

/**
 * @openapi
 * /lectores:
 *   get:
 *     tags: [Lectores]
 *     summary: Listar lectores con su estado de mora
 *     description: Solo bibliotecario.
 *     responses:
 *       200:
 *         description: Lista de lectores
 *         content:
 *           application/json:
 *             schema:
 *               type: array
 *               items: { $ref: '#/components/schemas/Lector' }
 *       401: { $ref: '#/components/responses/NoAutenticado' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *   post:
 *     tags: [Lectores]
 *     summary: Registrar un lector
 *     description: >
 *       Solo bibliotecario. Si no se envía `contrasena`, usa el documento como clave
 *       inicial y guarda únicamente su hash bcrypt.
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema: { $ref: '#/components/schemas/Lector' }
 *     responses:
 *       201:
 *         description: Lector creado
 *         content:
 *           application/json:
 *             schema: { $ref: '#/components/schemas/Lector' }
 *       400: { $ref: '#/components/responses/Invalido' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       409: { $ref: '#/components/responses/Conflicto' }
 */
rutasLectores.get('/lectores', requiere('bibliotecario'), async (req, res) => {
  const { rows } = await req.db.query(
    `SELECT u."PK_id_usuario" AS id, u.documento, u.nombres, u.apellidos,
            u.correo, u.telefono, u.estado,
            en_mora(u."PK_id_usuario") AS en_mora
     FROM usuario u
     JOIN rol r ON r."PK_id_rol" = u."FK_id_rol"
     WHERE lower(r.nombre_rol) = 'lector'
     ORDER BY u.apellidos, u.nombres`);
  res.json(rows);
});

rutasLectores.post('/lectores', requiere('bibliotecario'), async (req, res) => {
  const { documento, nombres, apellidos, correo, telefono, contrasena } = req.body ?? {};
  const claveInicial = contrasena ?? documento;
  if (typeof claveInicial !== 'string' || claveInicial.length < 6) {
    return res.status(400).json({ error: 'Se requiere documento válido (o contraseña de al menos 6 caracteres)' });
  }
  const hash = await bcrypt.hash(claveInicial, 10);
  const { rows } = await req.db.query(
    'SELECT * FROM registrar_lector($1, $2, $3, $4, $5, $6)',
    [documento ?? null, nombres ?? null, apellidos ?? null, correo ?? null, telefono ?? null, hash]);
  res.status(201).location(`/lectores/${rows[0].documento}`).json(rows[0]);
});

/**
 * @openapi
 * /lectores/{documento}:
 *   put:
 *     tags: [Lectores]
 *     summary: Modificar datos de un lector
 *     parameters:
 *       - { in: path, name: documento, required: true, schema: { type: string }, example: '1000000099' }
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema: { $ref: '#/components/schemas/Lector' }
 *     responses:
 *       200:
 *         description: Lector modificado
 *         content:
 *           application/json:
 *             schema: { $ref: '#/components/schemas/Lector' }
 *       400: { $ref: '#/components/responses/Invalido' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       404: { $ref: '#/components/responses/NoEncontrado' }
 *       409: { $ref: '#/components/responses/Conflicto' }
 *   delete:
 *     tags: [Lectores]
 *     summary: Dar de baja un lector (inactivar)
 *     parameters:
 *       - { in: path, name: documento, required: true, schema: { type: string }, example: '1000000099' }
 *     responses:
 *       204: { description: Lector dado de baja }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       404: { $ref: '#/components/responses/NoEncontrado' }
 */
rutasLectores.put('/lectores/:documento', requiere('bibliotecario'), async (req, res) => {
  const { nombres, apellidos, correo, telefono } = req.body ?? {};
  const { rows } = await req.db.query(
    'SELECT * FROM actualizar_lector($1, $2, $3, $4, $5)',
    [req.params.documento, nombres ?? null, apellidos ?? null, correo ?? null, telefono ?? null]);
  if (rows.length === 0) {
    return res.status(404).json({ error: 'No existe un lector con ese documento' });
  }
  res.json(rows[0]);
});

rutasLectores.delete('/lectores/:documento', requiere('bibliotecario'), async (req, res) => {
  const { rows } = await req.db.query(
    'SELECT inactivar_lector($1) AS inactivado', [req.params.documento]);
  if (!rows[0]?.inactivado) {
    return res.status(404).json({ error: 'No existe un lector activo con ese documento' });
  }
  res.status(204).end();
});

/**
 * @openapi
 * /lectores/{documento}/prestamos:
 *   get:
 *     tags: [Lectores]
 *     summary: Historial de préstamos de un lector
 *     description: Solo bibliotecario.
 *     parameters:
 *       - { in: path, name: documento, required: true, schema: { type: string }, example: '1000000001' }
 *     responses:
 *       200: { description: Préstamos del lector }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       404: { $ref: '#/components/responses/NoEncontrado' }
 */
rutasLectores.get('/lectores/:documento/prestamos', requiere('bibliotecario'), async (req, res) => {
  const lector = await req.db.query(
    `SELECT u."PK_id_usuario" AS id
     FROM usuario u
     JOIN rol r ON r."PK_id_rol" = u."FK_id_rol"
     WHERE u.documento = $1 AND lower(r.nombre_rol) = 'lector'`,
    [req.params.documento]);
  if (lector.rows.length === 0) {
    return res.status(404).json({ error: 'No existe un lector con ese documento' });
  }
  const { rows } = await req.db.query(
    `SELECT p."PK_id_prestamo" AS id, l.titulo, l.isbn,
            p.fecha_prestamo, p.fecha_vencimiento, p.estado_prestamo,
            d.fecha_devolucion, d.estado_devolucion
     FROM prestamo p
     JOIN libro l ON l."PK_id_libro" = p."FK_id_libro"
     LEFT JOIN devolucion d ON d."FK_id_prestamo" = p."PK_id_prestamo"
     WHERE p."FK_id_usuario" = $1
     ORDER BY p.fecha_prestamo DESC, p."PK_id_prestamo" DESC`,
    [lector.rows[0].id]);
  res.json(rows);
});
