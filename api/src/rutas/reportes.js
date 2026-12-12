// Recurso /reportes: consultas sobre las 4 vistas del proyecto (solo auditor).
import { Router } from 'express';
import { requiere } from '../auth.js';

export const rutasReportes = Router();

const reportes = {
  'top-libros': 'v_reporte_libros_mas_prestados',
  'lectores-que-mas-leen': 'v_reporte_lectores_que_mas_han_leido',
  'morosos': 'v_reporte_lectores_morosos',
  'avisos-mora': 'v_reporte_prestamos_en_mora',
};

/**
 * @openapi
 * /reportes/{nombre}:
 *   get:
 *     tags: [Reportes]
 *     summary: Consultar uno de los cuatro reportes del sistema
 *     description: Solo auditor. El nombre de la vista proviene de una lista blanca.
 *     parameters:
 *       - in: path
 *         name: nombre
 *         required: true
 *         schema:
 *           type: string
 *           enum: [top-libros, lectores-que-mas-leen, morosos, avisos-mora]
 *     responses:
 *       200: { description: Filas del reporte }
 *       401: { $ref: '#/components/responses/NoAutenticado' }
 *       403: { $ref: '#/components/responses/Prohibido' }
 *       404: { $ref: '#/components/responses/NoEncontrado' }
 */
rutasReportes.get('/reportes/:nombre', requiere('auditor'), async (req, res) => {
  const vista = reportes[req.params.nombre];
  if (!vista) {
    return res.status(404).json({ error: `No existe el reporte ${req.params.nombre}` });
  }
  const { rows } = await req.db.query(`SELECT * FROM ${vista}`);
  res.json(rows);
});
