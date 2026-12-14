import { html } from './html.js';

export function Alerta({ error, ok, alCerrar }) {
  if (!error && !ok) return null;
  return html`
    <div className=${`alert ${error ? 'alert-error' : 'alert-ok'}`} role="alert">
      <span>${error || ok}</span>
      ${alCerrar && html`
        <button type="button" className="alert-close" onClick=${alCerrar} aria-label="Cerrar mensaje">
          ×
        </button>
      `}
    </div>
  `;
}

export function BadgeEstado({ valor }) {
  if (!valor) return html`<span className="muted">—</span>`;
  const mapa = {
    activo: 'badge-ok',
    devuelto: 'badge-ok',
    a_tiempo: 'badge-ok',
    vencido: 'badge-danger',
    suspendido: 'badge-danger',
    danado: 'badge-danger',
    tardia: 'badge-warn',
    inactivo: 'badge',
  };
  return html`<span className=${`badge ${mapa[valor] || ''}`}>${valor}</span>`;
}

export function BandaModulo({ titulo, resumen = [], acciones = null }) {
  return html`
    <div className="page-band">
      <div>
        <h2 className="page-band-title">${titulo}</h2>
        ${resumen.length > 0 && html`
          <div className="page-band-meta">
            ${resumen.map((r) => html`
              <span key=${r.etiqueta} className=${`meta-pill ${r.tono || ''}`}>
                <strong>${r.valor}</strong> ${r.etiqueta}
              </span>
            `)}
          </div>
        `}
      </div>
      ${acciones && html`<div className="actions-row">${acciones}</div>`}
    </div>
  `;
}

export function EstadoVacio({ texto }) {
  return html`<div className="empty-state">${texto}</div>`;
}
