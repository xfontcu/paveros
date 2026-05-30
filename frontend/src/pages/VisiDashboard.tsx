/**
 * VisiDashboard - PaverBD
 * Panel VISI con 3 secciones:
 *   Sincronizaciónes | Templates CAM | Ejecuciónes
 */
import { useMemo, useState, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  RefreshCw, Cpu, Play, CheckCircle, XCircle, Upload,
  FileCode, Monitor, Clock, Palette, ArrowRight, AlertTriangle,
} from 'lucide-react'
import { Link } from 'react-router-dom'
import { useVisiSyncs, useVisiTemplates, useVisiExecutions } from '../hooks/useApi'
import { visi, extractItems } from '../services/api'
import { usePermissions } from '../hooks/usePermissions'
import { useQueryClient } from '@tanstack/react-query'
import { Button, Card } from '../components/ui'
import clsx from 'clsx'

// ---- Types ----
interface VisiSync {
  id: string
  die_number?: string
  sync_type?: string
  sync_date?: string
  status: string
  [key: string]: unknown
}

interface VisiTemplate {
  id: string
  template_code: string
  machine_name?: string
  material_name?: string
  is_validated?: boolean
  description?: string
  [key: string]: unknown
}

interface VisiExecution {
  id: string
  component_name?: string
  template_code?: string
  machine_name?: string
  status: string
  cnc_program?: string
  created_at?: string
  [key: string]: unknown
}

// ---- Config ----
const syncStatusConfig: Record<string, { label: string; bg: string; text: string }> = {
  ok:      { label: 'OK',      bg: 'bg-green-900/60', text: 'text-green-300' },
  error:   { label: 'Error',   bg: 'bg-red-900/60',   text: 'text-red-300' },
  pending: { label: 'Pendiente', bg: 'bg-gray-700',   text: 'text-gray-400' },
  running: { label: 'En Curso', bg: 'bg-blue-900/60', text: 'text-blue-300' },
}

const execStatusConfig: Record<string, { label: string; bg: string; text: string }> = {
  completado: { label: 'Completado', bg: 'bg-green-900/60', text: 'text-green-300' },
  en_curso:   { label: 'En Curso',   bg: 'bg-blue-900/60',  text: 'text-blue-300' },
  error:      { label: 'Error',      bg: 'bg-red-900/60',   text: 'text-red-300' },
  pendiente:  { label: 'Pendiente',  bg: 'bg-gray-700',     text: 'text-gray-400' },
}

interface WkfAnalysis {
  success: boolean
  upload_path?: string
  filename?: string
  die_number?: string
  die_exists?: boolean
  die_info?: { id: string; die_number: string; description: string }
  components_found?: number
  valid_components?: number
  invalid_components?: number
  components?: WkfComponent[]
  strip_study?: Record<string, unknown>
  message?: string
  error?: string
}

interface WkfComponent {
  index: number
  body_name: string
  position_code: string
  component_type: string
  material: string
  hardness_hrc?: number
  quantity: number
  revision: string
  geometry: Record<string, unknown>
  machining_estimate?: Record<string, unknown>
  validation_issues?: string[]
}

export default function VisiDashboard() {
  const { t } = useTranslation()
  const { data: syncsRaw, isLoading: loadingSyncs } = useVisiSyncs()
  const { data: templatesRaw, isLoading: loadingTemplates } = useVisiTemplates()
  const { data: execsRaw, isLoading: loadingExecs } = useVisiExecutions()
  const { canWrite } = usePermissions()
  const [executingId, setExecutingId] = useState<string | null>(null)
  const qc = useQueryClient()

  // WKF Import state
  const [wkfAnalysis, setWkfAnalysis] = useState<WkfAnalysis | null>(null)
  const [wkfUploading, setWkfUploading] = useState(false)
  const [wkfImporting, setWkfImporting] = useState(false)
  const [wkfResult, setWkfResult] = useState<Record<string, unknown> | null>(null)

  const handleWkfUpload = useCallback(async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    setWkfUploading(true)
    setWkfAnalysis(null)
    setWkfResult(null)
    try {
      const result = await visi.uploadWkfAnalyze(file)
      setWkfAnalysis(result as WkfAnalysis)
    } catch (err) {
      setWkfAnalysis({ success: false, error: String(err) })
    } finally {
      setWkfUploading(false)
      e.target.value = ''
    }
  }, [])

  const handleWkfImport = useCallback(async () => {
    if (!wkfAnalysis?.components || !wkfAnalysis.die_number) return
    setWkfImporting(true)
    try {
      const result = await visi.uploadWkfImport({
        die_number: wkfAnalysis.die_number,
        upload_path: wkfAnalysis.upload_path,
        components: wkfAnalysis.components.filter(c => !c.validation_issues?.length),
        strip_study: wkfAnalysis.strip_study,
      })
      setWkfResult(result as Record<string, unknown>)
      setWkfAnalysis(null)
    } catch (err) {
      setWkfResult({ success: false, error: String(err) })
    } finally {
      setWkfImporting(false)
    }
  }, [wkfAnalysis])

  const handleExecuteTemplate = useCallback(async (templateId: string) => {
    if (!confirm(t('visiDashboard.executeTemplate'))) return
    setExecutingId(templateId)
    try {
      await visi.executeTemplate(templateId, {})
      qc.invalidateQueries({ queryKey: ['visi-executions'] })
    } catch {
      // silently handled
    } finally {
      setExecutingId(null)
    }
  }, [qc, t])

  const syncs = useMemo(() =>
    extractItems<VisiSync>(syncsRaw), [syncsRaw])

  const templates = useMemo(() =>
    extractItems<VisiTemplate>(templatesRaw), [templatesRaw])

  const execs = useMemo(() =>
    extractItems<VisiExecution>(execsRaw), [execsRaw])

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Cpu className="text-[#c8a96e]" size={28} />
        <h1 className="text-2xl font-bold text-gray-100">{t('visiDashboard.title')}</h1>
        <span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">
          CAM
        </span>
      </div>

      {/* Section 0: Importar WKF */}
      <Card title="Importar archivo WKF" icon={<Upload size={18} />}>
        <div className="space-y-4">
          <div className="flex items-center gap-4">
            <label className="flex items-center gap-2 px-4 py-2.5 rounded-lg bg-[#c8a96e]/10 text-[#c8a96e] hover:bg-[#c8a96e]/20 transition-colors text-sm font-medium cursor-pointer">
              <Upload size={16} />
              {wkfUploading ? t('visiDashboard.analyzing') : t('visiDashboard.selectWkfFile')}
              <input
                type="file"
                accept=".wkf"
                className="hidden"
                onChange={handleWkfUpload}
                disabled={wkfUploading}
              />
            </label>
            <span className="text-xs text-gray-600 dark:text-gray-300">
              {t('visiDashboard.selectWkfFileHint')}
            </span>
          </div>

          {/* Analysis result */}
          {wkfAnalysis && (
            <div className="bg-gray-900/50 rounded-lg border border-gray-700/50 p-4 space-y-3">
              {!wkfAnalysis.success ? (
                <div className="flex items-center gap-2 text-red-400">
                  <XCircle size={16} />
                  <span className="text-sm">{wkfAnalysis.error || t('visiDashboard.errorAnalyzingFile')}</span>
                </div>
              ) : (
                <>
                  <div className="flex items-center justify-between">
                    <div>
                      <span className="text-sm text-gray-200 font-medium">{wkfAnalysis.filename}</span>
                      <span className="ml-3 text-xs text-gray-600 dark:text-gray-300">
                        {t('visiDashboard.die')}: <span className={clsx('font-mono', wkfAnalysis.die_exists ? 'text-green-400' : 'text-red-400')}>
                          {wkfAnalysis.die_number || t('visiDashboard.notDetected')}
                        </span>
                        {wkfAnalysis.die_exists ? ` (${t('visiDashboard.existsInDb')})` : ` (${t('visiDashboard.notExistsInDb')})`}
                      </span>
                    </div>
                    <span className="text-xs text-gray-500 dark:text-gray-400">
                      {wkfAnalysis.components_found} componentes ({wkfAnalysis.valid_components} validos)
                    </span>
                  </div>

                  {!wkfAnalysis.die_exists && (
                    <div className="flex items-center gap-2 text-yellow-400 bg-yellow-900/20 rounded-lg p-2.5">
                      <AlertTriangle size={14} />
                      <span className="text-xs">{t('visiDashboard.dieNotExistWarning')}</span>
                    </div>
                  )}

                  {/* Components table */}
                  {wkfAnalysis.components && wkfAnalysis.components.length > 0 && (
                    <div className="overflow-x-auto max-h-64 overflow-y-auto">
                      <table className="w-full text-xs">
                        <thead className="sticky top-0 bg-gray-900">
                          <tr className="border-b border-gray-700/50">
                            <th className="text-left px-2 py-1.5 text-gray-600 dark:text-gray-300">#</th>
                            <th className="text-left px-2 py-1.5 text-gray-600 dark:text-gray-300">{t('visiDashboard.nameCol')}</th>
                            <th className="text-left px-2 py-1.5 text-gray-600 dark:text-gray-300">{t('visiDashboard.positionCol')}</th>
                            <th className="text-left px-2 py-1.5 text-gray-600 dark:text-gray-300">{t('visiDashboard.typeCol')}</th>
                            <th className="text-left px-2 py-1.5 text-gray-600 dark:text-gray-300">{t('visiDashboard.materialCol')}</th>
                            <th className="text-left px-2 py-1.5 text-gray-600 dark:text-gray-300">{t('visiDashboard.dimensionsCol')}</th>
                            <th className="text-left px-2 py-1.5 text-gray-600 dark:text-gray-300">{t('visiDashboard.statusCol')}</th>
                          </tr>
                        </thead>
                        <tbody>
                          {wkfAnalysis.components.map((comp) => {
                            const geom = comp.geometry || {}
                            const hasIssues = comp.validation_issues && comp.validation_issues.length > 0
                            return (
                              <tr key={comp.index} className={clsx(
                                'border-b border-gray-700/20',
                                hasIssues ? 'opacity-50' : 'hover:bg-gray-700/20'
                              )}>
                                <td className="px-2 py-1.5 text-gray-600 dark:text-gray-300">{comp.index + 1}</td>
                                <td className="px-2 py-1.5 text-gray-200 font-mono">{comp.body_name}</td>
                                <td className="px-2 py-1.5 text-gray-300">{comp.position_code}</td>
                                <td className="px-2 py-1.5 text-gray-300">{comp.component_type}</td>
                                <td className="px-2 py-1.5 text-gray-300">{comp.material || '-'}</td>
                                <td className="px-2 py-1.5 text-gray-500 dark:text-gray-400">
                                  {Number(geom.bbox_l_mm) || 0}x{Number(geom.bbox_w_mm) || 0}x{Number(geom.bbox_h_mm) || 0}
                                </td>
                                <td className="px-2 py-1.5">
                                  {hasIssues ? (
                                    <span className="text-yellow-400" title={comp.validation_issues?.join(', ')}>
                                      {comp.validation_issues?.join(', ')}
                                    </span>
                                  ) : (
                                    <CheckCircle size={14} className="text-green-400" />
                                  )}
                                </td>
                              </tr>
                            )
                          })}
                        </tbody>
                      </table>
                    </div>
                  )}

                  {/* Strip study */}
                  {wkfAnalysis.strip_study && (
                    <div className="text-xs text-gray-500 dark:text-gray-400 bg-gray-800/50 rounded p-2">
                      <span className="text-[#c8a96e] font-medium">Strip Study:</span>{' '}
                      {Object.entries(wkfAnalysis.strip_study).map(([k, v]) => `${k}=${v}`).join(' | ')}
                    </div>
                  )}

                  {/* Import button */}
                  <div className="flex items-center gap-3 pt-2">
                    <Button
                      variant="primary"
                      size="sm"
                      icon={<Upload size={14} />}
                      loading={wkfImporting}
                      disabled={!wkfAnalysis.die_exists || !wkfAnalysis.valid_components}
                      onClick={handleWkfImport}
                    >
                      {t('visiDashboard.importComponents', { count: wkfAnalysis.valid_components })}
                    </Button>
                    <Button
                      variant="secondary"
                      size="sm"
                      onClick={() => setWkfAnalysis(null)}
                    >
                      {t('visiDashboard.cancel')}
                    </Button>
                  </div>
                </>
              )}
            </div>
          )}

          {/* Import result */}
          {wkfResult && (
            <div className={clsx(
              'rounded-lg border p-4',
              wkfResult.success ? 'border-green-700/50 bg-green-900/20' : 'border-red-700/50 bg-red-900/20'
            )}>
              <div className="flex items-center gap-2 mb-2">
                {wkfResult.success ? (
                  <CheckCircle size={16} className="text-green-400" />
                ) : (
                  <XCircle size={16} className="text-red-400" />
                )}
                <span className={clsx('text-sm font-medium', wkfResult.success ? 'text-green-300' : 'text-red-300')}>
                  {String(wkfResult.message || (wkfResult.success ? t('visiDashboard.importCompleted') : t('visiDashboard.importError')))}
                </span>
              </div>
              {Array.isArray(wkfResult.summary) && (
                <div className="overflow-x-auto max-h-48 overflow-y-auto">
                  <table className="w-full text-xs">
                    <thead>
                      <tr className="border-b border-gray-700/50">
                        <th className="text-left px-2 py-1 text-gray-600 dark:text-gray-300">{t('visiDashboard.partCol')}</th>
                        <th className="text-left px-2 py-1 text-gray-600 dark:text-gray-300">Posicion</th>
                        <th className="text-left px-2 py-1 text-gray-600 dark:text-gray-300">Tipo</th>
                        <th className="text-left px-2 py-1 text-gray-600 dark:text-gray-300">Material</th>
                        <th className="text-left px-2 py-1 text-gray-600 dark:text-gray-300">Dimensiones</th>
                        <th className="text-left px-2 py-1 text-gray-600 dark:text-gray-300">Estado</th>
                      </tr>
                    </thead>
                    <tbody>
                      {(wkfResult.summary as Array<Record<string, string>>).map((item, idx) => (
                        <tr key={idx} className="border-b border-gray-700/20">
                          <td className="px-2 py-1 text-gray-200">{item.name}</td>
                          <td className="px-2 py-1 text-gray-300">{item.position || '-'}</td>
                          <td className="px-2 py-1 text-gray-300">{item.type || '-'}</td>
                          <td className="px-2 py-1 text-gray-300">{item.material || '-'}</td>
                          <td className="px-2 py-1 text-gray-500 dark:text-gray-400">{item.dimensions || '-'}</td>
                          <td className="px-2 py-1">
                            <span className={clsx(
                              'px-1.5 py-0.5 rounded text-xs',
                              item.status === 'importado' ? 'bg-green-900/60 text-green-300' :
                              item.status === 'saltado' ? 'bg-yellow-900/60 text-yellow-300' :
                              'bg-red-900/60 text-red-300'
                            )}>
                              {item.status}
                            </span>
                            {item.reason && <span className="ml-1 text-gray-600 dark:text-gray-300">({item.reason})</span>}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
              <Button
                variant="secondary"
                size="sm"
                className="mt-2"
                onClick={() => setWkfResult(null)}
              >
                {t('visiDashboard.close')}
              </Button>
            </div>
          )}
        </div>
      </Card>

      {/* Section 1: Sincronizaciónes recientes */}
      <Card title={`${t('visiDashboard.recentSyncs')} (${syncs.length})`} icon={<RefreshCw size={18} />}>
        {loadingSyncs ? (
          <div className="flex items-center justify-center py-8">
            <svg className="animate-spin h-6 w-6 text-[#c8a96e]" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : syncs.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('visiDashboard.noRecentSyncs')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700/50">
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiDashboard.die')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiDashboard.syncType')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiDashboard.date')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiDashboard.status')}</th>
                </tr>
              </thead>
              <tbody>
                {syncs.map((s, idx) => {
                  const stCfg = syncStatusConfig[s.status] || syncStatusConfig.pending
                  return (
                    <tr key={idx} className="border-b border-gray-700/20 hover:bg-gray-700/20 transition-colors">
                      <td className="px-3 py-2 font-mono text-gray-200">{s.die_number || '-'}</td>
                      <td className="px-3 py-2 text-gray-300">{s.sync_type || '-'}</td>
                      <td className="px-3 py-2 text-gray-500 dark:text-gray-400 text-xs">
                        {s.sync_date ? new Date(s.sync_date).toLocaleString('es-ES') : '-'}
                      </td>
                      <td className="px-3 py-2">
                        <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                          {stCfg.label}
                        </span>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      {/* Section 2: Templates CAM */}
      <div>
        <div className="flex items-center gap-2 mb-3">
          <FileCode className="text-[#c8a96e]" size={20} />
          <h2 className="text-lg font-semibold text-gray-200">{t('visiDashboard.camTemplates')} ({templates.length})</h2>
        </div>

        {loadingTemplates ? (
          <div className="flex items-center justify-center py-8">
            <svg className="animate-spin h-6 w-6 text-[#c8a96e]" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : templates.length === 0 ? (
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-8 text-center text-gray-600 dark:text-gray-300">
            <FileCode size={32} className="mx-auto mb-2 opacity-50" />
            <p className="text-sm">{t('visiDashboard.noTemplates')}</p>
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
            {templates.map((tmpl, idx) => (
              <div
                key={idx}
                className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5 hover:border-[#c8a96e]/30 transition-all"
              >
                <div className="flex items-start justify-between mb-3">
                  <h3 className="font-mono font-semibold text-gray-200 text-sm">{tmpl.template_code}</h3>
                  {tmpl.is_validated ? (
                    <CheckCircle size={16} className="text-green-400 flex-shrink-0" />
                  ) : (
                    <XCircle size={16} className="text-gray-600 flex-shrink-0" />
                  )}
                </div>

                <div className="space-y-1.5 text-xs text-gray-600 dark:text-gray-300 mb-4">
                  <div className="flex items-center gap-1.5">
                    <Monitor size={10} />
                    <span>{t('visiDashboard.machine')}: <span className="text-gray-300">{tmpl.machine_name || '-'}</span></span>
                  </div>
                  <div className="flex items-center gap-1.5">
                    <FileCode size={10} />
                    <span>{t('visiDashboard.material')}: <span className="text-gray-300">{tmpl.material_name || '-'}</span></span>
                  </div>
                  {tmpl.is_validated !== undefined && (
                    <div className="flex items-center gap-1.5">
                      {tmpl.is_validated ? (
                        <span className="text-green-400">{t('visiDashboard.validated')}</span>
                      ) : (
                        <span className="text-yellow-400">{t('visiDashboard.notValidated')}</span>
                      )}
                    </div>
                  )}
                </div>

                {tmpl.description && (
                  <p className="text-xs text-gray-600 dark:text-gray-300 mb-3 line-clamp-2">{tmpl.description}</p>
                )}

                {canWrite('gmao') && (
                  <Button
                    variant="primary"
                    size="sm"
                    icon={<Play size={12} />}
                    className="w-full"
                    loading={executingId === tmpl.id}
                    onClick={() => handleExecuteTemplate(tmpl.id)}
                  >
                    {t('visiDashboard.execute')}
                  </Button>
                )}
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Section 3: Estandares de Color */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5 hover:border-[#c8a96e]/30 transition-all">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-lg bg-[#c8a96e]/10 flex items-center justify-center">
              <Palette className="text-[#c8a96e]" size={20} />
            </div>
            <div>
              <h3 className="font-semibold text-gray-200">{t('visiDashboard.colorStandards')}</h3>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('visiDashboard.colorStandardsDesc')}</p>
            </div>
          </div>
          <Link
            to="/visi/colors"
            className="flex items-center gap-1.5 px-4 py-2 rounded-lg bg-[#c8a96e]/10 text-[#c8a96e] hover:bg-[#c8a96e]/20 transition-colors text-sm font-medium"
          >
            {t('visiDashboard.viewTable')}
            <ArrowRight size={14} />
          </Link>
        </div>
        <div className="mt-3 flex gap-4 text-xs text-gray-600 dark:text-gray-300">
          <span>Color 27 <span className="inline-block w-3 h-3 rounded" style={{backgroundColor: 'rgb(175,255,242)'}} /> = {t('visiDashboard.wireEdm')}</span>
          <span>Color 28 <span className="inline-block w-3 h-3 rounded" style={{backgroundColor: 'rgb(100,100,100)'}} /> = {t('visiDashboard.reference')}</span>
          <span>{t('visiDashboard.colors014VdwfCompatible')}</span>
        </div>
      </div>

      {/* Section 4: Ejecuciónes recientes */}
      <Card title={`${t('visiDashboard.recentExecutions')} (${execs.length})`} icon={<Clock size={18} />}>
        {loadingExecs ? (
          <div className="flex items-center justify-center py-8">
            <svg className="animate-spin h-6 w-6 text-[#c8a96e]" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : execs.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('visiDashboard.noRecentExecutions')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700/50">
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiDashboard.component')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiDashboard.template')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiDashboard.machine')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiDashboard.status')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">CNC</th>
                </tr>
              </thead>
              <tbody>
                {execs.map((e, idx) => {
                  const stCfg = execStatusConfig[e.status] || execStatusConfig.pendiente
                  return (
                    <tr key={idx} className="border-b border-gray-700/20 hover:bg-gray-700/20 transition-colors">
                      <td className="px-3 py-2 text-gray-200">{e.component_name || '-'}</td>
                      <td className="px-3 py-2 font-mono text-gray-300 text-xs">{e.template_code || '-'}</td>
                      <td className="px-3 py-2 text-gray-500 dark:text-gray-400">{e.machine_name || '-'}</td>
                      <td className="px-3 py-2">
                        <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                          {stCfg.label}
                        </span>
                      </td>
                      <td className="px-3 py-2">
                        {e.cnc_program ? (
                          <span className="font-mono text-xs text-[#c8a96e]">{e.cnc_program}</span>
                        ) : (
                          <span className="text-gray-600 text-xs">-</span>
                        )}
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  )
}
