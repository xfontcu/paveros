/**
 * DynamicChart - PaverBD
 * Renderiza graficos Recharts dinamicamente segun chart_config del backend.
 * Soporta 10 tipos: bar, line, area, pie, radar, scatter, composed, radialBar, treemap, funnel.
 * Incluye descarga PNG e impresion directa.
 */
import { useMemo, useRef, useCallback } from 'react'
import {
  BarChart, Bar,
  LineChart, Line,
  AreaChart, Area,
  PieChart, Pie, Cell,
  RadarChart, Radar, PolarGrid, PolarAngleAxis, PolarRadiusAxis,
  ScatterChart, Scatter,
  ComposedChart,
  RadialBarChart, RadialBar,
  Treemap,
  FunnelChart, Funnel, LabelList,
  XAxis, YAxis, CartesianGrid, Tooltip, Legend, ResponsiveContainer,
} from 'recharts'

export interface ChartYKey {
  key: string
  label: string
  color: string
}

export interface ChartConfig {
  chart_type: string
  title: string
  x_key: string
  y_keys: ChartYKey[]
  data: Record<string, unknown>[]
  summary?: string
  row_count?: number
  sql?: string
}

const FALLBACK_COLORS = [
  '#3b82f6', '#22c55e', '#f59e0b', '#ef4444',
  '#a855f7', '#06b6d4', '#ec4899', '#6366f1',
  '#14b8a6', '#f97316',
]

function getColor(yk: ChartYKey, idx: number): string {
  return yk.color || FALLBACK_COLORS[idx % FALLBACK_COLORS.length]
}

/** Convierte el SVG del contenedor a canvas y devuelve dataURL PNG */
function svgToCanvas(container: HTMLDivElement, bg: string): Promise<HTMLCanvasElement> {
  const svg = container.querySelector('svg')
  if (!svg) return Promise.reject(new Error('No SVG found'))

  const clone = svg.cloneNode(true) as SVGSVGElement
  // Asegurar que tiene dimensiones explícitas
  const rect = svg.getBoundingClientRect()
  clone.setAttribute('width', String(rect.width))
  clone.setAttribute('height', String(rect.height))
  clone.setAttribute('xmlns', 'http://www.w3.org/2000/svg')

  const serializer = new XMLSerializer()
  const svgStr = serializer.serializeToString(clone)
  const blob = new Blob([svgStr], { type: 'image/svg+xml;charset=utf-8' })
  const url = URL.createObjectURL(blob)

  return new Promise((resolve, reject) => {
    const img = new Image()
    img.onload = () => {
      const scale = 2 // retina
      const canvas = document.createElement('canvas')
      canvas.width = rect.width * scale
      canvas.height = rect.height * scale
      const ctx = canvas.getContext('2d')!
      ctx.scale(scale, scale)
      ctx.fillStyle = bg
      ctx.fillRect(0, 0, rect.width, rect.height)
      ctx.drawImage(img, 0, 0, rect.width, rect.height)
      URL.revokeObjectURL(url)
      resolve(canvas)
    }
    img.onerror = () => { URL.revokeObjectURL(url); reject(new Error('SVG render failed')) }
    img.src = url
  })
}

/** Tooltip personalizado oscuro */
function CustomTooltip({ active, payload, label }: { active?: boolean; payload?: Array<{ name: string; value: number; color: string }>; label?: string }) {
  if (!active || !payload?.length) return null
  return (
    <div className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 shadow-xl text-xs">
      <p className="text-gray-500 dark:text-gray-400 mb-1 font-medium">{label}</p>
      {payload.map((p, i) => (
        <p key={i} style={{ color: p.color }} className="font-mono">
          {p.name}: {typeof p.value === 'number' ? p.value.toLocaleString('es-ES') : p.value}
        </p>
      ))}
    </div>
  )
}

export default function DynamicChart({ config, variant = 'dark' }: { config: ChartConfig; variant?: 'dark' | 'light' }) {
  const { chart_type, title, x_key, y_keys = [], data = [], summary } = config
  const chartRef = useRef<HTMLDivElement>(null)
  const yKeys = useMemo(() =>
    y_keys.length > 0 ? y_keys : [{ key: 'value', label: 'Valor', color: '#3b82f6' }],
    [y_keys]
  )

  const bgColor = variant === 'light' ? '#ffffff' : '#111827'

  const handleDownload = useCallback(async () => {
    if (!chartRef.current) return
    try {
      const canvas = await svgToCanvas(chartRef.current, bgColor)
      const a = document.createElement('a')
      a.download = `${(title || 'chart').replace(/[^a-zA-Z0-9]/g, '_')}.png`
      a.href = canvas.toDataURL('image/png')
      a.click()
    } catch { /* ignore */ }
  }, [title, bgColor])

  const handlePrint = useCallback(async () => {
    if (!chartRef.current) return
    try {
      const canvas = await svgToCanvas(chartRef.current, bgColor)
      const dataUrl = canvas.toDataURL('image/png')
      const win = window.open('', '_blank', 'width=900,height=600')
      if (!win) return
      win.document.write(`<!DOCTYPE html><html><head><title>${title || 'Grafico PaverBD'}</title>
        <style>
          body { margin: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; min-height: 100vh; background: #fff; font-family: system-ui, sans-serif; }
          h2 { color: #1f2937; margin-bottom: 8px; font-size: 16px; }
          p { color: #6b7280; font-size: 12px; margin-top: 0; }
          img { max-width: 95vw; max-height: 80vh; }
          .footer { position: fixed; bottom: 8px; color: #9ca3af; font-size: 10px; }
        </style>
      </head><body>
        <h2>${title || 'Grafico'}</h2>
        ${summary ? `<p>${summary}</p>` : ''}
        <img src="${dataUrl}" />
        <div class="footer">PaverBD &mdash; ${new Date().toLocaleDateString('es-ES')}</div>
      </body></html>`)
      win.document.close()
      setTimeout(() => { win.print() }, 400)
    } catch { /* ignore */ }
  }, [title, summary, bgColor])

  // Preparar datos: convertir strings numericos a Números
  const chartData = useMemo(() =>
    data.map(row => {
      const cleaned: Record<string, unknown> = { ...row }
      for (const yk of yKeys) {
        const v = cleaned[yk.key]
        if (typeof v === 'string' && !isNaN(Number(v))) {
          cleaned[yk.key] = Number(v)
        }
      }
      return cleaned
    }),
    [data, yKeys]
  )

  if (!chartData.length) {
    return (
      <div className="bg-gray-800/50 border border-gray-700 rounded-xl p-4 text-center text-gray-500 dark:text-gray-400 text-sm">
        Sin datos para generar el grafico
      </div>
    )
  }

  const commonProps = {
    data: chartData,
    margin: { top: 10, right: 20, left: 10, bottom: 5 },
  }

  function renderChart() {
    switch (chart_type) {
      case 'bar':
        return (
          <BarChart {...commonProps}>
            <CartesianGrid strokeDasharray="3 3" stroke="#374151" />
            <XAxis dataKey={x_key} tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <YAxis tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <Tooltip content={<CustomTooltip />} />
            <Legend wrapperStyle={{ fontSize: 11, color: '#9ca3af' }} />
            {yKeys.map((yk, i) => (
              <Bar key={yk.key} dataKey={yk.key} name={yk.label} fill={getColor(yk, i)} radius={[4, 4, 0, 0]} />
            ))}
          </BarChart>
        )

      case 'line':
        return (
          <LineChart {...commonProps}>
            <CartesianGrid strokeDasharray="3 3" stroke="#374151" />
            <XAxis dataKey={x_key} tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <YAxis tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <Tooltip content={<CustomTooltip />} />
            <Legend wrapperStyle={{ fontSize: 11, color: '#9ca3af' }} />
            {yKeys.map((yk, i) => (
              <Line key={yk.key} type="monotone" dataKey={yk.key} name={yk.label}
                    stroke={getColor(yk, i)} strokeWidth={2} dot={{ r: 3 }} activeDot={{ r: 5 }} />
            ))}
          </LineChart>
        )

      case 'area':
        return (
          <AreaChart {...commonProps}>
            <CartesianGrid strokeDasharray="3 3" stroke="#374151" />
            <XAxis dataKey={x_key} tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <YAxis tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <Tooltip content={<CustomTooltip />} />
            <Legend wrapperStyle={{ fontSize: 11, color: '#9ca3af' }} />
            {yKeys.map((yk, i) => (
              <Area key={yk.key} type="monotone" dataKey={yk.key} name={yk.label}
                    stroke={getColor(yk, i)} fill={getColor(yk, i)} fillOpacity={0.3} />
            ))}
          </AreaChart>
        )

      case 'pie': {
        const pieKey = yKeys[0]?.key || 'value'
        return (
          <PieChart>
            <Tooltip content={<CustomTooltip />} />
            <Legend wrapperStyle={{ fontSize: 11, color: '#9ca3af' }} />
            <Pie data={chartData} dataKey={pieKey} nameKey={x_key}
                 cx="50%" cy="50%" outerRadius={100} label={({ name, percent }) =>
                   `${name ?? ''}: ${((percent ?? 0) * 100).toFixed(0)}%`
                 } labelLine={{ stroke: '#6b7280' }}>
              {chartData.map((_, i) => (
                <Cell key={i} fill={FALLBACK_COLORS[i % FALLBACK_COLORS.length]} />
              ))}
            </Pie>
          </PieChart>
        )
      }

      case 'radar':
        return (
          <RadarChart cx="50%" cy="50%" outerRadius="70%" data={chartData}>
            <PolarGrid stroke="#374151" />
            <PolarAngleAxis dataKey={x_key} tick={{ fill: '#9ca3af', fontSize: 10 }} />
            <PolarRadiusAxis tick={{ fill: '#6b7280', fontSize: 9 }} />
            <Tooltip content={<CustomTooltip />} />
            <Legend wrapperStyle={{ fontSize: 11, color: '#9ca3af' }} />
            {yKeys.map((yk, i) => (
              <Radar key={yk.key} name={yk.label} dataKey={yk.key}
                     stroke={getColor(yk, i)} fill={getColor(yk, i)} fillOpacity={0.3} />
            ))}
          </RadarChart>
        )

      case 'scatter':
        return (
          <ScatterChart {...commonProps}>
            <CartesianGrid strokeDasharray="3 3" stroke="#374151" />
            <XAxis dataKey={x_key} name={x_key} tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <YAxis dataKey={yKeys[0]?.key} name={yKeys[0]?.label} tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <Tooltip content={<CustomTooltip />} />
            <Legend wrapperStyle={{ fontSize: 11, color: '#9ca3af' }} />
            <Scatter name={yKeys[0]?.label || 'Datos'} data={chartData} fill={getColor(yKeys[0], 0)} />
          </ScatterChart>
        )

      case 'composed':
        return (
          <ComposedChart {...commonProps}>
            <CartesianGrid strokeDasharray="3 3" stroke="#374151" />
            <XAxis dataKey={x_key} tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <YAxis tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <Tooltip content={<CustomTooltip />} />
            <Legend wrapperStyle={{ fontSize: 11, color: '#9ca3af' }} />
            {yKeys.map((yk, i) =>
              i === 0
                ? <Bar key={yk.key} dataKey={yk.key} name={yk.label} fill={getColor(yk, i)} radius={[4, 4, 0, 0]} />
                : <Line key={yk.key} type="monotone" dataKey={yk.key} name={yk.label}
                        stroke={getColor(yk, i)} strokeWidth={2} dot={{ r: 3 }} />
            )}
          </ComposedChart>
        )

      case 'radialBar':
        return (
          <RadialBarChart cx="50%" cy="50%" innerRadius="20%" outerRadius="90%"
                          data={chartData} startAngle={180} endAngle={0}>
            <RadialBar
              dataKey={yKeys[0]?.key || 'value'}
              label={{ fill: '#d1d5db', fontSize: 11, position: 'insideStart' }}
              background={{ fill: '#1f2937' }}
            />
            <Legend wrapperStyle={{ fontSize: 11, color: '#9ca3af' }} />
            <Tooltip content={<CustomTooltip />} />
          </RadialBarChart>
        )

      case 'treemap':
        return (
          <Treemap
            data={chartData}
            dataKey={yKeys[0]?.key || 'value'}
            nameKey={x_key}
            stroke="#1f2937"
            fill="#3b82f6"
            aspectRatio={4 / 3}
          >
            <Tooltip content={<CustomTooltip />} />
          </Treemap>
        )

      case 'funnel':
        return (
          <FunnelChart>
            <Tooltip content={<CustomTooltip />} />
            <Funnel dataKey={yKeys[0]?.key || 'value'} nameKey={x_key} data={chartData}>
              <LabelList dataKey={x_key} position="right" fill="#d1d5db" fontSize={11} />
              {chartData.map((_, i) => (
                <Cell key={i} fill={FALLBACK_COLORS[i % FALLBACK_COLORS.length]} />
              ))}
            </Funnel>
          </FunnelChart>
        )

      default:
        return (
          <BarChart {...commonProps}>
            <CartesianGrid strokeDasharray="3 3" stroke="#374151" />
            <XAxis dataKey={x_key} tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <YAxis tick={{ fill: '#9ca3af', fontSize: 11 }} />
            <Tooltip content={<CustomTooltip />} />
            <Legend wrapperStyle={{ fontSize: 11, color: '#9ca3af' }} />
            {yKeys.map((yk, i) => (
              <Bar key={yk.key} dataKey={yk.key} name={yk.label} fill={getColor(yk, i)} radius={[4, 4, 0, 0]} />
            ))}
          </BarChart>
        )
    }
  }

  const isDark = variant === 'dark'

  return (
    <div className={`${isDark ? 'bg-gray-900/80 border-gray-700' : 'bg-white border-gray-200'} border rounded-xl p-4 my-2`}>
      {/* Header */}
      <div className="mb-3 flex items-start justify-between">
        <div>
          <h3 className={`text-sm font-semibold ${isDark ? 'text-gray-100' : 'text-gray-800'}`}>{title}</h3>
          {summary && <p className={`text-xs mt-0.5 ${isDark ? 'text-gray-500 dark:text-gray-400' : 'text-gray-600 dark:text-gray-300'}`}>{summary}</p>}
          <div className={`flex items-center gap-3 mt-1 text-[10px] ${isDark ? 'text-gray-600 dark:text-gray-300' : 'text-gray-500 dark:text-gray-400'}`}>
            <span className="uppercase font-medium">{chart_type}</span>
            {config.row_count != null && <span>{config.row_count} registros</span>}
          </div>
        </div>
        {/* Download / Print buttons */}
        <div className="flex items-center gap-1 flex-shrink-0 ml-2">
          <button
            onClick={handleDownload}
            title="Descargar PNG"
            className={`p-1.5 rounded-lg transition-colors ${isDark ? 'hover:bg-gray-700 text-gray-500 dark:text-gray-400 hover:text-gray-200' : 'hover:bg-gray-100 text-gray-500 dark:text-gray-400 hover:text-gray-700'}`}
          >
            <svg xmlns="http://www.w3.org/2000/svg" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/></svg>
          </button>
          <button
            onClick={handlePrint}
            title="Imprimir"
            className={`p-1.5 rounded-lg transition-colors ${isDark ? 'hover:bg-gray-700 text-gray-500 dark:text-gray-400 hover:text-gray-200' : 'hover:bg-gray-100 text-gray-500 dark:text-gray-400 hover:text-gray-700'}`}
          >
            <svg xmlns="http://www.w3.org/2000/svg" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><polyline points="6 9 6 2 18 2 18 9"/><path d="M6 18H4a2 2 0 0 1-2-2v-5a2 2 0 0 1 2-2h16a2 2 0 0 1 2 2v5a2 2 0 0 1-2 2h-2"/><rect x="6" y="14" width="12" height="8"/></svg>
          </button>
        </div>
      </div>

      {/* Chart */}
      <div ref={chartRef} className="w-full" style={{ height: chart_type === 'pie' ? 280 : 260 }}>
        <ResponsiveContainer width="100%" height="100%">
          {renderChart()}
        </ResponsiveContainer>
      </div>
    </div>
  )
}
