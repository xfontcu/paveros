/**
 * AIProposalsInbox.tsx
 * Bandeja de propuestas de IA para PaverOS Recambios.
 * ADR-004 Decisión 19: IA sugiere intercambiabilidad cross-troquel; Ingeniería aprueba.
 * ADR-004 Norma oro: IA propone, humano decide (HITL siempre — nunca acción automática sin firma).
 * ADR-004 Decisión 4 (norma oro extendida): automatización máxima + IA propone humano decide.
 *
 * Proporciona Aprobar / Rechazar / Diferir para cada propuesta.
 * Modal de evidencia muestra evidence_data + input_data en formato legible.
 */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Brain, Check, X, Clock, FileText, ChevronDown, ChevronUp, AlertTriangle } from 'lucide-react'
import { message } from 'antd'
import { useAIProposalsWithDecision } from '../../hooks/paveros/useAIProposals'
import { getEvidence } from '../../api/paveros/aiProposalsApi'
import SectionErrorBoundary from '../ui/SectionErrorBoundary'
import type { AIProposal, TipoPropostaIA, CategoriaRecambio } from '../../mocks/paverosDashboardMocks'

// ─── Constantes ───────────────────────────────────────────────────────────────

const TIPO_LABELS: Record<TipoPropostaIA, string> = {
  wear_alert:              'Alerta desgaste',
  reorder_recommendation:  'Pedido urgente',
  scrap_recommendation:    'Chatarrizacion',
  min_max_adjustment:      'Ajuste Min-Max',
  interchange_candidate:   'Intercambiabilidad',
}

const TIPO_COLORS: Record<TipoPropostaIA, string> = {
  wear_alert:              'bg-red-500/20 text-red-300 border-red-500/30',
  reorder_recommendation:  'bg-orange-500/20 text-orange-300 border-orange-500/30',
  scrap_recommendation:    'bg-gray-500/20 text-gray-400 border-gray-500/30',
  min_max_adjustment:      'bg-blue-500/20 text-blue-300 border-blue-500/30',
  interchange_candidate:   'bg-purple-500/20 text-purple-300 border-purple-500/30',
}

const SCORE_COLOR = (score: number) => {
  if (score >= 90) return 'bg-green-500/20 text-green-300'
  if (score >= 75) return 'bg-yellow-500/20 text-yellow-300'
  return 'bg-red-500/20 text-red-300'
}

// ─── Props ────────────────────────────────────────────────────────────────────

interface AIProposalsInboxProps {
  /** Filtrar propuestas por categoría. Si undefined, muestra todas. */
  category?: CategoriaRecambio
  /** Altura máxima del panel antes de scroll */
  maxHeight?: string
}

// ─── Modal evidencia ──────────────────────────────────────────────────────────

interface EvidenceModalProps {
  proposalId: string
  titulo: string
  onClose: () => void
}

function EvidenceModal({ proposalId, titulo, onClose }: EvidenceModalProps) {
  const { t } = useTranslation()
  const [evidencia, setEvidencia] = useState<Awaited<ReturnType<typeof getEvidence>> | null>(null)
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState<string | null>(null)

  // Carga al montar
  useState(() => {
    getEvidence(proposalId)
      .then(setEvidencia)
      .catch(e => setError(e instanceof Error ? e.message : 'Error cargando evidencia'))
      .finally(() => setCargando(false))
  })

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 backdrop-blur-sm p-4">
      <div className="bg-gray-900 border border-gray-700 rounded-2xl shadow-2xl w-full max-w-2xl max-h-[85vh] flex flex-col">
        {/* Cabecera modal */}
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-800 flex-shrink-0">
          <div className="flex items-center gap-2">
            <FileText size={18} className="text-blue-400" />
            <h3 className="text-base font-bold text-white">
              {t('paveros.ia.evidenciaTitle', 'Evidencia IA')}
            </h3>
          </div>
          <button
            onClick={onClose}
            className="p-1.5 hover:bg-gray-800 rounded-lg text-gray-500 dark:text-gray-400 active:scale-95"
            aria-label={t('common.cerrar', 'Cerrar')}
          >
            <X size={16} />
          </button>
        </div>

        {/* Contenido */}
        <div className="overflow-y-auto flex-1 px-6 py-4 space-y-4">
          <p className="text-sm font-medium text-white">{titulo}</p>

          {cargando && (
            <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300 py-8 justify-center">
              <Brain size={16} className="animate-pulse" />
              <span>{t('paveros.ia.cargandoEvidencia', 'Cargando evidencia...')}</span>
            </div>
          )}

          {error && (
            <div className="bg-red-900/30 border border-red-500/40 rounded-xl p-3 text-red-300 text-sm">
              {error}
            </div>
          )}

          {evidencia && !cargando && (
            <>
              <div>
                <p className="text-xs text-gray-600 dark:text-gray-300 uppercase font-medium mb-2">
                  {t('paveros.ia.modeloUsado', 'Modelo IA:')} {evidencia.modelo_ia}
                </p>
              </div>

              <div>
                <p className="text-xs text-gray-500 dark:text-gray-400 uppercase font-medium mb-2">
                  {t('paveros.ia.datosEvidencia', 'Datos de evidencia')}
                </p>
                <div className="bg-gray-950 border border-gray-800 rounded-xl p-4 font-mono text-xs text-green-300 overflow-auto max-h-48">
                  {Object.entries(evidencia.evidence_data).map(([k, v]) => (
                    <div key={k} className="flex gap-2">
                      <span className="text-gray-600 dark:text-gray-300">{k}:</span>
                      <span>{JSON.stringify(v)}</span>
                    </div>
                  ))}
                </div>
              </div>

              <div>
                <p className="text-xs text-gray-500 dark:text-gray-400 uppercase font-medium mb-2">
                  {t('paveros.ia.datosInput', 'Datos de entrada (input_data)')}
                </p>
                <div className="bg-gray-950 border border-gray-800 rounded-xl p-4 font-mono text-xs text-blue-300 overflow-auto max-h-40">
                  {Object.entries(evidencia.input_data).map(([k, v]) => (
                    <div key={k} className="flex gap-2">
                      <span className="text-gray-600 dark:text-gray-300">{k}:</span>
                      <span>{JSON.stringify(v)}</span>
                    </div>
                  ))}
                </div>
              </div>
            </>
          )}
        </div>

        <div className="px-6 py-4 border-t border-gray-800 flex-shrink-0">
          <button
            onClick={onClose}
            className="w-full py-2 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-800 rounded-lg transition-colors"
          >
            {t('common.cerrar', 'Cerrar')}
          </button>
        </div>
      </div>
    </div>
  )
}

// ─── Tarjeta de propuesta ─────────────────────────────────────────────────────

interface ProposalCardProps {
  propuesta: AIProposal
  onDecision: (id: string, decision: 'approved' | 'rejected' | 'deferred') => void
  isDeciding: boolean
  onVerEvidencia: (id: string, titulo: string) => void
}

function ProposalCard({ propuesta, onDecision, isDeciding, onVerEvidencia }: ProposalCardProps) {
  const { t } = useTranslation()
  const [expandido, setExpandido] = useState(false)

  const fechaFormateada = new Date(propuesta.fecha_creacion).toLocaleDateString('es-ES', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
  })

  return (
    <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden hover:border-gray-700 transition-colors">
      {/* Cabecera tarjeta */}
      <div className="px-4 py-3">
        <div className="flex items-start gap-3">
          <Brain size={18} className="text-purple-400 flex-shrink-0 mt-0.5" />

          <div className="flex-1 min-w-0">
            <div className="flex items-center gap-2 flex-wrap mb-1">
              <span className={`px-2 py-0.5 rounded-full text-xs font-medium border ${TIPO_COLORS[propuesta.tipo]}`}>
                {TIPO_LABELS[propuesta.tipo]}
              </span>
              <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${SCORE_COLOR(propuesta.score_confianza)}`}>
                {propuesta.score_confianza}%
              </span>
              <span className="text-xs text-gray-600">{fechaFormateada}</span>
            </div>
            <p className="text-sm font-medium text-white leading-tight">{propuesta.titulo}</p>
          </div>

          <button
            onClick={() => setExpandido(p => !p)}
            className="p-1 hover:bg-gray-800 rounded text-gray-600 dark:text-gray-300 flex-shrink-0"
            aria-label={expandido ? t('common.colapsar', 'Colapsar') : t('common.expandir', 'Expandir')}
          >
            {expandido ? <ChevronUp size={14} /> : <ChevronDown size={14} />}
          </button>
        </div>

        {/* Resumen siempre visible */}
        <p className="text-sm text-gray-500 dark:text-gray-400 mt-2 pl-7">{propuesta.resumen}</p>

        {/* Modelo IA */}
        {expandido && (
          <p className="text-xs text-gray-600 mt-1 pl-7">
            {t('paveros.ia.generadoPor', 'Generado por:')} {propuesta.modelo_ia}
          </p>
        )}
      </div>

      {/* Acciones HITL */}
      <div className="px-4 pb-3 flex items-center gap-2 flex-wrap pl-7">
        <button
          onClick={() => onDecision(propuesta.id, 'approved')}
          disabled={isDeciding}
          className="flex items-center gap-1.5 px-3 py-1.5 text-xs bg-green-600/20 text-green-300 border border-green-700/50 rounded-lg hover:bg-green-600/30 disabled:opacity-50 active:scale-95 transition-all"
        >
          <Check size={12} />
          {t('paveros.ia.aprobar', 'Aprobar')}
        </button>
        <button
          onClick={() => onDecision(propuesta.id, 'rejected')}
          disabled={isDeciding}
          className="flex items-center gap-1.5 px-3 py-1.5 text-xs bg-red-600/20 text-red-300 border border-red-700/50 rounded-lg hover:bg-red-600/30 disabled:opacity-50 active:scale-95 transition-all"
        >
          <X size={12} />
          {t('paveros.ia.rechazar', 'Rechazar')}
        </button>
        <button
          onClick={() => onDecision(propuesta.id, 'deferred')}
          disabled={isDeciding}
          className="flex items-center gap-1.5 px-3 py-1.5 text-xs bg-gray-600/20 text-gray-300 border border-gray-700/50 rounded-lg hover:bg-gray-600/30 disabled:opacity-50 active:scale-95 transition-all"
        >
          <Clock size={12} />
          {t('paveros.ia.diferir', 'Diferir')}
        </button>
        <button
          onClick={() => onVerEvidencia(propuesta.id, propuesta.titulo)}
          className="flex items-center gap-1.5 px-3 py-1.5 text-xs bg-blue-600/20 text-blue-300 border border-blue-700/50 rounded-lg hover:bg-blue-600/30 active:scale-95 transition-all"
        >
          <FileText size={12} />
          {t('paveros.ia.verEvidencia', 'Ver evidencia')}
        </button>
      </div>
    </div>
  )
}

// ─── Componente principal ─────────────────────────────────────────────────────

export default function AIProposalsInbox({ category, maxHeight = '600px' }: AIProposalsInboxProps) {
  const { t } = useTranslation()
  const [modalEvidencia, setModalEvidencia] = useState<{ id: string; titulo: string } | null>(null)

  const { data, isLoading, error, decidir, isDeciding } = useAIProposalsWithDecision(category)

  const propuestas = data?.items ?? []

  const handleDecision = (id: string, decision: 'approved' | 'rejected' | 'deferred') => {
    decidir(
      { id, payload: { decision } },
      {
        onSuccess: () => {
          const labels = {
            approved: t('paveros.ia.toastAprobado', 'Propuesta aprobada'),
            rejected: t('paveros.ia.toastRechazado', 'Propuesta rechazada'),
            deferred: t('paveros.ia.toastDiferido', 'Propuesta diferida'),
          }
          message.success(labels[decision])
        },
        onError: (err) => {
          message.error(
            err instanceof Error ? err.message : t('paveros.ia.toastError', 'Error al procesar decisión')
          )
        },
      }
    )
  }

  return (
    <SectionErrorBoundary fallbackTitle={t('paveros.ia.errorCargando', 'Error cargando propuestas IA')}>
      <div className="space-y-4">
        {/* Cabecera */}
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-3">
            <Brain size={20} className="text-purple-400" />
            <div>
              <h2 className="text-base font-bold text-white">
                {t('paveros.ia.titulo', 'Propuestas IA Pendientes')}
                {propuestas.length > 0 && (
                  <span className="ml-2 px-2 py-0.5 text-xs bg-purple-500/20 text-purple-300 rounded-full">
                    {propuestas.length}
                  </span>
                )}
              </h2>
              <p className="text-xs text-gray-600 dark:text-gray-300">
                {t('paveros.ia.subtitulo', 'HITL — Humano decide siempre. ADR-004 §19')}
              </p>
            </div>
          </div>
        </div>

        {/* Aviso HITL */}
        <div className="bg-purple-900/20 border border-purple-700/30 rounded-xl p-3 flex items-center gap-2">
          <AlertTriangle size={14} className="text-purple-400 flex-shrink-0" />
          <p className="text-xs text-purple-300">
            {t('paveros.ia.avisoHitl',
              'Norma de oro PaverOS: ninguna acción de IA se ejecuta sin aprobación explícita del responsable.')}
          </p>
        </div>

        {/* Estado carga */}
        {isLoading && (
          <div className="space-y-3">
            {[...Array(3)].map((_, i) => (
              <div key={i} className="h-24 bg-gray-900/50 rounded-xl border border-gray-800 animate-pulse" />
            ))}
          </div>
        )}

        {error && !isLoading && (
          <div className="bg-red-900/30 border border-red-500/40 rounded-xl p-3 text-red-300 text-sm">
            {error instanceof Error ? error.message : t('paveros.ia.errorGenerico', 'Error al cargar propuestas')}
          </div>
        )}

        {/* Lista propuestas */}
        {!isLoading && !error && (
          <div
            className="space-y-3 overflow-y-auto pr-1"
            style={{ maxHeight }}
          >
            {propuestas.map(p => (
              <ProposalCard
                key={p.id}
                propuesta={p}
                onDecision={handleDecision}
                isDeciding={isDeciding}
                onVerEvidencia={(id, titulo) => setModalEvidencia({ id, titulo })}
              />
            ))}
            {propuestas.length === 0 && (
              <div className="text-center py-12">
                <Brain size={32} className="text-gray-700 mx-auto mb-3" />
                <p className="text-gray-600 dark:text-gray-300 text-sm">
                  {t('paveros.ia.sinPropuestas', 'No hay propuestas IA pendientes')}
                </p>
                <p className="text-gray-600 text-xs mt-1">
                  {category
                    ? t('paveros.ia.sinPropuestasCategoria', 'Para esta categoría de recambios')
                    : t('paveros.ia.sinPropuestasTodas', 'Para todas las categorías')}
                </p>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Modal evidencia */}
      {modalEvidencia && (
        <EvidenceModal
          proposalId={modalEvidencia.id}
          titulo={modalEvidencia.titulo}
          onClose={() => setModalEvidencia(null)}
        />
      )}
    </SectionErrorBoundary>
  )
}
