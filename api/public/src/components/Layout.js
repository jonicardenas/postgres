import { html } from './html.js';
import {
  IconoLibro,
  IconoLectores,
  IconoPrestamos,
  IconoReportes,
  IconoCuentas,
  IconoSalir,
} from './Iconos.js';

const ICONOS = {
  catalogo: IconoLibro,
  libros: IconoLibro,
  lectores: IconoLectores,
  prestamos: IconoPrestamos,
  'mis-prestamos': IconoPrestamos,
  reportes: IconoReportes,
  cuentas: IconoCuentas,
};

export function Layout({ sesion, vistas, vistaActiva, alCambiarVista, alSalir, children }) {
  const actual = vistas.find((v) => v.id === vistaActiva) || vistas[0];

  return html`
    <div className="portal-shell">
      <header className="masthead">
        <div className="masthead-inner">
          <div className="masthead-brand">
            <span className="masthead-mark"><${IconoLibro} size=${18} /></span>
            <div>
              <h1 className="masthead-title">Biblioteca</h1>
              <p className="masthead-edition">Catálogo y Circulación</p>
            </div>
          </div>

          <div className="masthead-account">
            <div className="account-chip">
              <span className="account-role">${sesion.perfil}</span>
              <span className="account-email">${sesion.correo}</span>
            </div>
            <a className="masthead-link" href="/docs" target="_blank" rel="noreferrer">
              API /docs
            </a>
            <button type="button" className="masthead-logout" onClick=${alSalir}>
              <${IconoSalir} size=${14} />
              <span>Cerrar sesión</span>
            </button>
          </div>
        </div>
      </header>

      <div className="dept-bar">
        <div className="dept-bar-inner">
          <nav className="dept-nav" aria-label="Departamentos">
            ${vistas.map((v) => {
              const Icono = ICONOS[v.id] || IconoLibro;
              return html`
                <button
                  key=${v.id}
                  type="button"
                  className=${`dept-tab ${vistaActiva === v.id ? 'activo' : ''}`}
                  onClick=${() => alCambiarVista(v.id)}
                >
                  <${Icono} size=${16} />
                  <span>${v.etiqueta}</span>
                </button>
              `;
            })}
          </nav>
          <span className="dept-context">${actual?.grupo || 'Portal'}</span>
        </div>
      </div>

      <main className="portal-main">
        ${children}
      </main>
    </div>
  `;
}
