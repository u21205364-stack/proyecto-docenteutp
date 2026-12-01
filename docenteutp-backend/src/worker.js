import { httpServerHandler } from 'cloudflare:node';
import { createApp } from './app.js';
import { setD1Database } from './db/pool.js';

let handler = null;

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);

    // Servir frontend SPA (Cloudflare Static Assets) para cualquier ruta fuera de /api
    if (!url.pathname.startsWith('/api')) {
      return env.ASSETS.fetch(request);
    }

    // Configurar flags e infraestructura para el Worker
    process.env.IS_CLOUDFLARE_WORKER = 'true';
    process.env.DB_DRIVER = env.DB_DRIVER || 'd1';
    if (env.CORS_ORIGINS) process.env.CORS_ORIGINS = env.CORS_ORIGINS;
    if (env.GITHUB_ML_TOKEN) process.env.GITHUB_ML_TOKEN = env.GITHUB_ML_TOKEN;
    if (env.GITHUB_REPO) process.env.GITHUB_REPO = env.GITHUB_REPO;
    if (env.GITHUB_ML_REF) process.env.GITHUB_ML_REF = env.GITHUB_ML_REF;

    if (env.DB) {
      setD1Database(env.DB);
    }

    if (!handler) {
      const app = createApp();
      handler = httpServerHandler(app);
    }

    return handler.fetch(request, env, ctx);
  },
};
