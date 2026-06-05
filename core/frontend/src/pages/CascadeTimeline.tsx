/**
 * CascadeTimeline - PaverBD Migration 111
 * Timeline view of all documents in a chain, ordered by creation date.
 * Vertical timeline with status nodes, expandable details, entity links.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useSearchParams, Link } from 'react-router-dom'
import {
  Clock, Search, Loader2, ChevronDown, ChevronUp, FileText,
  CheckCircle2, AlertTriangle, Lock, Play, Eye,
  ArrowRight, RefreshCw
} from 'lucide-react'
import { getErrorMessage, documentChainApi } from '../services/api'

interface TimelineNode {
  id: string
  document_code: string
  document_type: string
  title: string
  status: string
  chain_level: number
  chain_position: number
  parent_id: string | null
  chain_root_id: string
  wo_id?: string | null
  of_id?: string | null
  die_id?: string | null
  header_snapshot?: Record<string, unknown> | null
  body_data?: Record<string, unknown> | null
  created_at?: string
  [key: string]: unknown
}

interface CascadeProgress {
  chain_root_id: string
  root_code: string
  root_type: string
  root_title: string
  total_documents: number
  completed_documents: number
  active_documents: number
  draft_documents: number
  pending_gates: number
  progress_pct: number
  wo_id?: string
  of_id?: string
  cascade_started_at: string
  last_activity_at: string
}

// Note: labels will be translated dynamically in the component using t()
const statusConfig: Record<string, { icon: typeof CheckCircle2; color: string; bg: string; labelKey: string }> = {
  borrador:  { icon: FileText, color: 'text-gray-400', bg: 'bg-gray-700', labelKey: 'cascadeTimeline.statusDraft' },
  activo:    { icon: Play, color: 'text-blue-400', bg: 'bg-blue-700', labelKey: 'cascadeTimeline.statusActive' },
  aprobado:  { icon: CheckCircle2, color: 'text-green-400', bg: 'bg-green-700', labelKey: 'cascadeTimeline.statusApproved' },
  cerrado:   { icon: Lock, color: 'text-purple-400', bg: 'bg-purple-700', labelKey: 'cascadeTimeline.statusClosed' },
  anulado:   { icon: AlertTriangle, color: 'text-red-400', bg: 'bg-red-700', labelKey: 'cascadeTimeline.statusCancelled' },
}

const typeLabels: Record<string, string> = {
  ot_mecanizado: 'OT Mecanizado', hoja_ruta: 'Hoja de Ruta', programa_cnc: 'Programa CNC',
  pedido_material: 'Pedido Material', albaran_recepción: 'Albarán Recepción',
  certificado_material: 'Cert. Material', pedido_subcontratacion: 'Pedido Subcontr.',
  albaran_salida: 'Albarán Salida', albaran_entrada: 'Albarán Entrada',
  certificado_tt: 'Cert. TT', control_dimensional: 'Control Dimensional',
  certificado_dimensional: 'Cert. Dimensional', parte_trabajo: 'Parte Trabajo',
  informe_costes_ot: 'Informe Costes', dossier_troquel: 'Dossier Troquel',
  ot_mantenimiento: 'OT Mantenimiento', checklist_mantenimiento: 'Checklist Mto',
  instruccion_afilado: 'Instrucción Afilado', of_Producción: 'OF Producción',
  control_inicio_serie: 'Control Inicio Serie', registro_Producción: 'Registro Producción',
  control_dimensional_serie: 'Control Dim. Serie', parte_turno: 'Parte Turno',
  control_final_lote: 'Control Final Lote', certificado_lote: 'Cert. Lote',
  informe_oee: 'Informe OEE', informe_costes_Producción: 'Informe Costes Prod.',
  no_conformidad: 'No Conformidad', informe_8d: 'Informe 8D',
  oferta_comercial: 'Oferta Comercial', pedido_cliente: 'Pedido Cliente',
  albaran_entrega: 'Albarán Entrega', factura: 'Factura',
  informe_rentabilidad: 'Informe Rentabilidad', ppap_dossier: 'Dossier PPAP',
  proyecto_troquel: 'Proyecto Troquel', estudio_factibilidad: 'Estudio Factibilidad',
  estudio_banda: 'Estudio Banda', bom_troquel: 'BOM Troquel',
  plano_2d: 'Plano 2D', programa_cam: 'Programa CAM', amfe: 'AMFE',
  plan_control: 'Plan Control', presupuesto_troquel: 'Presupuesto Troquel',
}

function TimelineEntry({ node, isLast }: { node: TimelineNode; isLast: boolean }) {
  const { t } = useTranslation()
  const [expanded, setExpanded] = useState(false)
  const cfg = statusConfig[node.status] || statusConfig.borrador
  const Icon = cfg.icon
  const typeLabel = typeLabels[node.document_type] || node.document_type.replace(/_/g, ' ')

  return (
    <div className="relative flex gap-4">
      {/* Timeline line */}
      {!isLast && (
        <div className="absolute left-[15px] top-[32px] bottom-0 w-px bg-gray-700" />
      )}

      {/* Status dot */}
      <div className={`relative z-10 flex-shrink-0 w-8 h-8 rounded-full ${cfg.bg} flex items-center justify-center mt-1`}>
        <Icon size={14} className={cfg.color} />
      </div>

      {/* Content */}
      <div className="flex-1 pb-6">
        <button
          onClick={() => setExpanded(!expanded)}
          className="w-full text-left bg-gray-900 border border-gray-800 rounded-xl p-3 hover:border-gray-600 transition-colors"
        >
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2 min-w-0">
              <span className="text-xs font-mono text-blue-400">{node.document_code}</span>
              <span className={`px-1.5 py-0.5 rounded text-[9px] font-bold ${cfg.bg} ${cfg.color}`}>
                {t(cfg.labelKey)}
              </span>
              <span className="text-xs text-gray-600 dark:text-gray-300">L{node.chain_level}</span>
            </div>
            <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300">
              {node.created_at && (
                <span className="text-[10px]">
                  {new Date(node.created_at).toLocaleString('es-ES', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' })}
                </span>
              )}
              {expanded ? <ChevronUp size={12} /> : <ChevronDown size={12} />}
            </div>
          </div>
          <p className="text-sm text-gray-200 mt-1">{typeLabel}</p>
          <p className="text-xs text-gray-500 dark:text-gray-400 truncate">{node.title}</p>
        </button>

        {/* Expanded details */}
        {expanded && (
          <div className="mt-2 bg-gray-900/60 border border-gray-800 rounded-xl p-3 space-y-2">
            {node.header_snapshot && Object.keys(node.header_snapshot).length > 0 && (
              <div>
                <p className="text-[10px] text-gray-600 dark:text-gray-300 uppercase mb-1">{t('cascadeTimeline.header')}</p>
                <div className="flex flex-wrap gap-1">
                  {Object.entries(node.header_snapshot).map(([k, v]) => (
                    <span key={k} className="text-[10px] bg-gray-800 rounded px-1.5 py-0.5 text-gray-300">
                      {k}: {String(v).slice(0, 30)}
                    </span>
                  ))}
                </div>
              </div>
            )}

            {/* Entity links */}
            <div className="flex flex-wrap gap-2 pt-1">
              {node.wo_id && (
                <Link to={`/work-orders/${node.wo_id}`} className="text-[10px] text-blue-400 hover:underline flex items-center gap-1">
                  <ArrowRight size={8} /> {t('cascadeTimeline.viewWo')}
                </Link>
              )}
              {node.of_id && (
                <Link to={`/manufacturing-orders/${node.of_id}`} className="text-[10px] text-blue-400 hover:underline flex items-center gap-1">
                  <ArrowRight size={8} /> {t('cascadeTimeline.viewOf')}
                </Link>
              )}
              {node.die_id && (
                <Link to={`/dies/${node.die_id}`} className="text-[10px] text-blue-400 hover:underline flex items-center gap-1">
                  <ArrowRight size={8} /> {t('cascadeTimeline.viewDie')}
                </Link>
              )}
              <Link
                to={`/quality/document-chain?root=${node.chain_root_id}`}
                className="text-[10px] text-purple-400 hover:underline flex items-center gap-1"
              >
                <Eye size={8} /> {t('cascadeTimeline.viewInTree')}
              </Link>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}

export default function CascadeTimeline() {
  const { t } = useTranslation()
  const [searchParams] = useSearchParams()
  const [rootId, setRootId] = useState(searchParams.get('root') || '')
  const [searchInput, setSearchInput] = useState(rootId)
  const [nodes, setNodes] = useState<TimelineNode[]>([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [cascadeProgress, setCascadeProgress] = useState<CascadeProgress[]>([])

  const loadTimeline = useCallback(async (id: string) => {
    if (!id) return
    setLoading(true)
    setError(null)
    try {
      const data = await documentChainApi.tree(id)
      // Sort by created_at
      const sorted = [...data].sort((a: TimelineNode, b: TimelineNode) => {
        const da = a.created_at ? new Date(a.created_at).getTime() : 0
        const db = b.created_at ? new Date(b.created_at).getTime() : 0
        return da - db
      })
      setNodes(sorted)
    } catch (err) {
      setError(getErrorMessage(err))
      setNodes([])
    } finally {
      setLoading(false)
    }
  }, [])

  const loadProgress = useCallback(async () => {
    try {
      const data = await documentChainApi.progress()
      setCascadeProgress(data)
    } catch { /* ignore */ }
  }, [])

  useEffect(() => {
    if (rootId) loadTimeline(rootId)
    loadProgress()
  }, [rootId, loadTimeline, loadProgress])

  const handleSearch = (e: React.FormEvent) => {
    e.preventDefault()
    setRootId(searchInput)
  }

  // Stats
  const totalDocs = nodes.length
  const byStatus: Record<string, number> = {}
  nodes.forEach(n => { byStatus[n.status] = (byStatus[n.status] || 0) + 1 })

  return (
    <div className="min-h-screen bg-gray-950 text-gray-100 p-6">
      {/* Header */}
      <div className="flex items-center justify-between mb-6">
        <div className="flex items-center gap-3">
          <Clock className="w-7 h-7 text-blue-400" />
          <div>
            <h1 className="text-2xl font-bold">{t('cascadeTimeline.title')}</h1>
            <p className="text-sm text-gray-500 dark:text-gray-400">{t('cascadeTimeline.subtitle')}</p>
          </div>
        </div>
        <button
          onClick={() => { loadProgress(); if (rootId) loadTimeline(rootId) }}
          className="flex items-center gap-2 px-3 py-2 bg-gray-800 hover:bg-gray-700 rounded-lg text-sm text-gray-300"
        >
          <RefreshCw size={14} /> {t('common.refresh')}
        </button>
      </div>

      {/* Quick access: recent cascades */}
      {cascadeProgress.length > 0 && !rootId && (
        <div className="mb-6">
          <h3 className="text-sm font-semibold text-gray-500 dark:text-gray-400 mb-3">{t('cascadeTimeline.recentCascades')}</h3>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
            {cascadeProgress.slice(0, 6).map(cp => (
              <button
                key={cp.chain_root_id}
                onClick={() => { setRootId(cp.chain_root_id); setSearchInput(cp.chain_root_id) }}
                className="bg-gray-900 border border-gray-800 rounded-lg p-3 text-left hover:border-blue-600 transition-colors"
              >
                <div className="flex items-center gap-2 mb-1">
                  <span className="text-xs font-mono text-blue-400">{cp.root_code}</span>
                  <span className="text-[10px] text-gray-600 dark:text-gray-300">{cp.total_documents} {t('cascadeTimeline.docs')}</span>
                </div>
                <p className="text-xs text-gray-300 truncate">{cp.root_title}</p>
                <div className="w-full bg-gray-800 rounded-full h-1.5 mt-2">
                  <div
                    className={`h-1.5 rounded-full ${
                      cp.progress_pct >= 100 ? 'bg-green-500' :
                      cp.progress_pct >= 50 ? 'bg-blue-500' : 'bg-orange-500'
                    }`}
                    style={{ width: `${Math.min(cp.progress_pct, 100)}%` }}
                  />
                </div>
              </button>
            ))}
          </div>
        </div>
      )}

      {/* Search */}
      <form onSubmit={handleSearch} className="flex items-center gap-3 mb-6 max-w-xl">
        <div className="relative flex-1">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-600 dark:text-gray-300" />
          <input
            type="text"
            placeholder={t('cascadeTimeline.idDelDocumentoRaiz')}
            value={searchInput}
            onChange={e => setSearchInput(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 bg-gray-900 border border-gray-700 rounded-xl text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
        <button type="submit" className="px-5 py-2.5 bg-blue-600 hover:bg-blue-500 text-white rounded-xl text-sm font-medium">
          {t('common.search')}
        </button>
      </form>

      {error && (
        <div className="mb-4 px-4 py-3 bg-red-900/30 border border-red-800 rounded-xl text-red-300 text-sm">{error}</div>
      )}

      {loading && (
        <div className="flex items-center justify-center py-20">
          <Loader2 className="w-8 h-8 animate-spin text-blue-400" />
        </div>
      )}

      {!loading && nodes.length > 0 && (
        <div className="max-w-2xl">
          {/* Stats bar */}
          <div className="flex items-center gap-4 mb-6 flex-wrap">
            <span className="text-sm text-gray-500 dark:text-gray-400">{totalDocs} {t('cascadeTimeline.documents')}</span>
            {Object.entries(byStatus).map(([status, count]) => {
              const cfg = statusConfig[status] || statusConfig.borrador
              return (
                <span key={status} className={`text-xs ${cfg.color} flex items-center gap-1`}>
                  <span className={`w-2 h-2 rounded-full ${cfg.bg}`} />
                  {count} {t(cfg.labelKey)}
                </span>
              )
            })}
          </div>

          {/* Timeline */}
          <div className="pl-2">
            {nodes.map((node, idx) => (
              <TimelineEntry key={node.id} node={node} isLast={idx === nodes.length - 1} />
            ))}
          </div>
        </div>
      )}

      {!loading && nodes.length === 0 && rootId && !error && (
        <div className="text-center py-20 text-gray-600 dark:text-gray-300">
          <Clock className="w-12 h-12 mx-auto mb-3 opacity-50" />
          <p>{t('cascadeTimeline.noDocuments')}</p>
        </div>
      )}

      {!loading && !rootId && cascadeProgress.length === 0 && (
        <div className="text-center py-20 text-gray-600 dark:text-gray-300">
          <Clock className="w-12 h-12 mx-auto mb-3 opacity-50" />
          <p>{t('cascadeTimeline.enterRootId')}</p>
        </div>
      )}
    </div>
  )
}
