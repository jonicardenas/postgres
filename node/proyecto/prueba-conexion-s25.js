import pg from 'pg';

const db = new pg.Client({
    host: process.env.PGHOST,
    port: Number(process.env.PGPORT),
    database: process.env.PGDATABASE,
    user: process.env.PGUSER,
    password: process.env.PGPASSWORD,
    options: '-c timezone=America/Bogota'
});

try {
    await db.connect();

    const resultado = await db.query(`
        SELECT
            current_database() AS base,
            current_user AS rol,
            current_setting('TimeZone') AS zona
    `);

    console.table(resultado.rows);
} catch (error) {
    console.error('Error:', error.message);
    process.exitCode = 1;
} finally {
    await db.end().catch(() => {});
}
