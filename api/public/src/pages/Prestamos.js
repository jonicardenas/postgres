import { useState, useEffect, useCallback } from 'react';
import { html } from '../components/html.js';
import { Alerta, BadgeEstado, BandaModulo, EstadoVacio } from '../components/UI.js';
import { Drawer } from '../components/Modal.js';

export function Prestamos({ api }) {
  const [prestamos, setPrestamos] = useState([]);
  const [lectores, setLectores] = useState([]);
  const [libros, setLibros] = useState([]);
  const [soloAbiertos, setSoloAbiertos] = useState(false);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [ok, setOk] = useState('');

  const [idUsuario, setIdUsuario] = useState('');
  const [idLibro, setIdLibro] = useState('');
  const [fechaVencimiento, setFechaVencimiento] = useState('');
  const [errorNuevo, setErrorNuevo] = useState('');
  const [registrando, setRegistrando] = useState(false);

  const [devolucionPrestamo, setDevolucionPrestamo] = useState(null);
  const [idEjemplar, setIdEjemplar] = useState('');
  const [estadoDevolucion, setEstadoDevolucion] = useState('');
  const [errorDev, setErrorDev] = useState('');
  const [devolviendo, setDevolviendo] = useState(false);

  const cargarTodo = useCallback(async (abiertos) => {
    setCargando(true);
    setError('');
    try {
      const [listaPrestamos, listaLectores, listaLibros] = await Promise.all([
        api(abiertos ? '/prestamos?abiertos=true' : '/prestamos'),
        api('/lectores'),
        api('/libros'),
      ]);
      setPrestamos(listaPrestamos);
      setLectores(listaLectores);
      setLibros(listaLibros);
    } catch (err) {
      setError(err.message);
    } finally {
      setCargando(false);
    }
  }, [api]);

  useEffect(() => {
    cargarTodo(soloAbiertos);
  }, [cargarTodo, soloAbiertos]);

  async function registrarPrestamo(e) {
    e.preventDefault();
    setErrorNuevo('');
    setOk('');
    setRegistrando(true);
    try {
      const nuevo = await api('/prestamos', {
        method: 'POST',
        body: {
          id_usuario: Number(idUsuario),
          id_libro: Number(idLibro),
          fecha_vencimiento: fechaVencimiento || null,
        },
      });
      setOk(`Préstamo #${nuevo.id} registrado (vencimiento: ${nuevo.fecha_vencimiento}).`);
      setFechaVencimiento('');
      await cargarTodo(soloAbiertos);
    } catch (err) {
      setErrorNuevo(err.message);
    } finally {
      setRegistrando(false);
    }
  }

  function abrirDevolucion(prestamo) {
    setErrorDev('');
    setDevolucionPrestamo(prestamo);
    setIdEjemplar('');
    setEstadoDevolucion('');
  }

  async function confirmarDevolucion(e) {
    e.preventDefault();
    if (!devolucionPrestamo) return;
    setErrorDev('');
    setDevolviendo(true);
    try {
      const body = {};
      if (idEjemplar !== '') body.id_ejemplar = Number(idEjemplar);
      if (estadoDevolucion) body.estado_devolucion = estadoDevolucion;

      const actualizado = await api(`/prestamos/${devolucionPrestamo.id}/devolucion`, {
        method: 'POST',
        body,
      });
      setOk(`Préstamo #${actualizado.id} devuelto (${actualizado.estado_devolucion}).`);
      setDevolucionPrestamo(null);
      await cargarTodo(soloAbiertos);
    } catch (err) {
      setErrorDev(err.message);
    } finally {
      setDevolviendo(false);
    }
  }

  const activos = prestamos.filter((p) => p.estado_prestamo === 'activo').length;
  const vencidos = prestamos.filter((p) => p.estado_prestamo === 'vencido').length;
  const devueltos = prestamos.filter((p) => p.estado_prestamo === 'devuelto').length;

  return html`
    <div>
      <${BandaModulo}
        titulo="Mostrador de circulación"
        resumen=${[
          { valor: prestamos.length, etiqueta: soloAbiertos ? 'abiertos' : 'registrados' },
          { valor: activos, etiqueta: 'activos', tono: 'ok' },
          { valor: vencidos, etiqueta: 'vencidos', tono: vencidos > 0 ? 'danger' : '' },
          { valor: devueltos, etiqueta: 'devueltos' },
        ]}
      />

      <${Alerta} error=${error} ok=${ok} alCerrar=${() => { setError(''); setOk(''); }} />

      <div className="counter-grid">
        <section className="sheet inspector-sticky" aria-label="Registrar nuevo préstamo">
          <div className="sheet-header">
            <h3>Nuevo préstamo</h3>
          </div>
          <div className="sheet-body">
            <${Alerta} error=${errorNuevo} alCerrar=${() => setErrorNuevo('')} />
            <form onSubmit=${registrarPrestamo} className="form-stack">
              <div className="field">
                <label>Lector</label>
                <select value=${idUsuario} onChange=${(e) => setIdUsuario(e.target.value)} required>
                  <option value="">Selecciona un lector...</option>
                  ${lectores.map((l) => html`
                    <option key=${l.id} value=${l.id}>
                      ${l.documento} — ${l.nombres} ${l.apellidos}
                      ${l.estado !== 'activo' ? ` (${l.estado})` : ''}
                      ${l.en_mora ? ' [en mora]' : ''}
                    </option>
                  `)}
                </select>
              </div>

              <div className="field">
                <label>Libro</label>
                <select value=${idLibro} onChange=${(e) => setIdLibro(e.target.value)} required>
                  <option value="">Selecciona un libro...</option>
                  ${libros.map((b) => html`
                    <option key=${b.id} value=${b.id}>
                      ${b.titulo} (disp: ${b.ejemplares_disponibles})
                    </option>
                  `)}
                </select>
              </div>

              <div className="field">
                <label>Fecha de vencimiento</label>
                <input
                  type="date"
                  value=${fechaVencimiento}
                  onChange=${(e) => setFechaVencimiento(e.target.value)}
                />
                <small>Opcional: por defecto 14 días.</small>
              </div>

              <button type="submit" className="primary" style=${{ width: '100%' }} disabled=${registrando}>
                ${registrando ? 'Registrando...' : 'Registrar préstamo'}
              </button>
            </form>
          </div>
        </section>

        <section className="sheet" aria-label="Libro de circulación">
          <div className="sheet-header">
            <h3>Libro de circulación</h3>
            <div className="segmented" role="group" aria-label="Filtrar préstamos">
              <button
                type="button"
                className=${`seg-btn ${!soloAbiertos ? 'activo' : ''}`}
                onClick=${() => setSoloAbiertos(false)}
              >
                Todos
              </button>
              <button
                type="button"
                className=${`seg-btn ${soloAbiertos ? 'activo' : ''}`}
                onClick=${() => setSoloAbiertos(true)}
              >
                Solo abiertos
              </button>
            </div>
          </div>

          ${cargando
            ? html`<div className="sheet-body"><${EstadoVacio} texto="Cargando préstamos..." /></div>`
            : prestamos.length === 0
              ? html`<div className="sheet-body"><${EstadoVacio} texto="No hay préstamos para mostrar." /></div>`
              : html`
                <div className="table-wrap">
                  <table>
                    <thead>
                      <tr>
                        <th className="num">ID</th>
                        <th>Documento</th>
                        <th>Libro</th>
                        <th>Préstamo</th>
                        <th>Vencimiento</th>
                        <th>Estado</th>
                        <th>Devolución</th>
                        <th>Acción</th>
                      </tr>
                    </thead>
                    <tbody>
                      ${prestamos.map((p) => html`
                        <tr key=${p.id}>
                          <td className="num">${p.id}</td>
                          <td className="mono">${p.documento}</td>
                          <td className="cell-strong">${p.titulo}</td>
                          <td className="mono">${p.fecha_prestamo}</td>
                          <td className="mono">${p.fecha_vencimiento}</td>
                          <td><${BadgeEstado} valor=${p.estado_prestamo} /></td>
                          <td className="nowrap">
                            ${p.fecha_devolucion
                              ? html`
                                <span className="mono">${p.fecha_devolucion}</span>
                                ${' '}
                                <${BadgeEstado} valor=${p.estado_devolucion} />
                              `
                              : html`<span className="muted">—</span>`}
                          </td>
                          <td>
                            ${!p.fecha_devolucion
                              ? html`
                                <button type="button" className="small" onClick=${() => abrirDevolucion(p)}>
                                  Devolver
                                </button>
                              `
                              : html`<span className="muted">—</span>`}
                          </td>
                        </tr>
                      `)}
                    </tbody>
                  </table>
                </div>
              `}
        </section>
      </div>

      ${devolucionPrestamo && html`
        <${Drawer}
          titulo=${`Registrar devolución #${devolucionPrestamo.id}`}
          alCerrar=${() => setDevolucionPrestamo(null)}
          footer=${html`
            <button type="button" onClick=${() => setDevolucionPrestamo(null)} disabled=${devolviendo}>
              Cancelar
            </button>
            <button type="submit" form="form-devolucion" className="primary" disabled=${devolviendo}>
              ${devolviendo ? 'Registrando...' : 'Confirmar devolución'}
            </button>
          `}
        >
          <${Alerta} error=${errorDev} alCerrar=${() => setErrorDev('')} />
          <dl className="detail-list" style=${{ marginBottom: '1.15rem' }}>
            <div className="detail-row">
              <dt>Libro</dt>
              <dd className="cell-strong">${devolucionPrestamo.titulo}</dd>
            </div>
            <div className="detail-row">
              <dt>Documento del lector</dt>
              <dd className="mono">${devolucionPrestamo.documento}</dd>
            </div>
            <div className="detail-row">
              <dt>Fecha de vencimiento</dt>
              <dd className="mono">${devolucionPrestamo.fecha_vencimiento}</dd>
            </div>
          </dl>

          <form id="form-devolucion" onSubmit=${confirmarDevolucion} className="form-stack">
            <div className="field">
              <label>ID de ejemplar</label>
              <input
                type="number"
                value=${idEjemplar}
                onChange=${(e) => setIdEjemplar(e.target.value)}
                placeholder="Opcional (selección automática)"
              />
            </div>
            <div className="field">
              <label>Estado de devolución</label>
              <select value=${estadoDevolucion} onChange=${(e) => setEstadoDevolucion(e.target.value)}>
                <option value="">Automático (a_tiempo / tardia)</option>
                <option value="a_tiempo">a_tiempo</option>
                <option value="tardia">tardia</option>
                <option value="danado">danado</option>
              </select>
            </div>
          </form>
        <//>
      `}
    </div>
  `;
}
