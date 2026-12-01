/**
 * Adaptador ligero PostgreSQL -> Cloudflare D1 (SQLite) para mantener
 * compatibilidad dual con DB_DRIVER=postgres y DB_DRIVER=d1.
 */

export function translatePgSqlToSqlite(pgSql, params = []) {
  let sql = pgSql
    // Eliminar casts de PostgreSQL (::int, ::text, ::numeric, ::jsonb, etc.)
    .replace(/::(?:int|integer|smallint|bigint|text|varchar|numeric|double\s+precision|real|boolean|jsonb|json)\b/gi, '')
    // IS NOT DISTINCT FROM -> IS (igualdad null-safe en SQLite)
    .replace(/\bIS\s+NOT\s+DISTINCT\s+FROM\b/gi, 'IS')
    // ILIKE -> LIKE (case-insensitive ASCII en SQLite; usar LOWER si hace falta)
    .replace(/\bILIKE\b/gi, 'LIKE');

  // Reemplazar placeholders $1, $2... por ? expandiendo params en orden de aparición
  const expandedParams = [];
  sql = sql.replace(/\$(\d+)\b/g, (_match, numStr) => {
    const idx = Number(numStr) - 1;
    let val = idx >= 0 && idx < params.length ? params[idx] : null;
    if (typeof val === 'boolean') {
      val = val ? 1 : 0;
    } else if (val === undefined) {
      val = null;
    }
    expandedParams.push(val);
    return '?';
  });

  return { sql, params: expandedParams };
}

export function createD1Pool(d1Db) {
  return {
    async query(text, params = []) {
      const { sql, params: bound } = translatePgSqlToSqlite(text, params);
      const stmt = d1Db.prepare(sql);
      const prepared = bound.length > 0 ? stmt.bind(...bound) : stmt;
      const result = await prepared.all();
      return {
        rows: result?.results || [],
        rowCount: result?.results?.length ?? result?.meta?.changes ?? 0,
      };
    },
    async end() {
      // No-op en D1
    },
  };
}
