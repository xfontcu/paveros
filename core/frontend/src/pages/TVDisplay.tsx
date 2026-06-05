/**
 * TVDisplay — Migration 147 (45 Experts)
 * Pantalla TV para planta: OEE, OFs, máquinas, alertas.
 * Sin autenticación, auto-refresh cada 30s, fullscreen.
 * Rutas: /display/production, /display/quality, /display/maintenance
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useSearchParams } from 'react-router-dom'
import { Activity, AlertTriangle, Gauge, Wrench, Shield, RefreshCw } from 'lucide-react'

 
type R = Record<string, any>

const REFRESH_INTERVAL = 30_000

export default function TVDisplay() {
  const { t } = useTranslation()
  const [searchParams] = useSearchParams()
  const mode = searchParams.get('mode') || 'production'
  const [data, setData] = useState<R>({})
  const [lastUpdate, setLastUpdate] = useState('')
  const [error, setError] = useState('')

  const fetchData = useCallback(async () => {
    try {
      const res = await fetch(`/api/v1/display/${mode}`)
      if (!res.ok) throw new Error(`HTTP ${res.status}`)
      const json = await res.json()
      setData(json)
      setLastUpdate(new Date().toLocaleTimeString('es-ES'))
      setError('')
    } catch (e) {
      setError(String(e))
    }
  }, [mode])

  useEffect(() => {
    fetchData()
    const interval = setInterval(fetchData, REFRESH_INTERVAL)
    return () => clearInterval(interval)
  }, [fetchData])

  // Set document title based on mode
  document.title = mode === 'quality' ? t('tvDisplay.quality') : mode === 'maintenance' ? t('tvDisplay.maintenance') : t('tvDisplay.production')

  if (mode === 'quality') return <QualityDisplay data={data} lastUpdate={lastUpdate} error={error} />
  if (mode === 'maintenance') return <MaintenanceDisplay data={data} lastUpdate={lastUpdate} error={error} />
  return <ProductionDisplay data={data} lastUpdate={lastUpdate} error={error} />
}

function ProductionDisplay({ data, lastUpdate, error }: { data: R; lastUpdate: string; error: string }) {
  const { t } = useTranslation()
  const oee = data.oee || {}
  const ofs = data.manufacturing_orders || {}
  const machines = data.machines || {}
  const alerts = data.alerts || []

  return (
    <div className="min-h-screen bg-slate-950 text-white p-8">
      <Header title={t('tvDisplay.production', 'PRODUCCIÓN')} lastUpdate={lastUpdate} error={error} />

      <div className="grid grid-cols-4 gap-6 mt-8">
        <BigCard icon={<Gauge className="w-12 h-12" />} label="OEE" value={`${(oee.oee_pct || 0).toFixed(1)}%`}
          color={oeeColor(oee.oee_pct)} subtitle={`A:${(oee.availability_pct||0).toFixed(0)}% R:${(oee.performance_pct||0).toFixed(0)}% Q:${(oee.quality_pct||0).toFixed(0)}%`} />
        <BigCard icon={<Activity className="w-12 h-12" />} label={t('tvDisplay.ofActive', 'OFs Activas')} value={String(ofs.in_progress || 0)}
          color="text-blue-400" subtitle={t('tvDisplay.pending', `${ofs.pending || 0} pendientes`)} />
        <BigCard icon={<RefreshCw className="w-12 h-12" />} label={t('tvDisplay.machines', 'Máquinas')} value={`${machines.running || 0}/${machines.total || 0}`}
          color="text-emerald-400" subtitle={t('tvDisplay.machinesStopped', `${machines.stopped || 0} paradas, ${machines.maintenance || 0} mto`)} />
        <BigCard icon={<Gauge className="w-12 h-12" />} label={t('tvDisplay.strokes', 'Golpes hoy')} value={formatNum(oee.total_strokes)}
          color="text-amber-400" subtitle={t('tvDisplay.goodParts', `${formatNum(oee.good_parts)} piezas OK`)} />
      </div>

      {/* OEE Bar */}
      <div className="mt-8 bg-slate-900 rounded-2xl p-6">
        <div className="text-slate-400 text-lg mb-3">{t('tvDisplay.oeeGlobal', 'OEE Global')}</div>
        <div className="w-full bg-slate-800 rounded-full h-8 overflow-hidden">
          <div className={`h-full rounded-full ${oeeBarColor(oee.oee_pct)} transition-all duration-1000`}
            style={{ width: `${Math.min(oee.oee_pct || 0, 100)}%` }}>
            <span className="flex items-center justify-center h-full text-white font-bold text-lg">
              {(oee.oee_pct || 0).toFixed(1)}%
            </span>
          </div>
        </div>
      </div>

      {/* Alerts */}
      {alerts.length > 0 && (
        <div className="mt-8 bg-slate-900 rounded-2xl p-6">
          <div className="text-red-400 text-lg mb-3 flex items-center gap-2">
            <AlertTriangle className="w-6 h-6" /> {t('tvDisplay.recentAlerts', 'Alertas recientes')}
          </div>
          {alerts.map((a: R, i: number) => (
            <div key={i} className="py-2 border-b border-slate-800 text-sm text-slate-300">
              <span className="text-red-300 font-mono">{a.event_type}</span> — {String(a.created_at).slice(11, 19)}
            </div>
          ))}
        </div>
      )}
    </div>
  )
}

function QualityDisplay({ data, lastUpdate, error }: { data: R; lastUpdate: string; error: string }) {
  const { t } = useTranslation()
  const ncrs = data.nonconformities || {}
  return (
    <div className="min-h-screen bg-slate-950 text-white p-8">
      <Header title={t('tvDisplay.quality', 'CALIDAD')} lastUpdate={lastUpdate} error={error} />
      <div className="grid grid-cols-3 gap-6 mt-8">
        <BigCard icon={<Shield className="w-12 h-12" />} label={t('tvDisplay.ncrOpen', 'NCRs Abiertas')} value={String(ncrs.total_open || 0)}
          color={ncrs.critical > 0 ? 'text-red-400' : 'text-amber-400'} subtitle={t('tvDisplay.critical', `${ncrs.critical || 0} críticas`)} />
        <BigCard icon={<AlertTriangle className="w-12 h-12" />} label={t('tvDisplay.spcViolations', 'SPC Violaciones')} value={String(data.spc_violations || 0)}
          color={(data.spc_violations || 0) > 0 ? 'text-red-400' : 'text-emerald-400'} subtitle={t('tvDisplay.westernElectric', 'Western Electric')} />
        <BigCard icon={<Activity className="w-12 h-12" />} label={t('tvDisplay.inspectionPending', 'Inspecciónes Pend.')} value={String(data.pending_inspections || 0)}
          color="text-blue-400" subtitle={t('tvDisplay.incomingQuality', 'Incoming quality')} />
      </div>
    </div>
  )
}

function MaintenanceDisplay({ data, lastUpdate, error }: { data: R; lastUpdate: string; error: string }) {
  const { t } = useTranslation()
  const wos = data.work_orders || {}
  return (
    <div className="min-h-screen bg-slate-950 text-white p-8">
      <Header title={t('tvDisplay.maintenance', 'MANTENIMIENTO')} lastUpdate={lastUpdate} error={error} />
      <div className="grid grid-cols-3 gap-6 mt-8">
        <BigCard icon={<Wrench className="w-12 h-12" />} label={t('tvDisplay.otOpen', 'OTs Abiertas')} value={String(wos.total_open || 0)}
          color="text-amber-400" subtitle={t('tvDisplay.urgent', `${wos.urgent || 0} urgentes`)} />
        <BigCard icon={<AlertTriangle className="w-12 h-12" />} label={t('tvDisplay.lowStock', 'Stock bajo')} value={String(data.low_stock_components || 0)}
          color={(data.low_stock_components || 0) > 5 ? 'text-red-400' : 'text-emerald-400'} subtitle={t('tvDisplay.componentsMin', 'Componentes bajo mín.')} />
        <BigCard icon={<Activity className="w-12 h-12" />} label={t('tvDisplay.diesMto', 'Troqueles Mto')} value={String(data.dies_maintenance_due || 0)}
          color={(data.dies_maintenance_due || 0) > 0 ? 'text-amber-400' : 'text-emerald-400'} subtitle={t('tvDisplay.maintenancePending', 'Mantenimiento pendiente')} />
      </div>
    </div>
  )
}

function Header({ title, lastUpdate, error }: { title: string; lastUpdate: string; error: string }) {
  const { t } = useTranslation()
  return (
    <div className="flex items-center justify-between">
      <div className="flex items-center gap-4">
        <div className="text-4xl font-black tracking-wider">PAVER</div>
        <div className="text-2xl font-bold text-slate-400">|</div>
        <div className="text-3xl font-bold">{title}</div>
      </div>
      <div className="text-right">
        <div className="text-5xl font-mono font-bold">{new Date().toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })}</div>
        <div className="text-sm text-slate-500">{error ? <span className="text-red-400">{error}</span> : t('tvDisplay.updated', `Actualizado: ${lastUpdate}`)}</div>
      </div>
    </div>
  )
}

function BigCard({ icon, label, value, color, subtitle }: { icon: React.ReactNode; label: string; value: string; color: string; subtitle: string }) {
  return (
    <div className="bg-slate-900 rounded-2xl p-8 flex flex-col items-center">
      <div className={color}>{icon}</div>
      <div className="text-slate-400 text-lg mt-4">{label}</div>
      <div className={`text-6xl font-black mt-2 ${color}`}>{value}</div>
      <div className="text-slate-500 text-sm mt-2">{subtitle}</div>
    </div>
  )
}

function oeeColor(pct: number) {
  if (!pct) return 'text-slate-500'
  if (pct >= 85) return 'text-emerald-400'
  if (pct >= 65) return 'text-amber-400'
  return 'text-red-400'
}

function oeeBarColor(pct: number) {
  if (!pct) return 'bg-slate-600'
  if (pct >= 85) return 'bg-emerald-500'
  if (pct >= 65) return 'bg-amber-500'
  return 'bg-red-500'
}

function formatNum(n: number | undefined) {
  if (!n) return '0'
  return n.toLocaleString('es-ES')
}
