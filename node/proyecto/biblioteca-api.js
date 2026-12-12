import express from 'express';
import { createHmac, timingSafeEqual } from 'node:crypto';
import { pool } from './biblioteca-db.js';

const app = express();
const puerto = Number(process.env.PORT || 3000);
const secreto = process.env.SESSION_SECRET;

if (!secreto || secreto.length < 32) {
    throw new Error('SESSION_SECRET debe tener al menos 32 caracteres.');
}

app.use(express.json({ limit: '10kb' }));

const DURACION_TOKEN = 60 * 60;

function firmar(contenido) {
    return createHmac('sha256', secreto)
        .update(contenido)
        .digest('base64url');
}

function crearToken(idUsuario, rol) {
    const ahora = Math.floor(Date.now() / 1000);

    const contenido = Buffer.from(JSON.stringify({
        sub: idUsuario,
        rol,
        iat: ahora,
        exp: ahora + DURACION_TOKEN
    })).toString('base64url');

    return `${contenido}.${firmar(contenido)}`;
}

function autenticar(req, res, next) {
    const cabecera = req.headers.authorization || '';
    const coincidencia = cabecera.match(/^Bearer ([A-Za-z0-9_.-]+)$/);

    if (!coincidencia) {
        return res.status(401).json({
            error: 'Se requiere un token Bearer.'
        });
    }

    const [contenido, firma] = coincidencia[1].split('.');

    if (!contenido || !firma) {
        return res.status(401).json({ error: 'Token inválido.' });
    }

    const firmaEsperada = firmar(contenido);
    const recibida = Buffer.from(firma);
    const esperada = Buffer.from(firmaEsperada);

    if (
        recibida.length !== esperada.length ||
        !timingSafeEqual(recibida, esperada)
    ) {
        return res.status(401).json({ error: 'Token inválido.' });
    }

    try {
        const usuario = JSON.parse(
            Buffer.from(contenido, 'base64url').toString('utf8')
        );

        const ahora = Math.floor(Date.now() / 1000);

        if (
            !Number.isInteger(usuario.sub) ||
            usuario.rol !== 'lector' ||
            !Number.isInteger(usuario.exp) ||
            usuario.exp <= ahora
        ) {
            return res.status(401).json({
                error: 'Token vencido o inválido.'
            });
        }

        req.usuario = usuario;
        next();
    } catch {
        return res.status(401).json({ error: 'Token inválido.' });
    }
}

// Comprueba que el servidor puede consultar PostgreSQL.
app.get('/api/salud', async (req, res) => {
    const resultado = await pool.query(`
        SELECT current_database() AS base,
               current_user AS rol,
               current_setting('TimeZone') AS zona
    `);

    res.json({
        estado: 'correcto',
        ...resultado.rows[0]
    });
});

// Catálogo. La búsqueda usa parámetros, nunca concatena entrada SQL.
app.get('/api/libros', async (req, res) => {
    const busqueda = String(req.query.q || '').trim();

    if (busqueda.length > 100) {
        return res.status(400).json({
            error: 'La búsqueda no puede superar 100 caracteres.'
        });
    }

    const resultado = await pool.query(`
        SELECT
            "PK_id_libro" AS id,
            isbn,
            titulo,
            autor,
            categoria,
            editorial,
            anio_publicacion,
            ejemplares_disponibles
        FROM biblioteca.libro
        WHERE $1 = ''
           OR titulo ILIKE '%' || $1 || '%'
           OR autor ILIKE '%' || $1 || '%'
           OR isbn ILIKE '%' || $1 || '%'
        ORDER BY titulo
        LIMIT 50
    `, [busqueda]);

    res.json({
        total: resultado.rowCount,
        libros: resultado.rows
    });
});

// Consulta individual por ISBN.
app.get('/api/libros/:isbn', async (req, res) => {
    const resultado = await pool.query(`
        SELECT
            "PK_id_libro" AS id,
            isbn,
            titulo,
            autor,
            categoria,
            editorial,
            anio_publicacion,
            ejemplares_disponibles
        FROM biblioteca.libro
        WHERE isbn = $1
    `, [req.params.isbn]);

    if (resultado.rowCount === 0) {
        return res.status(404).json({
            error: 'No se encontró un libro con ese ISBN.'
        });
    }

    res.json(resultado.rows[0]);
});

// Login: el hash se verifica dentro de PostgreSQL y nunca se devuelve.
app.post('/api/login', async (req, res) => {
    const correo = req.body?.correo;
    const contrasena = req.body?.contrasena;

    if (
        typeof correo !== 'string' ||
        typeof contrasena !== 'string' ||
        !correo.trim() ||
        !contrasena ||
        correo.length > 254 ||
        contrasena.length > 1024
    ) {
        return res.status(400).json({
            error: 'Correo y contraseña son obligatorios.'
        });
    }

    const resultado = await pool.query(`
        SELECT
            id_usuario,
            nombre_rol,
            estado,
            clave_valida
        FROM biblioteca.autenticar_lector($2, $1)
    `, [contrasena, correo.trim().toLowerCase()]);

    const cuenta = resultado.rows[0];

    if (!cuenta || !cuenta.clave_valida) {
        return res.status(401).json({
            error: 'Credenciales incorrectas.'
        });
    }

    if (cuenta.estado !== 'activo' || cuenta.nombre_rol !== 'lector') {
        return res.status(403).json({
            error: 'La cuenta no está habilitada para esta API.'
        });
    }

    res.json({
        mensaje: 'Autenticación correcta.',
        token: crearToken(cuenta.id_usuario, cuenta.nombre_rol),
        tipo: 'Bearer',
        expira_en_segundos: DURACION_TOKEN
    });
});

// El ID del lector procede exclusivamente del token firmado.
app.get('/api/me/historial', autenticar, async (req, res) => {
    const validacion = await pool.query(
        'SELECT biblioteca.lector_activo($1) AS activo',
        [req.usuario.sub]
    );

    if (validacion.rows[0]?.activo !== true) {
        return res.status(403).json({
            error: 'La cuenta no esta habilitada para esta API.'
        });
    }


    const resultado = await pool.query(
        'SELECT * FROM biblioteca.historial_lector($1)',
        [req.usuario.sub]
    );

    res.json({
        id_usuario: req.usuario.sub,
        total: resultado.rowCount,
        historial: resultado.rows
    });
});

// Respuestas uniformes para errores.
app.use((error, req, res, next) => {
    console.error('Error en la API:', error.message);

    if (res.headersSent) {
        return next(error);
    }

    res.status(500).json({
        error: 'Error interno del servidor.'
    });
});

const servidor = app.listen(puerto, () => {
    console.log(`API de biblioteca escuchando en el puerto ${puerto}.`);
    console.log(`Base configurada: ${process.env.PGDATABASE}`);
    console.log('Rol PostgreSQL: biblio_api');
});

async function cerrar() {
    console.log('Cerrando servidor y conexiones...');
    servidor.close(async () => {
        await pool.end();
        process.exit(0);
    });
}

process.on('SIGTERM', cerrar);
process.on('SIGINT', cerrar);
