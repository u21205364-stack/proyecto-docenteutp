-- =============================================================================
-- DocenteUTP - Esquema Cloudflare D1 (SQLite 3) Equivalente a docenteutp_schema.sql
-- =============================================================================

PRAGMA foreign_keys = ON;

-- 1. CATÁLOGOS ACADÉMICOS E INSTITUCIONALES
CREATE TABLE IF NOT EXISTS sedes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  codigo TEXT NOT NULL UNIQUE,
  nombre TEXT NOT NULL UNIQUE,
  ciudad TEXT NOT NULL DEFAULT 'Lima',
  activo INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS facultades (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  codigo TEXT NOT NULL UNIQUE,
  nombre TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS carreras (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  facultad_id INTEGER NOT NULL REFERENCES facultades(id) ON DELETE RESTRICT,
  codigo TEXT NOT NULL UNIQUE,
  nombre TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS periodos_academicos (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  codigo TEXT NOT NULL UNIQUE,
  fecha_inicio TEXT NOT NULL,
  fecha_fin TEXT NOT NULL,
  es_actual INTEGER NOT NULL DEFAULT 0,
  CHECK (fecha_fin > fecha_inicio)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_periodo_actual_unico
  ON periodos_academicos (es_actual)
  WHERE es_actual = 1;

CREATE TABLE IF NOT EXISTS cursos (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  carrera_id INTEGER REFERENCES carreras(id) ON DELETE SET NULL,
  codigo TEXT NOT NULL UNIQUE,
  nombre TEXT NOT NULL,
  creditos INTEGER NOT NULL DEFAULT 4 CHECK (creditos BETWEEN 1 AND 10),
  ciclo_sugerido INTEGER CHECK (ciclo_sugerido BETWEEN 1 AND 12),
  tipo TEXT NOT NULL DEFAULT 'OBLIGATORIO' CHECK (tipo IN ('OBLIGATORIO', 'ELECTIVO', 'GENERAL')),
  activo INTEGER NOT NULL DEFAULT 1
);

-- 2. USUARIOS
CREATE TABLE IF NOT EXISTS usuarios (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  nombre TEXT NOT NULL,
  correo TEXT NOT NULL UNIQUE,
  password TEXT NOT NULL,
  carrera_id INTEGER REFERENCES carreras(id) ON DELETE RESTRICT,
  carrera TEXT NOT NULL,
  sede_id INTEGER REFERENCES sedes(id) ON DELETE SET NULL,
  ciclo INTEGER NOT NULL CHECK (ciclo BETWEEN 1 AND 12),
  rol TEXT NOT NULL DEFAULT 'ESTUDIANTE' CHECK (rol IN ('ESTUDIANTE', 'MODERADOR', 'ADMIN')),
  activo INTEGER NOT NULL DEFAULT 1,
  creado_en TEXT NOT NULL DEFAULT (datetime('now')),
  actualizado_en TEXT NOT NULL DEFAULT (datetime('now'))
);

-- 3. DOCENTES, OFERTA DE CURSOS Y ETIQUETAS
CREATE TABLE IF NOT EXISTS docentes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  codigo_docente TEXT UNIQUE,
  nombre TEXT NOT NULL UNIQUE,
  facultad_id INTEGER REFERENCES facultades(id) ON DELETE RESTRICT,
  carrera_id INTEGER REFERENCES carreras(id) ON DELETE SET NULL,
  sede_id INTEGER REFERENCES sedes(id) ON DELETE RESTRICT,
  facultad TEXT NOT NULL,
  sede TEXT NOT NULL DEFAULT 'UTP Lima Centro · Edificio Arequipa',
  verificado INTEGER NOT NULL DEFAULT 1,
  activo INTEGER NOT NULL DEFAULT 1,
  estilo_ensenanza TEXT NOT NULL,
  estilo_evaluacion TEXT NOT NULL,
  modalidad_principal TEXT NOT NULL DEFAULT 'PRESENCIAL'
    CHECK (modalidad_principal IN ('PRESENCIAL', 'VIRTUAL', 'SEMIPRESENCIAL')),
  anios_experiencia_utp INTEGER NOT NULL DEFAULT 1 CHECK (anios_experiencia_utp >= 0),
  resumen TEXT,
  etiquetas TEXT,
  creado_en TEXT NOT NULL DEFAULT (datetime('now')),
  actualizado_en TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS docente_curso (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  docente_id INTEGER NOT NULL REFERENCES docentes(id) ON DELETE CASCADE,
  curso_id INTEGER NOT NULL REFERENCES cursos(id) ON DELETE CASCADE,
  modalidad TEXT NOT NULL DEFAULT 'PRESENCIAL'
    CHECK (modalidad IN ('PRESENCIAL', 'VIRTUAL', 'SEMIPRESENCIAL')),
  activo INTEGER NOT NULL DEFAULT 1,
  UNIQUE (docente_id, curso_id)
);

CREATE TABLE IF NOT EXISTS etiquetas (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  slug TEXT NOT NULL UNIQUE,
  nombre TEXT NOT NULL UNIQUE,
  categoria TEXT NOT NULL DEFAULT 'METODOLOGIA'
    CHECK (categoria IN ('METODOLOGIA', 'EVALUACION', 'TRATO', 'CARGA'))
);

CREATE TABLE IF NOT EXISTS docente_etiqueta (
  docente_id INTEGER NOT NULL REFERENCES docentes(id) ON DELETE CASCADE,
  etiqueta_id INTEGER NOT NULL REFERENCES etiquetas(id) ON DELETE CASCADE,
  peso INTEGER NOT NULL DEFAULT 1 CHECK (peso >= 1),
  PRIMARY KEY (docente_id, etiqueta_id)
);

-- 4. RESEÑAS, VOTOS, REPORTES, AUDITORÍA Y GUARDADOS
CREATE TABLE IF NOT EXISTS resenas (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  usuario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
  docente_id INTEGER NOT NULL REFERENCES docentes(id) ON DELETE CASCADE,
  curso_id INTEGER NOT NULL REFERENCES cursos(id) ON DELETE CASCADE,
  periodo_id INTEGER REFERENCES periodos_academicos(id) ON DELETE SET NULL,

  dominio INTEGER NOT NULL CHECK (dominio BETWEEN 1 AND 5),
  claridad INTEGER NOT NULL CHECK (claridad BETWEEN 1 AND 5),
  empatia INTEGER NOT NULL CHECK (empatia BETWEEN 1 AND 5),
  retroalimentacion INTEGER NOT NULL DEFAULT 3 CHECK (retroalimentacion BETWEEN 1 AND 5),
  organizacion INTEGER NOT NULL DEFAULT 3 CHECK (organizacion BETWEEN 1 AND 5),
  puntualidad INTEGER NOT NULL DEFAULT 4 CHECK (puntualidad BETWEEN 1 AND 5),

  dificultad TEXT NOT NULL CHECK (dificultad IN ('LIGERO', 'MODERADO', 'EXIGENTE')),
  dificultad_num INTEGER GENERATED ALWAYS AS (
    CASE dificultad WHEN 'LIGERO' THEN 1 WHEN 'MODERADO' THEN 2 ELSE 3 END
  ) STORED,
  horas_estudio_semanal REAL NOT NULL DEFAULT 4.0 CHECK (horas_estudio_semanal BETWEEN 0.0 AND 40.0),
  recomienda INTEGER NOT NULL DEFAULT 1,
  asistencia_obligatoria INTEGER NOT NULL DEFAULT 1,
  nota_obtenida REAL CHECK (nota_obtenida IS NULL OR (nota_obtenida BETWEEN 0.0 AND 20.0)),

  comentario TEXT NOT NULL CHECK (LENGTH(TRIM(comentario)) >= 30),
  longitud_comentario INTEGER GENERATED ALWAYS AS (LENGTH(comentario)) STORED,
  calificacion_promedio REAL GENERATED ALWAYS AS (
    ROUND((dominio + claridad + empatia) / 3.0, 2)
  ) STORED,
  calificacion_integral REAL GENERATED ALWAYS AS (
    ROUND((dominio + claridad + empatia + retroalimentacion + organizacion + puntualidad) / 6.0, 2)
  ) STORED,

  estado TEXT NOT NULL DEFAULT 'PENDIENTE'
    CHECK (estado IN ('PENDIENTE', 'APROBADA', 'RECHAZADA', 'MARCADA_ANOMALIA')),
  es_anomalia_ml INTEGER NOT NULL DEFAULT 0,
  moderado_en TEXT,
  moderado_por INTEGER REFERENCES usuarios(id) ON DELETE SET NULL,
  motivo_rechazo TEXT,
  fecha TEXT NOT NULL DEFAULT (datetime('now')),

  FOREIGN KEY (docente_id, curso_id) REFERENCES docente_curso(docente_id, curso_id) ON DELETE CASCADE
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_resena_usuario_docente_curso_periodo
  ON resenas (usuario_id, docente_id, curso_id, COALESCE(periodo_id, -1));

CREATE TABLE IF NOT EXISTS moderacion_historial (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  resena_id INTEGER NOT NULL REFERENCES resenas(id) ON DELETE CASCADE,
  admin_id INTEGER REFERENCES usuarios(id) ON DELETE SET NULL,
  estado_anterior TEXT NOT NULL,
  estado_nuevo TEXT NOT NULL,
  observacion TEXT,
  creado_en TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TRIGGER IF NOT EXISTS trg_resenas_auditar_moderacion
AFTER UPDATE OF estado ON resenas
WHEN OLD.estado IS NOT NEW.estado
BEGIN
  UPDATE resenas SET moderado_en = datetime('now') WHERE id = NEW.id;
  INSERT INTO moderacion_historial (resena_id, admin_id, estado_anterior, estado_nuevo, observacion)
  VALUES (NEW.id, NEW.moderado_por, OLD.estado, NEW.estado, NEW.motivo_rechazo);
END;

CREATE TABLE IF NOT EXISTS resena_votos (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  resena_id INTEGER NOT NULL REFERENCES resenas(id) ON DELETE CASCADE,
  usuario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
  es_util INTEGER NOT NULL DEFAULT 1,
  creado_en TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE (resena_id, usuario_id)
);

CREATE TABLE IF NOT EXISTS resena_reportes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  resena_id INTEGER NOT NULL REFERENCES resenas(id) ON DELETE CASCADE,
  usuario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
  motivo TEXT NOT NULL CHECK (motivo IN ('SPAM', 'LENGUAJE_OFENSIVO', 'INFORMACION_FALSA', 'DUPLICADO', 'OTRO')),
  detalle TEXT,
  resuelto INTEGER NOT NULL DEFAULT 0,
  creado_en TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE (resena_id, usuario_id)
);

CREATE TABLE IF NOT EXISTS docentes_guardados (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  usuario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
  docente_id INTEGER NOT NULL REFERENCES docentes(id) ON DELETE CASCADE,
  prioridad INTEGER NOT NULL DEFAULT 1 CHECK (prioridad BETWEEN 1 AND 5),
  nota_personal TEXT,
  fecha TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE (usuario_id, docente_id)
);

-- 5. PERSISTENCIA DE MODELOS ML
CREATE TABLE IF NOT EXISTS ml_experimentos (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  nombre TEXT NOT NULL UNIQUE,
  algoritmo TEXT NOT NULL CHECK (algoritmo IN ('KMEANS', 'DBSCAN', 'MEAN_SHIFT')),
  entidad_objetivo TEXT NOT NULL CHECK (entidad_objetivo IN ('DOCENTE', 'DOCENTE_CURSO', 'RESENA', 'USUARIO')),
  periodo_id INTEGER REFERENCES periodos_academicos(id) ON DELETE SET NULL,
  hiperparametros TEXT NOT NULL DEFAULT '{}',
  features_usadas TEXT NOT NULL,
  escalador TEXT NOT NULL DEFAULT 'StandardScaler',
  n_muestras INTEGER NOT NULL CHECK (n_muestras >= 0),
  n_clusters_encontrados INTEGER NOT NULL CHECK (n_clusters_encontrados >= 0),
  n_outliers INTEGER NOT NULL DEFAULT 0 CHECK (n_outliers >= 0),
  silhouette_score REAL,
  davies_bouldin_score REAL,
  calinski_harabasz_score REAL,
  activo INTEGER NOT NULL DEFAULT 0,
  ejecutado_por INTEGER REFERENCES usuarios(id) ON DELETE SET NULL,
  ejecutado_en TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_ml_experimento_activo
  ON ml_experimentos (algoritmo, entidad_objetivo)
  WHERE activo = 1;

CREATE TABLE IF NOT EXISTS ml_clusters (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  experimento_id INTEGER NOT NULL REFERENCES ml_experimentos(id) ON DELETE CASCADE,
  cluster_label INTEGER NOT NULL,
  etiqueta_negocio TEXT,
  descripcion TEXT,
  tamano INTEGER NOT NULL DEFAULT 0 CHECK (tamano >= 0),
  centroide_original TEXT NOT NULL DEFAULT '{}',
  centroide_escalado TEXT,
  radio_dispersion REAL,
  UNIQUE (experimento_id, cluster_label)
);

CREATE TABLE IF NOT EXISTS ml_asignaciones (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  experimento_id INTEGER NOT NULL REFERENCES ml_experimentos(id) ON DELETE CASCADE,
  cluster_label INTEGER NOT NULL,
  docente_id INTEGER REFERENCES docentes(id) ON DELETE CASCADE,
  curso_id INTEGER REFERENCES cursos(id) ON DELETE CASCADE,
  resena_id INTEGER REFERENCES resenas(id) ON DELETE CASCADE,
  usuario_id INTEGER REFERENCES usuarios(id) ON DELETE CASCADE,
  es_outlier INTEGER NOT NULL DEFAULT 0,
  distancia_centroide REAL,
  probabilidad_pertenencia REAL CHECK (probabilidad_pertenencia IS NULL OR (probabilidad_pertenencia BETWEEN 0.0 AND 1.0)),
  pca_x REAL,
  pca_y REAL,
  vector_features TEXT NOT NULL DEFAULT '{}',
  creado_en TEXT NOT NULL DEFAULT (datetime('now')),
  FOREIGN KEY (experimento_id, cluster_label) REFERENCES ml_clusters(experimento_id, cluster_label) ON DELETE CASCADE
);

-- 6. ÍNDICES
CREATE INDEX IF NOT EXISTS idx_resenas_docente_estado ON resenas (docente_id, estado, fecha DESC);
CREATE INDEX IF NOT EXISTS idx_resenas_usuario_fecha ON resenas (usuario_id, fecha DESC);
CREATE INDEX IF NOT EXISTS idx_ml_asig_exp_cluster ON ml_asignaciones (experimento_id, cluster_label);

-- 7. VISTAS OPERATIVAS Y ML
CREATE VIEW IF NOT EXISTS vw_docentes_resumen AS
WITH stats_resenas AS (
  SELECT
    r.docente_id,
    COUNT(*) FILTER (WHERE r.estado = 'APROBADA') AS total_resenas,
    COUNT(*) FILTER (WHERE r.estado IN ('PENDIENTE', 'MARCADA_ANOMALIA')) AS resenas_pendientes,
    COALESCE(ROUND(AVG(r.dominio) FILTER (WHERE r.estado = 'APROBADA'), 2), 0.0) AS promedio_dominio,
    COALESCE(ROUND(AVG(r.claridad) FILTER (WHERE r.estado = 'APROBADA'), 2), 0.0) AS promedio_claridad,
    COALESCE(ROUND(AVG(r.empatia) FILTER (WHERE r.estado = 'APROBADA'), 2), 0.0) AS promedio_empatia,
    COALESCE(ROUND(AVG(r.calificacion_promedio) FILTER (WHERE r.estado = 'APROBADA'), 1), 0.0) AS calificacion_general,
    COALESCE(ROUND(AVG(r.calificacion_integral) FILTER (WHERE r.estado = 'APROBADA'), 2), 0.0) AS calificacion_integral
  FROM resenas r
  GROUP BY r.docente_id
),
primer_curso AS (
  SELECT dc.docente_id, MIN(c.nombre) AS curso_principal
  FROM docente_curso dc
  JOIN cursos c ON c.id = dc.curso_id
  WHERE dc.activo = 1
    AND dc.id = (SELECT MIN(dc2.id) FROM docente_curso dc2 WHERE dc2.docente_id = dc.docente_id AND dc2.activo = 1)
  GROUP BY dc.docente_id
)
SELECT
  d.id,
  d.codigo_docente,
  d.nombre,
  d.facultad,
  d.sede,
  d.verificado,
  d.activo,
  d.estilo_ensenanza,
  d.estilo_evaluacion,
  d.modalidad_principal,
  d.resumen,
  d.etiquetas,
  COALESCE(pc.curso_principal, 'Sin curso asignado') AS curso_principal,
  COALESCE(sr.calificacion_general, 0.0) AS calificacion,
  COALESCE(sr.calificacion_integral, 0.0) AS calificacion_integral,
  COALESCE(sr.promedio_dominio, 0.0) AS promedio_dominio,
  COALESCE(sr.promedio_claridad, 0.0) AS promedio_claridad,
  COALESCE(sr.promedio_empatia, 0.0) AS promedio_empatia,
  COALESCE(sr.total_resenas, 0) AS total_resenas,
  COALESCE(sr.resenas_pendientes, 0) AS resenas_pendientes,
  COALESCE(
    (SELECT r2.dificultad FROM resenas r2
     WHERE r2.docente_id = d.id AND r2.estado = 'APROBADA'
     GROUP BY r2.dificultad ORDER BY COUNT(*) DESC LIMIT 1),
    'SIN_DATOS'
  ) AS nivel_dificultad
FROM docentes d
LEFT JOIN stats_resenas sr ON sr.docente_id = d.id
LEFT JOIN primer_curso pc ON pc.docente_id = d.id;

CREATE VIEW IF NOT EXISTS vw_ml_docentes_features AS
WITH nota_global AS (
  SELECT COALESCE(AVG(nota_obtenida), 14.5) AS avg_global_nota
  FROM resenas WHERE estado = 'APROBADA' AND nota_obtenida IS NOT NULL
),
votos_por_resena AS (
  SELECT resena_id, COUNT(*) FILTER (WHERE es_util = 1) AS votos_utiles
  FROM resena_votos GROUP BY resena_id
),
agg_resenas AS (
  SELECT
    r.docente_id,
    COUNT(*) FILTER (WHERE r.estado = 'APROBADA') AS total_resenas_aprobadas,
    COUNT(*) FILTER (WHERE r.estado = 'PENDIENTE') AS total_resenas_pendientes,
    COUNT(*) FILTER (WHERE r.estado = 'RECHAZADA') AS total_resenas_rechazadas,
    COUNT(*) AS total_resenas_brutas,
    COALESCE(AVG(r.dominio) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_dominio,
    COALESCE(AVG(r.claridad) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_claridad,
    COALESCE(AVG(r.empatia) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_empatia,
    COALESCE(AVG(r.retroalimentacion) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_retroalimentacion,
    COALESCE(AVG(r.organizacion) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_organizacion,
    COALESCE(AVG(r.puntualidad) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_puntualidad,
    COALESCE(AVG(r.calificacion_promedio) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_general,
    COALESCE(AVG(r.calificacion_integral) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_integral,
    SQRT(MAX(0.0,
      COALESCE(AVG(r.calificacion_promedio * r.calificacion_promedio) FILTER (WHERE r.estado = 'APROBADA'), 0.0) -
      COALESCE(AVG(r.calificacion_promedio) FILTER (WHERE r.estado = 'APROBADA'), 0.0) *
      COALESCE(AVG(r.calificacion_promedio) FILTER (WHERE r.estado = 'APROBADA'), 0.0)
    )) AS indice_polarizacion,
    COALESCE(AVG(r.dificultad_num) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS dificultad_score,
    COALESCE(AVG(r.horas_estudio_semanal) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_horas_estudio,
    COALESCE(AVG(CASE WHEN r.recomienda = 1 THEN 1.0 ELSE 0.0 END) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS tasa_recomendacion,
    AVG(r.nota_obtenida) FILTER (WHERE r.estado = 'APROBADA' AND r.nota_obtenida IS NOT NULL) AS avg_nota_raw,
    COALESCE(AVG(r.longitud_comentario) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_longitud_comentario,
    COALESCE(AVG(COALESCE(v.votos_utiles, 0)) FILTER (WHERE r.estado = 'APROBADA'), 0.0) AS avg_votos_utiles
  FROM resenas r
  LEFT JOIN votos_por_resena v ON v.resena_id = r.id
  GROUP BY r.docente_id
),
agg_guardados AS (
  SELECT docente_id, COUNT(*) AS total_guardados FROM docentes_guardados GROUP BY docente_id
),
agg_cursos AS (
  SELECT docente_id, COUNT(*) AS total_cursos FROM docente_curso WHERE activo = 1 GROUP BY docente_id
)
SELECT
  d.id AS docente_id,
  d.nombre,
  d.facultad,
  d.sede,
  d.estilo_ensenanza,
  d.modalidad_principal,
  d.anios_experiencia_utp,
  COALESCE(ar.total_resenas_aprobadas, 0) AS total_resenas_aprobadas,
  COALESCE(ar.total_resenas_pendientes, 0) AS total_resenas_pendientes,
  COALESCE(ar.total_resenas_rechazadas, 0) AS total_resenas_rechazadas,
  CASE WHEN COALESCE(ar.total_resenas_brutas, 0) > 0
    THEN CAST(ar.total_resenas_rechazadas AS REAL) / ar.total_resenas_brutas ELSE 0.0 END AS tasa_rechazo_bruta,
  COALESCE(ag.total_guardados, 0) AS total_guardados,
  COALESCE(ac.total_cursos, 0) AS total_cursos,
  CASE WHEN COALESCE(ar.total_resenas_aprobadas, 0) > 0
    THEN CAST(COALESCE(ag.total_guardados, 0) AS REAL) / ar.total_resenas_aprobadas ELSE 0.0 END AS ratio_guardados_resena,
  COALESCE(ar.avg_dominio, 0.0) AS avg_dominio,
  COALESCE(ar.avg_claridad, 0.0) AS avg_claridad,
  COALESCE(ar.avg_empatia, 0.0) AS avg_empatia,
  COALESCE(ar.avg_retroalimentacion, 0.0) AS avg_retroalimentacion,
  COALESCE(ar.avg_organizacion, 0.0) AS avg_organizacion,
  COALESCE(ar.avg_puntualidad, 0.0) AS avg_puntualidad,
  COALESCE(ar.avg_general, 0.0) AS avg_general,
  COALESCE(ar.avg_integral, 0.0) AS avg_integral,
  COALESCE(ar.indice_polarizacion, 0.0) AS indice_polarizacion,
  COALESCE(ar.dificultad_score, 0.0) AS dificultad_score,
  COALESCE(ar.avg_horas_estudio, 0.0) AS avg_horas_estudio,
  COALESCE(ar.tasa_recomendacion, 0.0) AS tasa_recomendacion,
  COALESCE(ar.avg_nota_raw, ng.avg_global_nota) AS avg_nota_obtenida,
  CASE WHEN COALESCE(ar.total_resenas_aprobadas, 0) >= 3 THEN 1 ELSE 0 END AS tiene_suficientes_datos
FROM docentes d
CROSS JOIN nota_global ng
LEFT JOIN agg_resenas ar ON ar.docente_id = d.id
LEFT JOIN agg_guardados ag ON ag.docente_id = d.id
LEFT JOIN agg_cursos ac ON ac.docente_id = d.id
WHERE d.activo = 1;

CREATE VIEW IF NOT EXISTS vw_ml_resenas_features AS
WITH docente_baseline AS (
  SELECT
    docente_id,
    COUNT(*) AS doc_n,
    SUM(calificacion_promedio) AS doc_sum,
    AVG(calificacion_promedio) AS doc_avg,
    MAX(0.5, SQRT(MAX(0.0, AVG(calificacion_promedio * calificacion_promedio) - AVG(calificacion_promedio) * AVG(calificacion_promedio)))) AS doc_std
  FROM resenas WHERE estado = 'APROBADA' GROUP BY docente_id
),
votos_resena AS (
  SELECT resena_id, COUNT(*) FILTER (WHERE es_util = 1) AS votos_utiles FROM resena_votos GROUP BY resena_id
),
reportes_resena AS (
  SELECT resena_id, COUNT(*) AS total_reportes FROM resena_reportes GROUP BY resena_id
),
rafaga_24h AS (
  SELECT r1.id AS resena_id,
    (SELECT COUNT(*) FROM resenas r2
     WHERE r2.usuario_id = r1.usuario_id
       AND ABS(julianday(r2.fecha) - julianday(r1.fecha)) <= 1.0) AS resenas_usuario_24h
  FROM resenas r1
)
SELECT
  r.id AS resena_id,
  r.docente_id,
  r.curso_id,
  r.usuario_id,
  r.estado,
  u.ciclo AS usuario_ciclo,
  r.dominio,
  r.claridad,
  r.empatia,
  r.retroalimentacion,
  r.organizacion,
  r.puntualidad,
  r.calificacion_promedio,
  r.calificacion_integral,
  r.dificultad_num,
  r.horas_estudio_semanal,
  r.longitud_comentario,
  (MAX(r.dominio, r.claridad, r.empatia, r.retroalimentacion, r.organizacion, r.puntualidad)
   - MIN(r.dominio, r.claridad, r.empatia, r.retroalimentacion, r.organizacion, r.puntualidad)) AS rango_interno_rubrica,
  CASE WHEN LENGTH(REPLACE(r.comentario, ' ', '')) > 0
    THEN CAST(LENGTH(r.comentario) - LENGTH(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
      r.comentario, 'A',''),'E',''),'I',''),'O',''),'U',''),'S',''),'R',''),'N',''),'L',''),'T','')) AS REAL) / LENGTH(r.comentario)
    ELSE 0.0 END AS ratio_mayusculas,
  COALESCE(vr.votos_utiles, 0) AS votos_utiles,
  COALESCE(rr.total_reportes, 0) AS total_reportes,
  COALESCE(ABS(r.calificacion_promedio - CASE
    WHEN r.estado = 'APROBADA' AND db.doc_n > 1 THEN (db.doc_sum - r.calificacion_promedio) / (db.doc_n - 1)
    ELSE db.doc_avg END), 0.0) AS desviacion_abs_vs_docente,
  COALESCE((r.calificacion_promedio - CASE
    WHEN r.estado = 'APROBADA' AND db.doc_n > 1 THEN (db.doc_sum - r.calificacion_promedio) / (db.doc_n - 1)
    ELSE db.doc_avg END) / db.doc_std, 0.0) AS zscore_vs_docente,
  rf.resenas_usuario_24h
FROM resenas r
JOIN usuarios u ON u.id = r.usuario_id
JOIN rafaga_24h rf ON rf.resena_id = r.id
LEFT JOIN docente_baseline db ON db.docente_id = r.docente_id
LEFT JOIN votos_resena vr ON vr.resena_id = r.id
LEFT JOIN reportes_resena rr ON rr.resena_id = r.id;

CREATE VIEW IF NOT EXISTS vw_ml_usuarios_features AS
WITH agg_res AS (
  SELECT
    r.usuario_id,
    COUNT(*) AS total_resenas,
    COALESCE(AVG(r.calificacion_promedio), 0.0) AS avg_calificacion_dada,
    COALESCE(AVG(r.dificultad_num), 0.0) AS avg_dificultad_dada,
    COALESCE(AVG(r.horas_estudio_semanal), 0.0) AS avg_horas_reportadas,
    COALESCE(AVG(CASE WHEN r.recomienda = 1 THEN 1.0 ELSE 0.0 END), 0.0) AS tasa_recomendacion_dada,
    COALESCE(AVG(CASE WHEN r.estado = 'RECHAZADA' THEN 1.0 ELSE 0.0 END), 0.0) AS tasa_resenas_rechazadas
  FROM resenas r GROUP BY r.usuario_id
),
agg_guard AS (
  SELECT usuario_id, COUNT(*) AS total_guardados FROM docentes_guardados GROUP BY usuario_id
),
agg_reportes_recibidos AS (
  SELECT r.usuario_id, COUNT(rep.id) AS total_reportes_recibidos
  FROM resenas r JOIN resena_reportes rep ON rep.resena_id = r.id GROUP BY r.usuario_id
)
SELECT
  u.id AS usuario_id,
  u.carrera,
  u.ciclo,
  COALESCE(ar.total_resenas, 0) AS total_resenas,
  COALESCE(ag.total_guardados, 0) AS total_guardados,
  COALESCE(arr.total_reportes_recibidos, 0) AS total_reportes_recibidos,
  COALESCE(ar.avg_calificacion_dada, 0.0) AS avg_calificacion_dada,
  COALESCE(ar.avg_dificultad_dada, 0.0) AS avg_dificultad_dada,
  COALESCE(ar.avg_horas_reportadas, 0.0) AS avg_horas_reportadas,
  COALESCE(ar.tasa_recomendacion_dada, 0.0) AS tasa_recomendacion_dada,
  COALESCE(ar.tasa_resenas_rechazadas, 0.0) AS tasa_resenas_rechazadas,
  CASE WHEN COALESCE(ar.total_resenas, 0) >= 2 THEN 1 ELSE 0 END AS tiene_actividad
FROM usuarios u
LEFT JOIN agg_res ar ON ar.usuario_id = u.id
LEFT JOIN agg_guard ag ON ag.usuario_id = u.id
LEFT JOIN agg_reportes_recibidos arr ON arr.usuario_id = u.id
WHERE u.rol = 'ESTUDIANTE' AND u.activo = 1;

CREATE VIEW IF NOT EXISTS vw_docentes_clusters_activos AS
SELECT
  e.algoritmo,
  e.id AS experimento_id,
  e.nombre AS experimento_nombre,
  e.silhouette_score,
  a.docente_id,
  d.nombre AS docente_nombre,
  a.cluster_label,
  c.etiqueta_negocio,
  a.es_outlier,
  a.distancia_centroide,
  a.pca_x,
  a.pca_y,
  e.ejecutado_en
FROM ml_asignaciones a
JOIN ml_experimentos e ON e.id = a.experimento_id
JOIN docentes d ON d.id = a.docente_id
JOIN ml_clusters c ON c.experimento_id = a.experimento_id AND c.cluster_label = a.cluster_label
WHERE e.activo = 1 AND e.entidad_objetivo = 'DOCENTE';

CREATE VIEW IF NOT EXISTS vw_resenas_anomalias_activas AS
SELECT
  e.algoritmo,
  e.id AS experimento_id,
  a.resena_id,
  r.docente_id,
  d.nombre AS docente_nombre,
  r.usuario_id,
  u.correo AS usuario_correo,
  r.estado,
  r.calificacion_promedio,
  r.comentario,
  a.cluster_label,
  a.es_outlier,
  a.distancia_centroide,
  e.ejecutado_en
FROM ml_asignaciones a
JOIN ml_experimentos e ON e.id = a.experimento_id
JOIN resenas r ON r.id = a.resena_id
JOIN docentes d ON d.id = r.docente_id
JOIN usuarios u ON u.id = r.usuario_id
WHERE e.activo = 1 AND e.entidad_objetivo = 'RESENA' AND a.es_outlier = 1;
