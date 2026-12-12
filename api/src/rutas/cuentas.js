// Recurso /cuentas: administración de cuentas (solo administrador).
import { Router } from 'express';
import bcrypt from 'bcryptjs';
import { requiere } from '../auth.js';

export const rutasCuentas = Router();

/**
 * @openapi
 * /cuentas:
 *   get:
 *     tags: [Cuentas]
 *     summary: Listar cuentas (sin contraseñas)
 *     description: Solo administrador.
 *     responses:
 *       200:
 *         description: Lista de cuentas
 *         content:
 *           application/json:
 *             schema:
 *               type: array
 *               items: { $ref: '#/components/schemas/Cuenta' }
 *       401: { $ref: '#/components/responses/NoAutenticado' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *   post:
 *     tags: [Cuentas]
 *     summary: Crear una cuenta de bibliotecario (o lector)
 *     description: >
 *       Solo administrador. La contraseña se convierte en hash bcrypt en la API
 *       antes de llamar a `crear_cuenta`.
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [correo, contrasena, nombres, apellidos, documento]
 *             properties:
 *               correo: { type: string, example: pedro.biblio@biblioteca.edu.co }
 *               contrasena: { type: string, minLength: 8, example: pedro-segura-1 }
 *               nombres: { type: string, example: Pedro }
 *               apellidos: { type: string, example: Morales Silva }
 *               documento: { type: string, example: '2000000099' }
 *               telefono: { type: string, nullable: true, example: '3002000099' }
 *               perfil: { type: string, enum: [bibliotecario, lector], default: bibliotecario }
 *     responses:
 *       201:
 *         description: Cuenta creada
 *         content:
 *           application/json:
 *             schema: { $ref: '#/components/schemas/Cuenta' }
 *       400: { $ref: '#/components/responses/Invalido' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       409: { $ref: '#/components/responses/Conflicto' }
 */
rutasCuentas.get('/cuentas', requiere('administrador'), async (req, res) => {
  const { rows } = await req.db.query(
    `SELECT u."PK_id_usuario" AS id, u.correo, lower(r.nombre_rol) AS perfil,
            u.nombres, u.apellidos, u.documento, u.telefono, u.estado
     FROM usuario u
     JOIN rol r ON r."PK_id_rol" = u."FK_id_rol"
     ORDER BY u."PK_id_usuario"`);
  res.json(rows);
});

rutasCuentas.post('/cuentas', requiere('administrador'), async (req, res) => {
  const {
    correo, contrasena, nombres, apellidos, documento, telefono,
    perfil = 'bibliotecario',
  } = req.body ?? {};
  if (typeof contrasena !== 'string' || contrasena.length < 8) {
    return res.status(400).json({ error: 'La contraseña debe tener al menos 8 caracteres' });
  }
  const hash = await bcrypt.hash(contrasena, 10);
  const { rows: [{ id }] } = await req.db.query(
    'SELECT crear_cuenta($1, $2, $3, $4, $5, $6, $7) AS id',
    [correo ?? null, hash, nombres ?? null, documento ?? null, apellidos ?? null, telefono ?? null, perfil]);

  const { rows } = await req.db.query(
    `SELECT u."PK_id_usuario" AS id, u.correo, lower(r.nombre_rol) AS perfil,
            u.nombres, u.apellidos, u.documento, u.telefono, u.estado
     FROM usuario u
     JOIN rol r ON r."PK_id_rol" = u."FK_id_rol"
     WHERE u."PK_id_usuario" = $1`,
    [id]);
  res.status(201).location(`/cuentas/${id}`).json(rows[0]);
});

/**
 * @openapi
 * /cuentas/{id}:
 *   patch:
 *     tags: [Cuentas]
 *     summary: Cambiar el estado de una cuenta de bibliotecario o lector
 *     description: Solo administrador. Llama a `cambiar_estado_cuenta`.
 *     parameters:
 *       - { in: path, name: id, required: true, schema: { type: integer }, example: 21 }
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [estado]
 *             properties:
 *               estado: { type: string, enum: [activo, inactivo, suspendido], example: inactivo }
 *     responses:
 *       200:
 *         description: Cuenta actualizada
 *         content:
 *           application/json:
 *             schema: { $ref: '#/components/schemas/Cuenta' }
 *       400: { $ref: '#/components/responses/Invalido' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       404: { $ref: '#/components/responses/NoEncontrado' }
 */
rutasCuentas.patch('/cuentas/:id', requiere('administrador'), async (req, res) => {
  const { estado } = req.body ?? {};
  if (typeof estado !== 'string') {
    return res.status(400).json({ error: 'Se espera {"estado": "activo"|"inactivo"|"suspendido"}' });
  }
  await req.db.query('SELECT cambiar_estado_cuenta($1, $2)', [req.params.id, estado]);
  const { rows } = await req.db.query(
    `SELECT u."PK_id_usuario" AS id, u.correo, lower(r.nombre_rol) AS perfil,
            u.nombres, u.apellidos, u.documento, u.telefono, u.estado
     FROM usuario u
     JOIN rol r ON r."PK_id_rol" = u."FK_id_rol"
     WHERE u."PK_id_usuario" = $1`,
    [req.params.id]);
  res.json(rows[0]);
});
