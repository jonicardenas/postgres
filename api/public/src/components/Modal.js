import { useEffect } from 'react';
import { html } from './html.js';
import { Alerta } from './UI.js';

export function Drawer({ titulo, alCerrar, ancho = '', footer = null, children }) {
  useEffect(() => {
    function alPresionar(e) {
      if (e.key === 'Escape') alCerrar();
    }
    window.addEventListener('keydown', alPresionar);
    return () => window.removeEventListener('keydown', alPresionar);
  }, [alCerrar]);

  return html`
    <div className="drawer-backdrop" onClick=${alCerrar} role="dialog" aria-modal="true">
      <aside className=${`drawer-panel ${ancho}`} onClick=${(e) => e.stopPropagation()}>
        <div className="drawer-header">
          <h3>${titulo}</h3>
          <button type="button" className="drawer-close" onClick=${alCerrar} aria-label="Cerrar panel">
            ×
          </button>
        </div>
        <div className="drawer-body">${children}</div>
        ${footer && html`<div className="drawer-footer">${footer}</div>`}
      </aside>
    </div>
  `;
}

export function DrawerConfirmar({
  titulo,
  texto,
  textoConfirmar = 'Confirmar',
  cargando,
  error,
  alCancelar,
  alConfirmar,
}) {
  const footer = html`
    <button type="button" onClick=${alCancelar} disabled=${cargando}>Cancelar</button>
    <button type="button" className="danger-solid" onClick=${alConfirmar} disabled=${cargando}>
      ${cargando ? 'Procesando...' : textoConfirmar}
    </button>
  `;

  return html`
    <${Drawer} titulo=${titulo} alCerrar=${alCancelar} footer=${footer}>
      <${Alerta} error=${error} />
      <p style=${{ marginTop: 0, lineHeight: 1.6 }}>${texto}</p>
    <//>
  `;
}
