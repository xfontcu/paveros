/**
 * ILUODashboard.tsx — Sprint 4
 * Dashboard RRHH standalone: Matriz operario × fase con nivel ILUO.
 * Filtros: empresa, departamento, vencidas.
 * Botón certificar nuevo nivel.
 */
import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { Award, AlertTriangle, Filter, CheckCircle, Loader2, RefreshCw } from 'lucide-react'
import { rrhhIluoApi, getErrorMessage } from '../services/api'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'

type ILUOLevel = 'I' | 'L' | 'U' | 'O' | '-'

const ILUO_COLORS: Record<ILUOLevel, string> = {
  I: 'bg-red-100 text-red-700 border-red-200',
  L: 'bg-amber-100 text-amber-700 border-amber-200',
  U: 'bg-blue-100 text-blue-700 border-blue-200',
  O: 'bg-green-100 text-green-700 border-green-200',
  '-': 'bg-gray-100 text-gray-500 dark:text-gray-400 border-gray-200',
}

const ILUO_LABELS: Record<ILUOLevel, string> = {
  I: 'I — Iniciación',
  L: 'L — Aprendizaje',
  U: 'U — Uso autónomo',
  O: 'O — Dominio/Formador',
  '-': 'Sin evaluar',
}

interface IluoMatrixRow {
  staff_id: string
  employee_code: string
  full_name: string
  department: string
  phases: Record<string, { level: ILUOLevel; certified_at: string | null; expires_at: string | null; is_expired: boolean }>
}

interface Props {
  companyId?: string
}

export default function ILUODashboard({ companyId }: Props) {
  const queryClient = useQueryClient()
  const [deptFilter, setDeptFilter] = useState('')
  const [showExpiredOnly, setShowExpiredOnly] = useState(false)
  const [certifyModal, setCertifyModal] = useState<{ staffId: string; staffName: string } | null>(null)
  const [certPhase, setCertPhase] = useState('')
  const [certLevel, setCertLevel] = useState<ILUOLevel>('U')
  const [certNotes, setCertNotes] = useState('')
  const [toast, setToast] = useState<{ msg: string; type: 'ok' | 'err' } | null>(null)

  const showToast = (msg: string, type: 'ok' | 'err' = 'ok') => {
    setToast({ msg, type })
    setTimeout(() => setToast(null), 3500)
  }

  const { data, isLoading, refetch } = useQuery({
    queryKey: ['iluo-matrix', companyId, deptFilter, showExpiredOnly],
    queryFn: () => rrhhIluoApi.matrix({ company_id: companyId, department: deptFilter || undefined, expired_only: showExpiredOnly }),
  })

  const matrix: IluoMatrixRow[] = data?.rows ?? []
  const phases: string[] = data?.phases ?? []

  // Departamentos únicos para filtro
  const departments = [...new Set(matrix.map(r => r.department).filter(Boolean))]

  const certifyMutation = useMutation({
    mutationFn: () =>
      rrhhIluoApi.certifyLevel({
        staff_id: certifyModal!.staffId,
        phase_code: certPhase,
        iluo_level: certLevel,
        notes: certNotes || undefined,
      }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['iluo-matrix'] })
      setCertifyModal(null)
      setCertPhase('')
      setCertLevel('U')
      setCertNotes('')
      showToast('Nivel ILUO certificado correctamente')
    },
    onError: (err) => showToast(getErrorMessage(err), 'err'),
  })

  return (
    <div className="space-y-5">
      {/* Toast */}
      {toast && (
        <div className={`fixed top-4 right-4 z-50 flex items-center gap-2 px-4 py-3 rounded-xl shadow-lg text-sm font-medium ${
          toast.type === 'ok' ? 'bg-green-600 text-white' : 'bg-red-600 text-white'
        }`}>
          {toast.type === 'ok' ? <CheckCircle size={16} /> : <AlertTriangle size={16} />}
          {toast.msg}
        </div>
      )}

      {/* Cabecera */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div className="flex items-center gap-3">
          <div className="p-2 bg-amber-100 rounded-xl">
            <Award size={22} className="text-amber-600" />
          </div>
          <div>
            <h2 className="text-lg font-bold text-gray-900">Matriz ILUO</h2>
            <p className="text-xs text-gray-600 dark:text-gray-300">{matrix.length} operarios × {phases.length} fases</p>
          </div>
        </div>

        {/* Filtros */}
        <div className="flex items-center gap-2 flex-wrap">
          <div className="flex items-center gap-1.5 px-2.5 py-1.5 bg-gray-100 rounded-lg text-xs text-gray-600 dark:text-gray-300">
            <Filter size={12} />
            <select
              value={deptFilter}
              onChange={e => setDeptFilter(e.target.value)}
              className="bg-transparent focus:outline-none text-xs"
            >
              <option value="">Todos los depts.</option>
              {departments.map(d => <option key={d} value={d}>{d}</option>)}
            </select>
          </div>
          <button
            onClick={() => setShowExpiredOnly(v => !v)}
            className={`flex items-center gap-1.5 px-2.5 py-1.5 text-xs rounded-lg border transition ${
              showExpiredOnly
                ? 'bg-red-100 border-red-300 text-red-700'
                : 'bg-white border-gray-200 text-gray-600 dark:text-gray-300 hover:bg-gray-50'
            }`}
          >
            <AlertTriangle size={12} />
            Solo vencidas
          </button>
          <button onClick={() => refetch()} className="p-1.5 bg-white border border-gray-200 rounded-lg hover:bg-gray-50 text-gray-500 dark:text-gray-400">
            <RefreshCw size={14} />
          </button>
        </div>
      </div>

      {/* Leyenda */}
      <div className="flex flex-wrap gap-2">
        {(Object.entries(ILUO_LABELS) as [ILUOLevel, string][]).map(([lvl, lbl]) => (
          <span key={lvl} className={`text-[11px] px-2 py-0.5 rounded border font-medium ${ILUO_COLORS[lvl]}`}>
            {lbl}
          </span>
        ))}
      </div>

      {isLoading ? (
        <div className="flex justify-center py-12">
          <Loader2 size={32} className="animate-spin text-amber-400" />
        </div>
      ) : (
        /* Tabla matriz */
        <div className="overflow-x-auto rounded-xl border border-gray-200">
          <table className="min-w-full text-xs">
            <thead className="bg-gray-50 border-b border-gray-200">
              <tr>
                <th className="px-3 py-2.5 text-left font-semibold text-gray-600 sticky left-0 bg-gray-50 z-10 min-w-[160px]">Operario</th>
                <th className="px-3 py-2.5 text-left font-semibold text-gray-600 dark:text-gray-300 min-w-[100px]">Dpto.</th>
                {phases.map(p => (
                  <th key={p} className="px-2 py-2.5 text-center font-semibold text-gray-600 min-w-[70px]">{p}</th>
                ))}
                <th className="px-3 py-2.5 text-center font-semibold text-gray-600 dark:text-gray-300">Certificar</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {matrix.map(row => (
                <tr key={row.staff_id} className="hover:bg-gray-50">
                  <td className="px-3 py-2.5 sticky left-0 bg-white z-10">
                    <div className="font-medium text-gray-800">{row.full_name}</div>
                    <div className="text-gray-500 dark:text-gray-400">{row.employee_code}</div>
                  </td>
                  <td className="px-3 py-2.5 text-gray-600 dark:text-gray-300">{row.department}</td>
                  {phases.map(p => {
                    const cell = row.phases?.[p]
                    const lvl: ILUOLevel = cell?.level ?? '-'
                    return (
                      <td key={p} className="px-2 py-2.5 text-center">
                        <span
                          title={cell?.certified_at ? `Cert: ${new Date(cell.certified_at).toLocaleDateString('es-ES')}` : 'Sin certificar'}
                          className={`inline-flex items-center justify-center w-8 h-8 rounded-lg border font-bold text-sm ${ILUO_COLORS[lvl]} ${cell?.is_expired ? 'ring-2 ring-red-400 ring-offset-1' : ''}`}
                        >
                          {lvl}
                        </span>
                      </td>
                    )
                  })}
                  <td className="px-3 py-2.5 text-center">
                    <button
                      onClick={() => setCertifyModal({ staffId: row.staff_id, staffName: row.full_name })}
                      className="px-2.5 py-1 text-[11px] font-medium text-amber-700 bg-amber-100 rounded-lg hover:bg-amber-200 transition"
                    >
                      Certificar
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {matrix.length === 0 && (
            <div className="text-center py-10 text-sm text-gray-500 dark:text-gray-400">
              No hay datos ILUO con los filtros seleccionados
            </div>
          )}
        </div>
      )}

      {/* Modal certificar */}
      {certifyModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 backdrop-blur-sm p-4">
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-sm p-6">
            <h3 className="font-bold text-gray-900 mb-1">Certificar nivel ILUO</h3>
            <p className="text-xs text-gray-600 dark:text-gray-300 mb-4">{certifyModal.staffName}</p>

            <div className="space-y-3 mb-4">
              <div>
                <label className="block text-xs font-medium text-gray-600 mb-1">Fase</label>
                {phases.length === 0 ? (
                  <EmptyDropdownNotice entity="fases ILUO" masterPath="/rrhh" hint="Define fases de producción antes de certificar niveles" />
                ) : (
                  <select
                    value={certPhase}
                    onChange={e => setCertPhase(e.target.value)}
                    className="w-full text-sm border border-gray-200 rounded-lg px-2.5 py-2 focus:outline-none focus:border-amber-400"
                  >
                    <option value="">Seleccionar fase...</option>
                    {phases.map(p => <option key={p} value={p}>{p}</option>)}
                  </select>
                )}
              </div>
              <div>
                <label className="block text-xs font-medium text-gray-600 mb-1">Nivel ILUO</label>
                <select
                  value={certLevel}
                  onChange={e => setCertLevel(e.target.value as ILUOLevel)}
                  className="w-full text-sm border border-gray-200 rounded-lg px-2.5 py-2 focus:outline-none focus:border-amber-400"
                >
                  {(['I', 'L', 'U', 'O'] as ILUOLevel[]).map(lvl => (
                    <option key={lvl} value={lvl}>{ILUO_LABELS[lvl]}</option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-gray-600 mb-1">Notas</label>
                <textarea
                  value={certNotes}
                  onChange={e => setCertNotes(e.target.value)}
                  rows={2}
                  placeholder="Observaciones..."
                  className="w-full text-sm border border-gray-200 rounded-lg px-2.5 py-2 focus:outline-none focus:border-amber-400 resize-none"
                />
              </div>
            </div>

            <div className="flex gap-3">
              <button
                onClick={() => setCertifyModal(null)}
                className="flex-1 px-4 py-2.5 text-sm text-gray-600 border border-gray-200 rounded-lg hover:bg-gray-50"
              >
                Cancelar
              </button>
              <button
                onClick={() => certifyMutation.mutate()}
                disabled={!certPhase || certifyMutation.isPending}
                className="flex-1 px-4 py-2.5 text-sm font-semibold text-white bg-amber-500 rounded-lg hover:bg-amber-600 disabled:opacity-50 flex items-center justify-center gap-2"
              >
                {certifyMutation.isPending ? <Loader2 size={16} className="animate-spin" /> : <Award size={16} />}
                Certificar
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
