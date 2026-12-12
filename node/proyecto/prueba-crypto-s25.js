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
        WITH temporal AS (
            SELECT public.crypt(
                'clave_temporal_s25',
                public.gen_salt('bf')
            ) AS hash
        )
        SELECT
            hash = public.crypt('clave_temporal_s25', hash)
                AS clave_correcta,
            hash <> public.crypt('otra_clave', hash)
                AS clave_incorrecta_rechazada
        FROM temporal
    `);

    console.table(resultado.rows);
} catch (error) {
    console.error('Error:', error.message);
    process.exitCode = 1;
} finally {
    await db.end().catch(() => {});
}
