import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import {
  ArrowLeft, CheckCircle, Play, Archive, Cpu, ShieldCheck,
  FileDigit, Hash, Calendar, AlertTriangle, Info,
} from 'lucide-react'
import { Button, Badge, Card } from '../components/ui'
import EntityLink from '../components/ui/EntityLink'
import { useCncProgram } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { cncPrograms } from '../services/api'
import { useMutation, useQueryClient } from '@tanstack/react-query'

const machineLabels: Record<string, string> = {
  edm_wire: 'Hilo (EDM)',
  cnc_mill: 'Centro Mecanizado',
  cnc_lathe: 'Torno CNC',
  subcontract: 'Subcontratación',
  edm_sink: 'EDM Penetración',
  grinder: 'Rectificadora',
  press: 'Prensa',
}

const approvalLabels: Record<string, string> = {
  biometric: 'Biométrico',
  digital_signature: 'Firma Digital',
  manual: 'Manual',
}

export default function CncProgramDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const { data: program, isLoading } = useCncProgram(id!)
  const { canApprove } = usePermissions()

  const [approvalMethod, setApprovalMethod] = useState('manual')
  const [showApproveDialog, setShowApproveDialog] = useState(false)
  const [validationResult, setValidationResult] = useState<{ is_valid?: boolean; errors?: string[]; warnings?: string[] } | null>(null)

  const invalidate = () => {
    queryClient.invalidateQueries({ queryKey: ['cnc-program', id] })
    queryClient.invalidateQueries({ queryKey: ['cnc-programs'] })
  }

  const approveMut = useMutation({
    mutationFn: () => cncPrograms.approve(id!, { approval_method: approvalMethod }),
    onSuccess: () => { invalidate(); setShowApproveDialog(false) },
  })

  const activateMut = useMutation({
    mutationFn: () => cncPrograms.activate(id!),
    onSuccess: invalidate,
  })

  const retireMut = useMutation({
    mutationFn: () => cncPrograms.retire(id!),
    onSuccess: invalidate,
  })

  const validateMut = useMutation({
    mutationFn: () => cncPrograms.validate(id!),
    onSuccess: (data) => setValidationResult(data as { is_valid?: boolean; errors?: string[]; warnings?: string[] }),
  })

  if (isLoading) return <div className="animate-pulse"><div className="h-64 bg-gray-100 rounded-xl" /></div>

  const p = program as Record<string, string | number | boolean | null | undefined> | undefined
  if (!p) return <div className="text-center py-12 text-gray-400">{t('cncProgram.notFound')}</div>

  const st = String(p.status)
  const anyPending = approveMut.isPending || activateMut.isPending || retireMut.isPending

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/cnc-programs')}>
          <ArrowLeft size={16} /> {t('common.back')}
        </Button>
        <div className="flex-1">
          <div className="flex items-center gap-3">
            <Cpu size={24} className="text-paver-blue" />
            <h1 className="text-2xl font-bold text-gray-800 font-mono">{String(p.program_number)}</h1>
            <Badge value={st} type="cnc-status" />
            <span className="inline-flex items-center px-2 py-0.5 rounded bg-indigo-50 text-indigo-700 text-xs font-mono font-medium">
              {String(p.version_id)}
            </span>
          </div>
          <p className="text-sm text-gray-500 mt-1 flex items-center gap-1 flex-wrap">
            <span>Troquel:</span> <EntityLink type="die" id={p.die_id as string} label={String(p.die_number || '')} fallback="-" className="text-sm" />
            <span className="mx-1">&middot;</span>
            <span>Máquina:</span> <EntityLink type="machine" id={p.machine_id as string} label={machineLabels[String(p.machine_type)] || String(p.machine_type)} fallback="-" className="text-sm" />
          </p>
        </div>

        {/* Botones de flujo */}
        <div className="flex gap-2 flex-wrap">
          {/* Validar integridad */}
          <Button variant="ghost" size="sm" icon={<ShieldCheck size={16} />}
            loading={validateMut.isPending}
            onClick={() => validateMut.mutate()}>
            {t('cncProgramDetail.validar')}
          </Button>

          {/* Aprobar: draft → approved (nivel 4+) */}
          {st === 'draft' && canApprove('gmao') && (
            <Button variant="primary" icon={<CheckCircle size={16} />}
              disabled={anyPending}
              onClick={() => setShowApproveDialog(true)}>
              {t('cncProgramDetail.aprobar')}
            </Button>
          )}

          {/* Activar: approved → active (nivel 3+) */}
          {st === 'approved' && canApprove('gmao') && (
            <Button variant="success" icon={<Play size={16} />}
              loading={activateMut.isPending} disabled={anyPending}
              onClick={() => activateMut.mutate()}>
              {t('cncProgramDetail.activar')}
            </Button>
          )}

          {/* Retirar: cualquier estado no retirado (nivel 3+) */}
          {st !== 'retired' && canApprove('gmao') && (
            <Button variant="danger" icon={<Archive size={16} />}
              loading={retireMut.isPending} disabled={anyPending}
              onClick={() => retireMut.mutate()}>
              {t('cncProgramDetail.retirar')}
            </Button>
          )}
        </div>
      </div>

      {/* Diálogo de aprobación */}
      {showApproveDialog && (
        <Card title={t('cncProgramDetail.aprobarProgramaCncLeyDeLaFirmaDeVersion')}>
          <div className="space-y-3">
            <p className="text-sm text-gray-600">
              {t('cncProgramDetail.seleccionaElMetodoDeAprobacion')}
            </p>
            <div className="flex gap-3">
              {Object.entries(approvalLabels).map(([key, label]) => (
                <label key={key} className="flex items-center gap-2 cursor-pointer">
                  <input
                    type="radio"
                    name="approval_method"
                    value={key}
                    checked={approvalMethod === key}
                    onChange={() => setApprovalMethod(key)}
                    className="text-paver-blue"
                  />
                  <span className="text-sm">{label}</span>
                </label>
              ))}
            </div>
            <div className="flex gap-2 justify-end">
              <Button variant="ghost" size="sm" onClick={() => setShowApproveDialog(false)}>{t('cncProgramDetail.cancelarAprobacion')}</Button>
              <Button variant="primary" size="sm"
                loading={approveMut.isPending}
                onClick={() => approveMut.mutate()}>
                {t('cncProgramDetail.confirmarAprobacion')}
              </Button>
            </div>
          </div>
        </Card>
      )}

      {/* Resultado de validación */}
      <ValidationResultCard result={validationResult} onClose={() => setValidationResult(null)} />

      {/* Info principal */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <Card title={t('cncProgramDetail.informacionDelPrograma')}>
          <dl className="grid grid-cols-2 gap-3 text-sm">
            {([
              [t('cncProgramDetail.numero'), String(p.program_number ?? '-')],
              [t('cncProgramDetail.version'), String(p.version_id ?? '-')],
              [t('cncProgramDetail.maquina'), machineLabels[String(p.machine_type)] || String(p.machine_type ?? '-')],
              [t('cncProgramDetail.troquel'), String(p.die_number || '-')],
              [t('cncProgramDetail.prensa'), String(p.press_line_name || '-')],
              [t('cncProgramDetail.componente'), String(p.component_position_code || '-')],
              [t('cncProgramDetail.estrategia'), String(p.cutting_strategy || '-')],
              [t('cncProgramDetail.cicloEstimado'), p.estimated_cycle_minutes ? `${p.estimated_cycle_minutes} ${t('cncProgramDetail.min')}` : '-'],
            ] as [string, string][]).map(([k, v]) => (
              <div key={k}>
                <dt className="text-gray-500">{k}</dt>
                <dd className="font-medium text-gray-800">{v}</dd>
              </div>
            ))}
          </dl>
        </Card>

        <Card title={t('cncProgramDetail.aprobacionYTrazabilidad')}>
          <dl className="grid grid-cols-2 gap-3 text-sm">
            {([
              [t('cncProgramDetail.estado'), st],
              [t('cncProgramDetail.aprobadoPor'), String(p.approved_by_name || '-')],
              [t('cncProgramDetail.metodoAprobacion'), p.approval_method ? (approvalLabels[String(p.approval_method)] || String(p.approval_method)) : '-'],
              [t('cncProgramDetail.fechaAprobacion'), p.approved_at ? new Date(String(p.approved_at)).toLocaleString('es-ES') : '-'],
              [t('cncProgramDetail.creadoPor'), String(p.created_by_name || '-')],
              [t('cncProgramDetail.fechaCreacion'), p.created_at ? new Date(String(p.created_at)).toLocaleString('es-ES') : '-'],
              [t('cncProgramDetail.modificado'), p.modified_at ? new Date(String(p.modified_at)).toLocaleString('es-ES') : '-'],
            ] as [string, string][]).map(([k, v]) => (
              <div key={k}>
                <dt className="text-gray-500">{k}</dt>
                <dd className="font-medium text-gray-800">{v}</dd>
              </div>
            ))}
          </dl>
        </Card>
      </div>

      {/* VISI + Integridad */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <Card title={t('cncProgramDetail.referenciaVisiCam')}>
          <dl className="space-y-3 text-sm">
            <div className="flex items-center gap-2">
              <FileDigit size={16} className="text-gray-400" />
              <dt className="text-gray-500">{t('cncProgramDetail.proyectoVisi')}</dt>
              <dd className="font-mono font-medium">{String(p.visi_project_ref || t('cncProgramDetail.noAsignado'))}</dd>
            </div>
            <div className="flex items-center gap-2">
              <Calendar size={16} className="text-gray-400" />
              <dt className="text-gray-500">{t('cncProgramDetail.fechaExport')}</dt>
              <dd>{p.visi_export_date ? new Date(String(p.visi_export_date)).toLocaleString('es-ES') : '-'}</dd>
            </div>
          </dl>
        </Card>

        <Card title={t('cncProgramDetail.integridadDelArchivo')}>
          <dl className="space-y-3 text-sm">
            <div className="flex items-center gap-2">
              <Hash size={16} className="text-gray-400" />
              <dt className="text-gray-500">{t('cncProgramDetail.sha256')}</dt>
              <dd className="font-mono text-xs break-all">{String(p.file_hash_sha256 || t('cncProgramDetail.noCalculado'))}</dd>
            </div>
            <div className="flex items-center gap-2">
              {p.file_hash_sha256 ? (
                <CheckCircle size={16} className="text-green-500" />
              ) : (
                <AlertTriangle size={16} className="text-amber-500" />
              )}
              <span className={`text-sm ${p.file_hash_sha256 ? 'text-green-700' : 'text-amber-700'}`}>
                {p.file_hash_sha256 ? t('cncProgramDetail.hashRegistrado') : t('cncProgramDetail.sinVerificacion')}
              </span>
            </div>
          </dl>
        </Card>
      </div>

      {/* Notas */}
      {p.notes && (
        <Card title={t('cncProgramDetail.notas')}>
          <div className="flex items-start gap-2">
            <Info size={16} className="text-gray-400 mt-0.5" />
            <p className="text-sm text-gray-700 whitespace-pre-wrap">{String(p.notes)}</p>
          </div>
        </Card>
      )}

      {/* Flujo de estado */}
      <Card title={t('cncProgramDetail.flujoDeEstado')}>
        <div className="flex items-center gap-1 text-xs overflow-x-auto pb-2">
          {['draft', 'approved', 'active'].map((s, i) => {
            const isActive = s === st
            const stateOrder = ['draft', 'approved', 'active']
            const isPast = stateOrder.indexOf(st) > i
            const isRetired = st === 'retired'
            return (
              <div key={s} className="flex items-center">
                {i > 0 && <div className={`w-8 h-0.5 ${isPast ? 'bg-green-400' : 'bg-gray-200'}`} />}
                <div className={`px-3 py-1.5 rounded-full font-medium whitespace-nowrap ${
                  isRetired && isActive ? 'bg-gray-200 text-gray-600' :
                  isActive ? 'bg-paver-blue text-white' :
                  isPast ? 'bg-green-100 text-green-700' :
                  'bg-gray-100 text-gray-400'
                }`}>
                  {s === 'draft' ? t('cncProgramDetail.borrador') :
                   s === 'approved' ? t('cncProgramDetail.aprobado') :
                   t('cncProgramDetail.activo')}
                </div>
              </div>
            )
          })}
          {st === 'retired' && (
            <>
              <div className="w-8 h-0.5 bg-gray-300" />
              <div className="px-3 py-1.5 rounded-full font-medium bg-gray-200 text-gray-600 whitespace-nowrap">
                <Archive size={12} className="inline mr-1" />{t('cncProgramDetail.retirado')}
              </div>
            </>
          )}
        </div>
      </Card>
    </div>
  )
}

function ValidationResultCard({ result, onClose }: { result: { is_valid?: boolean; errors?: string[]; warnings?: string[] } | null; onClose: () => void }) {
  const { t } = useTranslation()
  if (!result) return null
  return (
    <Card title={t('cncProgramDetail.resultadoDeValidacion')}>
      <div className="space-y-2">
        <div className="flex items-center gap-2">
          {result.is_valid ? (
            <CheckCircle size={20} className="text-green-500" />
          ) : (
            <AlertTriangle size={20} className="text-red-500" />
          )}
          <span className={`font-semibold ${result.is_valid ? 'text-green-700' : 'text-red-700'}`}>
            {result.is_valid ? t('cncProgramDetail.programaValido') : t('cncProgramDetail.programaNoValido')}
          </span>
        </div>
        {result.errors && result.errors.length > 0 && (
          <div className="bg-red-50 border border-red-200 rounded-lg p-3">
            <p className="text-sm font-semibold text-red-800 mb-1">{t('cncProgramDetail.errores')}</p>
            <ul className="text-sm text-red-700 list-disc ml-4 space-y-1">
              {result.errors.map((e: string, i: number) => <li key={i}>{e}</li>)}
            </ul>
          </div>
        )}
        {result.warnings && result.warnings.length > 0 && (
          <div className="bg-amber-50 border border-amber-200 rounded-lg p-3">
            <p className="text-sm font-semibold text-amber-800 mb-1">{t('cncProgramDetail.advertencias')}</p>
            <ul className="text-sm text-amber-700 list-disc ml-4 space-y-1">
              {result.warnings.map((w: string, i: number) => <li key={i}>{w}</li>)}
            </ul>
          </div>
        )}
        <Button variant="ghost" size="sm" onClick={onClose}>{t('cncProgramDetail.cerrar')}</Button>
      </div>
    </Card>
  )
}
