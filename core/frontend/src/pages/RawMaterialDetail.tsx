/**
 * RawMaterialDetail - PaverBD
 * Detalle de lote de materia prima con 3 tabs:
 *   General | Inspección | Trazabilidad
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  Package, ShieldCheck, Link2, FileText,
  Download, CheckCircle, XCircle, AlertTriangle,
  ExternalLink,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import EntityLink from '../components/ui/EntityLink'
import { Button, Card } from '../components/ui'
import {
  useRawMaterial, useRawMaterialInspection, useRawMaterialTraceability,
  useApproveRawMaterial, useRejectRawMaterial, useConditionalRawMaterial,
} from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { extractItems } from '../services/api'
import clsx from 'clsx'

// ---- Config ----
const inspectionConfig: Record<string, { labelKey: string; bg: string; text: string }> = {
  aprobada:    { labelKey: 'rawMaterialDetail.statusApproved',    bg: 'bg-green-900/60',  text: 'text-green-300' },
  rechazada:   { labelKey: 'rawMaterialDetail.statusRejected',   bg: 'bg-red-900/60',    text: 'text-red-300' },
  pendiente:   { labelKey: 'rawMaterialDetail.statusPending',   bg: 'bg-gray-700',      text: 'text-gray-400' },
  condiciónal: { labelKey: 'rawMaterialDetail.statusConditional', bg: 'bg-orange-900/60', text: 'text-orange-300' },
}

type TabKey = 'general' | 'inspection' | 'traceability'
const tabs: { key: TabKey; label: string; icon: typeof Package }[] = [
  { key: 'general', label: 'General', icon: Package },
  { key: 'inspection', label: 'Inspección', icon: ShieldCheck },
  { key: 'traceability', label: 'Trazabilidad', icon: Link2 },
]

export default function RawMaterialDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const { data: lot, isLoading } = useRawMaterial(id!)
  const [activeTab, setActiveTab] = useState<TabKey>('general')

  if (isLoading) {
    return (
      <div className="animate-pulse space-y-4">
        <div className="h-10 bg-gray-700/50 rounded-lg w-1/3" />
        <div className="h-64 bg-gray-700/50 rounded-xl" />
      </div>
    )
  }

  const m = lot as Record<string, unknown> | undefined
  if (!m) return <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('rawMaterialDetail.notFound')}</div>

  const insStatus = String(m.inspection_status || 'pendiente')
  const insCfg = inspectionConfig[insStatus] || inspectionConfig.pendiente

  return (
    <div className="space-y-4">
      {/* Header */}
      <PageHeader
        backTo="/raw-materials"
        title={String(m.lot_code)}
        subtitle={
          <>
            <span>{String(m.material_name || 'Material')}</span>
            <span>-</span>
            <EntityLink type="supplier" id={m.supplier_id as string} label={String(m.supplier_name || 'Proveedor')} className="text-sm" />
          </>
        }
        badges={
          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', insCfg.bg, insCfg.text)}>
            {t(insCfg.labelKey)}
          </span>
        }
      />

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-800/50 p-1 rounded-lg overflow-x-auto">
        {tabs.map(t => {
          const Icon = t.icon
          return (
            <button
              key={t.key}
              onClick={() => setActiveTab(t.key)}
              className={clsx(
                'flex items-center gap-1.5 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap',
                activeTab === t.key
                  ? 'bg-gray-700 text-[#c8a96e] shadow-sm'
                  : 'text-gray-600 dark:text-gray-300 hover:text-gray-300'
              )}
            >
              <Icon size={14} />
              {t.label}
            </button>
          )
        })}
      </div>

      {/* Tab content */}
      {activeTab === 'general' && <TabGeneral m={m} />}
      {activeTab === 'inspection' && <TabInspeccion lotId={id!} m={m} />}
      {activeTab === 'traceability' && <TabTrazabilidad lotId={id!} />}
    </div>
  )
}

// ============================================================
// TAB: General
// ============================================================
function TabGeneral({ m }: { m: Record<string, unknown> }) {
  const { t } = useTranslation()
  const chemComp = normalizeApiList<Record<string, unknown>>(m.chemical_composition)
  const mechProps = normalizeApiList<Record<string, unknown>>(m.mechanical_properties)

  return (
    <div className="space-y-4">
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <Card title={t('rawMaterialDetail.datosDelLote')} icon={<Package size={18} />}>
          <dl className="space-y-3 text-sm">
            {([
              [t('rawMaterialDetail.lotCode'), m.lot_code],
              [t('rawMaterialDetail.material'), m.material_name || m.material_code || '-'],
              [t('rawMaterialDetail.format'), m.material_format || '-'],
              [t('rawMaterialDetail.supplier'), m.supplier_name || '-'],
              [t('rawMaterialDetail.weight'), m.weight_kg != null ? `${Number(m.weight_kg).toLocaleString('es-ES')} kg` : '-'],
              [t('rawMaterialDetail.status'), m.status || '-'],
              [t('rawMaterialDetail.receptionDate'), m.reception_date ? new Date(String(m.reception_date)).toLocaleDateString('es-ES') : '-'],
            ] as [string, unknown][]).map(([k, v]) => (
              <div key={k}>
                <dt className="text-gray-600 dark:text-gray-300 text-xs">{k}</dt>
                <dd className="font-medium text-gray-200">{String(v ?? '-')}</dd>
              </div>
            ))}
          </dl>
        </Card>

        <Card title={t('rawMaterialDetail.certificado')} icon={<FileText size={18} />}>
          {m.certificate_url ? (
            <div className="space-y-3">
              <p className="text-sm text-gray-500 dark:text-gray-400">{t('rawMaterialDetail.certificateAvailable')}</p>
              <a
                href={String(m.certificate_url)}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-2 px-3 py-2 bg-[#c8a96e]/10 text-[#c8a96e] rounded-lg hover:bg-[#c8a96e]/20 transition-colors text-sm"
              >
                <Download size={14} />
                {t('rawMaterialDetail.downloadCertificate')}
              </a>
            </div>
          ) : (
            <p className="text-sm text-gray-600 dark:text-gray-300">{t('rawMaterialDetail.noCertificateAttached')}</p>
          )}
          {Boolean(m.certificate_number) && (
            <div className="mt-3">
              <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('rawMaterialDetail.certificateNumber')}</dt>
              <dd className="font-mono text-sm text-gray-200">{String(m.certificate_number)}</dd>
            </div>
          )}
        </Card>
      </div>

      {/* Composición quimica */}
      <Card title={t('rawMaterialDetail.composicionQuimica')}>
        {chemComp.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-4">{t('rawMaterialDetail.noChemicalData')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700/50">
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('rawMaterialDetail.element')}</th>
                  <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('rawMaterialDetail.minPercent')}</th>
                  <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('rawMaterialDetail.actualPercent')}</th>
                  <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('rawMaterialDetail.maxPercent')}</th>
                </tr>
              </thead>
              <tbody>
                {chemComp.map((c, idx) => {
                  const real = Number(c.actual || c.value || 0)
                  const min = Number(c.min || 0)
                  const max = Number(c.max || 100)
                  const inRange = real >= min && real <= max
                  return (
                    <tr key={idx} className="border-b border-gray-700/20">
                      <td className="px-3 py-2 text-gray-200 font-medium">{String(c.element || c.name || '-')}</td>
                      <td className="px-3 py-2 text-right text-gray-600 dark:text-gray-300 font-mono">{min.toFixed(3)}</td>
                      <td className={clsx('px-3 py-2 text-right font-mono font-semibold', inRange ? 'text-green-400' : 'text-red-400')}>
                        {real.toFixed(3)}
                      </td>
                      <td className="px-3 py-2 text-right text-gray-600 dark:text-gray-300 font-mono">{max.toFixed(3)}</td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      {/* Propiedades Mecánicas */}
      <Card title={t('rawMaterialDetail.propiedadesMecanicas')}>
        {mechProps.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-4">{t('rawMaterialDetail.noMechanicalData')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700/50">
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('rawMaterialDetail.property')}</th>
                  <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('rawMaterialDetail.value')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('rawMaterialDetail.unit')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('rawMaterialDetail.range')}</th>
                </tr>
              </thead>
              <tbody>
                {mechProps.map((p, idx) => (
                  <tr key={idx} className="border-b border-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{String(p.property || p.name || '-')}</td>
                    <td className="px-3 py-2 text-right font-mono text-gray-200">{String(p.value ?? '-')}</td>
                    <td className="px-3 py-2 text-gray-500 dark:text-gray-400">{String(p.unit || '-')}</td>
                    <td className="px-3 py-2 text-gray-600 dark:text-gray-300 text-xs">
                      {p.min != null && p.max != null ? `${p.min} - ${p.max}` : '-'}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  )
}

// ============================================================
// TAB: Inspección
// ============================================================
function TabInspeccion({ lotId, m }: { lotId: string; m: Record<string, unknown> }) {
  const { t } = useTranslation()
  const { data: inspRaw } = useRawMaterialInspection(lotId)
  const approveMut = useApproveRawMaterial()
  const rejectMut = useRejectRawMaterial()
  const conditionalMut = useConditionalRawMaterial()
  const { canApprove } = usePermissions()

  const [notes, setNotes] = useState('')

  const inspection = inspRaw as Record<string, unknown> | undefined
  const currentStatus = String(inspection?.status || m.inspection_status || 'pendiente')
  const insCfg = inspectionConfig[currentStatus] || inspectionConfig.pendiente
  const anyPending = approveMut.isPending || rejectMut.isPending || conditionalMut.isPending

  return (
    <Card title={t('rawMaterialDetail.inspeccionDeCalidad')} icon={<ShieldCheck size={18} />}>
      <div className="space-y-4">
        <div className="flex items-center gap-3">
          <span className="text-sm text-gray-500 dark:text-gray-400">{t('rawMaterialDetail.currentStatus')}</span>
          <span className={clsx('inline-flex px-3 py-1.5 rounded-full text-sm font-medium', insCfg.bg, insCfg.text)}>
            {t(insCfg.labelKey)}
          </span>
        </div>

        {Boolean(inspection?.inspector_name) && (
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('rawMaterialDetail.inspector')}</dt>
            <dd className="text-sm text-gray-200">{String(inspection!.inspector_name)}</dd>
          </div>
        )}

        {Boolean(inspection?.inspection_date) && (
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('rawMaterialDetail.inspectionDate')}</dt>
            <dd className="text-sm text-gray-200">
              {new Date(String(inspection!.inspection_date)).toLocaleString('es-ES')}
            </dd>
          </div>
        )}

        {Boolean(inspection?.notes) && (
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('rawMaterialDetail.notes')}</dt>
            <dd className="text-sm text-gray-300 whitespace-pre-wrap bg-gray-700/30 p-3 rounded-lg">
              {String(inspection!.notes)}
            </dd>
          </div>
        )}

        {/* Action area */}
        {canApprove('gmao') && currentStatus === 'pendiente' && (
          <div className="border-t border-gray-700 pt-4 space-y-3">
            <textarea
              value={notes}
              onChange={e => setNotes(e.target.value)}
              placeholder={t('rawMaterialDetail.notasDeInspeccionOpcional')}
              rows={3}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e] resize-none"
            />
            <div className="flex flex-wrap gap-2">
              <Button variant="success" icon={<CheckCircle size={14} />}
                loading={approveMut.isPending} disabled={anyPending}
                onClick={() => approveMut.mutate({ id: lotId, data: { notes } })}>
                {t('rawMaterialDetail.approve')}
              </Button>
              <Button variant="danger" icon={<XCircle size={14} />}
                loading={rejectMut.isPending} disabled={anyPending}
                onClick={() => rejectMut.mutate({ id: lotId, data: { notes } })}>
                {t('rawMaterialDetail.reject')}
              </Button>
              <Button variant="secondary" icon={<AlertTriangle size={14} />}
                loading={conditionalMut.isPending} disabled={anyPending}
                onClick={() => conditionalMut.mutate({ id: lotId, data: { notes } })}>
                {t('rawMaterialDetail.conditional')}
              </Button>
            </div>
          </div>
        )}
      </div>
    </Card>
  )
}

// ============================================================
// TAB: Trazabilidad
// ============================================================
function TabTrazabilidad({ lotId }: { lotId: string }) {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { data: traceRaw } = useRawMaterialTraceability(lotId)
  const traces = extractItems<Record<string, unknown>>(traceRaw)

  return (
    <Card title={t('rawMaterialDetail.manufacturingComponents', { count: traces.length })} icon={<Link2 size={18} />}>
      {traces.length === 0 ? (
        <div className="text-center py-8 text-gray-600 dark:text-gray-300">
          <Link2 size={32} className="mx-auto mb-2 opacity-50" />
          <p className="text-sm">{t('rawMaterialDetail.noManufacturedComponents')}</p>
        </div>
      ) : (
        <div className="divide-y divide-gray-700/30">
          {traces.map((tr, idx) => (
            <div key={idx} className="flex items-center justify-between py-3">
              <div>
                <p className="text-sm font-medium text-gray-200">{String(tr.component_name || tr.component_code || '-')}</p>
                <div className="flex gap-3 text-xs text-gray-600 dark:text-gray-300 mt-0.5">
                  {Boolean(tr.die_number) && (
                    <span>{t('rawMaterialDetail.die')}: <span className="font-mono text-gray-500 dark:text-gray-400">{String(tr.die_number)}</span></span>
                  )}
                  {Boolean(tr.wo_number) && (
                    <span>{t('rawMaterialDetail.wo')}: <span className="font-mono text-gray-500 dark:text-gray-400">{String(tr.wo_number)}</span></span>
                  )}
                  {Boolean(tr.of_number) && (
                    <span>{t('rawMaterialDetail.of')}: <span className="font-mono text-gray-500 dark:text-gray-400">{String(tr.of_number)}</span></span>
                  )}
                </div>
              </div>
              <div className="flex gap-2">
                {Boolean(tr.die_id) && (
                  <button
                    onClick={() => navigate(`/dies/${tr.die_id}`)}
                    className="text-xs text-[#c8a96e] hover:underline flex items-center gap-1"
                  >
                    <ExternalLink size={10} />
                    {t('rawMaterialDetail.die')}
                  </button>
                )}
                {Boolean(tr.wo_id) && (
                  <button
                    onClick={() => navigate(`/work-orders/${tr.wo_id}`)}
                    className="text-xs text-[#c8a96e] hover:underline flex items-center gap-1"
                  >
                    <ExternalLink size={10} />
                    {t('rawMaterialDetail.wo')}
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      )}
    </Card>
  )
}
