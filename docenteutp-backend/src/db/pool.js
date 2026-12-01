import { createD1Pool } from './d1Adapter.js';

let activePool = null;
let activeDriver = null;

export function getDbDriver() {
  if (activeDriver) return activeDriver;
  return (process.env.DB_DRIVER || 'postgres').toLowerCase();
}

export async function getPool() {
  if (!activePool) {
    const driver = getDbDriver();
    if (driver === 'd1') {
      throw new Error('D1 binding no inicializado. Asegúrate de invocar setD1Database(env.DB) en el Worker.');
    }
    const connectionString = process.env.DATABASE_URL;
    if (!connectionString) {
      throw new Error('DATABASE_URL no está configurada. Define DATABASE_URL en tu archivo .env.');
    }
    const { default: pg } = await import('pg');
    const { Pool } = pg;
    activePool = new Pool({
      connectionString,
      ssl: process.env.PG_SSL === 'true' ? { rejectUnauthorized: false } : false,
    });
    activeDriver = 'postgres';
  }
  return activePool;
}

export function setPool(customPool, driver = 'postgres') {
  activePool = customPool;
  activeDriver = driver;
}

export function setD1Database(d1Binding) {
  activePool = createD1Pool(d1Binding);
  activeDriver = 'd1';
}

export async function query(text, params = []) {
  const pool = await getPool();
  return pool.query(text, params);
}

export async function closePool() {
  if (activePool && typeof activePool.end === 'function') {
    await activePool.end();
  }
  activePool = null;
  activeDriver = null;
}
