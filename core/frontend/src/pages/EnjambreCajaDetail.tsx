/**
 * EnjambreCajaDetail — vista detalle de una caja específica
 *
 * Consume:
 *   /enjambre/caja/{empresa}/{caja_slug}/status      (manifest + migration + subdirs)
 *   /enjambre/caja/{empresa}/{caja_slug}/manifest    (manifest yaml completo)
 *   /enjambre/caja/{empresa}/{caja_slug}/runbooks    (markdowns)
 *   /enjambre/caja/{empresa}/{caja_slug}/invariantes (SQL queries)
 *   /enjambre/caja/{empresa}/{caja_slug}/experts     (biblias + firmas)
 *
 * Acceso: Director ROL47 + jefes departamento (L5+).
 */
import { useState, useEffect } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import {
  FileText, Database, Award, Settings,
  CheckCircle, AlertCircle, Loader2, Box, Code, BookOpen,
  Activity,
} from 'lucide-react'
import api from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'

interface ManifestSummary {
  tier?: string
  numero?: number
  responsable?: { staff_id?: string; email?: string }
}

interface SubdirInfo {
  subdir: string
  files_count: number
  files_sample: string[]
}

interface StatusResponse {
  empresa: string
  caja_slug: string
  manifest_present: boolean
  manifest_summary: ManifestSummary | null
  migration_h3: { complete_pct: number; checklist: Array<{ item: string; status: string }> }
  subdirs: SubdirInfo[]
  total_files: number
}

interface RunbookInfo {
  filename: string
  size_bytes: number
  content?: string
}

interface InvarianteInfo {
  code: string
  filename: string
  sql_preview: string
}

interface BibliaInfo {
  filename: string
  size_kb: number
}

type Tab = 'overview' | 'manifest' | 'runbooks' | 'invariantes' | 'experts'

export default function EnjambreCajaDetail() {
  const { empresa, cajaSlug } = useParams<{ empresa: string; cajaSlug: string }>()
  const navigate = useNavigate()

  const [status, setStatus] = useState<StatusResponse | null>(null)
  const [manifest, setManifest] = useState<Record<string, unknown> | null>(null)
  const [runbooks, setRunbooks] = useState<RunbookInfo[]>([])
  const [invariantes, setInvariantes] = useState<InvarianteInfo[]>([])
  const [biblias, setBiblias] = useState<BibliaInfo[]>([])
  const [activeRunbook, setActiveRunbook] = useState<string | null>(null)
  const [runbookContent, setRunbookContent] = useState<string>('')
  const [tab, setTab] = useState<Tab>('overview')
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    if (!empresa || !cajaSlug) return
    setLoading(true)
    Promise.all([
      api.get(`/enjambre/caja/${empresa}/${cajaSlug}/status`),
      api.get(`/enjambre/caja/${empresa}/${cajaSlug}/manifest`).catch(() => ({ data: null })),
      api.get(`/enjambre/caja/${empresa}/${cajaSlug}/runbooks`).catch(() => ({ data: { runbooks: [] } })),
      api.get(`/enjambre/caja/${empresa}/${cajaSlug}/invariantes`).catch(() => ({ data: { invariantes: [] } })),
      api.get(`/enjambre/caja/${empresa}/${cajaSlug}/experts`).catch(() => ({ data: { biblias: [] } })),
    ])
      .then(([st, mn, rb, inv, ex]) => {
        setStatus(st.data)
        setManifest(mn.data)
        setRunbooks(rb.data?.runbooks || [])
        setInvariantes(inv.data?.invariantes || [])
        setBiblias(ex.data?.biblias || [])
      })
      .catch(() => {/* silent */})
      .finally(() => setLoading(false))
  }, [empresa, cajaSlug])

  const loadRunbookContent = async (filename: string) => {
    setActiveRunbook(filename)
    setRunbookContent('Cargando...')
    try {
      const r = await api.get(
        `/enjambre/caja/${empresa}/${cajaSlug}/runbooks?include_content=true`
      )
      const rb = (r.data?.runbooks || []).find((x: RunbookInfo) => x.filename === filename)
      setRunbookContent(rb?.content || '<no content>')
    } catch {
      setRunbookContent('<error cargando>')
    }
  }

  if (loading) {
    return (
      <div className="container mx-auto p-6 text-center">
        <Loader2 className="w-8 h-8 animate-spin mx-auto mb-2 text-paver-blue" />
        Cargando caja…
      </div>
    )
  }

  if (!status) {
    return (
      <div className="container mx-auto p-6">
        <div className="bg-red-50 dark:bg-red-900/20 border-l-4 border-red-500 p-4">
          <div className="flex items-start gap-2 text-red-700 dark:text-red-300">
            <AlertCircle size={18} />
            <div>Caja {empresa}/{cajaSlug} no encontrada</div>
          </div>
          <button onClick={() => navigate('/enjambre')}
            className="mt-2 text-sm text-paver-blue hover:underline">
            Volver al enjambre
          </button>
        </div>
      </div>
    )
  }

  const tabs: { key: Tab; label: string; icon: typeof Box; count?: number }[] = [
    { key: 'overview', label: 'Resumen', icon: Box },
    { key: 'manifest', label: 'MANIFEST', icon: Settings },
    { key: 'runbooks', label: 'Runbooks', icon: BookOpen, count: runbooks.length },
    { key: 'invariantes', label: 'Invariantes', icon: Database, count: invariantes.length },
    { key: 'experts', label: 'Biblias', icon: Award, count: biblias.length },
  ]

  return (
    <div className="container mx-auto p-6 max-w-7xl space-y-4">
      <PageHeader
        backTo="/enjambre"
        title={<><Box className="inline w-6 h-6 mr-2" />{empresa}/{cajaSlug}</>}
        subtitle={
          <>
            Caja {status.manifest_summary?.numero || '?'} ·
            Tier <span className="font-semibold">{status.manifest_summary?.tier || 'unknown'}</span> ·
            {status.total_files} archivos · Migration {status.migration_h3.complete_pct}% complete
          </>
        }
      />

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-100 dark:bg-gray-800 p-1 rounded-lg overflow-x-auto">
        {tabs.map(tb => (
          <button
            key={tb.key}
            onClick={() => setTab(tb.key)}
            className={`flex items-center gap-2 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap ${
              tab === tb.key
                ? 'bg-white dark:bg-gray-900 text-paver-blue dark:text-paver-gold shadow-sm'
                : 'text-gray-600 dark:text-gray-300 hover:text-gray-800 dark:hover:text-gray-100'
            }`}
          >
            <tb.icon size={16} />
            {tb.label}
            {tb.count !== undefined && (
              <span className="text-xs bg-gray-200 dark:bg-gray-700 rounded-full px-1.5 py-0.5">
                {tb.count}
              </span>
            )}
          </button>
        ))}
      </div>

      {/* Tab content */}
      {tab === 'overview' && (
        <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-6">
          <h3 className="font-semibold text-gray-800 dark:text-gray-100 mb-4">
            <Activity className="inline w-4 h-4 mr-1" /> Estado migración H3
          </h3>
          <div className="space-y-1 mb-6">
            {status.migration_h3.checklist.map((it, i) => (
              <div key={i} className="flex items-center gap-2 text-sm">
                {it.status === 'complete' ? (
                  <CheckCircle size={14} className="text-emerald-500" />
                ) : (
                  <AlertCircle size={14} className="text-gray-400" />
                )}
                <span className={it.status === 'complete'
                  ? 'text-gray-800 dark:text-gray-100'
                  : 'text-gray-500 dark:text-gray-400'}>{it.item}</span>
                <span className="text-xs text-gray-500 dark:text-gray-400 ml-auto">{it.status}</span>
              </div>
            ))}
          </div>

          <h3 className="font-semibold text-gray-800 dark:text-gray-100 mb-4">
            <FileText className="inline w-4 h-4 mr-1" /> Subdirectorios ({status.subdirs.length})
          </h3>
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-2">
            {status.subdirs.map(sd => (
              <div key={sd.subdir} className="border border-gray-200 dark:border-gray-700 rounded-lg p-3">
                <div className="font-mono text-xs text-paver-blue dark:text-paver-gold">{sd.subdir}/</div>
                <div className="text-xs text-gray-500 dark:text-gray-400">{sd.files_count} archivos</div>
                {sd.files_sample.length > 0 && (
                  <ul className="text-xs text-gray-600 dark:text-gray-300 mt-1 truncate">
                    {sd.files_sample.slice(0, 3).map((f, i) => (
                      <li key={i} className="truncate">· {f}</li>
                    ))}
                  </ul>
                )}
              </div>
            ))}
          </div>
        </div>
      )}

      {tab === 'manifest' && manifest && (
        <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-6">
          <pre className="text-xs text-gray-700 dark:text-gray-200 overflow-auto bg-gray-50 dark:bg-gray-900 p-4 rounded">
            {JSON.stringify(manifest, null, 2)}
          </pre>
        </div>
      )}

      {tab === 'runbooks' && (
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <div className="md:col-span-1 space-y-2">
            {runbooks.map(rb => (
              <button
                key={rb.filename}
                onClick={() => loadRunbookContent(rb.filename)}
                className={`w-full text-left p-3 rounded-lg border text-sm ${
                  activeRunbook === rb.filename
                    ? 'border-paver-blue bg-paver-blue/5'
                    : 'border-gray-200 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-900'
                }`}
              >
                <div className="font-medium text-gray-800 dark:text-gray-100 truncate">
                  <BookOpen className="inline w-3 h-3 mr-1" />
                  {rb.filename}
                </div>
                <div className="text-xs text-gray-500 dark:text-gray-400">{rb.size_bytes} bytes</div>
              </button>
            ))}
            {runbooks.length === 0 && (
              <div className="text-sm text-gray-500 dark:text-gray-400 italic">No hay runbooks aún.</div>
            )}
          </div>
          <div className="md:col-span-2">
            {activeRunbook ? (
              <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4">
                <h4 className="font-semibold text-gray-800 dark:text-gray-100 mb-2">{activeRunbook}</h4>
                <pre className="text-xs text-gray-700 dark:text-gray-200 overflow-auto bg-gray-50 dark:bg-gray-900 p-3 rounded whitespace-pre-wrap">
                  {runbookContent}
                </pre>
              </div>
            ) : (
              <div className="text-sm text-gray-500 dark:text-gray-400 italic p-4">
                Selecciona un runbook para ver contenido.
              </div>
            )}
          </div>
        </div>
      )}

      {tab === 'invariantes' && (
        <div className="space-y-2">
          {invariantes.map(inv => (
            <div key={inv.code}
              className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4">
              <div className="flex items-center justify-between mb-2">
                <div className="font-mono text-sm font-semibold text-paver-blue dark:text-paver-gold">
                  <Code className="inline w-3 h-3 mr-1" />
                  {inv.code}
                </div>
                <span className="text-xs text-gray-500 dark:text-gray-400">{inv.filename}</span>
              </div>
              <pre className="text-xs text-gray-700 dark:text-gray-200 overflow-auto bg-gray-50 dark:bg-gray-900 p-2 rounded">
                {inv.sql_preview}
              </pre>
            </div>
          ))}
          {invariantes.length === 0 && (
            <div className="text-sm text-gray-500 dark:text-gray-400 italic p-4">No hay invariantes aún.</div>
          )}
        </div>
      )}

      {tab === 'experts' && (
        <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-6">
          <h3 className="font-semibold text-gray-800 dark:text-gray-100 mb-4">
            <Award className="inline w-4 h-4 mr-1" /> Biblias firmadas ({biblias.length})
          </h3>
          {biblias.length === 0 ? (
            <div className="text-sm text-gray-500 dark:text-gray-400 italic">No hay Biblias en esta caja.</div>
          ) : (
            <ul className="space-y-1">
              {biblias.map(b => (
                <li key={b.filename}
                  className="flex items-center justify-between p-2 border border-gray-200 dark:border-gray-700 rounded">
                  <span className="font-mono text-sm">{b.filename}</span>
                  <span className="text-xs text-gray-500 dark:text-gray-400">{b.size_kb} KB</span>
                </li>
              ))}
            </ul>
          )}
        </div>
      )}
    </div>
  )
}
