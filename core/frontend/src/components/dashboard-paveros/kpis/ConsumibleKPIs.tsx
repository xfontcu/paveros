/**
 * ConsumibleKPIs.tsx
 * Panel KPIs para la categoría CONSUMIBLE en PaverOS Recambios.
 * ADR-004 Decisión 5: consumibles DIRECTOS (lote fabricante) vs INDIRECTOS (lote compra).
 * ADR-004 Decisión 8: 4 estados — recibido/abierto/agotado/caducado.
 * ADR-004 Decisión 11: Quality_Hold aplica a consumibles directos.
 * Trigger TR_PreventUseOfExpired: los caducados se resaltan en rojo como alerta crítica.
 */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Droplets, AlertTriangle, Package, Euro, Calendar, ChevronRight } from 'lucide-react'
import { useCategoryData } from '../../../hooks/paveros/useCategoryKPIs'
import SectionErrorBoundary from '../../ui/SectionErrorBoundary'
import type { ConsumableBatch, EstadoConsumible, SubtipoConsumible } from '../../../mocks/paverosDashboardMocks'

// ─── Constantes de estilos ──────────────────────────────────────────────────

const ESTADO_COLORS: Record<EstadoConsumible, string> = {
  recibido:  'bg-blue-500/20 text-blue-300',
  abierto:   'bg-green-500/20 text-green-300',
  agotado:   'bg-gray-500/20 text-gray-400',
  caducado:  'bg-red-500/20 text-red-300',
}

const SUBTIPO_COLORS: Record<SubtipoConsumible, string> = {
  directo:   'bg-purple-500/20 text-purple-300',
  indirecto: 'bg-cyan-500/20 text-cyan-300',
}

// ─── Subcomponentes ──────────────────────────────────────────────────────────

function StatCard({
  icon: Icon,
  label,
  value,
  color,
  alerta,
}: {
  icon: typeof Droplets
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
  }
  const iconColorsMap: Record<string, string> = {
    blue:   'text-blue-400',
    green:  'text-green-400',
    yellow: 'text-yellow-400',
    red:    'text-red-400',
    purple: 'text-purple-400',
    cyan:   'text-cyan-400',
  }

  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colorsMap[color] ?? colorsMap.blue} ${alerta ? 'ring-1 ring-red-500/50' : ''}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColorsMap[color] ?? 'text-gray-500 dark:text-gray-400'} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
        {alerta && <AlertTriangle size={14} className="text-red-400 ml-auto" />}
      </div>
      <div className="mt-2 text-2xl font-bold text-white">{value}</div>
    </div>
  )
}

function EstadoBadge({ estado }: { estado: EstadoConsumible }) {
  const { t } = useTranslation()
  const labels: Record<EstadoConsumible, string> = {
    recibido: t('paveros.consumible.estadoRecibido', 'Recibido'),
    abierto:  t('paveros.consumible.estadoAbierto', 'Abierto'),
    agotado:  t('paveros.consumible.estadoAgotado', 'Agotado'),
    caducado: t('paveros.consumible.estadoCaducado', 'Caducado'),
  }
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${ESTADO_COLORS[estado]}`}>
      {labels[estado]}
    </span>
  )
}

function SubtipoBadge({ subtipo }: { subtipo: SubtipoConsumible }) {
  const { t } = useTranslation()
  const labels: Record<SubtipoConsumible, string> = {
    directo:   t('paveros.consumible.subtipoDirecto', 'Directo'),
    indirecto: t('paveros.consumible.subtipoIndirecto', 'Indirecto'),
  }
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${SUBTIPO_COLORS[subtipo]}`}>
      {labels[subtipo]}
    </span>
  )
}

function calcularDiasCaducidad(fecha: string | null): number | null {
  if (!fecha) return null
  const hoy = new Date()
  const caducidad = new Date(fecha)
  return Math.round((caducidad.getTime() - hoy.getTime()) / (1000 * 60 * 60 * 24))
}

// ─── Componente principal ────────────────────────────────────────────────────

export default function ConsumibleKPIs() {
  const { t } = useTranslation()
  const [filtroEstado, setFiltroEstado] = useState<EstadoConsumible | 'all'>('all')
  const [filtroSubtipo, setFiltroSubtipo] = useState<SubtipoConsumible | 'all'>('all')

  const { kpis, items, isLoadingKpis, isLoadingItems } = useCategoryData('consumible')
  const lotes = items?.consumable_batches ?? []

  // Filtrado local
  const lotesFiltrados = lotes.filter(l => {
    if (filtroEstado !== 'all' && l.estado !== filtroEstado) return false
    if (filtroSubtipo !== 'all' && l.subtipo !== filtroSubtipo) return false
    return true
  })

  const lotesCaducados = lotes.filter(l => l.estado === 'caducado').length
  const lotesProximosCaducidad = lotes.filter(l => {
    const dias = calcularDiasCaducidad(l.fecha_caducidad)
    return dias !== null && dias >= 0 && dias <= 30 && l.estado !== 'caducado'
  }).length

  const consumoMensualEur = typeof kpis?.extra?.consumo_mensual_eur === 'number'
    ? kpis.extra.consumo_mensual_eur
    : 0

  return (
    <SectionErrorBoundary fallbackTitle={t('paveros.consumible.errorCargando', 'Error cargando consumibles')}>
      <div className="space-y-6">
        {/* Cabecera */}
        <div className="flex items-center gap-3">
          <Droplets size={22} className="text-cyan-400" />
          <div>
            <h2 className="text-lg font-bold text-white">
              {t('paveros.consumible.titulo', 'Consumibles')}
            </h2>
            <p className="text-xs text-gray-500 dark:text-gray-400">
              {t('paveros.consumible.subtitulo',
                'Directos (lote fabricante) + Indirectos (lote compra) — ADR-004 §5, §8')}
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
              icon={Package}
              label={t('paveros.consumible.kpiLotesActivos', 'Lotes activos')}
              value={kpis?.total ?? '-'}
              color="blue"
            />
            <StatCard
              icon={Calendar}
              label={t('paveros.consumible.kpiProximosCaducidad', 'Prox. caducidad (<30d)')}
              value={lotesProximosCaducidad}
              color={lotesProximosCaducidad > 0 ? 'yellow' : 'green'}
              alerta={lotesProximosCaducidad > 0}
            />
            <StatCard
              icon={AlertTriangle}
              label={t('paveros.consumible.kpiCaducados', 'Caducados')}
              value={lotesCaducados}
              color={lotesCaducados > 0 ? 'red' : 'green'}
              alerta={lotesCaducados > 0}
            />
            <StatCard
              icon={Euro}
              label={t('paveros.consumible.kpiConsumoMensual', 'Consumo mensual')}
              value={consumoMensualEur > 0 ? `${consumoMensualEur.toFixed(0)} EUR` : '-'}
              color="purple"
            />
          </div>
        )}

        {/* Alerta TR_PreventUseOfExpired */}
        {lotesCaducados > 0 && (
          <div className="bg-red-900/30 border border-red-500/40 rounded-xl p-4 flex items-center gap-3">
            <AlertTriangle className="text-red-400 flex-shrink-0" size={22} />
            <div>
              <p className="font-semibold text-red-300">
                {lotesCaducados} {t('paveros.consumible.alertaCaducadosTitle', 'lotes caducados en almacén')}
              </p>
              <p className="text-sm text-red-400 mt-0.5">
                {t('paveros.consumible.alertaCaducadosDesc',
                  'Trigger TR_PreventUseOfExpired activo — uso bloqueado hasta retirada. Gestionar inmediatamente.')}
              </p>
            </div>
          </div>
        )}

        {/* Distribución Directo vs Indirecto */}
        <div className="grid grid-cols-2 gap-4">
          <div className="bg-purple-900/20 border border-purple-700/30 rounded-xl p-4">
            <p className="text-sm text-purple-300 font-medium">
              {t('paveros.consumible.directos', 'Directos (lote fabricante)')}
            </p>
            <p className="text-2xl font-bold text-white mt-1">
              {lotes.filter(l => l.subtipo === 'directo').length}
            </p>
            <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">
              {t('paveros.consumible.directosDesc', 'Con trazabilidad lote certificado fabricante')}
            </p>
          </div>
          <div className="bg-cyan-900/20 border border-cyan-700/30 rounded-xl p-4">
            <p className="text-sm text-cyan-300 font-medium">
              {t('paveros.consumible.indirectos', 'Indirectos (lote compra)')}
            </p>
            <p className="text-2xl font-bold text-white mt-1">
              {lotes.filter(l => l.subtipo === 'indirecto').length}
            </p>
            <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">
              {t('paveros.consumible.indirectosDesc', 'Referenciados por número de pedido interno')}
            </p>
          </div>
        </div>

        {/* Tabla lotes */}
        <div>
          <div className="flex items-center gap-3 mb-3 flex-wrap">
            <h3 className="text-sm font-medium text-gray-300">
              {t('paveros.consumible.tablaLotes', 'Últimos lotes recibidos')}
            </h3>
            {/* Filtro estado */}
            <select
              value={filtroEstado}
              onChange={e => setFiltroEstado(e.target.value as EstadoConsumible | 'all')}
              className="text-xs bg-gray-800 border border-gray-700 text-gray-300 rounded-lg px-2 py-1"
            >
              <option value="all">{t('paveros.consumible.filtroTodosEstados', 'Todos los estados')}</option>
              <option value="recibido">{t('paveros.consumible.estadoRecibido', 'Recibido')}</option>
              <option value="abierto">{t('paveros.consumible.estadoAbierto', 'Abierto')}</option>
              <option value="agotado">{t('paveros.consumible.estadoAgotado', 'Agotado')}</option>
              <option value="caducado">{t('paveros.consumible.estadoCaducado', 'Caducado')}</option>
            </select>
            {/* Filtro subtipo */}
            <select
              value={filtroSubtipo}
              onChange={e => setFiltroSubtipo(e.target.value as SubtipoConsumible | 'all')}
              className="text-xs bg-gray-800 border border-gray-700 text-gray-300 rounded-lg px-2 py-1"
            >
              <option value="all">{t('paveros.consumible.filtroTipos', 'Todos los tipos')}</option>
              <option value="directo">{t('paveros.consumible.subtipoDirecto', 'Directo')}</option>
              <option value="indirecto">{t('paveros.consumible.subtipoIndirecto', 'Indirecto')}</option>
            </select>
          </div>

          {isLoadingItems ? (
            <div className="space-y-2">
              {[...Array(3)].map((_, i) => (
                <div key={i} className="h-12 bg-gray-900/50 rounded-lg animate-pulse" />
              ))}
            </div>
          ) : (
            <div className="overflow-x-auto rounded-xl border border-gray-800">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-800 bg-gray-900/70">
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.consumible.colCodigo', 'Código')}
                    </th>
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                      {t('paveros.consumible.colDescripcion', 'Descripción')}
                    </th>
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.consumible.colTipo', 'Tipo')}
                    </th>
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.consumible.colEstado', 'Estado')}
                    </th>
                    <th className="text-right px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                      {t('paveros.consumible.colStock', 'Stock')}
                    </th>
                    <th className="text-right px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.consumible.colCaducidad', 'Caducidad')}
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-800/50">
                  {lotesFiltrados.map((lote: ConsumableBatch) => {
                    const diasCaducidad = calcularDiasCaducidad(lote.fecha_caducidad)
                    const esUrgente = diasCaducidad !== null && diasCaducidad <= 30 && lote.estado !== 'caducado'
                    const esCaducado = lote.estado === 'caducado'

                    return (
                      <tr
                        key={lote.id}
                        className={`hover:bg-gray-800/30 transition-colors ${esCaducado ? 'bg-red-900/10' : ''}`}
                      >
                        <td className="px-4 py-3 font-mono text-xs text-gray-300">
                          {lote.codigo}
                          <div className="text-gray-600 text-xs">{lote.lote_id}</div>
                        </td>
                        <td className="px-4 py-3 text-gray-300 hidden md:table-cell">
                          {lote.descripcion}
                        </td>
                        <td className="px-4 py-3">
                          <SubtipoBadge subtipo={lote.subtipo} />
                        </td>
                        <td className="px-4 py-3">
                          <EstadoBadge estado={lote.estado} />
                        </td>
                        <td className="px-4 py-3 text-right text-gray-300 hidden md:table-cell">
                          {lote.cantidad_actual}/{lote.cantidad_inicial} {lote.unidad}
                        </td>
                        <td className="px-4 py-3 text-right">
                          {lote.fecha_caducidad ? (
                            <span className={
                              esCaducado ? 'text-red-400 font-medium' :
                              esUrgente ? 'text-yellow-400 font-medium' :
                              'text-gray-500 dark:text-gray-400'
                            }>
                              {esCaducado
                                ? t('paveros.consumible.caducado', 'CADUCADO')
                                : diasCaducidad !== null
                                  ? `${diasCaducidad}d`
                                  : lote.fecha_caducidad}
                            </span>
                          ) : (
                            <span className="text-gray-600">
                              {t('paveros.consumible.sinCaducidad', 'N/A')}
                            </span>
                          )}
                        </td>
                      </tr>
                    )
                  })}
                  {lotesFiltrados.length === 0 && (
                    <tr>
                      <td colSpan={6} className="text-center py-8 text-gray-600 dark:text-gray-300">
                        {t('paveros.consumible.sinResultados', 'No hay lotes con estos filtros')}
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {/* Nota ADR-004 */}
        <p className="text-xs text-gray-600 flex items-center gap-1">
          <ChevronRight size={10} />
          {t('paveros.consumible.notaAdr',
            'ADR-004 §5, §8, §11 — Consumibles directos sujetos a Quality_Hold hasta liberación por Calidad')}
        </p>
      </div>
    </SectionErrorBoundary>
  )
}
