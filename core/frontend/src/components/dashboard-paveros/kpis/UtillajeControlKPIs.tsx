/**
 * UtillajeControlKPIs.tsx
 * Panel KPIs para UTILLAJE_CONTROL en PaverOS Recambios.
 * ADR-004 Decisión 3: utillaje control tiene la MISMA vida útil que la pieza que se estampa.
 * ADR-004 Decisión 4: retirada AUTOMÁTICA cuando pieza se da de baja (EOP) — trigger TR_ProductsEopRetireFixtures.
 * ADR-004 Decisión 10: Quality_Hold default para utillajes nuevos.
 * ADR-004 Decisión 11: Quality_Hold también aplica a utillajes de control.
 */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Ruler, AlertTriangle, Calendar, Shield, ChevronRight, BadgeAlert } from 'lucide-react'
import { useCategoryData } from '../../../hooks/paveros/useCategoryKPIs'
import SectionErrorBoundary from '../../ui/SectionErrorBoundary'
import type { ControlFixture } from '../../../mocks/paverosDashboardMocks'

// ─── Subcomponentes ──────────────────────────────────────────────────────────

function StatCard({
  icon: Icon,
  label,
  value,
  color,
  alerta,
}: {
  icon: typeof Ruler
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
    orange: 'from-orange-500/20 to-orange-600/5 border-orange-500/30',
  }
  const iconColorsMap: Record<string, string> = {
    blue:   'text-blue-400',
    green:  'text-green-400',
    yellow: 'text-yellow-400',
    red:    'text-red-400',
    purple: 'text-purple-400',
    cyan:   'text-cyan-400',
    orange: 'text-orange-400',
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

type EmpresaBadgeProps = { empresa: ControlFixture['empresa'] }
function EmpresaBadge({ empresa }: EmpresaBadgeProps) {
  const colors: Record<ControlFixture['empresa'], string> = {
    Paver:   'bg-blue-500/20 text-blue-300',
    Relem:   'bg-green-500/20 text-green-300',
    Fontime: 'bg-purple-500/20 text-purple-300',
  }
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${colors[empresa]}`}>
      {empresa}
    </span>
  )
}

function calcularDiasRestantes(fecha: string): number {
  const hoy = new Date()
  const target = new Date(fecha)
  return Math.round((target.getTime() - hoy.getTime()) / (1000 * 60 * 60 * 24))
}

// ─── Componente principal ─────────────────────────────────────────────────────

export default function UtillajeControlKPIs() {
  const { t } = useTranslation()
  const [mostrarEop, setMostrarEop] = useState(false)

  const { items, isLoadingKpis, isLoadingItems } = useCategoryData('utillaje_control')
  const fixtures = items?.control_fixtures ?? []

  // Separar operativos y retirados por EOP
  const operativos = fixtures.filter(f => f.operativo && !f.eop_date)
  const eopDetectados = fixtures.filter(f => f.eop_date)
  const enCalibracion = fixtures.filter(f => f.en_calibracion && f.operativo)
  const qualityHoldPendientes = fixtures.filter(f => f.quality_hold && f.operativo)

  const proximosCalibracion30d = fixtures.filter(f => {
    if (!f.operativo || f.en_calibracion) return false
    const dias = calcularDiasRestantes(f.fecha_proxima_calibracion)
    return dias >= 0 && dias <= 30
  })

  const fixturesMostrados = mostrarEop
    ? fixtures
    : fixtures.filter(f => !f.eop_date)

  return (
    <SectionErrorBoundary fallbackTitle={t('paveros.utillaje.errorCargando', 'Error cargando utillajes de control')}>
      <div className="space-y-6">
        {/* Cabecera */}
        <div className="flex items-center gap-3">
          <Ruler size={22} className="text-purple-400" />
          <div>
            <h2 className="text-lg font-bold text-white">
              {t('paveros.utillaje.titulo', 'Utillaje de Control')}
            </h2>
            <p className="text-xs text-gray-500 dark:text-gray-400">
              {t('paveros.utillaje.subtitulo',
                'Vida útil = vida de la pieza vinculada — ADR-004 §3, §4, §10')}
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
          <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-5 gap-4">
            <StatCard
              icon={Ruler}
              label={t('paveros.utillaje.kpiOperativos', 'Total operativos')}
              value={operativos.length}
              color="blue"
            />
            <StatCard
              icon={Calendar}
              label={t('paveros.utillaje.kpiEnCalibracion', 'En calibración')}
              value={enCalibracion.length}
              color={enCalibracion.length > 0 ? 'yellow' : 'green'}
            />
            <StatCard
              icon={AlertTriangle}
              label={t('paveros.utillaje.kpiProximosCalibracion', 'Prox. calibración (<30d)')}
              value={proximosCalibracion30d.length}
              color={proximosCalibracion30d.length > 0 ? 'orange' : 'green'}
              alerta={proximosCalibracion30d.length > 0}
            />
            <StatCard
              icon={BadgeAlert}
              label={t('paveros.utillaje.kpiEopDetectados', 'EOP detectados')}
              value={eopDetectados.length}
              color={eopDetectados.length > 0 ? 'red' : 'green'}
              alerta={eopDetectados.length > 0}
            />
            <StatCard
              icon={Shield}
              label={t('paveros.utillaje.kpiQualityHold', 'Quality_Hold pend.')}
              value={qualityHoldPendientes.length}
              color={qualityHoldPendientes.length > 0 ? 'red' : 'green'}
              alerta={qualityHoldPendientes.length > 0}
            />
          </div>
        )}

        {/* Alerta EOP (TR_ProductsEopRetireFixtures) */}
        {eopDetectados.length > 0 && (
          <div className="bg-red-900/30 border border-red-500/40 rounded-xl p-4">
            <div className="flex items-center gap-3 mb-2">
              <BadgeAlert className="text-red-400 flex-shrink-0" size={22} />
              <p className="font-semibold text-red-300">
                {eopDetectados.length} {t('paveros.utillaje.alertaEopTitle', 'utillajes afectados por EOP')}
              </p>
            </div>
            <p className="text-sm text-red-400 mb-3">
              {t('paveros.utillaje.alertaEopDesc',
                'Trigger TR_ProductsEopRetireFixtures activo. Pieza vinculada declarada obsoleta. Requiere confirmación de archivo por Ingeniería.')}
            </p>
            <div className="space-y-2">
              {eopDetectados.map(f => (
                <div key={f.id} className="flex items-center gap-2 text-sm">
                  <span className="font-mono text-red-300">{f.codigo}</span>
                  <span className="text-gray-600 dark:text-gray-300">—</span>
                  <span className="text-gray-500 dark:text-gray-400">{f.descripcion}</span>
                  <EmpresaBadge empresa={f.empresa} />
                  {f.eop_date && (
                    <span className="text-red-500 text-xs ml-auto">
                      EOP: {f.eop_date}
                    </span>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}

        {/* Alerta Quality_Hold */}
        {qualityHoldPendientes.length > 0 && (
          <div className="bg-amber-900/30 border border-amber-500/40 rounded-xl p-4 flex items-center gap-3">
            <Shield className="text-amber-400 flex-shrink-0" size={20} />
            <div>
              <p className="font-semibold text-amber-300 text-sm">
                {qualityHoldPendientes.length} {t('paveros.utillaje.alertaQhTitle', 'utillajes en Quality_Hold — pendientes de liberación')}
              </p>
              <p className="text-xs text-amber-400 mt-0.5">
                {t('paveros.utillaje.alertaQhDesc',
                  'Bloqueados hasta certificado de Calidad. ADR-004 §10, §11.')}
              </p>
            </div>
          </div>
        )}

        {/* Tabla utillajes vinculados a pieza */}
        <div>
          <div className="flex items-center gap-3 mb-3">
            <h3 className="text-sm font-medium text-gray-300">
              {t('paveros.utillaje.tablaVinculados', 'Utillajes vinculados a pieza')}
            </h3>
            <label className="flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400 cursor-pointer ml-auto">
              <input
                type="checkbox"
                checked={mostrarEop}
                onChange={e => setMostrarEop(e.target.checked)}
                className="rounded border-gray-600 bg-gray-800"
              />
              {t('paveros.utillaje.mostrarEop', 'Mostrar EOP/retirados')}
            </label>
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
                      {t('paveros.utillaje.colCodigo', 'Código')}
                    </th>
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                      {t('paveros.utillaje.colCliente', 'Cliente')}
                    </th>
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                      {t('paveros.utillaje.colEmpresa', 'Empresa')}
                    </th>
                    <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.utillaje.colEstado', 'Estado')}
                    </th>
                    <th className="text-right px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {t('paveros.utillaje.colCalibracion', 'Prox. calibración')}
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-800/50">
                  {fixturesMostrados.map((f: ControlFixture) => {
                    const diasCalibracion = calcularDiasRestantes(f.fecha_proxima_calibracion)
                    const calibracionUrgente = !f.en_calibracion && diasCalibracion <= 30 && diasCalibracion >= 0
                    const esEop = Boolean(f.eop_date)

                    return (
                      <tr
                        key={f.id}
                        className={`hover:bg-gray-800/30 transition-colors ${esEop ? 'opacity-60 bg-red-900/5' : ''}`}
                      >
                        <td className="px-4 py-3">
                          <span className="font-mono text-xs text-gray-300">{f.codigo}</span>
                          <div className="text-xs text-gray-600 dark:text-gray-300 mt-0.5 hidden md:block">{f.pieza_vinculada}</div>
                        </td>
                        <td className="px-4 py-3 text-xs text-gray-500 dark:text-gray-400 hidden md:table-cell">
                          {f.cliente}
                        </td>
                        <td className="px-4 py-3 hidden md:table-cell">
                          <EmpresaBadge empresa={f.empresa} />
                        </td>
                        <td className="px-4 py-3">
                          <div className="flex flex-col gap-1">
                            {esEop && (
                              <span className="px-2 py-0.5 rounded-full text-xs font-medium bg-red-500/20 text-red-300">
                                EOP
                              </span>
                            )}
                            {f.en_calibracion && !esEop && (
                              <span className="px-2 py-0.5 rounded-full text-xs font-medium bg-yellow-500/20 text-yellow-300">
                                {t('paveros.utillaje.enCalibracion', 'Calibración')}
                              </span>
                            )}
                            {f.quality_hold && !esEop && (
                              <span className="px-2 py-0.5 rounded-full text-xs font-medium bg-amber-500/20 text-amber-300">
                                Q-Hold
                              </span>
                            )}
                            {f.operativo && !f.en_calibracion && !f.quality_hold && !esEop && (
                              <span className="px-2 py-0.5 rounded-full text-xs font-medium bg-green-500/20 text-green-300">
                                {t('paveros.utillaje.operativo', 'Operativo')}
                              </span>
                            )}
                          </div>
                        </td>
                        <td className="px-4 py-3 text-right">
                          {esEop ? (
                            <span className="text-xs text-red-500">
                              {t('paveros.utillaje.retiradaEop', 'EOP {fecha}').replace('{fecha}', f.eop_date ?? '')}
                            </span>
                          ) : f.en_calibracion ? (
                            <span className="text-xs text-yellow-400">
                              {t('paveros.utillaje.enCalibracionAhora', 'En calibración')}
                            </span>
                          ) : (
                            <span className={`text-xs ${calibracionUrgente ? 'text-orange-400 font-medium' : 'text-gray-500 dark:text-gray-400'}`}>
                              {calibracionUrgente ? `${diasCalibracion}d` : f.fecha_proxima_calibracion}
                            </span>
                          )}
                        </td>
                      </tr>
                    )
                  })}
                  {fixturesMostrados.length === 0 && (
                    <tr>
                      <td colSpan={5} className="text-center py-8 text-gray-600 dark:text-gray-300">
                        {t('paveros.utillaje.sinResultados', 'No hay utillajes')}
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
          {t('paveros.utillaje.notaAdr',
            'ADR-004 §3, §4 — Vida útil = vida pieza vinculada. EOP retira automáticamente (TR_ProductsEopRetireFixtures).')}
        </p>
      </div>
    </SectionErrorBoundary>
  )
}
