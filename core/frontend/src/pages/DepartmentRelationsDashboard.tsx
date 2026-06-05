/**
 * DepartmentRelationsDashboard -- PaverBD
 * CRUD for department internal client/supplier relations + CHR by department.
 * Endpoints: /departments/relations (GET/POST/DELETE), /departments/chr,
 *            /departments/{id}/clients, /departments/{id}/suppliers, /departments/{id}/chr
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { departmentRelationsApi, getErrorMessage, machines } from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import { GoToMaster, AddNewButton } from '../components/ui/DropdownActions'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import {
  Users, ArrowRight, DollarSign, Plus, Trash2,
  Loader2, Building2
} from 'lucide-react'

type Tab = 'relations' | 'chr'

interface DepartmentRelation {
  id: string
  client_department_id: string
  client_code: string
  client_name: string
  supplier_department_id: string
  supplier_code: string
  supplier_name: string
  relation_type: string
  service_description: string | null
  sla_days: number | null
  cost_allocation_method: string
  is_active: boolean
  created_at: string
}

interface ChrDept {
  department_id: string
  department_name: string
  department_code: string
  staff_count: number
  avg_chr_eur_hour: number
  avg_machine_purchase_cost_eur: number
  combined_rate_eur_hour: number
}

export default function DepartmentRelationsDashboard() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('relations')
  const [showForm, setShowForm] = useState(false)
  const [formData, setFormData] = useState({
    client_department_id: '',
    supplier_department_id: '',
    relation_type: 'interno',
    service_description: '',
    sla_days: '',
    cost_allocation_method: 'directo',
  })
  const [selectedDeptId, setSelectedDeptId] = useState<string | null>(null)
  const [departmentsList, setDepartmentsList] = useState<Array<{id: string, name: string, code: string}>>([])
  const qc = useQueryClient()

  useEffect(() => {
    machines.lookupDepartments().then((r: any) => {
      const items = Array.isArray(r) ? r : r?.departments ?? r?.data ?? []
      setDepartmentsList(items.map((d: any) => ({
        id: d.id,
        name: d.name || d.department_name || d.label,
        code: d.code || d.department_code || ''
      })))
    }).catch(() => {
      setDepartmentsList([])
    })
  }, [])

  const tabs: { key: Tab; label: string; icon: React.ReactNode }[] = [
    { key: 'relations', label: t('departmentRelationsDashboard.relacionesDepartamentales'), icon: <ArrowRight size={16} /> },
    { key: 'chr', label: t('departmentRelationsDashboard.chrPorDepartamento'), icon: <DollarSign size={16} /> },
  ]

  const relations = useQuery({
    queryKey: ['dept-relations'],
    queryFn: () => departmentRelationsApi.listRelations(),
    enabled: tab === 'relations',
  })

  const chrList = useQuery({
    queryKey: ['dept-chr'],
    queryFn: () => departmentRelationsApi.chrByDepartment(),
    enabled: tab === 'chr',
  })

  const chrDetail = useQuery({
    queryKey: ['dept-chr-detail', selectedDeptId],
    queryFn: () => departmentRelationsApi.chrDetail(selectedDeptId!),
    enabled: tab === 'chr' && !!selectedDeptId,
  })

  const createMut = useMutation({
    mutationFn: (data: Record<string, unknown>) => departmentRelationsApi.createRelation(data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['dept-relations'] })
      setShowForm(false)
      setFormData({ client_department_id: '', supplier_department_id: '', relation_type: 'interno', service_description: '', sla_days: '', cost_allocation_method: 'directo' })
    },
    onError: (err) => alert(getErrorMessage(err)),
  })

  const deleteMut = useMutation({
    mutationFn: (id: string) => departmentRelationsApi.deleteRelation(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['dept-relations'] }),
    onError: (err) => alert(getErrorMessage(err)),
  })

  const handleCreate = () => {
    if (!formData.client_department_id || !formData.supplier_department_id) {
      alert(t('departmentRelationsDashboard.seleccionaAmbos'))
      return
    }
    createMut.mutate({
      ...formData,
      sla_days: formData.sla_days ? Number(formData.sla_days) : null,
      service_description: formData.service_description || null,
    })
  }

  const relationTypeBadge = (rt: string) => {
    if (rt === 'interno') return 'bg-blue-900/40 text-blue-300'
    if (rt === 'externo') return 'bg-purple-900/40 text-purple-300'
    return 'bg-gray-700 text-gray-300'
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Users className="text-[#c8a96e]" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-100">{t('departmentRelationsDashboard.relacionesDepartamentales')}</h1>
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.matrizClienteProveedor')}</p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-1 border-b border-gray-700/50">
        {tabs.map(t => (
          <button key={t.key} onClick={() => setTab(t.key)}
            className={`flex items-center gap-1.5 px-4 py-2 text-sm font-medium rounded-t-lg transition-colors ${
              tab === t.key
                ? 'bg-gray-800/50 text-[#c8a96e] border-b-2 border-[#c8a96e]'
                : 'text-gray-500 dark:text-gray-400 hover:text-gray-200'
            }`}>
            {t.icon} {t.label}
          </button>
        ))}
      </div>

      {/* ── Relations Tab ── */}
      {tab === 'relations' && (
        <div className="space-y-3">
          <div className="flex items-center justify-between">
            <span className="text-sm text-gray-500 dark:text-gray-400">{relations.data?.total ?? 0} {t('departmentRelationsDashboard.relaciones')}</span>
            <button
              onClick={() => setShowForm(!showForm)}
              className="flex items-center gap-1.5 px-3 py-1.5 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#d4b87e] text-sm font-medium"
            >
              <Plus size={16} /> {t('departmentRelationsDashboard.nuevaRelacion')}
            </button>
          </div>

          {/* Create form */}
          {showForm && (
            <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-4 space-y-3">
              <h3 className="text-sm font-semibold text-gray-200">{t('departmentRelationsDashboard.crearRelacion')}</h3>
              <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
                <div>
                  <div className="flex items-center gap-1 mb-1">
                    <label className="block text-xs text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.dptoClienteUuid')}</label>
                    <GoToMaster path="/master-data" title="Departamentos" />
                    <AddNewButton path="/master-data" title="Departamento" />
                  </div>
                  <div className="flex gap-2 items-center">
                    {departmentsList.length === 0 ? (
                      <EmptyDropdownNotice
                        entity="departamentos"
                        masterPath="/master-data"
                        hint="Crea departamentos antes de definir relaciones"
                      />
                    ) : (
                      <select
                        value={formData.client_department_id}
                        onChange={e => setFormData({ ...formData, client_department_id: e.target.value })}
                        className="flex-1 bg-gray-900/50 border border-gray-700/50 rounded px-3 py-1.5 text-sm text-gray-200"
                      >
                        <option value="">-- Seleccionar --</option>
                        {departmentsList.map(d => (
                          <option key={d.id} value={d.id}>{d.name} ({d.code})</option>
                        ))}
                      </select>
                    )}
                    {formData.client_department_id && (
                      <EntityLink type="machine" id={formData.client_department_id}
                        label={departmentsList.find(d => d.id === formData.client_department_id)?.code} />
                    )}
                  </div>
                </div>
                <div>
                  <div className="flex items-center gap-1 mb-1">
                    <label className="block text-xs text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.dptoProveedorUuid')}</label>
                    <GoToMaster path="/master-data" title="Departamentos" />
                    <AddNewButton path="/master-data" title="Departamento" />
                  </div>
                  <div className="flex gap-2 items-center">
                    {departmentsList.length === 0 ? (
                      <EmptyDropdownNotice
                        entity="departamentos"
                        masterPath="/master-data"
                        hint="Crea departamentos antes de definir relaciones"
                      />
                    ) : (
                      <select
                        value={formData.supplier_department_id}
                        onChange={e => setFormData({ ...formData, supplier_department_id: e.target.value })}
                        className="flex-1 bg-gray-900/50 border border-gray-700/50 rounded px-3 py-1.5 text-sm text-gray-200"
                      >
                        <option value="">-- Seleccionar --</option>
                        {departmentsList.map(d => (
                          <option key={d.id} value={d.id}>{d.name} ({d.code})</option>
                        ))}
                      </select>
                    )}
                    {formData.supplier_department_id && (
                      <EntityLink type="machine" id={formData.supplier_department_id}
                        label={departmentsList.find(d => d.id === formData.supplier_department_id)?.code} />
                    )}
                  </div>
                </div>
                <div>
                  <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('departmentRelationsDashboard.tipoRelacion')}</label>
                  <select
                    value={formData.relation_type}
                    onChange={e => setFormData({ ...formData, relation_type: e.target.value })}
                    className="w-full bg-gray-900/50 border border-gray-700/50 rounded px-3 py-1.5 text-sm text-gray-200"
                  >
                    <option value="interno">{t('departmentRelationsDashboard.interno')}</option>
                    <option value="externo">{t('departmentRelationsDashboard.externo')}</option>
                    <option value="mixto">{t('departmentRelationsDashboard.mixto')}</option>
                  </select>
                </div>
                <div>
                  <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('departmentRelationsDashboard.descripcionServicio')}</label>
                  <input
                    value={formData.service_description}
                    onChange={e => setFormData({ ...formData, service_description: e.target.value })}
                    className="w-full bg-gray-900/50 border border-gray-700/50 rounded px-3 py-1.5 text-sm text-gray-200"
                    placeholder={t('departmentRelationsDashboard.opcional')}
                  />
                </div>
                <div>
                  <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('departmentRelationsDashboard.slaDias')}</label>
                  <input
                    type="number"
                    value={formData.sla_days}
                    onChange={e => setFormData({ ...formData, sla_days: e.target.value })}
                    className="w-full bg-gray-900/50 border border-gray-700/50 rounded px-3 py-1.5 text-sm text-gray-200"
                    placeholder={t('departmentRelationsDashboard.opcional')}
                  />
                </div>
                <div>
                  <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('departmentRelationsDashboard.metodoImputacion')}</label>
                  <select
                    value={formData.cost_allocation_method}
                    onChange={e => setFormData({ ...formData, cost_allocation_method: e.target.value })}
                    className="w-full bg-gray-900/50 border border-gray-700/50 rounded px-3 py-1.5 text-sm text-gray-200"
                  >
                    <option value="directo">{t('departmentRelationsDashboard.directo')}</option>
                    <option value="prorrateo">{t('departmentRelationsDashboard.prorrateo')}</option>
                    <option value="abc">{t('departmentRelationsDashboard.abc')}</option>
                  </select>
                </div>
              </div>
              <div className="flex gap-2 pt-1">
                <button
                  onClick={handleCreate}
                  disabled={createMut.isPending}
                  className="flex items-center gap-1.5 px-4 py-1.5 bg-[#c8a96e] text-gray-900 rounded hover:bg-[#d4b87e] text-sm font-medium disabled:opacity-50"
                >
                  {createMut.isPending && <Loader2 size={14} className="animate-spin" />}
                  {t('departmentRelationsDashboard.crear')}
                </button>
                <button
                  onClick={() => setShowForm(false)}
                  className="px-4 py-1.5 text-gray-500 dark:text-gray-400 hover:text-gray-200 text-sm"
                >
                  {t('departmentRelationsDashboard.cancelar')}
                </button>
              </div>
            </div>
          )}

          {/* Relations table */}
          {relations.isLoading && <div className="flex justify-center py-8"><Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={32} /></div>}
          {relations.data && (
            <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg overflow-hidden">
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead><tr className="bg-gray-900/50">
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.dptoCliente')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400"></th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.dptoProveedor')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.tipo')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.servicio')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.sla')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.imputacion')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.acciones')}</th>
                  </tr></thead>
                  <tbody>
                    {(relations.data.relations ?? []).map((r: DepartmentRelation) => (
                      <tr key={r.id} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                        <td className="px-3 py-2">
                          <span className="text-gray-200 font-medium">{r.client_name}</span>
                          <span className="text-xs text-gray-600 dark:text-gray-300 ml-1">({r.client_code})</span>
                        </td>
                        <td className="px-3 py-2 text-center"><ArrowRight size={14} className="text-[#c8a96e] inline" /></td>
                        <td className="px-3 py-2">
                          <span className="text-gray-200 font-medium">{r.supplier_name}</span>
                          <span className="text-xs text-gray-600 dark:text-gray-300 ml-1">({r.supplier_code})</span>
                        </td>
                        <td className="px-3 py-2">
                          <span className={`px-2 py-0.5 rounded text-xs font-medium ${relationTypeBadge(r.relation_type)}`}>
                            {r.relation_type}
                          </span>
                        </td>
                        <td className="px-3 py-2 text-xs text-gray-500 dark:text-gray-400 max-w-[180px] truncate">{r.service_description ?? '-'}</td>
                        <td className="px-3 py-2 text-center text-gray-300">{r.sla_days ?? '-'}</td>
                        <td className="px-3 py-2 text-xs text-gray-300">{r.cost_allocation_method}</td>
                        <td className="px-3 py-2 text-center">
                          <button
                            onClick={() => {
                              if (confirm(t('hardcoded.confirmDeleteRelation'))) deleteMut.mutate(r.id)
                            }}
                            className="text-red-400 hover:text-red-300 p-1"
                            title={t('departmentRelationsDashboard.eliminar')}
                          >
                            <Trash2 size={14} />
                          </button>
                        </td>
                      </tr>
                    ))}
                    {(relations.data.relations ?? []).length === 0 && (
                      <tr><td colSpan={8} className="px-3 py-8 text-center text-gray-600 dark:text-gray-300">{t('departmentRelationsDashboard.noHayRelaciones')}</td></tr>
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </div>
      )}

      {/* ── CHR Tab ── */}
      {tab === 'chr' && (
        <div className="space-y-4">
          {chrList.isLoading && <div className="flex justify-center py-8"><Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={32} /></div>}
          {chrList.data && (
            <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg overflow-hidden">
              <div className="px-4 py-3 border-b border-gray-700/50">
                <h3 className="text-sm font-semibold text-gray-200">{t('departmentRelationsDashboard.costeHoraPorDepartamento')} ({chrList.data.total ?? 0})</h3>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead><tr className="bg-gray-900/50">
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.codigo')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.departamento')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.plantilla')}</th>
                    <th className="px-3 py-2 text-right font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.chrMedio')}</th>
                    <th className="px-3 py-2 text-right font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.costeMaquinaMedio')}</th>
                    <th className="px-3 py-2 text-right font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.tasaCombinada')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.detalle')}</th>
                  </tr></thead>
                  <tbody>
                    {(chrList.data.departments ?? []).map((d: ChrDept) => (
                      <tr key={d.department_id} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                        <td className="px-3 py-2 font-mono text-xs text-gray-500 dark:text-gray-400">{d.department_code}</td>
                        <td className="px-3 py-2 text-gray-200 font-medium">{d.department_name}</td>
                        <td className="px-3 py-2 text-center text-gray-300">{d.staff_count}</td>
                        <td className="px-3 py-2 text-right text-[#c8a96e] font-bold">{Number(d.avg_chr_eur_hour ?? 0).toFixed(2)}</td>
                        <td className="px-3 py-2 text-right text-gray-300">{Number(d.avg_machine_purchase_cost_eur ?? 0).toLocaleString('es-ES', { maximumFractionDigits: 0 })}</td>
                        <td className="px-3 py-2 text-right text-green-400 font-bold">{Number(d.combined_rate_eur_hour ?? 0).toFixed(2)}</td>
                        <td className="px-3 py-2 text-center">
                          <button
                            onClick={() => setSelectedDeptId(d.department_id === selectedDeptId ? null : d.department_id)}
                            className="text-[#c8a96e] hover:text-[#d4b87e] text-xs underline"
                          >
                            {selectedDeptId === d.department_id ? t('departmentRelationsDashboard.cerrar') : t('departmentRelationsDashboard.ver')}
                          </button>
                        </td>
                      </tr>
                    ))}
                    {(chrList.data.departments ?? []).length === 0 && (
                      <tr><td colSpan={7} className="px-3 py-8 text-center text-gray-600 dark:text-gray-300">{t('departmentRelationsDashboard.noDatosChr')}</td></tr>
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          )}

          {/* CHR Detail Panel */}
          {selectedDeptId && chrDetail.data && (
            <div className="bg-gray-800/50 border border-[#c8a96e]/30 rounded-lg p-4 space-y-4">
              <div className="flex items-center gap-2">
                <Building2 size={16} className="text-[#c8a96e]" />
                <h3 className="text-sm font-semibold text-gray-200">
                  Detalle: {chrDetail.data.summary?.department_name ?? ''} ({chrDetail.data.summary?.department_code ?? ''})
                </h3>
              </div>

              {/* Staff CHR */}
              {(chrDetail.data.staff_chr ?? []).length > 0 && (
                <div>
                  <h4 className="text-xs text-gray-500 dark:text-gray-400 uppercase mb-2">{t('departmentRelationsDashboard.personal')} ({(chrDetail.data.staff_chr ?? []).length})</h4>
                  <div className="overflow-x-auto">
                    <table className="w-full text-sm">
                      <thead><tr className="bg-gray-900/50">
                        <th className="px-3 py-1.5 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.codeCol')}</th>
                        <th className="px-3 py-1.5 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.nameCol')}</th>
                        <th className="px-3 py-1.5 text-right font-medium text-gray-500 dark:text-gray-400">CHR (EUR/h)</th>
                        <th className="px-3 py-1.5 text-right font-medium text-gray-500 dark:text-gray-400">CET Anual (EUR)</th>
                        <th className="px-3 py-1.5 text-left font-medium text-gray-500 dark:text-gray-400">Snapshot</th>
                      </tr></thead>
                      <tbody>
                        {(chrDetail.data.staff_chr as Record<string, unknown>[]).map((s, i: number) => (
                          <tr key={i} className="border-b border-gray-700/20">
                            <td className="px-3 py-1.5 font-mono text-xs text-gray-500 dark:text-gray-400">{String(s.employee_code ?? '')}</td>
                            <td className="px-3 py-1.5 text-gray-200">{String(s.nombre ?? '')}</td>
                            <td className="px-3 py-1.5 text-right text-[#c8a96e]">{Number(s.chr_eur_hour ?? 0).toFixed(2)}</td>
                            <td className="px-3 py-1.5 text-right text-gray-300">{Number(s.cet_annual_eur ?? 0).toLocaleString('es-ES', { maximumFractionDigits: 0 })}</td>
                            <td className="px-3 py-1.5 text-xs text-gray-500 dark:text-gray-400">{s.snapshot_date ? String(s.snapshot_date).slice(0, 10) : '-'}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}

              {/* Machines */}
              {(chrDetail.data.machines ?? []).length > 0 && (
                <div>
                  <h4 className="text-xs text-gray-500 dark:text-gray-400 uppercase mb-2">{t('departmentRelationsDashboard.maquinaria')} ({(chrDetail.data.machines ?? []).length})</h4>
                  <div className="overflow-x-auto">
                    <table className="w-full text-sm">
                      <thead><tr className="bg-gray-900/50">
                        <th className="px-3 py-1.5 text-left font-medium text-gray-500 dark:text-gray-400">Código</th>
                        <th className="px-3 py-1.5 text-left font-medium text-gray-500 dark:text-gray-400">{t('departmentRelationsDashboard.machineCol')}</th>
                        <th className="px-3 py-1.5 text-right font-medium text-gray-500 dark:text-gray-400">Coste Adquisicion (EUR)</th>
                        <th className="px-3 py-1.5 text-right font-medium text-gray-500 dark:text-gray-400">Tasa Amortizada (EUR/h)</th>
                      </tr></thead>
                      <tbody>
                        {(chrDetail.data.machines as Record<string, unknown>[]).map((m, i: number) => (
                          <tr key={i} className="border-b border-gray-700/20">
                            <td className="px-3 py-1.5 font-mono text-xs text-gray-500 dark:text-gray-400">{String(m.machine_code ?? '')}</td>
                            <td className="px-3 py-1.5 text-gray-200">{String(m.machine_name ?? '')}</td>
                            <td className="px-3 py-1.5 text-right text-gray-300">{Number(m.purchase_cost_eur ?? 0).toLocaleString('es-ES', { maximumFractionDigits: 0 })}</td>
                            <td className="px-3 py-1.5 text-right text-green-400">{Number(m.amortized_rate_eur_hour ?? 0).toFixed(2)}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}
            </div>
          )}
        </div>
      )}
    </div>
  )
}
