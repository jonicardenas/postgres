import { useState, useEffect, useCallback, useRef } from 'react';
import { html } from '../components/html.js';
import { Alerta, BadgeEstado, BandaModulo, EstadoVacio } from '../components/UI.js';
import { Drawer, DrawerConfirmar } from '../components/Modal.js';
import { IconoBuscar } from '../components/Iconos.js';

const FORM_VACIO = {
  documento: '',
  nombres: '',
  apellidos: '',
  correo: '',
  telefono: '',
  contrasena: '',
};

export function Lectores({ api }) {
  const [lectores, setLectores] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [ok, setOk] = useState('');

  const [filtroTexto, setFiltroTexto] = useState('');
  const [soloMora, setSoloMora] = useState(false);

  const [seleccionado, setSeleccionado] = useState(null);
  const [historial, setHistorial] = useState([]);
  const [filtroHistorial, setFiltroHistorial] = useState('todos'); // 'todos' | 'abiertos'
  const [cargandoHistorial, setCargandoHistorial] = useState(false);
  const [errorHistorial, setErrorHistorial] = useState('');

  const scrollHistorialRef = useRef(null);
  const inspectorRef = useRef(null);

  const [modoForm, setModoForm] = useState(null);
  const [form, setForm] = useState(FORM_VACIO);
  const [errorForm, setErrorForm] = useState('');
  const [guardando, setGuardando] = useState(false);

  const [bajaLector, setBajaLector] = useState(null);
  const [errorBaja, setErrorBaja] = useState('');
  const [procesandoBaja, setProcesandoBaja] = useState(false);

  const cargarHistorial = useCallback(async (lector, desplazarEnMovil = false) => {
    setSeleccionado(lector);
    setFiltroHistorial('todos');
    setErrorHistorial('');
    setCargandoHistorial(true);
    if (scrollHistorialRef.current) {
      scrollHistorialRef.current.scrollTop = 0;
    }
    if (desplazarEnMovil && window.innerWidth <= 1024 && inspectorRef.current) {
      inspectorRef.current.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }
    try {
      const datos = await api(`/lectores/${encodeURIComponent(lector.documento)}/prestamos`);
      setHistorial(datos);
    } catch (err) {
      setErrorHistorial(err.message);
      setHistorial([]);
    } finally {
      setCargandoHistorial(false);
    }
  }, [api]);

  const cargar = useCallback(async (docMantener = null) => {
    setCargando(true);
    setError('');
    try {
      const datos = await api('/lectores');
      setLectores(datos);
      if (datos.length > 0) {
        const objetivo = docMantener
          ? datos.find((l) => l.documento === docMantener) || datos[0]
          : datos[0];
        cargarHistorial(objetivo, false);
      } else {
        setSeleccionado(null);
        setHistorial([]);
      }
    } catch (err) {
      setError(err.message);
    } finally {
      setCargando(false);
    }
  }, [api, cargarHistorial]);

  useEffect(() => {
    cargar();
  }, [cargar]);

  function abrirCrear() {
    setErrorForm('');
    setForm(FORM_VACIO);
    setModoForm('crear');
  }

  function abrirEditar(lector) {
    setErrorForm('');
    setForm({
      documento: lector.documento,
      nombres: lector.nombres || '',
      apellidos: lector.apellidos || '',
      correo: lector.correo || '',
      telefono: lector.telefono || '',
      contrasena: '',
    });
    setModoForm('editar');
  }

  async function guardarLector(e) {
    e.preventDefault();
    setErrorForm('');
    setGuardando(true);
    try {
      const doc = form.documento.trim();
      if (modoForm === 'crear') {
        const body = {
          documento: doc,
          nombres: form.nombres.trim(),
          apellidos: form.apellidos.trim(),
          correo: form.correo.trim(),
          telefono: form.telefono.trim() || null,
        };
        if (form.contrasena) {
          body.contrasena = form.contrasena;
        }
        await api('/lectores', { method: 'POST', body });
        setOk(`Lector ${doc} registrado.`);
      } else {
        await api(`/lectores/${encodeURIComponent(doc)}`, {
          method: 'PUT',
          body: {
            nombres: form.nombres.trim(),
            apellidos: form.apellidos.trim(),
            correo: form.correo.trim(),
            telefono: form.telefono.trim() || null,
          },
        });
        setOk(`Lector ${doc} actualizado.`);
      }

      setModoForm(null);
      setForm(FORM_VACIO);
      await cargar(doc);
    } catch (err) {
      setErrorForm(err.message);
    } finally {
      setGuardando(false);
    }
  }

  async function confirmarBaja() {
    if (!bajaLector) return;
    setErrorBaja('');
    setProcesandoBaja(true);
    try {
      const doc = bajaLector.documento;
      await api(`/lectores/${encodeURIComponent(doc)}`, { method: 'DELETE' });
      setOk(`Lector ${doc} dado de baja.`);
      setBajaLector(null);
      await cargar(doc);
    } catch (err) {
      setErrorBaja(err.message);
    } finally {
      setProcesandoBaja(false);
    }
  }

  const activos = lectores.filter((l) => l.estado === 'activo').length;
  const enMora = lectores.filter((l) => l.en_mora).length;

  const termino = filtroTexto.trim().toLowerCase();
  const lectoresFiltrados = lectores.filter((l) => {
    if (soloMora && !l.en_mora) return false;
    if (!termino) return true;
    const texto = `${l.documento} ${l.nombres} ${l.apellidos} ${l.correo}`.toLowerCase();
    return texto.includes(termino);
  });

  const prestamosAbiertosCount = historial.filter((p) => !p.fecha_devolucion).length;
  const historialVisible = filtroHistorial === 'abiertos'
    ? historial.filter((p) => !p.fecha_devolucion)
    : historial;

  return html`
    <div>
      <${BandaModulo}
        titulo="Directorio de lectores"
        resumen=${[
          { valor: lectores.length, etiqueta: 'lectores' },
          { valor: activos, etiqueta: 'activos', tono: 'ok' },
          { valor: enMora, etiqueta: 'en mora', tono: enMora > 0 ? 'danger' : '' },
        ]}
        acciones=${html`
          <button type="button" className="primary" onClick=${abrirCrear}>
            + Nuevo lector
          </button>
        `}
      />

      <${Alerta} error=${error} ok=${ok} alCerrar=${() => { setError(''); setOk(''); }} />

      <div className="master-detail">
        <div className="sheet">
          <div className="sheet-header">
            <h3>Padrón de lectores</h3>
            <span className="meta-pill">${lectoresFiltrados.length} mostrados</span>
          </div>

          <div className="filter-bar">
            <div className="search-box" style=${{ maxWidth: '340px' }}>
              <${IconoBuscar} />
              <input
                type="text"
                value=${filtroTexto}
                onChange=${(e) => setFiltroTexto(e.target.value)}
                placeholder="Buscar nombre, documento o correo..."
              />
            </div>

            <div className="segmented" role="group" aria-label="Filtrar lectores">
              <button
                type="button"
                className=${`seg-btn ${!soloMora ? 'activo' : ''}`}
                onClick=${() => setSoloMora(false)}
              >
                Todos
              </button>
              <button
                type="button"
                className=${`seg-btn ${soloMora ? 'activo' : ''}`}
                onClick=${() => setSoloMora(true)}
              >
                En mora (${enMora})
              </button>
            </div>
          </div>

          ${cargando
            ? html`<div className="sheet-body"><${EstadoVacio} texto="Cargando lectores..." /></div>`
            : lectoresFiltrados.length === 0
              ? html`<div className="sheet-body"><${EstadoVacio} texto="No hay lectores que coincidan con el filtro." /></div>`
              : html`
                <div className="table-wrap">
                  <table>
                    <thead>
                      <tr>
                        <th>Documento</th>
                        <th>Lector</th>
                        <th>Estado</th>
                        <th>Mora</th>
                        <th>Acciones</th>
                      </tr>
                    </thead>
                    <tbody>
                      ${lectoresFiltrados.map((l) => {
                        const activoSel = seleccionado && seleccionado.documento === l.documento;
                        return html`
                          <tr
                            key=${l.id}
                            className=${activoSel ? 'reader-row-selected' : ''}
                            style=${{ cursor: 'pointer' }}
                            onClick=${() => cargarHistorial(l, true)}
                          >
                            <td className="mono">${l.documento}</td>
                            <td>
                              <div className="cell-strong">${l.nombres} ${l.apellidos}</div>
                              <div className="muted" style=${{ fontSize: '0.78rem' }}>${l.correo}</div>
                            </td>
                            <td><${BadgeEstado} valor=${l.estado} /></td>
                            <td>
                              ${l.en_mora
                                ? html`<span className="badge badge-danger">En mora</span>`
                                : html`<span className="badge badge-ok">Al día</span>`}
                            </td>
                            <td onClick=${(e) => e.stopPropagation()}>
                              <div className="actions-row">
                                <button type="button" className="small" onClick=${() => abrirEditar(l)}>
                                  Editar
                                </button>
                                <button
                                  type="button"
                                  className="small danger"
                                  disabled=${l.estado !== 'activo'}
                                  onClick=${() => { setErrorBaja(''); setBajaLector(l); }}
                                >
                                  Baja
                                </button>
                              </div>
                            </td>
                          </tr>
                        `;
                      })}
                    </tbody>
                  </table>
                </div>
              `}
        </div>

        <aside ref=${inspectorRef} className="sheet inspector-panel" aria-label="Inspector del lector">
          <div className="sheet-header">
            <div style=${{ minWidth: 0 }}>
              <h3>${seleccionado ? `${seleccionado.nombres} ${seleccionado.apellidos}` : 'Ficha e historial'}</h3>
              ${seleccionado && html`<div className="mono muted" style=${{ fontSize: '0.75rem' }}>ID #${seleccionado.id} · Doc. ${seleccionado.documento}</div>`}
            </div>
            ${seleccionado && html`
              <button type="button" className="small" onClick=${() => abrirEditar(seleccionado)}>
                Editar
              </button>
            `}
          </div>

          ${!seleccionado
            ? html`<div className="sheet-body"><${EstadoVacio} texto="Selecciona un lector del padrón para ver su ficha y sus préstamos." /></div>`
            : html`
              <div className="inspector-profile">
                <dl className="profile-summary-grid">
                  <div className="profile-summary-item full">
                    <dt>Correo</dt>
                    <dd>${seleccionado.correo}</dd>
                  </div>
                  <div className="profile-summary-item">
                    <dt>Teléfono</dt>
                    <dd className="mono">${seleccionado.telefono || '—'}</dd>
                  </div>
                  <div className="profile-summary-item">
                    <dt>Situación</dt>
                    <dd style=${{ display: 'flex', gap: '0.35rem', flexWrap: 'wrap', marginTop: '0.18rem' }}>
                      <${BadgeEstado} valor=${seleccionado.estado} />
                      ${seleccionado.en_mora
                        ? html`<span className="badge badge-danger">En mora</span>`
                        : html`<span className="badge badge-ok">Al día</span>`}
                    </dd>
                  </div>
                </dl>
              </div>

              <div className="inspector-history-bar">
                <span style=${{ fontSize: '0.76rem', fontWeight: 700, textTransform: 'uppercase', letterSpacing: '0.07em', color: 'var(--text-secondary)' }}>
                  Préstamos (${historial.length})
                </span>
                <div className="segmented" role="group" aria-label="Filtrar historial del lector">
                  <button
                    type="button"
                    className=${`seg-btn ${filtroHistorial === 'todos' ? 'activo' : ''}`}
                    onClick=${() => setFiltroHistorial('todos')}
                  >
                    Todos
                  </button>
                  <button
                    type="button"
                    className=${`seg-btn ${filtroHistorial === 'abiertos' ? 'activo' : ''}`}
                    onClick=${() => setFiltroHistorial('abiertos')}
                  >
                    Abiertos (${prestamosAbiertosCount})
                  </button>
                </div>
              </div>

              <div ref=${scrollHistorialRef} className="inspector-history-scroll">
                <${Alerta} error=${errorHistorial} alCerrar=${() => setErrorHistorial('')} />

                ${cargandoHistorial
                  ? html`<${EstadoVacio} texto="Cargando préstamos..." />`
                  : historialVisible.length === 0
                    ? html`<${EstadoVacio} texto=${filtroHistorial === 'abiertos' ? 'Sin préstamos abiertos.' : 'Sin préstamos registrados.'} />`
                    : html`
                      <div className="mini-loan-list">
                        ${historialVisible.map((p) => html`
                          <div key=${p.id} className=${`mini-loan-card estado-${p.estado_prestamo || 'activo'}`}>
                            <div className="mini-loan-top">
                              <span className="mini-loan-title">${p.titulo}</span>
                              <${BadgeEstado} valor=${p.estado_prestamo} />
                            </div>
                            <div className="mini-loan-meta">
                              <span className="mono">#${p.id}</span>
                              <span className="mono">${p.fecha_prestamo} → ${p.fecha_vencimiento}</span>
                              ${p.fecha_devolucion && html`
                                <span className="mono">Dev: ${p.fecha_devolucion}</span>
                              `}
                              ${p.estado_devolucion && html`<${BadgeEstado} valor=${p.estado_devolucion} />`}
                            </div>
                          </div>
                        `)}
                      </div>
                    `}
              </div>
            `}
        </aside>
      </div>

      ${modoForm && html`
        <${Drawer}
          titulo=${modoForm === 'crear' ? 'Registrar lector' : `Editar lector (${form.documento})`}
          alCerrar=${() => setModoForm(null)}
          footer=${html`
            <button type="button" onClick=${() => setModoForm(null)} disabled=${guardando}>Cancelar</button>
            <button type="submit" form="form-lector" className="primary" disabled=${guardando}>
              ${guardando ? 'Guardando...' : 'Guardar'}
            </button>
          `}
        >
          <${Alerta} error=${errorForm} alCerrar=${() => setErrorForm('')} />
          <form id="form-lector" onSubmit=${guardarLector} className="form-stack">
            <div className="field">
              <label>Documento</label>
              <input
                type="text"
                value=${form.documento}
                onChange=${(e) => setForm({ ...form, documento: e.target.value })}
                disabled=${modoForm === 'editar'}
                required
              />
            </div>
            <div className="field">
              <label>Nombres</label>
              <input
                type="text"
                value=${form.nombres}
                onChange=${(e) => setForm({ ...form, nombres: e.target.value })}
                required
              />
            </div>
            <div className="field">
              <label>Apellidos</label>
              <input
                type="text"
                value=${form.apellidos}
                onChange=${(e) => setForm({ ...form, apellidos: e.target.value })}
                required
              />
            </div>
            <div className="field">
              <label>Correo</label>
              <input
                type="email"
                value=${form.correo}
                onChange=${(e) => setForm({ ...form, correo: e.target.value })}
                required
              />
            </div>
            <div className="field">
              <label>Teléfono</label>
              <input
                type="text"
                value=${form.telefono}
                onChange=${(e) => setForm({ ...form, telefono: e.target.value })}
              />
            </div>
            ${modoForm === 'crear' && html`
              <div className="field">
                <label>Contraseña inicial</label>
                <input
                  type="password"
                  value=${form.contrasena}
                  onChange=${(e) => setForm({ ...form, contrasena: e.target.value })}
                  placeholder="Opcional"
                />
                <small>Si se deja vacía, se usa el documento como clave inicial.</small>
              </div>
            `}
          </form>
        <//>
      `}

      ${bajaLector && html`
        <${DrawerConfirmar}
          titulo="Dar de baja lector"
          texto=${`¿Inactivar la cuenta del lector ${bajaLector.nombres} ${bajaLector.apellidos} (documento ${bajaLector.documento})?`}
          textoConfirmar="Dar de baja"
          cargando=${procesandoBaja}
          error=${errorBaja}
          alCancelar=${() => setBajaLector(null)}
          alConfirmar=${confirmarBaja}
        />
      `}
    </div>
  `;
}
