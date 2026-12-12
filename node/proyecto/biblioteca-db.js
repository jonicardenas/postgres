import pg from 'pg';

const { Pool, types } = pg;

// PostgreSQL DATE debe conservarse como YYYY-MM-DD,
// sin convertirse en una fecha UTC de JavaScript.
types.setTypeParser(1082, value => value);

const obligatorias = [
    'PGHOST',
    'PGDATABASE',
    'PGUSER',
    'PGPASSWORD'
];

for (const variable of obligatorias) {
    if (!process.env[variable]) {
        throw new Error(`Falta la variable de entorno ${variable}`);
    }
}

if (process.env.PGDATABASE === 'curso') {
    throw new Error(
        'Conexión bloqueada: esta API de prueba no debe utilizar la base curso.'
    );
}

if (process.env.PGUSER !== 'biblio_api') {
    throw new Error('Esta API debe conectarse exclusivamente con biblio_api.');
}

export const pool = new Pool({
    host: process.env.PGHOST,
    port: Number(process.env.PGPORT || 5432),
    database: process.env.PGDATABASE,
    user: process.env.PGUSER,
    password: process.env.PGPASSWORD,
    options: '-c search_path=biblioteca,public -c timezone=America/Bogota',
    max: 5,
    idleTimeoutMillis: 10000,
    connectionTimeoutMillis: 5000
});

pool.on('error', error => {
    console.error('Error inesperado en el pool PostgreSQL:', error.message);
});
