import { useState, useEffect, useCallback } from 'react';
import { html } from '../components/html.js';
import { Alerta, BandaModulo, EstadoVacio } from '../components/UI.js';
import { Drawer, DrawerConfirmar } from '../components/Modal.js';
import { IconoBuscar } from '../components/Iconos.js';

const FORM_VACIO = {
  isbn: '',
  titulo: '',
  autor: '',
  editorial: '',
  anio_publicacion: '',
  categoria: '',
  ejemplares: '',
};

function claseCategoria(cat) {
  const c = (cat || '').toLowerCase();
  if (c.includes('novela')) return 'cat-novela';
  if (c.includes('cuento') || c.includes('poes')) return 'cat-cuento';
  if (c.includes('infantil') || c.includes('fábula')) return 'cat-infantil';
  return 'cat-ciencia';
}

export function Libros({ api, esBibliotecario }) {
  const [libros, setLibros] = useState([]);
  const [busqueda, setBusqueda] = useState('');
  const [modoVista, setModoVista] = useState('estanteria'); // 'estanteria' | 'tabla'
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [ok, setOk] = useState('');

  const [detalle, setDetalle] = useState(null);
  const [modoForm, setModoForm] = useState(null);
  const [form, setForm] = useState(FORM_VACIO);
  const [errorForm, setErrorForm] = useState('');
  const [guardando, setGuardando] = useState(false);

  const [bajaLibro, setBajaLibro] = useState(null);
  const [errorBaja, setErrorBaja] = useState('');
  const [procesandoBaja, setProcesandoBaja] = useState(false);

  const cargar = useCallback(async (q = '') => {
    setCargando(true);
    setError('');
    try {
      const ruta = q.trim() ? `/libros?q=${encodeURIComponent(q.trim())}` : '/libros';
      const datos = await api(ruta);
      setLibros(datos);
    } catch (err) {
      setError(err.message);
    } finally {
      setCargando(false);
    }
  }, [api]);

  useEffect(() => {
    cargar('');
  }, [cargar]);

  function buscar(e) {
    e.preventDefault();
    setOk('');
    cargar(busqueda);
  }

  function limpiarBusqueda() {
    setBusqueda('');
    setOk('');
    cargar('');
  }

  async function verDetalle(isbn) {
    setError('');
    try {
      const libro = await api(`/libros/${encodeURIComponent(isbn)}`);
      setDetalle(libro);
    } catch (err) {
      setError(err.message);
    }
  }

  function abrirCrear() {
    setErrorForm('');
    setForm(FORM_VACIO);
    setModoForm('crear');
  }

  function abrirEditar(libro) {
    setErrorForm('');
    setForm({
      isbn: libro.isbn,
      titulo: libro.titulo || '',
      autor: libro.autor || '',
      editorial: libro.editorial || '',
      anio_publicacion: libro.anio_publicacion ?? '',
      categoria: libro.categoria || '',
      ejemplares: '',
    });
    setModoForm('editar');
  }

  async function guardarLibro(e) {
    e.preventDefault();
    setErrorForm('');
    setGuardando(true);
    try {
      const base = {
        titulo: form.titulo.trim(),
        autor: form.autor.trim(),
        editorial: form.editorial.trim() || null,
        anio_publicacion: form.anio_publicacion === '' ? null : Number(form.anio_publicacion),
        categoria: form.categoria.trim() || null,
      };

      if (modoForm === 'crear') {
        const body = { isbn: form.isbn.trim(), ...base };
        if (form.ejemplares !== '') {
          body.ejemplares = Number(form.ejemplares);
        }
        await api('/libros', { method: 'POST', body });
        setOk(`Libro ${body.isbn} registrado en el catálogo.`);
      } else {
        await api(`/libros/${encodeURIComponent(form.isbn)}`, {
          method: 'PUT',
          body: base,
        });
        setOk(`Libro ${form.isbn} actualizado.`);
      }

      setModoForm(null);
      setForm(FORM_VACIO);
      await cargar(busqueda);
    } catch (err) {
      setErrorForm(err.message);
    } finally {
      setGuardando(false);
    }
  }

  async function confirmarBaja() {
    if (!bajaLibro) return;
    setErrorBaja('');
    setProcesandoBaja(true);
    try {
      await api(`/libros/${encodeURIComponent(bajaLibro.isbn)}`, { method: 'DELETE' });
      setOk(`Libro ${bajaLibro.isbn} dado de baja.`);
      setBajaLibro(null);
      await cargar(busqueda);
    } catch (err) {
      setErrorBaja(err.message);
    } finally {
      setProcesandoBaja(false);
    }
  }

  const conStock = libros.filter((l) => l.ejemplares_disponibles > 0).length;
  const totalEjemplares = libros.reduce((acc, l) => acc + (Number(l.ejemplares_disponibles) || 0), 0);

  return html`
    <div>
      <${BandaModulo}
        titulo=${esBibliotecario ? 'Catálogo bibliográfico' : 'Catálogo de libros'}
        resumen=${[
          { valor: libros.length, etiqueta: 'títulos' },
          { valor: conStock, etiqueta: 'disponibles', tono: 'ok' },
          { valor: totalEjemplares, etiqueta: 'ejemplares en estante', tono: 'prussian' },
        ]}
        acciones=${esBibliotecario && html`
          <button type="button" className="primary" onClick=${abrirCrear}>
            + Nuevo libro
          </button>
        `}
      />

      <${Alerta} error=${error} ok=${ok} alCerrar=${() => { setError(''); setOk(''); }} />

      <div className="catalog-hero">
        <form className="catalog-search-form" onSubmit=${buscar}>
          <div className="search-box">
            <${IconoBuscar} />
            <input
              type="text"
              value=${busqueda}
              onChange=${(e) => setBusqueda(e.target.value)}
              placeholder="Buscar por título, autor o ISBN..."
            />
          </div>
          <button type="submit">Buscar</button>
          ${busqueda && html`
            <button type="button" onClick=${limpiarBusqueda}>Limpiar</button>
          `}
        </form>

        <div className="segmented" role="group" aria-label="Formato de vista">
          <button
            type="button"
            className=${`seg-btn ${modoVista === 'estanteria' ? 'activo' : ''}`}
            onClick=${() => setModoVista('estanteria')}
          >
            Estantería
          </button>
          <button
            type="button"
            className=${`seg-btn ${modoVista === 'tabla' ? 'activo' : ''}`}
            onClick=${() => setModoVista('tabla')}
          >
            Tabla
          </button>
        </div>
      </div>

      ${cargando
        ? html`<${EstadoVacio} texto="Cargando catálogo..." />`
        : libros.length === 0
          ? html`<${EstadoVacio} texto="No se encontraron libros para el criterio buscado." />`
          : modoVista === 'estanteria'
            ? html`
              <div className="shelf-grid">
                ${libros.map((libro) => html`
                  <article key=${libro.id} className=${`book-card ${claseCategoria(libro.categoria)}`}>
                    <div>
                      <div className="book-card-top">
                        <span className="book-card-cat">${libro.categoria || 'Sin categoría'}</span>
                        <span className=${`badge ${libro.ejemplares_disponibles > 0 ? 'badge-ok' : 'badge-warn'}`}>
                          ${libro.ejemplares_disponibles} disp.
                        </span>
                      </div>
                      <h3 className="book-card-title">${libro.titulo}</h3>
                      <p className="book-card-author">${libro.autor}</p>
                    </div>

                    <div>
                      <div className="book-card-meta">
                        <span className="mono">${libro.isbn}</span>
                        <span>${libro.anio_publicacion ?? 's. f.'}</span>
                        ${libro.editorial && html`<span>${libro.editorial}</span>`}
                      </div>

                      <div className="book-card-footer">
                        <button type="button" className="small" onClick=${() => verDetalle(libro.isbn)}>
                          Ver ficha
                        </button>
                        ${esBibliotecario && html`
                          <div className="actions-row">
                            <button type="button" className="small" onClick=${() => abrirEditar(libro)}>
                              Editar
                            </button>
                            <button
                              type="button"
                              className="small danger"
                              onClick=${() => { setErrorBaja(''); setBajaLibro(libro); }}
                            >
                              Baja
                            </button>
                          </div>
                        `}
                      </div>
                    </div>
                  </article>
                `)}
              </div>
            `
            : html`
              <div className="sheet">
                <div className="table-wrap">
                  <table>
                    <thead>
                      <tr>
                        <th>ISBN</th>
                        <th>Título</th>
                        <th>Autor</th>
                        <th>Editorial</th>
                        <th className="num">Año</th>
                        <th>Categoría</th>
                        <th className="num">Disponibles</th>
                        <th>Acciones</th>
                      </tr>
                    </thead>
                    <tbody>
                      ${libros.map((libro) => html`
                        <tr key=${libro.id}>
                          <td className="mono">${libro.isbn}</td>
                          <td className="cell-strong">${libro.titulo}</td>
                          <td>${libro.autor}</td>
                          <td>${libro.editorial || html`<span className="muted">—</span>`}</td>
                          <td className="num">${libro.anio_publicacion ?? html`<span className="muted">—</span>`}</td>
                          <td>${libro.categoria || html`<span className="muted">—</span>`}</td>
                          <td className="num">
                            <span className=${`badge ${libro.ejemplares_disponibles > 0 ? 'badge-ok' : 'badge-warn'}`}>
                              ${libro.ejemplares_disponibles}
                            </span>
                          </td>
                          <td>
                            <div className="actions-row">
                              <button type="button" className="small" onClick=${() => verDetalle(libro.isbn)}>
                                Ficha
                              </button>
                              ${esBibliotecario && html`
                                <button type="button" className="small" onClick=${() => abrirEditar(libro)}>
                                  Editar
                                </button>
                                <button
                                  type="button"
                                  className="small danger"
                                  onClick=${() => { setErrorBaja(''); setBajaLibro(libro); }}
                                >
                                  Baja
                                </button>
                              `}
                            </div>
                          </td>
                        </tr>
                      `)}
                    </tbody>
                  </table>
                </div>
              </div>
            `}

      ${detalle && html`
        <${Drawer}
          titulo="Ficha bibliográfica"
          alCerrar=${() => setDetalle(null)}
          footer=${html`<button type="button" onClick=${() => setDetalle(null)}>Cerrar</button>`}
        >
          <dl className="detail-list">
            <div className="detail-row"><dt>Título</dt><dd className="cell-strong">${detalle.titulo}</dd></div>
            <div className="detail-row"><dt>Autor</dt><dd>${detalle.autor}</dd></div>
            <div className="detail-row"><dt>ISBN</dt><dd className="mono">${detalle.isbn}</dd></div>
            <div className="detail-row"><dt>ID interno</dt><dd className="mono">${detalle.id}</dd></div>
            <div className="detail-row"><dt>Editorial</dt><dd>${detalle.editorial || '—'}</dd></div>
            <div className="detail-row"><dt>Año de publicación</dt><dd className="mono">${detalle.anio_publicacion ?? '—'}</dd></div>
            <div className="detail-row"><dt>Categoría</dt><dd>${detalle.categoria || '—'}</dd></div>
            <div className="detail-row">
              <dt>Ejemplares disponibles</dt>
              <dd>
                <span className=${`badge ${detalle.ejemplares_disponibles > 0 ? 'badge-ok' : 'badge-warn'}`}>
                  ${detalle.ejemplares_disponibles} disponibles
                </span>
              </dd>
            </div>
          </dl>
        <//>
      `}

      ${esBibliotecario && modoForm && html`
        <${Drawer}
          titulo=${modoForm === 'crear' ? 'Registrar libro' : `Editar libro (${form.isbn})`}
          alCerrar=${() => setModoForm(null)}
          footer=${html`
            <button type="button" onClick=${() => setModoForm(null)} disabled=${guardando}>Cancelar</button>
            <button type="submit" form="form-libro" className="primary" disabled=${guardando}>
              ${guardando ? 'Guardando...' : 'Guardar cambios'}
            </button>
          `}
        >
          <${Alerta} error=${errorForm} alCerrar=${() => setErrorForm('')} />
          <form id="form-libro" onSubmit=${guardarLibro} className="form-stack">
            <div className="field">
              <label>ISBN</label>
              <input
                type="text"
                value=${form.isbn}
                onChange=${(e) => setForm({ ...form, isbn: e.target.value })}
                disabled=${modoForm === 'editar'}
                required
              />
            </div>
            <div className="field">
              <label>Título</label>
              <input
                type="text"
                value=${form.titulo}
                onChange=${(e) => setForm({ ...form, titulo: e.target.value })}
                required
              />
            </div>
            <div className="field">
              <label>Autor</label>
              <input
                type="text"
                value=${form.autor}
                onChange=${(e) => setForm({ ...form, autor: e.target.value })}
                required
              />
            </div>
            <div className="field">
              <label>Editorial</label>
              <input
                type="text"
                value=${form.editorial}
                onChange=${(e) => setForm({ ...form, editorial: e.target.value })}
              />
            </div>
            <div className="form-grid">
              <div className="field">
                <label>Año de publicación</label>
                <input
                  type="number"
                  value=${form.anio_publicacion}
                  onChange=${(e) => setForm({ ...form, anio_publicacion: e.target.value })}
                />
              </div>
              <div className="field">
                <label>Categoría</label>
                <input
                  type="text"
                  value=${form.categoria}
                  onChange=${(e) => setForm({ ...form, categoria: e.target.value })}
                />
              </div>
            </div>
            ${modoForm === 'crear' && html`
              <div className="field">
                <label>Ejemplares iniciales</label>
                <input
                  type="number"
                  value=${form.ejemplares}
                  onChange=${(e) => setForm({ ...form, ejemplares: e.target.value })}
                  placeholder="Opcional"
                />
              </div>
            `}
          </form>
        <//>
      `}

      ${bajaLibro && html`
        <${DrawerConfirmar}
          titulo="Dar de baja libro"
          texto=${`Se retirarán de circulación los ejemplares disponibles de "${bajaLibro.titulo}" (ISBN ${bajaLibro.isbn}), conservando el historial de préstamos.`}
          textoConfirmar="Dar de baja"
          cargando=${procesandoBaja}
          error=${errorBaja}
          alCancelar=${() => setBajaLibro(null)}
          alConfirmar=${confirmarBaja}
        />
      `}
    </div>
  `;
}
