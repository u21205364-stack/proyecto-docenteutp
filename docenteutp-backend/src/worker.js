import { query, setD1Database } from './db/pool.js';
import { ApiError } from './utils/errors.js';
import * as authService from './services/authService.js';
import * as docenteService from './services/docenteService.js';
import * as cursoService from './services/cursoService.js';
import * as resenaService from './services/resenaService.js';
import * as guardadoService from './services/guardadoService.js';
import * as reporteService from './services/reporteService.js';
import * as estadisticasService from './services/estadisticasService.js';

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    },
  });
}

async function readBody(request) {
  try {
    const text = await request.text();
    return text ? JSON.parse(text) : {};
  } catch {
    throw new ApiError(400, 'JSON inválido en el cuerpo de la solicitud');
  }
}

async function routeApi(request, url) {
  const method = request.method.toUpperCase();
  const path = url.pathname.replace(/\/+$/, '') || '/';
  const q = Object.fromEntries(url.searchParams.entries());

  if (method === 'OPTIONS') {
    return json({}, 204);
  }

  // Health
  if (method === 'GET' && path === '/api/health') {
    await query('SELECT 1');
    return json({ ok: true, service: 'docenteutp-backend', database: 'cloudflare-d1' });
  }

  // Auth
  if (method === 'POST' && path === '/api/auth/registro') {
    return json(await authService.registrar(await readBody(request)), 201);
  }
  if (method === 'POST' && path === '/api/auth/login') {
    return json(await authService.login(await readBody(request)));
  }

  // Docentes
  if (method === 'GET' && path === '/api/docentes') {
    return json(await docenteService.buscar(q));
  }
  let m = path.match(/^\/api\/docentes\/([^/]+)$/);
  if (method === 'GET' && m) {
    return json(await docenteService.obtenerDetalle(m[1]));
  }

  // Cursos
  if (method === 'GET' && path === '/api/cursos') {
    return json(await cursoService.listar(q.q));
  }
  m = path.match(/^\/api\/cursos\/([^/]+)\/docentes$/);
  if (method === 'GET' && m) {
    return json(await cursoService.docentesDelCurso(m[1]));
  }

  // Reseñas
  if (method === 'POST' && path === '/api/resenas') {
    return json(await resenaService.publicar(await readBody(request)), 201);
  }
  m = path.match(/^\/api\/resenas\/docente\/([^/]+)$/);
  if (method === 'GET' && m) {
    return json(await resenaService.listarPorDocente(m[1]));
  }
  m = path.match(/^\/api\/resenas\/usuario\/([^/]+)$/);
  if (method === 'GET' && m) {
    return json(await resenaService.listarPorUsuario(m[1]));
  }
  m = path.match(/^\/api\/resenas\/([^/]+)\/voto$/);
  if (method === 'POST' && m) {
    const body = await readBody(request);
    return json(await resenaService.votarUtil(m[1], body.usuarioId, body.esUtil ?? true));
  }
  m = path.match(/^\/api\/resenas\/([^/]+)$/);
  if (method === 'DELETE' && m) {
    await resenaService.eliminar(m[1], q.usuarioId);
    return json({ mensaje: 'Reseña eliminada' });
  }

  // Guardados
  m = path.match(/^\/api\/guardados\/usuario\/([^/]+)$/);
  if (method === 'GET' && m) {
    return json(await guardadoService.listar(m[1]));
  }
  m = path.match(/^\/api\/guardados\/usuario\/([^/]+)\/docente\/([^/]+)$/);
  if (method === 'POST' && m) {
    await guardadoService.guardar(m[1], m[2]);
    return json({ mensaje: 'Docente guardado' });
  }
  if (method === 'DELETE' && m) {
    await guardadoService.quitar(m[1], m[2]);
    return json({ mensaje: 'Docente quitado de guardados' });
  }

  // Estadísticas
  if (method === 'GET' && path === '/api/estadisticas') {
    return json(await estadisticasService.obtenerEstadisticasCompletas());
  }

  // Admin
  if (method === 'GET' && path === '/api/admin/resenas/pendientes') {
    return json(await resenaService.listarPendientes());
  }
  m = path.match(/^\/api\/admin\/resenas\/([^/]+)\/aprobar$/);
  if (method === 'PUT' && m) {
    const body = await readBody(request);
    await resenaService.cambiarEstado(m[1], true, { adminId: body.adminId });
    return json({ mensaje: 'Reseña aprobada' });
  }
  m = path.match(/^\/api\/admin\/resenas\/([^/]+)\/rechazar$/);
  if (method === 'PUT' && m) {
    const body = await readBody(request);
    await resenaService.cambiarEstado(m[1], false, { adminId: body.adminId, motivo: body.motivo });
    return json({ mensaje: 'Reseña rechazada' });
  }
  if (method === 'GET' && path === '/api/admin/reportes/docentes') {
    return json(await reporteService.reportePorDocente());
  }
  if (method === 'GET' && path === '/api/admin/docentes') {
    return json(await docenteService.buscar({}));
  }
  if (method === 'POST' && path === '/api/admin/docentes') {
    return json(await docenteService.crearDocente(await readBody(request)), 201);
  }
  if (method === 'GET' && path === '/api/admin/usuarios') {
    return json(await authService.listarUsuariosAdmin());
  }
  if (method === 'GET' && path === '/api/admin/moderacion/historial') {
    return json(await estadisticasService.obtenerHistorialModeracion(q.limit));
  }
  if (method === 'POST' && path === '/api/admin/ml/recalcular') {
    const body = await readBody(request);
    const result = await estadisticasService.recalcularClustering(body.adminId);
    return json({ mensaje: 'Modelos K-Means, Mean Shift y DBSCAN actualizados', resumen: result });
  }

  return json({ mensaje: 'Ruta no encontrada' }, 404);
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (!url.pathname.startsWith('/api')) {
      return env.ASSETS.fetch(request);
    }

    process.env.IS_CLOUDFLARE_WORKER = 'true';
    process.env.DB_DRIVER = env.DB_DRIVER || 'd1';
    if (env.GITHUB_ML_TOKEN) process.env.GITHUB_ML_TOKEN = env.GITHUB_ML_TOKEN;
    if (env.GITHUB_REPO) process.env.GITHUB_REPO = env.GITHUB_REPO;
    if (env.GITHUB_ML_REF) process.env.GITHUB_ML_REF = env.GITHUB_ML_REF;

    if (env.DB) {
      setD1Database(env.DB);
    }

    try {
      return await routeApi(request, url);
    } catch (err) {
      if (err instanceof ApiError || (err && typeof err.status === 'number')) {
        return json({ mensaje: err.message }, err.status);
      }
      if (err?.message?.includes('UNIQUE constraint failed')) {
        return json({ mensaje: 'Registro duplicado' }, 409);
      }
      console.error('[DocenteUTP Worker Error]', err);
      return json({ mensaje: 'Error interno del servidor' }, 500);
    }
  },
};
