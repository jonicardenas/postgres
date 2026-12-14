const CLAVE_SESION = 'biblioteca_sesion';

export function leerSesion() {
  try {
    const raw = sessionStorage.getItem(CLAVE_SESION);
    return raw ? JSON.parse(raw) : null;
  } catch {
    return null;
  }
}

export function guardarSesion(sesion) {
  sessionStorage.setItem(CLAVE_SESION, JSON.stringify(sesion));
}

export function limpiarSesion() {
  sessionStorage.removeItem(CLAVE_SESION);
}

export async function apiFetch(ruta, opciones = {}, token = null, alExpirar = null) {
  const headers = {};
  if (opciones.body !== undefined) {
    headers['Content-Type'] = 'application/json';
  }
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  const res = await fetch(ruta, {
    method: opciones.method || 'GET',
    headers,
    body: opciones.body !== undefined ? JSON.stringify(opciones.body) : undefined,
  });

  if (res.status === 204) {
    return null;
  }

  const datos = await res.json().catch(() => ({}));

  if (!res.ok) {
    const mensaje = datos.detalle
      ? `${datos.error || `Error ${res.status}`} (${datos.detalle})`
      : (datos.error || `Error ${res.status}`);

    if (res.status === 401 && token && alExpirar) {
      alExpirar(mensaje);
    }
    throw new Error(mensaje);
  }

  return datos;
}
