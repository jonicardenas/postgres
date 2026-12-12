// API REST del proyecto de biblioteca (Hito 5) sobre el esquema "biblioteca".
//
//   GUI (navegador) ──HTTP/JSON──▶ esta API ──SQL, con el rol del perfil──▶ PostgreSQL
import express from 'express';
import { apiReference } from '@scalar/express-api-reference';
import { rutasAuth } from './auth.js';
import { rutasLibros } from './rutas/libros.js';
import { rutasLectores } from './rutas/lectores.js';
import { rutasPrestamos } from './rutas/prestamos.js';
import { rutasReportes } from './rutas/reportes.js';
import { rutasCuentas } from './rutas/cuentas.js';
import { especificacion } from './openapi.js';
import { manejarError } from './errores.js';
import { verificarConexiones } from './db.js';

const app = express();
app.use(express.json());
app.use(express.static('public'));

// Documentación OpenAPI y página interactiva Scalar
// Se usa unpkg porque algunos DNS locales (p. ej. Movistar) no resuelven cdn.jsdelivr.net
app.get('/openapi.json', (req, res) => res.json(especificacion));
app.use('/docs', apiReference({
  url: '/openapi.json',
  cdn: 'https://unpkg.com/@scalar/api-reference/dist/browser/standalone.js',
}));

// Rutas de la API
app.use(rutasAuth);
app.use(rutasLibros);
app.use(rutasLectores);
app.use(rutasPrestamos);
app.use(rutasReportes);
app.use(rutasCuentas);

// Cualquier otra ruta: 404 en JSON
app.use((req, res) => res.status(404).json({ error: `No existe ${req.method} ${req.path}` }));

// Traducción de errores de Express y PostgreSQL
app.use(manejarError);

const puerto = Number(process.env.PORT ?? 3000);

console.log('Verificando las conexiones a PostgreSQL...');
await verificarConexiones();
app.listen(puerto, () => {
  console.log(`API en http://localhost:${puerto}  ·  documentación en http://localhost:${puerto}/docs`);
});
