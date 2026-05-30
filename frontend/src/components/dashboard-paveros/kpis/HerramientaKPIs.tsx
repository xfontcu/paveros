/**
 * HerramientaKPIs.tsx
 * Panel KPIs para la categoría HERRAMIENTA en PaverOS Recambios.
 * ADR-004 Decisión 6: 3 estados únicos — comprado/afilado/desechado.
 * ADR-004 Decisión 7: stock agregado, preparado para código único individual futuro.
 * ADR-004 Decisión 11: Quality_Hold aplica a herramientas de calibre.
 */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Wrench, AlertTriangle, BarChart3, Euro, ChevronRight } from 'lucide-react'
import { useCategoryData } from '../../../hooks/paveros/useCategoryKPIs'
import SectionErrorBoundary from '../../ui/SectionErrorBoundary'
import type { Tool, EstadoHerramienta } from '../../../mocks/paverosDashboardMocks'

// ─── Constantes de estilos ───────────────────────────────────────────────────

const ESTADO_COLORS: Record<EstadoHerramienta, string> = {
  comprado:  'bg-blue-500/20 text-blue-300',
  afilado:   'bg-yellow-500/20 text-yellow-300',
  desechado: 'bg-gray-500/20 text-gray-500',
}

// ─── Subcomponentes ──────────────────────────────────────────────────────────

function StatCard({
  icon: Icon,
  label,
  value,
  color,
  alerta,
}: {
  icon: typeof Wrench
  label: string
  value: string | number
  color: string
  alerta?: boolean
}) {
  const colorsMap: Record<string, string> = {
    blue:   'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    green:  'from-green-500/20 to-green-600/5 border-green-500/30',
    yellow: 'from-yellow-500/20 to-yellow-600/5 border-yellow-500/30',
    red:    'from-red-500/20 to-red-600/5 border-red-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
    cyan:   'from-cyan-500/20 to-cyan-600/5 border-cyan-500/30',
    gray:   'from-gray-500/20 to-gray-600/5 border-gray-500/30',
  }
  const iconColorsMap: Record<string, string> = {
    blue:   'text-blue-400',
    green:  'text-green-400',
    yellow: 'text-yellow-400',
    red:    'text-red-400',
    purple: 'text-purple-400',
    cyan:   'text-cyan-400',
    gray:   'text-gray-400',
  }

  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colorsMap[color] ?? colorsMap.blue} ${alerta ? 'ring-1 ring-yellow-500/50' : ''}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColorsMap[color] ?? 'text-gray-500 dark:text-gray-400'} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
        {alerta && <AlertTriangle size={14} className="text-yellow-400 ml-auto" />}
      </div>
      <div className="mt-2 text-2xl font-bold text-white">{value}</div>
    </div>
  )
}

function EstadoBadge({ estado }: { estado: EstadoHerramienta }) {
  const { t } = useTranslation()
  const labels: Record<EstadoHerramienta, string> = {
    comprado:  t('paveros.herramienta.estadoComprado', 'Comprado'),
    afilado:   t('paveros.herramienta.estadoAfilado', 'Afilado'),
    desechado: t('paveros.herramienta.estadoDesechado', 'Desechado'),
  }
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${ESTADO_COLORS[estado]}`}>
      {labels[estado]}
    </span>
  )
}

function BarraVidaUtil({ acumulados, maximo }: { acumulados: number; maximo: number }) {
  if (maximo === 0) return <span className="text-xs text-gray-600">N/A</span>
  const pct = Math.min(100, (acumulados / maximo) * 100)
  const color = pct >= 90 ? 'bg-red-500' : pct >= 70 ? 'bg-yellow-500' : 'bg-green-500'

  return (
    <div className="flex items-center gap-2">
      <div className="flex-1 bg-gray-700 rounded-full h-1.5 min-w-12">
        <div className={`h-1.5 rounded-full ${color}`} style={{ width: `${pct}%` }} />
      </div>
      <span className="text-xs text-gray-500 dark:text-gray-400 whitespace-nowrap">
        {acumulados}/{maximo}
      </span>
    </div>
  )
}

// ─── Componente principal ─────────────────────────────────────────────────────

export default function HerramientaKPIs() {
  const { t } = useTranslation()
  const [filtroEstado, setFiltroEstado] = useState<EstadoHerramienta | 'all'>('all')

  const { kpis, items, isLoadingKpis, isLoadingItems } = useCategoryData('herramienta')
  const herramientas = items?.tools ?? []

  // Filtrado local (desechadas ocultas por defecto a menos que se seleccionen)
  const herramientasFiltradas = herramientas.filter(h => {
    if (filtroEstado !== 'all') return h.estado === filtroEstado
    return h.estado !== 'desechado'   // por defecto no mostrar desechadas
  })

  const enUso = herramientas.filter(h => h.en_uso && h.estado !== 'desechado').length
  const afiladosPendientes = herramientas.filter(
    h => h.estado === 'afilado' && (h.afilados_acumulados / Math.max(h.afilados_max_esperados, 1)) >= 0.8
  ).length
  const desechadasMes = typeof kpis?.extra?.desechadas_mes === 'number' ? kpis.extra.desechadas_mes : 0
  const costeAfiladoPromedio = typeof kpis?.extra?.coste_afilado_promedio_eur === 'number'
    ? kpis.extra.coste_afilado_promedio_eur
    : 0

  // Herramientas más usadas: ordenar por afilados acumulados desc
  const masUsadas = [...herramientas]
    .filter(h => h.afilados_max_esperados > 0)
    .sort((a, b) => b.afilados_acumulados - a.afilados_acumulados)
    .slice(0, 5)

  return (
    <SectionErrorBoundary fallbackTitle={t('paveros.herramienta.errorCargando', 'Error cargando herramientas')}>
      <div className="space-y-6">
        {/* Cabecera */}
        <div className="flex items-center gap-3">
          <Wrench size={22} className="text-yellow-400" />
          <div>
            <h2 className="text-lg font-bold text-white">
              {t('paveros.herramienta.titulo', 'Herramientas')}
            </h2>
            <p className="text-xs text-gray-500 dark:text-gray-400">
              {t('paveros.herramienta.subtitulo',
                '3 estados: comprado / afilado / desechado — ADR-004 §6, §7')}
            </p>
          </div>
        </div>

        {/* KPIs */}
        {isLoadingKpis ? (
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            {[...Array(4)].map((_, i) => (
              <div key={i} className="rounded-xl border border-gray-800 bg-gray-900/50 h-20 animate-pulse" />
            ))}
          </div>
        ) : (
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            <StatCard
              icon={Wrench}
              label={t('paveros.herramienta.kpiTotal', 'Stock total')}
              value={kpis?.total ?? '-'}
              color="blue"
            />
            <StatCard
              icon={BarChart3}
              label={t('paveros.herramienta.kpiEnUso', 'En uso')}
              value={enUso}
              color="green"
            />
            <StatCard
              icon={AlertTriangle}
              label={t('paveros.herramienta.kpiAfiladosPendientes', 'Afilados urgentes')}
              value={afiladosPendientes}
              color={afiladosPendientes > 0 ? 'yellow' : 'green'}
              alerta={afiladosPendientes > 0}
            />
            <StatCard
              icon={Euro}
              label={t('paveros.herramienta.kpiCosteAfilado', 'Coste afilado prom.')}
              value={costeAfiladoPromedio > 0 ? `${costeAfiladoPromedio.toFixed(2)} EUR` : '-'}
              color="purple"
            />
          </div>
        )}

        {/* Desechadas este mes */}
        {desechadasMes > 0 && (
          <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-3 flex items-center gap-3">
            <span className="text-xs text-gray-600 dark:text-gray-300">
              {desechadasMes} {t('paveros.herramienta.desechadasMes', 'herramientas desechadas este mes')}
            </span>
          </div>
        )}

        {/* Top herramientas más usadas */}
        <div>
          <h3 className="text-sm font-medium text-gray-300 mb-3">
            {t('paveros.herramienta.tablaMasUsadas', 'Herramientas con más afilados acumulados')}
          </h3>
          {masUsadas.length > 0 && (
            <div className="overflow-x-auto rounded-xl border border-gray-800">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-800 bg-gray-900/70">
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.herramienta.colHerramienta', 'Herramienta')}
                    </th>
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.herramienta.colEstado', 'Estado')}
                    </th>
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                      {t('paveros.herramienta.colVidaUtil', 'Vida útil')}
                    </th>
                    <th className="text-right px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                      {t('paveros.herramienta.colUbicacion', 'Ubicación')}
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-800/50">
                  {masUsadas.map((h: Tool) => (
                    <tr key={h.id} className="hover:bg-gray-800/30 transition-colors">
                      <td className="px-4 py-3">
                        <span className="font-mono text-xs text-gray-300">{h.codigo}</span>
                        <div className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{h.descripcion}</div>
                      </td>
                      <td className="px-4 py-3">
                        <EstadoBadge estado={h.estado} />
                        {h.en_uso && (
                          <span className="ml-1 px-1.5 py-0.5 text-xs bg-green-900/30 text-green-400 rounded">
                            {t('paveros.herramienta.enUso', 'en uso')}
                          </span>
                        )}
                      </td>
                      <td className="px-4 py-3 hidden md:table-cell">
                        <BarraVidaUtil
                          acumulados={h.afilados_acumulados}
                          maximo={h.afilados_max_esperados}
                        />
                      </td>
                      <td className="px-4 py-3 text-right text-xs text-gray-600 dark:text-gray-300 hidden md:table-cell">
                        {h.ubicacion}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {/* Tabla completa con filtro */}
        <div>
          <div className="flex items-center gap-3 mb-3">
            <h3 className="text-sm font-medium text-gray-300">
              {t('paveros.herramienta.tablaCompleta', 'Inventario herramientas')}
            </h3>
            <select
              value={filtroEstado}
              onChange={e => setFiltroEstado(e.target.value as EstadoHerramienta | 'all')}
              className="text-xs bg-gray-800 border border-gray-700 text-gray-300 rounded-lg px-2 py-1"
            >
              <option value="all">{t('paveros.herramienta.filtroActivas', 'Activas (sin desechadas)')}</option>
              <option value="comprado">{t('paveros.herramienta.estadoComprado', 'Comprado')}</option>
              <option value="afilado">{t('paveros.herramienta.estadoAfilado', 'Afilado')}</option>
              <option value="desechado">{t('paveros.herramienta.estadoDesechado', 'Desechado')}</option>
            </select>
          </div>

          {isLoadingItems ? (
            <div className="space-y-2">
              {[...Array(4)].map((_, i) => (
                <div key={i} className="h-10 bg-gray-900/50 rounded-lg animate-pulse" />
              ))}
            </div>
          ) : (
            <div className="overflow-x-auto rounded-xl border border-gray-800">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-800 bg-gray-900/70">
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.herramienta.colCodigo', 'Código')}
                    </th>
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.herramienta.colEstado', 'Estado')}
                    </th>
                    <th className="text-right px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                      {t('paveros.herramienta.colAfilados', 'Afilados')}
                    </th>
                    <th className="text-right px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                      {t('paveros.herramienta.colCosteAfilado', 'Coste/afilado')}
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-800/50">
                  {herramientasFiltradas.map((h: Tool) => (
                    <tr
                      key={h.id}
                      className={`hover:bg-gray-800/30 transition-colors ${h.estado === 'desechado' ? 'opacity-50' : ''}`}
                    >
                      <td className="px-4 py-3">
                        <span className="font-mono text-xs text-gray-300">{h.codigo}</span>
                        <div className="text-xs text-gray-600 dark:text-gray-300">{h.descripcion}</div>
                      </td>
                      <td className="px-4 py-3">
                        <EstadoBadge estado={h.estado} />
                      </td>
                      <td className="px-4 py-3 text-right hidden md:table-cell">
                        {h.afilados_max_esperados > 0 ? (
                          <span className="text-xs text-gray-500 dark:text-gray-400">
                            {h.afilados_acumulados}/{h.afilados_max_esperados}
                          </span>
                        ) : (
                          <span className="text-xs text-gray-600">N/A</span>
                        )}
                      </td>
                      <td className="px-4 py-3 text-right hidden md:table-cell">
                        {h.coste_afilado_eur > 0 ? (
                          <span className="text-xs text-gray-500 dark:text-gray-400">{h.coste_afilado_eur.toFixed(2)} EUR</span>
                        ) : (
                          <span className="text-xs text-gray-600">—</span>
                        )}
                      </td>
                    </tr>
                  ))}
                  {herramientasFiltradas.length === 0 && (
                    <tr>
                      <td colSpan={4} className="text-center py-8 text-gray-600 dark:text-gray-300">
                        {t('paveros.herramienta.sinResultados', 'No hay herramientas con este filtro')}
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          )}
        </div>

        <p className="text-xs text-gray-600 flex items-center gap-1">
          <ChevronRight size={10} />
          {t('paveros.herramienta.notaAdr',
            'ADR-004 §6, §7 — Stock agregado. Código individual preparado para expansión futura (barcode)')}
        </p>
      </div>
    </SectionErrorBoundary>
  )
}
