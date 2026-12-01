import { useState } from 'react';
import { Link } from 'react-router-dom';

export interface ScatterPoint {
  id: number;
  title: string;
  subtitle?: string;
  xVal: number;
  yVal: number;
  clusterLabel: number;
  clusterName: string;
  isOutlier?: boolean;
  href?: string;
  extra?: string;
}

export interface ScatterCentroid {
  clusterLabel: number;
  name: string;
  xVal: number;
  yVal: number;
  tamano: number;
}

interface ClusterScatterChartProps {
  badge: string;
  title: string;
  subtitle: string;
  xLabel: string;
  yLabel: string;
  xMax?: number;
  xMin?: number;
  xTicks: number[];
  xSuffix?: string;
  points: ScatterPoint[];
  centroids?: ScatterCentroid[];
  showOutliersAsX?: boolean;
}

const CLUSTER_COLORS = [
  '#065f46',
  '#2b5c8f',
  '#b45309',
  '#7c3aed',
  '#0f766e',
  '#dc2626',
];

function colorForCluster(name: string, label: number): string {
  if (label === -1) return '#dc2626';
  const n = name.toLowerCase();
  if (n.includes('excelencia')) return '#065f46';
  if (n.includes('accesible')) return '#2b5c8f';
  if (n.includes('carga extrema')) return '#0f766e';
  if (n.includes('exigente')) return '#b45309';
  if (n.includes('riesgo')) return '#dc2626';
  if (n.includes('polariz') || n.includes('dividid') || n.includes('mixtas')) return '#7c3aed';
  if (n.includes('promocional')) return '#db2777';
  if (n.includes('consenso')) return '#2b5c8f';
  return CLUSTER_COLORS[Math.abs(label) % CLUSTER_COLORS.length];
}

export function ClusterScatterChart({
  badge,
  title,
  subtitle,
  xLabel,
  yLabel,
  xMin = 0,
  xMax = 26,
  xTicks,
  xSuffix = 'h',
  points,
  centroids = [],
  showOutliersAsX = false,
}: ClusterScatterChartProps) {
  const [hovered, setHovered] = useState<ScatterPoint | null>(null);

  const svgW = 540;
  const svgH = 290;
  const padL = 44;
  const padR = 16;
  const padT = 18;
  const padB = 40;
  const plotW = svgW - padL - padR;
  const plotH = svgH - padT - padB;

  const toX = (v: number) =>
    padL + ((Math.min(xMax, Math.max(xMin, v)) - xMin) / (xMax - xMin)) * plotW;
  const toY = (v: number) =>
    padT + (1 - (Math.min(5, Math.max(1, v)) - 1) / 4) * plotH;

  // Leyenda única por clúster
  const legendItems = Array.from(
    new Map(
      points.map((p) => [
        p.clusterLabel,
        {
          label: p.clusterLabel,
          name: p.clusterName,
          color: colorForCluster(p.clusterName, p.clusterLabel),
          count: points.filter((q) => q.clusterLabel === p.clusterLabel).length,
        },
      ])
    ).values()
  ).sort((a, b) => a.label - b.label);

  return (
    <div className="card card-pad" style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
      <div>
        <span className="pill-verified" style={{ fontSize: 11, marginBottom: 6 }}>
          {badge}
        </span>
        <h3 style={{ fontSize: 16, fontWeight: 700, margin: '4px 0 2px' }}>{title}</h3>
        <p style={{ margin: 0, fontSize: 12.5, color: 'var(--ink-muted)' }}>{subtitle}</p>
      </div>

      <div className="scatter-svg-wrap" style={{ padding: 8 }}>
        <svg
          viewBox={`0 0 ${svgW} ${svgH}`}
          role="img"
          aria-label={title}
          style={{ width: '100%', height: 'auto', display: 'block' }}
        >
          {[1, 2, 3, 4, 5].map((yVal) => {
            const y = toY(yVal);
            return (
              <g key={`y-${yVal}`}>
                <line x1={padL} y1={y} x2={svgW - padR} y2={y} stroke="#e3e8ee" strokeDasharray="3 3" />
                <text x={padL - 8} y={y + 4} textAnchor="end" fontSize="10" fill="#64748b">
                  {yVal}★
                </text>
              </g>
            );
          })}

          {xTicks.map((xVal) => {
            const x = toX(xVal);
            return (
              <g key={`x-${xVal}`}>
                <line x1={x} y1={padT} x2={x} y2={svgH - padB} stroke="#e3e8ee" strokeDasharray="3 3" />
                <text x={x} y={svgH - padB + 15} textAnchor="middle" fontSize="10" fill="#64748b">
                  {xVal}
                  {xSuffix}
                </text>
              </g>
            );
          })}

          <text
            x={padL + plotW / 2}
            y={svgH - 6}
            textAnchor="middle"
            fontSize="11"
            fontWeight="600"
            fill="#475569"
          >
            {xLabel}
          </text>
          <text
            x={13}
            y={padT + plotH / 2}
            textAnchor="middle"
            fontSize="11"
            fontWeight="600"
            fill="#475569"
            transform={`rotate(-90 13 ${padT + plotH / 2})`}
          >
            {yLabel}
          </text>

          {/* Puntos */}
          {points.map((p) => {
            const cx = toX(p.xVal);
            const cy = toY(p.yVal);
            const color = colorForCluster(p.clusterName, p.clusterLabel);
            const isOut = showOutliersAsX && p.isOutlier;
            const isHov = hovered?.id === p.id;

            const shape = isOut ? (
              <g
                onMouseEnter={() => setHovered(p)}
                onMouseLeave={() => setHovered(null)}
                style={{ cursor: p.href ? 'pointer' : 'default' }}
              >
                <circle cx={cx} cy={cy} r={isHov ? 10 : 8} fill="#fee2e2" stroke="#dc2626" strokeWidth={1.5} />
                <path
                  d={`M${cx - 4},${cy - 4} L${cx + 4},${cy + 4} M${cx + 4},${cy - 4} L${cx - 4},${cy + 4}`}
                  stroke="#dc2626"
                  strokeWidth={2}
                />
              </g>
            ) : (
              <circle
                cx={cx}
                cy={cy}
                r={isHov ? 7 : points.length > 100 ? 3.5 : 5.5}
                fill={color}
                stroke="#ffffff"
                strokeWidth={points.length > 100 ? 0.6 : 1.2}
                opacity={points.length > 100 ? 0.72 : 0.9}
                onMouseEnter={() => setHovered(p)}
                onMouseLeave={() => setHovered(null)}
                style={{ cursor: p.href ? 'pointer' : 'default' }}
              />
            );

            return p.href ? (
              <Link key={p.id} to={p.href}>
                {shape}
              </Link>
            ) : (
              <g key={p.id}>{shape}</g>
            );
          })}

          {/* Centroides (X) para K-Means y Mean Shift */}
          {centroids.map((c) => {
            const cx = toX(c.xVal);
            const cy = toY(c.yVal);
            const color = colorForCluster(c.name, c.clusterLabel);
            return (
              <g key={`ctr-${c.clusterLabel}`} style={{ pointerEvents: 'none' }}>
                <circle cx={cx} cy={cy} r={9} fill="#ffffff" stroke={color} strokeWidth={2} />
                <path
                  d={`M${cx - 4.5},${cy - 4.5} L${cx + 4.5},${cy + 4.5} M${cx + 4.5},${cy - 4.5} L${cx - 4.5},${cy + 4.5}`}
                  stroke={color}
                  strokeWidth={2.2}
                />
              </g>
            );
          })}
        </svg>
      </div>

      {/* Hover bar */}
      <div
        style={{
          minHeight: 24,
          fontSize: 12,
          color: 'var(--ink-secondary)',
          background: 'var(--bg-canvas)',
          padding: '6px 10px',
          borderRadius: 'var(--radius-sm)',
          border: '1px solid var(--border)',
        }}
      >
        {hovered ? (
          <span>
            <strong>{hovered.title}</strong> · {hovered.clusterName} · {hovered.yVal.toFixed(1)}★ ·{' '}
            {hovered.xVal.toFixed(1)}
            {xSuffix}
            {hovered.extra ? ` · ${hovered.extra}` : ''}
          </span>
        ) : (
          <span style={{ color: 'var(--ink-muted)' }}>
            Pasa el cursor sobre cualquier punto para ver su detalle
            {centroids.length > 0 ? ' · Las cruces (✕) indican los centroides del modelo' : ''}
            {showOutliersAsX ? ' · Las cruces rojas (✕) indican anomalías/outliers (-1)' : ''}
          </span>
        )}
      </div>

      {/* Legend */}
      <div style={{ display: 'flex', flexWrap: 'wrap', gap: 10, fontSize: 11.5 }}>
        {legendItems.map((item) => (
          <span key={item.label} style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
            <span
              style={{
                width: 9,
                height: 9,
                borderRadius: 99,
                background: item.color,
                flexShrink: 0,
              }}
            />
            <span>
              {item.name} ({item.count})
            </span>
          </span>
        ))}
      </div>
    </div>
  );
}
