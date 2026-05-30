/**
 * QuotationDetail - PaverBD
 * Detalle de oferta comercial con 4 tabs:
 *   General | Lineas | DNA Match | Actividad
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  FileText, DollarSign, Dna, Activity,
  Send, CheckCircle, XCircle, Plus, TrendingUp, Calendar,
} from 'lucide-react'
import { Button, Card } from '../components/ui'
import { PageHeader } from '../components/ui/PageHeader'
import EntityLink from '../components/ui/EntityLink'
import {
  useQuotation, useQuotationLines, useQuotationActivity,
  useSendQuotation, useWinQuotation, useLoseQuotation,
  useCreateQuotationLine, useDnaMatch,
  useCreateActivity,
} from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import clsx from 'clsx'

// ---- Config ----
// Note: Status labels will be fetched from translations in TabGeneral
const statusConfig: Record<string, { bg: string; text: string }> = {
  borrador:        { bg: 'bg-gray-700',       text: 'text-gray-300' },
  enviada:         { bg: 'bg-blue-900/60',    text: 'text-blue-300' },
  en_negociacion:  { bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  ganada:          { bg: 'bg-green-900/60',   text: 'text-green-300' },
  perdida:         { bg: 'bg-red-900/60',     text: 'text-red-300' },
  cancelada:       { bg: 'bg-gray-800',       text: 'text-gray-500' },
  expirada:        { bg: 'bg-orange-900/60',  text: 'text-orange-300' },
}

type TabKey = 'general' | 'lineas' | 'dna' | 'actividad'

export default function QuotationDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const { data: quotation, isLoading } = useQuotation(id!)
  const [activeTab, setActiveTab] = useState<TabKey>('general')

  if (isLoading) {
    return (
      <div className="animate-pulse space-y-4">
        <div className="h-10 bg-gray-700/50 rounded-lg w-1/3" />
        <div className="h-64 bg-gray-700/50 rounded-xl" />
      </div>
    )
  }

  const q = quotation as Record<string, unknown> | undefined
  if (!q) return <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('quotationDetail.notFound')}</div>

  const status = String(q.status || 'borrador')
  const stCfg = statusConfig[status] || statusConfig.borrador

  // Status label mapping
  const statusLabelMap: Record<string, string> = {
    borrador: t('quotationDetail.borrador'),
    enviada: t('quotationDetail.sent'),
    en_negociacion: t('quotationDetail.negociacion'),
    ganada: t('quotationDetail.ganada'),
    perdida: t('quotationDetail.perdida'),
    cancelada: t('quotationDetail.canceled'),
    expirada: t('quotationDetail.expired'),
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <PageHeader
        backTo="/quotations"
        title={String(q.quotation_number)}
        subtitle={<>{String(q.customer_name || '')}</>}
        badges={<span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
          {statusLabelMap[status] || stCfg.bg}
        </span>}
        actions={<QuotationActions quotationId={id!} status={status} />}
      />

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-800/50 p-1 rounded-lg overflow-x-auto">
        {[
          { key: 'general' as TabKey, label: t('quotationDetail.informacionDeLaOferta'), icon: FileText },
          { key: 'lineas' as TabKey, label: t('quotationDetail.lineas'), icon: DollarSign },
          { key: 'dna' as TabKey, label: t('quotationDetail.dnaMatch'), icon: Dna },
          { key: 'actividad' as TabKey, label: t('quotationDetail.activityCommercial'), icon: Activity },
        ].map(tb => {
          const Icon = tb.icon
          return (
            <button
              key={tb.key}
              onClick={() => setActiveTab(tb.key)}
              className={clsx(
                'flex items-center gap-1.5 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap',
                activeTab === tb.key
                  ? 'bg-gray-700 text-[#c8a96e] shadow-sm'
                  : 'text-gray-600 dark:text-gray-300 hover:text-gray-300'
              )}
            >
              <Icon size={14} />
              {tb.label}
            </button>
          )
        })}
      </div>

      {/* Tab content */}
      {activeTab === 'general' && <TabGeneral q={q} />}
      {activeTab === 'lineas' && <TabLineas quotationId={id!} status={status} />}
      {activeTab === 'dna' && <TabDnaMatch quotationId={id!} />}
      {activeTab === 'actividad' && <TabActividad quotationId={id!} />}
    </div>
  )
}

// ============================================================
// Quotation Actions (Send, Win, Lose)
// ============================================================
function QuotationActions({ quotationId, status }: { quotationId: string; status: string }) {
  const { t } = useTranslation()
  const { canWrite } = usePermissions()
  const sendMut = useSendQuotation()
  const winMut = useWinQuotation()
  const loseMut = useLoseQuotation()
  const [showLoseModal, setShowLoseModal] = useState(false)
  const [loseReason, setLoseReason] = useState('')
  const [competitorName, setCompetitorName] = useState('')

  if (!canWrite('gmao')) return null

  return (
    <div className="flex gap-2 flex-wrap">
      {status === 'borrador' && (
        <Button variant="primary" size="sm" loading={sendMut.isPending}
          icon={<Send size={14} />}
          onClick={() => sendMut.mutate(quotationId)}>
          {t('quotationDetail.send')}
        </Button>
      )}
      {(status === 'enviada' || status === 'en_negociacion') && (
        <>
          <Button variant="success" size="sm" loading={winMut.isPending}
            icon={<CheckCircle size={14} />}
            onClick={() => winMut.mutate(quotationId)}>
            {t('quotationDetail.won')}
          </Button>
          <Button variant="danger" size="sm"
            icon={<XCircle size={14} />}
            onClick={() => setShowLoseModal(true)}>
            {t('quotationDetail.perdida')}
          </Button>
        </>
      )}

      {/* Lose modal */}
      {showLoseModal && (
        <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4">
          <div className="bg-gray-800 rounded-xl border border-gray-700 p-6 max-w-md w-full space-y-4">
            <h3 className="text-lg font-semibold text-gray-100">{t('quotationDetail.resultLostModal')}</h3>
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.reason')}</label>
              <textarea
                value={loseReason}
                onChange={e => setLoseReason(e.target.value)}
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:ring-2 focus:ring-[#c8a96e]/30"
                rows={3}
              />
            </div>
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.competitor')}</label>
              <input
                value={competitorName}
                onChange={e => setCompetitorName(e.target.value)}
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:ring-2 focus:ring-[#c8a96e]/30"
              />
            </div>
            <div className="flex justify-end gap-2">
              <Button variant="ghost" size="sm" onClick={() => setShowLoseModal(false)}>{t('quotationDetail.cancel')}</Button>
              <Button variant="danger" size="sm" loading={loseMut.isPending}
                onClick={() => {
                  if (!loseReason.trim()) return
                  loseMut.mutate({ quotationId, reason: loseReason, competitor_name: competitorName || undefined }, {
                    onSuccess: () => setShowLoseModal(false),
                  })
                }}>
                {t('quotationDetail.confirmLost')}
              </Button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}

// ============================================================
// TAB: General
// ============================================================
function TabGeneral({ q }: { q: Record<string, unknown> }) {
  const { t } = useTranslation()
  const cost = Number(q.estimated_cost_eur || 0)
  const price = Number(q.selling_price_eur || 0)
  const margin = Number(q.margin_pct || 0)
  const dnaScore = q.dna_match_score != null ? Number(q.dna_match_score) : null

  return (
    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
      <Card title={t('quotationDetail.informacionDeLaOferta')} icon={<FileText size={18} />}>
        <dl className="space-y-3 text-sm">
          {([
            [t('quotationDetail.numero'), q.quotation_number],
            [t('quotationDetail.revision'), q.revisión],
            [t('quotationDetail.tipo'), q.quotation_type],
            [t('quotationDetail.fechaOferta'), q.quotation_date ? new Date(String(q.quotation_date)).toLocaleDateString('es-ES') : '-'],
            [t('quotationDetail.validUntil'), q.valid_until ? new Date(String(q.valid_until)).toLocaleDateString('es-ES') : '-'],
            ['Comercial', q.comercial || '-'],
            [t('quotationDetail.createdBy'), q.creado_por || '-'],
          ] as [string, unknown][]).map(([k, v]) => (
            <div key={String(k)}>
              <dt className="text-gray-600 dark:text-gray-300 text-xs">{String(k)}</dt>
              <dd className="font-medium text-gray-200">{String(v ?? '-')}</dd>
            </div>
          ))}
        </dl>
      </Card>

      <Card title={t('quotationDetail.clienteYPieza')} icon={<FileText size={18} />}>
        <dl className="space-y-3 text-sm">
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.cliente')}</dt><dd className="font-medium text-gray-200">{`${q.customer_name || '-'} (${q.customer_code || '-'})`}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.countryLabel')}</dt><dd className="font-medium text-gray-200">{String(q.customer_country || '-')}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.descriptionPart')}</dt><dd className="font-medium text-gray-200">{String(q.part_description || '-')}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.material')}</dt><dd className="font-medium text-gray-200">{String(q.material_spec || '-')}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.volumenAnual')}</dt><dd className="font-medium text-gray-200">{q.annual_volume ? Number(q.annual_volume).toLocaleString('es-ES') : '-'}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.referencia')}</dt><dd className="font-medium text-gray-200">{String(q.part_drawing_ref || '-')}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.productLabel')}</dt><dd><EntityLink type="product" id={q.product_id as string} label={q.product_name ? `${q.product_name} (${q.product_code})` : null} fallback="-" className="text-green-400 hover:text-green-300" /></dd></div>
        </dl>
      </Card>

      {/* Económico + DNA */}
      <Card title={t('quotationDetail.resumenEconomico')} icon={<DollarSign size={18} />} className="md:col-span-2">
        <div className="grid grid-cols-2 md:grid-cols-5 gap-4 text-center">
          <div>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('quotationDetail.horasEst')}</p>
            <p className="text-xl font-bold text-gray-200">{q.estimated_hours_total ? Number(q.estimated_hours_total).toFixed(1) : '-'}</p>
          </div>
          <div>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('quotationDetail.costeEstimado')}</p>
            <p className="text-xl font-bold text-gray-200">{cost > 0 ? cost.toLocaleString('es-ES', { minimumFractionDigits: 2 }) : '-'} EUR</p>
          </div>
          <div>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('quotationDetail.precioVenta')}</p>
            <p className="text-xl font-bold text-[#c8a96e]">{price > 0 ? price.toLocaleString('es-ES', { minimumFractionDigits: 2 }) : '-'} EUR</p>
          </div>
          <div>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('quotationDetail.margen')}</p>
            <p className={clsx('text-xl font-bold', margin >= 25 ? 'text-green-400' : margin >= 10 ? 'text-yellow-400' : 'text-red-400')}>
              {margin ? `${margin.toFixed(1)}%` : '-'}
            </p>
          </div>
          <div>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('quotationDetail.dnaMatch')}</p>
            {dnaScore != null ? (
              <div className="flex items-center justify-center gap-1">
                <Dna size={16} className={clsx(dnaScore >= 70 ? 'text-green-400' : dnaScore >= 40 ? 'text-yellow-400' : 'text-orange-400')} />
                <p className={clsx('text-xl font-bold', dnaScore >= 70 ? 'text-green-400' : dnaScore >= 40 ? 'text-yellow-400' : 'text-orange-400')}>
                  {dnaScore.toFixed(0)}%
                </p>
              </div>
            ) : (
              <p className="text-xl font-bold text-gray-600">-</p>
            )}
            {Boolean(q.dna_match_die_number) && (
              <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{t('quotationDetail.dieNumber')}: {String(q.dna_match_die_number)}</p>
            )}
          </div>
        </div>
        {price > 0 && cost > 0 && (
          <div className="mt-4 h-3 bg-gray-700 rounded-full overflow-hidden">
            <div
              className={clsx('h-full rounded-full transition-all', margin >= 25 ? 'bg-green-500' : margin >= 10 ? 'bg-[#c8a96e]' : 'bg-red-500')}
              style={{ width: `${Math.min(Math.max(margin, 0), 100)}%` }}
            />
          </div>
        )}
      </Card>

      {/* Notas */}
      {(Boolean(q.notes) || Boolean(q.internal_notes)) && (
        <Card title={t('quotationDetail.notas')} icon={<FileText size={18} />} className="md:col-span-2">
          {Boolean(q.notes) && (
            <div className="mb-3">
              <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('quotationDetail.notas')}</p>
              <p className="text-sm text-gray-300">{String(q.notes)}</p>
            </div>
          )}
          {Boolean(q.internal_notes) && (
            <div className="bg-yellow-900/20 border border-yellow-800/30 rounded-lg p-3">
              <p className="text-xs text-yellow-400 mb-1">{t('quotationDetail.internalNotes')}</p>
              <p className="text-sm text-gray-300">{String(q.internal_notes)}</p>
            </div>
          )}
        </Card>
      )}

      {/* Resultado (si ganada/perdida) */}
      {(String(q.status) === 'ganada' || String(q.status) === 'perdida') && (
        <Card title={t('quotationDetail.resultado')} icon={String(q.status) === 'ganada' ? <CheckCircle size={18} className="text-green-400" /> : <XCircle size={18} className="text-red-400" />} className="md:col-span-2">
          <dl className="space-y-2 text-sm">
            <div>
              <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.fechaResultado')}</dt>
              <dd className="text-gray-200">{q.won_lost_date ? new Date(String(q.won_lost_date)).toLocaleDateString('es-ES') : '-'}</dd>
            </div>
            {Boolean(q.won_lost_reason) && (
              <div>
                <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.reason')}</dt>
                <dd className="text-gray-200">{String(q.won_lost_reason)}</dd>
              </div>
            )}
            {Boolean(q.competitor_name) && (
              <div>
                <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.competitor')}</dt>
                <dd className="text-gray-200">{String(q.competitor_name)}</dd>
              </div>
            )}
            {Boolean(q.competitor_price_eur) && (
              <div>
                <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('quotationDetail.competitorPrice')}</dt>
                <dd className="text-gray-200">{Number(q.competitor_price_eur).toLocaleString('es-ES', { minimumFractionDigits: 2 })} EUR</dd>
              </div>
            )}
          </dl>
        </Card>
      )}
    </div>
  )
}

// ============================================================
// TAB: Lineas
// ============================================================
function TabLineas({ quotationId, status }: { quotationId: string; status: string }) {
  const { t } = useTranslation()
  const { data: linesRaw } = useQuotationLines(quotationId)
  const createLineMut = useCreateQuotationLine()
  const { canWrite } = usePermissions()
  const [showAdd, setShowAdd] = useState(false)
  const [newLine, setNewLine] = useState({ concept: 'mecanizado', description: '', estimated_hours: '', cost_per_hour_eur: '', material_cost_eur: '', total_cost_eur: '' })

  const lines = normalizeApiList<Record<string, unknown>>(linesRaw)

  const totalCost = lines.reduce((sum, l) => sum + Number(l.total_cost_eur || 0), 0)
  const totalPrice = lines.reduce((sum, l) => sum + Number(l.selling_price_eur || 0), 0)
  const totalHours = lines.reduce((sum, l) => sum + Number(l.estimated_hours || 0), 0)

  const concepts = [
    'diseno', 'mecanizado', 'electroerosion', 'rectificado', 'tratamiento_termico',
    'tratamiento_superficie', 'montaje', 'ajuste', 'material_troquel', 'material_pieza',
    'componentes_normalizados', 'subcontratacion', 'transporte', 'margen', 'otro',
  ]

  const handleAddLine = () => {
    if (!newLine.description.trim()) return
    createLineMut.mutate({
      quotationId,
      data: {
        concept: newLine.concept,
        description: newLine.description,
        estimated_hours: newLine.estimated_hours ? parseFloat(newLine.estimated_hours) : undefined,
        cost_per_hour_eur: newLine.cost_per_hour_eur ? parseFloat(newLine.cost_per_hour_eur) : undefined,
        material_cost_eur: newLine.material_cost_eur ? parseFloat(newLine.material_cost_eur) : undefined,
        total_cost_eur: newLine.total_cost_eur ? parseFloat(newLine.total_cost_eur) : undefined,
      },
    }, {
      onSuccess: () => {
        setShowAdd(false)
        setNewLine({ concept: 'mecanizado', description: '', estimated_hours: '', cost_per_hour_eur: '', material_cost_eur: '', total_cost_eur: '' })
      },
    })
  }

  return (
    <div className="space-y-4">
      <Card title={`${t('quotationDetail.addLine')} (${lines.length})`} icon={<DollarSign size={18} />}>
        {lines.length === 0 ? (
          <div className="text-center py-8 text-gray-600 dark:text-gray-300">
            <DollarSign size={32} className="mx-auto mb-2 opacity-50" />
            <p className="text-sm">{t('quotationDetail.emptyLines')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700/50">
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('quotationDetail.tableColumnIndex')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('quotationDetail.tableColumnConcept')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('quotationDetail.tableColumnDescription')}</th>
                  <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('quotationDetail.tableColumnHours')}</th>
                  <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('quotationDetail.tableColumnEur')}</th>
                  <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('quotationDetail.tableColumnMaterial')}</th>
                  <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('quotationDetail.tableColumnTotalCost')}</th>
                  <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('quotationDetail.tableColumnPrice')}</th>
                </tr>
              </thead>
              <tbody>
                {lines.map((l, idx) => (
                  <tr key={idx} className="border-b border-gray-700/20 hover:bg-gray-700/20 transition-colors">
                    <td className="px-3 py-2 text-gray-600 dark:text-gray-300 text-xs">{Number(l.line_number)}</td>
                    <td className="px-3 py-2 text-gray-300 text-xs capitalize">{String(l.concept).replace(/_/g, ' ')}</td>
                    <td className="px-3 py-2 text-gray-200">{String(l.description || '-')}</td>
                    <td className="px-3 py-2 text-right font-mono text-gray-500 dark:text-gray-400">{l.estimated_hours ? Number(l.estimated_hours).toFixed(1) : '-'}</td>
                    <td className="px-3 py-2 text-right font-mono text-gray-500 dark:text-gray-400">{l.cost_per_hour_eur ? Number(l.cost_per_hour_eur).toFixed(2) : '-'}</td>
                    <td className="px-3 py-2 text-right font-mono text-gray-500 dark:text-gray-400">{l.material_cost_eur ? Number(l.material_cost_eur).toLocaleString('es-ES') : '-'}</td>
                    <td className="px-3 py-2 text-right font-mono text-gray-200 font-semibold">{l.total_cost_eur ? Number(l.total_cost_eur).toLocaleString('es-ES', { minimumFractionDigits: 2 }) : '-'}</td>
                    <td className="px-3 py-2 text-right font-mono text-[#c8a96e]">{l.selling_price_eur ? Number(l.selling_price_eur).toLocaleString('es-ES', { minimumFractionDigits: 2 }) : '-'}</td>
                  </tr>
                ))}
              </tbody>
              <tfoot>
                <tr className="border-t-2 border-gray-600">
                  <td colSpan={3} className="px-3 py-2 font-semibold text-gray-200">{t('quotationDetail.tableTotal')}</td>
                  <td className="px-3 py-2 text-right font-mono font-semibold text-gray-300">{totalHours.toFixed(1)}</td>
                  <td />
                  <td />
                  <td className="px-3 py-2 text-right font-mono font-semibold text-gray-200">{totalCost.toLocaleString('es-ES', { minimumFractionDigits: 2 })}</td>
                  <td className="px-3 py-2 text-right font-mono font-semibold text-[#c8a96e]">{totalPrice.toLocaleString('es-ES', { minimumFractionDigits: 2 })}</td>
                </tr>
              </tfoot>
            </table>
          </div>
        )}

        {/* Add line */}
        {canWrite('gmao') && status === 'borrador' && (
          <div className="mt-4">
            {!showAdd ? (
              <Button variant="secondary" size="sm" icon={<Plus size={14} />} onClick={() => setShowAdd(true)}>
                {t('quotationDetail.addLine')}
              </Button>
            ) : (
              <div className="bg-gray-900/50 p-4 rounded-lg border border-gray-700/50 space-y-3">
                <div className="grid grid-cols-2 md:grid-cols-3 gap-3">
                  <div>
                    <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.concepto')}</label>
                    <select
                      value={newLine.concept}
                      onChange={e => setNewLine(p => ({ ...p, concept: e.target.value }))}
                      className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200"
                    >
                      {concepts.map(c => (
                        <option key={c} value={c}>{c.replace(/_/g, ' ')}</option>
                      ))}
                    </select>
                  </div>
                  <div className="col-span-2">
                    <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.description')} *</label>
                    <input
                      value={newLine.description}
                      onChange={e => setNewLine(p => ({ ...p, description: e.target.value }))}
                      className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200"
                    />
                  </div>
                  <div>
                    <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.horas')}</label>
                    <input type="number" step="0.5" value={newLine.estimated_hours}
                      onChange={e => setNewLine(p => ({ ...p, estimated_hours: e.target.value }))}
                      className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200" />
                  </div>
                  <div>
                    <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.costePerHour')}</label>
                    <input type="number" step="0.01" value={newLine.cost_per_hour_eur}
                      onChange={e => setNewLine(p => ({ ...p, cost_per_hour_eur: e.target.value }))}
                      className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200" />
                  </div>
                  <div>
                    <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.costeTotal')}</label>
                    <input type="number" step="0.01" value={newLine.total_cost_eur}
                      onChange={e => setNewLine(p => ({ ...p, total_cost_eur: e.target.value }))}
                      className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200" />
                  </div>
                </div>
                <div className="flex gap-2">
                  <Button variant="primary" size="sm" loading={createLineMut.isPending} onClick={handleAddLine}>
                    {t('quotationDetail.guardar')}
                  </Button>
                  <Button variant="ghost" size="sm" onClick={() => setShowAdd(false)}>{t('quotationDetail.cancel')}</Button>
                </div>
              </div>
            )}
          </div>
        )}
      </Card>
    </div>
  )
}

// ============================================================
// TAB: DNA Match
// ============================================================
function TabDnaMatch({ quotationId }: { quotationId: string }) {
  const { t } = useTranslation()
  const dnaMatchMut = useDnaMatch()
  const [criteria, setCriteria] = useState({
    process_type: '', num_stages_min: '', num_stages_max: '',
    strip_width_min_mm: '', strip_width_max_mm: '', part_complexity: '',
  })
  const [results, setResults] = useState<Array<Record<string, unknown>>>([])
  const [searched, setSearched] = useState(false)

  const handleSearch = () => {
    const req: Record<string, unknown> = {}
    if (criteria.process_type) req.process_type = criteria.process_type
    if (criteria.num_stages_min) req.num_stages_min = parseInt(criteria.num_stages_min)
    if (criteria.num_stages_max) req.num_stages_max = parseInt(criteria.num_stages_max)
    if (criteria.strip_width_min_mm) req.strip_width_min_mm = parseFloat(criteria.strip_width_min_mm)
    if (criteria.strip_width_max_mm) req.strip_width_max_mm = parseFloat(criteria.strip_width_max_mm)
    if (criteria.part_complexity) req.part_complexity = criteria.part_complexity

    dnaMatchMut.mutate({ quotationId, data: req }, {
      onSuccess: (data: Record<string, unknown>) => {
        setResults(Array.isArray(data.results) ? data.results as Array<Record<string, unknown>> : [])
        setSearched(true)
      },
    })
  }

  return (
    <div className="space-y-4">
      {/* Search criteria */}
      <Card title={t('quotationDetail.criteriosDeBusquedaDna')} icon={<Dna size={18} />}>
        <div className="grid grid-cols-2 md:grid-cols-3 gap-3">
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.procesoTipo')}</label>
            <select
              value={criteria.process_type}
              onChange={e => setCriteria(p => ({ ...p, process_type: e.target.value }))}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200"
            >
              <option value="">{t('quotationDetail.any')}</option>
              <option value="progresivo">{t('quotationDetail.procesosProgresivo')}</option>
              <option value="transfer">{t('quotationDetail.procesosTransfer')}</option>
              <option value="simple">{t('quotationDetail.procesosSimple')}</option>
            </select>
          </div>
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.etapasMin')}</label>
            <input type="number" value={criteria.num_stages_min}
              onChange={e => setCriteria(p => ({ ...p, num_stages_min: e.target.value }))}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200" />
          </div>
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.etapasMax')}</label>
            <input type="number" value={criteria.num_stages_max}
              onChange={e => setCriteria(p => ({ ...p, num_stages_max: e.target.value }))}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200" />
          </div>
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.anchoArtesanalMin')}</label>
            <input type="number" step="0.1" value={criteria.strip_width_min_mm}
              onChange={e => setCriteria(p => ({ ...p, strip_width_min_mm: e.target.value }))}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200" />
          </div>
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.anchoArtesanalMax')}</label>
            <input type="number" step="0.1" value={criteria.strip_width_max_mm}
              onChange={e => setCriteria(p => ({ ...p, strip_width_max_mm: e.target.value }))}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200" />
          </div>
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.complejidad')}</label>
            <select
              value={criteria.part_complexity}
              onChange={e => setCriteria(p => ({ ...p, part_complexity: e.target.value }))}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200"
            >
              <option value="">{t('quotationDetail.any')}</option>
              <option value="baja">{t('quotationDetail.complejidadBaja')}</option>
              <option value="media">{t('quotationDetail.complejidadMedia')}</option>
              <option value="alta">{t('quotationDetail.complejidadAlta')}</option>
              <option value="muy_alta">{t('quotationDetail.complejidadMuyAlta')}</option>
            </select>
          </div>
        </div>
        <div className="mt-4">
          <Button variant="primary" size="sm" loading={dnaMatchMut.isPending}
            icon={<Dna size={14} />} onClick={handleSearch}>
            {t('quotationDetail.buscarTroquelesSimilares')}
          </Button>
        </div>
      </Card>

      {/* Results */}
      {searched && (
        <Card title={`${t('quotationDetail.results')} (${results.length})`} icon={<TrendingUp size={18} />}>
          {results.length === 0 ? (
            <div className="text-center py-8 text-gray-600 dark:text-gray-300">
              <Dna size={32} className="mx-auto mb-2 opacity-50" />
              <p className="text-sm">{t('quotationDetail.emptyResults')}</p>
            </div>
          ) : (
            <div className="space-y-3">
              {results.map((r, idx) => {
                const score = Number(r.match_score || 0)
                const scoreCls = score >= 70 ? 'text-green-400' : score >= 40 ? 'text-yellow-400' : 'text-orange-400'
                const barCls = score >= 70 ? 'bg-green-500' : score >= 40 ? 'bg-[#c8a96e]' : 'bg-orange-500'
                return (
                  <div key={idx} className="bg-gray-900/50 border border-gray-700/50 rounded-lg p-4">
                    <div className="flex items-center justify-between mb-2">
                      <div>
                        <span className="font-mono text-sm font-semibold text-gray-200">{String(r.die_number || '-')}</span>
                        <span className="ml-2 text-xs text-gray-600 dark:text-gray-300">{String(r.process_type || '-')}</span>
                      </div>
                      <span className={clsx('text-2xl font-bold', scoreCls)}>{score.toFixed(0)}%</span>
                    </div>
                    <div className="h-2 bg-gray-700 rounded-full overflow-hidden mb-2">
                      <div className={clsx('h-full rounded-full', barCls)} style={{ width: `${score}%` }} />
                    </div>
                    <div className="grid grid-cols-3 gap-2 text-xs text-gray-600 dark:text-gray-300">
                      <span>{t('quotationDetail.etapas')}: {r.num_stages != null ? String(r.num_stages) : '-'}</span>
                      <span>{t('quotationDetail.ancho')}: {r.strip_width_mm != null ? `${Number(r.strip_width_mm).toFixed(1)} mm` : '-'}</span>
                      <span>{String(r.description || '').substring(0, 50)}</span>
                    </div>
                  </div>
                )
              })}
            </div>
          )}
        </Card>
      )}
    </div>
  )
}

// ============================================================
// TAB: Actividad
// ============================================================
function TabActividad({ quotationId }: { quotationId: string }) {
  const { t } = useTranslation()
  const { data: activityRaw } = useQuotationActivity(quotationId)
  const createActivityMut = useCreateActivity()
  const { canWrite } = usePermissions()
  const [showAdd, setShowAdd] = useState(false)
  const [newAct, setNewAct] = useState({ activity_type: 'llamada', description: '', next_action: '' })

  const activities = normalizeApiList<Record<string, unknown>>(activityRaw)

  // Activity type labels mapping
  const activityTypeLabelsMap: Record<string, string> = {
    llamada: 'Llamada',
    email: 'Email',
    Reunión: 'Reunión',
    visita: 'Visita',
    envio_oferta: 'Envío Oferta',
    negociacion: 'Negociación',
    seguimiento: 'Seguimiento',
    reclamacion: 'Reclamación',
    feedback: 'Feedback',
    otro: 'Otro',
  }

  const handleAdd = () => {
    if (!newAct.description.trim()) return
    createActivityMut.mutate({
      entity_type: 'quotation',
      entity_id: quotationId,
      activity_type: newAct.activity_type,
      description: newAct.description,
      next_action: newAct.next_action || undefined,
    }, {
      onSuccess: () => {
        setShowAdd(false)
        setNewAct({ activity_type: 'llamada', description: '', next_action: '' })
      },
    })
  }

  return (
    <Card title={`${t('quotationDetail.activityCommercial')} (${activities.length})`} icon={<Activity size={18} />}>
      {activities.length === 0 && !showAdd ? (
        <div className="text-center py-8 text-gray-600 dark:text-gray-300">
          <Activity size={32} className="mx-auto mb-2 opacity-50" />
          <p className="text-sm">{t('quotationDetail.emptyActivity')}</p>
        </div>
      ) : (
        <div className="relative">
          {activities.length > 0 && <div className="absolute left-5 top-4 bottom-4 w-0.5 bg-gray-700" />}
          <div className="space-y-4">
            {activities.map((a, idx) => (
              <div key={idx} className="ml-10 border-l-2 border-gray-600 bg-gray-800/50 rounded-lg p-4 relative">
                <div className="absolute -left-[1.9rem] top-4 w-6 h-6 rounded-full flex items-center justify-center z-10 bg-gray-900 text-[#c8a96e]">
                  <Calendar size={12} />
                </div>
                <div className="flex items-start justify-between mb-1">
                  <div>
                    <span className="text-xs font-semibold text-[#c8a96e] uppercase">{activityTypeLabelsMap[String(a.activity_type)] || String(a.activity_type)}</span>
                    <span className="ml-2 text-xs text-gray-600 dark:text-gray-300">{String(a.performed_by_name || '-')}</span>
                  </div>
                  <span className="text-xs text-gray-600">
                    {a.activity_date ? new Date(String(a.activity_date)).toLocaleString('es-ES') : '-'}
                  </span>
                </div>
                <p className="text-sm text-gray-300">{String(a.description || '-')}</p>
                {Boolean(a.next_action) && (
                  <div className="mt-2 bg-gray-700/30 rounded p-2">
                    <p className="text-xs text-gray-600 dark:text-gray-300">{t('quotationDetail.nextActionDateLabel')} <span className="text-gray-500 dark:text-gray-400">{String(a.next_action)}</span></p>
                    {Boolean(a.next_action_date) && <p className="text-xs text-gray-600 dark:text-gray-300">{t('quotationDetail.nextActionDate')}: {new Date(String(a.next_action_date)).toLocaleDateString('es-ES')}</p>}
                  </div>
                )}
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Add activity */}
      {canWrite('gmao') && (
        <div className="mt-4">
          {!showAdd ? (
            <Button variant="secondary" size="sm" icon={<Plus size={14} />} onClick={() => setShowAdd(true)}>
              {t('quotationDetail.registrarActividad')}
            </Button>
          ) : (
            <div className="bg-gray-900/50 p-4 rounded-lg border border-gray-700/50 space-y-3">
              <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                <div>
                  <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.tipoActividad')}</label>
                  <select
                    value={newAct.activity_type}
                    onChange={e => setNewAct(p => ({ ...p, activity_type: e.target.value }))}
                    className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200"
                  >
                    {Object.entries(activityTypeLabelsMap).map(([k, v]) => (
                      <option key={k} value={k}>{v}</option>
                    ))}
                  </select>
                </div>
                <div>
                  <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.nextAction')}</label>
                  <input value={newAct.next_action}
                    onChange={e => setNewAct(p => ({ ...p, next_action: e.target.value }))}
                    className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200" />
                </div>
              </div>
              <div>
                <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('quotationDetail.description')} *</label>
                <textarea value={newAct.description}
                  onChange={e => setNewAct(p => ({ ...p, description: e.target.value }))}
                  rows={2}
                  className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200" />
              </div>
              <div className="flex gap-2">
                <Button variant="primary" size="sm" loading={createActivityMut.isPending} onClick={handleAdd}>{t('quotationDetail.guardar')}</Button>
                <Button variant="ghost" size="sm" onClick={() => setShowAdd(false)}>{t('quotationDetail.cancel')}</Button>
              </div>
            </div>
          )}
        </div>
      )}
    </Card>
  )
}
