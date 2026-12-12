// Conexión a PostgreSQL: un pool por perfil, cada uno con su propio rol (roles.sql).
// No se usan PGUSER ni PGPASSWORD para evitar conectarse como superusuario.
import pg from 'pg';

// Dejar columnas DATE como texto 'AAAA-MM-DD' sin corrimientos por zona horaria.
pg.types.setTypeParser(1082, (valor) => valor);

const comun = {
  host: process.env.PGHOST ?? 'localhost',
  port: Number(process.env.PGPORT ?? 5432),
  database: process.env.PGDATABASE ?? 'curso',
  max: 5,
  options: '-c search_path=biblioteca -c timezone=America/Bogota',
};

function pool(perfil, usuario, clave) {
  const p = new pg.Pool({
    ...comun,
    user: process.env[`DB_USUARIO_${perfil}`] ?? usuario,
    password: process.env[`DB_CLAVE_${perfil}`] ?? clave,
  });
  p.on('error', (err) => console.error(`[pool ${perfil}]`, err.message));
  return p;
}

export const pools = {
  autenticador:  pool('AUTENTICADOR',  'biblio_api',           'dev_api_2026'),
  lector:        pool('LECTOR',        'biblio_lector',        'dev_lector_2026'),
  bibliotecario: pool('BIBLIOTECARIO', 'biblio_bibliotecario', 'dev_bibliotecario_2026'),
  administrador: pool('ADMINISTRADOR', 'biblio_administrador', 'dev_administrador_2026'),
  auditor:       pool('AUDITOR',       'biblio_auditor',       'dev_auditor_2026'),
};

export async function verificarConexiones() {
  for (const [perfil, p] of Object.entries(pools)) {
    const { rows } = await p.query(
      'SELECT current_user AS rol, rolsuper FROM pg_roles WHERE rolname = current_user');
    const { rol, rolsuper } = rows[0];
    if (rolsuper) {
      throw new Error(`El perfil ${perfil} se conecta como ${rol}, que es superusuario`);
    }
    console.log(`  ${perfil.padEnd(13)} → rol ${rol}`);
  }
}
