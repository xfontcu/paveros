/**
 * GctConfig - PaverBD (Migracion 022)
 * Configuración editable del Motor GCT.
 * 4 tabs: Personal, Maquinaria, Gastos, Parametros.
 * Dark theme. Responsive. Espanol.
 */
import { useState, useEffect, useCallback } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  Users, Wrench, BarChart3, Settings, ArrowLeft,
  Plus, Trash2, Save, RefreshCw, Check,
} from 'lucide-react'
import api from '../services/api'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

/* ── Types ── */
interface DeptOption {
  department_id: string
  department_code: string
  department_name: string
  company_id: number
  company_name: string
}

interface StaffCost {
  id: string
  employee_name: string
  is_direct: boolean
  annual_gross_salary_eur: number
  social_security_pct: number
  social_security_eur: number
  total_cost_eur: number
}

interface Asset {
  id: string
  machine_id: string | null
  asset_name: string
  purchase_price_eur: number
  useful_life_years: number
  annual_depreciation_eur: number
  notes: string | null
}

interface Expense {
  id: string
  department_id: string | null
  department_name: string | null
  company_id: number
  fiscal_year: number
  expense_type: string
  expense_name: string
  annual_amount_eur: number
  is_direct: boolean
  notes: string | null
}

interface GctConfigData {
  id: string
  department_id: string
  company_id: number
  fiscal_year: number
  working_days: number
  hours_per_day: number
  efficiency_factor: number
  direct_staff_count: number
  indirect_staff_count: number
  profit_target_eur: number
  notes: string | null
}

interface DeptRate {
  hourly_rate_eur: number
  total_cost_eur: number
  billable_hours: number
  direct_staff_cost_eur: number
  depreciation_eur: number
  direct_expenses_eur: number
  prorated_indirect_expenses_eur: number
  indirect_staff_cost_eur: number
}

/* ── Helpers ── */
function fmtEur(v: number | undefined | null): string {
  if (v == null) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 2 }).format(v)
}

const EXPENSE_TYPES = [
  'alquiler', 'luz', 'seguros', 'programas', 'consumibles', 'telefono',
  'informatica', 'leasing', 'Formación', 'epi', 'mantenimiento',
  'herramientas', 'subcontratacion', 'transporte', 'otro',
]

const TABS_STATIC = [
  { key: 'personal' as const, i18nKey: 'gctConfig.personal', icon: Users },
  { key: 'maquinaria' as const, i18nKey: 'gctConfig.maquinaria', icon: Wrench },
  { key: 'gastos' as const, i18nKey: 'gctConfig.gastos', icon: BarChart3 },
  { key: 'parametros' as const, i18nKey: 'gctConfig.parametros', icon: Settings },
] as const

type TabKey = typeof TABS_STATIC[number]['key']

/* ── Component ── */
export default function GctConfig() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [tab, setTab] = useState<TabKey>('personal')
  const [year, setYear] = useState(2026)
  const [departments, setDepartments] = useState<DeptOption[]>([])
  const [selectedDeptId, setSelectedDeptId] = useState<string | null>(null)
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [toast, setToast] = useState('')

  // Data
  const [staff, setStaff] = useState<StaffCost[]>([])
  const [assets, setAssets] = useState<Asset[]>([])
  const [expenses, setExpenses] = useState<Expense[]>([])
  const [config, setConfig] = useState<GctConfigData | null>(null)
  const [liveRate, setLiveRate] = useState<DeptRate | null>(null)

  const showToast = (msg: string) => {
    setToast(msg)
    setTimeout(() => setToast(''), 3000)
  }

  // Load departments list
  useEffect(() => {
    (async () => {
      try {
        const { data } = await api.get('/gct/summary', { params: { fiscal_year: year } })
        const depts: DeptOption[] = (data.departments || []).map((d: Record<string, unknown>) => ({
          department_id: d.department_id as string,
          department_code: d.department_code as string,
          department_name: d.department_name as string,
          company_id: d.company_id as number,
          company_name: d.company_name as string,
        }))
        setDepartments(depts)
        if (depts.length > 0 && !selectedDeptId) {
          setSelectedDeptId(depts[0].department_id)
        }
      } catch { /* ignore */ }
    })()
  }, [year, selectedDeptId])

  // Load data for selected department
  const loadData = useCallback(async () => {
    if (!selectedDeptId) return
    setLoading(true)
    try {
      const selectedDept = departments.find(d => d.department_id === selectedDeptId)
      const companyId = selectedDept?.company_id ?? 20

      const [staffRes, assetsRes, expensesRes, configRes, rateRes] = await Promise.all([
        api.get(`/gct/staff-costs/${selectedDeptId}/${year}`),
        api.get(`/gct/assets/${selectedDeptId}`),
        api.get(`/gct/expenses/${companyId}/${year}`),
        api.get(`/gct/config/${selectedDeptId}/${year}`).catch(() => ({ data: null })),
        api.get(`/gct/department/${selectedDeptId}/${year}`).catch(() => ({ data: null })),
      ])

      setStaff(staffRes.data || [])
      setAssets(assetsRes.data || [])
      setExpenses(expensesRes.data || [])
      setConfig(configRes.data)
      setLiveRate(rateRes.data)
    } catch { /* ignore */ } finally {
      setLoading(false)
    }
  }, [selectedDeptId, year, departments])

  useEffect(() => { loadData() }, [loadData])

  // ── Handlers ──
  const handleSaveConfig = async () => {
    if (!config || !selectedDeptId) return
    setSaving(true)
    try {
      await api.put(`/gct/config/${selectedDeptId}/${year}`, {
        working_days: config.working_days,
        hours_per_day: config.hours_per_day,
        efficiency_factor: config.efficiency_factor,
        direct_staff_count: config.direct_staff_count,
        indirect_staff_count: config.indirect_staff_count,
        profit_target_eur: config.profit_target_eur,
      })
      showToast(t('gctConfig.parametrosGuardados'))
      loadData()
    } catch { showToast(t('gctConfig.errorGuardar')) } finally { setSaving(false) }
  }

  const handleSaveStaff = async (s: StaffCost) => {
    const selectedDept = departments.find(d => d.department_id === selectedDeptId)
    if (!selectedDept) return
    setSaving(true)
    try {
      await api.post('/gct/staff-costs', {
        id: s.id,
        department_id: selectedDeptId,
        company_id: selectedDept.company_id,
        fiscal_year: year,
        employee_name: s.employee_name,
        is_direct: s.is_direct,
        annual_gross_salary_eur: s.annual_gross_salary_eur,
        social_security_pct: s.social_security_pct,
      })
      showToast(t('gctConfig.personalGuardado'))
      loadData()
    } catch { showToast(t('gctConfig.errorGuardar')) } finally { setSaving(false) }
  }

  const handleAddStaff = async () => {
    const selectedDept = departments.find(d => d.department_id === selectedDeptId)
    if (!selectedDept) return
    setSaving(true)
    try {
      await api.post('/gct/staff-costs', {
        department_id: selectedDeptId,
        company_id: selectedDept.company_id,
        fiscal_year: year,
        employee_name: t('gctConfig.nuevoEmpleado'),
        is_direct: true,
        annual_gross_salary_eur: 25000,
        social_security_pct: 33.0,
      })
      showToast(t('gctConfig.empleadoAnadido'))
      loadData()
    } catch { showToast(t('gctConfig.errorCrear')) } finally { setSaving(false) }
  }

  const handleDeleteStaff = async (id: string) => {
    setSaving(true)
    try {
      await api.delete(`/gct/staff-costs/${id}`)
      showToast(t('gctConfig.empleadoEliminado'))
      loadData()
    } catch { showToast(t('gctConfig.errorEliminar')) } finally { setSaving(false) }
  }

  const handleSaveAsset = async (a: Asset) => {
    const selectedDept = departments.find(d => d.department_id === selectedDeptId)
    if (!selectedDept) return
    setSaving(true)
    try {
      await api.post('/gct/assets', {
        id: a.id,
        department_id: selectedDeptId,
        company_id: selectedDept.company_id,
        asset_name: a.asset_name,
        purchase_price_eur: a.purchase_price_eur,
        useful_life_years: a.useful_life_years,
        notes: a.notes,
      })
      showToast(t('gctConfig.activoGuardado'))
      loadData()
    } catch { showToast(t('gctConfig.errorGuardar')) } finally { setSaving(false) }
  }

  const handleAddAsset = async () => {
    const selectedDept = departments.find(d => d.department_id === selectedDeptId)
    if (!selectedDept) return
    setSaving(true)
    try {
      await api.post('/gct/assets', {
        department_id: selectedDeptId,
        company_id: selectedDept.company_id,
        asset_name: t('gctConfig.nuevoActivo'),
        purchase_price_eur: 0,
        useful_life_years: 5,
      })
      showToast(t('gctConfig.activoAnadido'))
      loadData()
    } catch { showToast(t('gctConfig.errorCrear')) } finally { setSaving(false) }
  }

  const handleDeleteAsset = async (id: string) => {
    setSaving(true)
    try {
      await api.delete(`/gct/assets/${id}`)
      showToast(t('gctConfig.activoEliminado'))
      loadData()
    } catch { showToast(t('gctConfig.errorEliminar')) } finally { setSaving(false) }
  }

  const handleSaveExpense = async (e: Expense) => {
    setSaving(true)
    try {
      await api.post('/gct/expenses', {
        id: e.id,
        department_id: e.department_id,
        company_id: e.company_id,
        fiscal_year: year,
        expense_type: e.expense_type,
        expense_name: e.expense_name,
        annual_amount_eur: e.annual_amount_eur,
        is_direct: e.is_direct,
        notes: e.notes,
      })
      showToast(t('gctConfig.gastoGuardado'))
      loadData()
    } catch { showToast(t('gctConfig.errorGuardar')) } finally { setSaving(false) }
  }

  const handleAddExpense = async () => {
    const selectedDept = departments.find(d => d.department_id === selectedDeptId)
    if (!selectedDept) return
    setSaving(true)
    try {
      await api.post('/gct/expenses', {
        department_id: null,
        company_id: selectedDept.company_id,
        fiscal_year: year,
        expense_type: 'otro',
        expense_name: t('gctConfig.nuevoGasto'),
        annual_amount_eur: 0,
        is_direct: false,
      })
      showToast(t('gctConfig.gastoAnadido'))
      loadData()
    } catch { showToast(t('gctConfig.errorCrear')) } finally { setSaving(false) }
  }

  const handleDeleteExpense = async (id: string) => {
    setSaving(true)
    try {
      await api.delete(`/gct/expenses/${id}`)
      showToast(t('gctConfig.gastoEliminado'))
      loadData()
    } catch { showToast(t('gctConfig.errorEliminar')) } finally { setSaving(false) }
  }

  const selectedDept = departments.find(d => d.department_id === selectedDeptId)

  return (
    <div className="space-y-6">
      {/* Toast */}
      {toast && (
        <div className="fixed bottom-5 right-5 z-50 bg-orange-600 text-white px-5 py-3 rounded-lg shadow-xl font-medium flex items-center gap-2">
          <Check className="w-4 h-4" /> {toast}
        </div>
      )}

      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div className="flex items-center gap-3">
          <button
            onClick={() => navigate('/gct')}
            className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 text-gray-300"
          >
            <ArrowLeft className="w-4 h-4" />
          </button>
          <div>
            <h1 className="text-2xl font-bold text-white flex items-center gap-2">
              <Settings className="w-6 h-6 text-orange-400" />
              {t('gctConfig.title')}
            </h1>
            <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">
              {t('gctConfig.edicionCostes')}
            </p>
          </div>
        </div>

        {/* Live rate */}
        {liveRate && (
          <div className="bg-gradient-to-r from-gray-800 to-gray-900 border border-orange-500/50 rounded-xl px-6 py-3 text-center">
            <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider">{t('gctConfig.precioHoraActual')}</p>
            <p className="text-3xl font-black text-orange-400">{liveRate.hourly_rate_eur?.toFixed(2)} <span className="text-sm text-orange-300">EUR/h</span></p>
          </div>
        )}
      </div>

      {/* Selectors */}
      <div className="flex flex-wrap gap-3 items-center">
        <select
          value={selectedDeptId ?? ''}
          onChange={e => setSelectedDeptId(e.target.value)}
          className="bg-gray-800 border border-gray-600 text-white rounded-lg px-3 py-2 text-sm min-w-[250px]"
        >
          {departments.map(d => (
            <option key={d.department_id} value={d.department_id}>
              {d.company_name} — {d.department_name}
            </option>
          ))}
        </select>
        <select
          value={year}
          onChange={e => setYear(Number(e.target.value))}
          className="bg-gray-800 border border-gray-600 text-white rounded-lg px-3 py-2 text-sm"
        >
          {[2024, 2025, 2026, 2027].map(y => (
            <option key={y} value={y}>{y}</option>
          ))}
        </select>
        <button onClick={loadData} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 text-gray-300" aria-label={t('gctConfig.actualizar')}>
          <RefreshCw className={clsx('w-4 h-4', loading && 'animate-spin')} />
        </button>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-900 p-1 rounded-lg w-fit border border-gray-700">
        {TABS_STATIC.map(tabItem => (
          <button
            key={tabItem.key}
            onClick={() => setTab(tabItem.key)}
            className={clsx(
              'flex items-center gap-2 px-4 py-2 rounded-md text-sm font-medium transition-all',
              tab === tabItem.key
                ? 'bg-orange-600 text-white'
                : 'text-gray-500 dark:text-gray-400 hover:text-white hover:bg-gray-800'
            )}
          >
            <tabItem.icon className="w-4 h-4" /> {t(tabItem.i18nKey)}
          </button>
        ))}
      </div>

      {loading ? (
        <div className="flex items-center justify-center py-20">
          <RefreshCw className="w-8 h-8 text-orange-400 animate-spin" />
        </div>
      ) : (
        <>
          {/* Tab Personal */}
          {tab === 'personal' && (
            <div className="bg-gray-800/50 border border-gray-700 rounded-xl overflow-hidden">
              <div className="px-5 py-3 border-b border-gray-700 flex items-center justify-between">
                <h3 className="text-sm font-semibold text-gray-300 uppercase tracking-wider">
                  {t('gctConfig.personal')} — {selectedDept?.department_name}
                </h3>
                <button
                  onClick={handleAddStaff}
                  className="flex items-center gap-1 px-3 py-1.5 bg-green-700 hover:bg-green-600 text-white rounded-lg text-xs font-medium"
                >
                  <Plus className="w-3 h-3" /> {t('gctConfig.anadirEmpleado')}
                </button>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="text-xs text-gray-500 dark:text-gray-400 uppercase border-b border-gray-700">
                      <th className="text-left px-4 py-2">{t('gctConfig.nombre')}</th>
                      <th className="text-center px-4 py-2">{t('gctConfig.tipo')}</th>
                      <th className="text-right px-4 py-2">{t('gctConfig.sueldoBruto')}</th>
                      <th className="text-right px-4 py-2">SS %</th>
                      <th className="text-right px-4 py-2">SS EUR</th>
                      <th className="text-right px-4 py-2">{t('gctConfig.costeTotal')}</th>
                      <th className="text-center px-4 py-2">{t('gctConfig.acciones')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-700/50">
                    {staff.map(s => (
                      <StaffRow
                        key={s.id}
                        data={s}
                        onSave={handleSaveStaff}
                        onDelete={handleDeleteStaff}
                      />
                    ))}
                    {staff.length === 0 && (
                      <tr><td colSpan={7} className="text-center text-gray-600 dark:text-gray-300 py-8">{t('gctConfig.sinPersonal')}</td></tr>
                    )}
                  </tbody>
                  <tfoot>
                    <tr className="border-t-2 border-gray-600 bg-gray-700/20">
                      <td className="px-4 py-2 font-bold text-white">{t('gctConfig.total')}</td>
                      <td></td>
                      <td className="text-right px-4 py-2 font-mono text-white font-bold">
                        {fmtEur(staff.reduce((s, e) => s + (e.annual_gross_salary_eur || 0), 0))}
                      </td>
                      <td></td>
                      <td className="text-right px-4 py-2 font-mono text-white font-bold">
                        {fmtEur(staff.reduce((s, e) => s + (e.social_security_eur || 0), 0))}
                      </td>
                      <td className="text-right px-4 py-2 font-mono text-orange-400 font-bold">
                        {fmtEur(staff.reduce((s, e) => s + (e.total_cost_eur || 0), 0))}
                      </td>
                      <td></td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>
          )}

          {/* Tab Maquinaria */}
          {tab === 'maquinaria' && (
            <div className="bg-gray-800/50 border border-gray-700 rounded-xl overflow-hidden">
              <div className="px-5 py-3 border-b border-gray-700 flex items-center justify-between">
                <h3 className="text-sm font-semibold text-gray-300 uppercase tracking-wider">
                  {t('gctConfig.maquinariaActivos')} — {selectedDept?.department_name}
                </h3>
                <button
                  onClick={handleAddAsset}
                  className="flex items-center gap-1 px-3 py-1.5 bg-green-700 hover:bg-green-600 text-white rounded-lg text-xs font-medium"
                >
                  <Plus className="w-3 h-3" /> {t('gctConfig.anadirActivo')}
                </button>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="text-xs text-gray-500 dark:text-gray-400 uppercase border-b border-gray-700">
                      <th className="text-left px-4 py-2">{t('gctConfig.activo')}</th>
                      <th className="text-right px-4 py-2">{t('gctConfig.precioCompra')}</th>
                      <th className="text-right px-4 py-2">{t('gctConfig.aniosAmortizacion')}</th>
                      <th className="text-right px-4 py-2">{t('gctConfig.amortizacionAnual')}</th>
                      <th className="text-center px-4 py-2">{t('gctConfig.acciones')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-700/50">
                    {assets.map(a => (
                      <AssetRow key={a.id} data={a} onSave={handleSaveAsset} onDelete={handleDeleteAsset} />
                    ))}
                    {assets.length === 0 && (
                      <tr><td colSpan={5} className="text-center text-gray-600 dark:text-gray-300 py-8">{t('gctConfig.sinActivos')}</td></tr>
                    )}
                  </tbody>
                  <tfoot>
                    <tr className="border-t-2 border-gray-600 bg-gray-700/20">
                      <td className="px-4 py-2 font-bold text-white">{t('gctConfig.total')}</td>
                      <td className="text-right px-4 py-2 font-mono text-white font-bold">
                        {fmtEur(assets.reduce((s, a) => s + (a.purchase_price_eur || 0), 0))}
                      </td>
                      <td></td>
                      <td className="text-right px-4 py-2 font-mono text-orange-400 font-bold">
                        {fmtEur(assets.reduce((s, a) => s + (a.annual_depreciation_eur || 0), 0))}
                      </td>
                      <td></td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>
          )}

          {/* Tab Gastos */}
          {tab === 'gastos' && (
            <div className="bg-gray-800/50 border border-gray-700 rounded-xl overflow-hidden">
              <div className="px-5 py-3 border-b border-gray-700 flex items-center justify-between">
                <h3 className="text-sm font-semibold text-gray-300 uppercase tracking-wider">
                  {t('gctConfig.gastos')} — {selectedDept?.company_name}
                </h3>
                <button
                  onClick={handleAddExpense}
                  className="flex items-center gap-1 px-3 py-1.5 bg-green-700 hover:bg-green-600 text-white rounded-lg text-xs font-medium"
                >
                  <Plus className="w-3 h-3" /> {t('gctConfig.anadirGasto')}
                </button>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="text-xs text-gray-500 dark:text-gray-400 uppercase border-b border-gray-700">
                      <th className="text-left px-4 py-2">{t('gctConfig.concepto')}</th>
                      <th className="text-left px-4 py-2">{t('gctConfig.tipo')}</th>
                      <th className="text-center px-4 py-2">{t('gctConfig.dirIndir')}</th>
                      <th className="text-left px-4 py-2">{t('gctConfig.departamento')}</th>
                      <th className="text-right px-4 py-2">{t('gctConfig.importeAnual')}</th>
                      <th className="text-center px-4 py-2">{t('gctConfig.acciones')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-700/50">
                    {expenses.map(e => (
                      <ExpenseRow
                        key={e.id}
                        data={e}
                        departments={departments.filter(d => d.company_id === (selectedDept?.company_id ?? 0))}
                        onSave={handleSaveExpense}
                        onDelete={handleDeleteExpense}
                      />
                    ))}
                    {expenses.length === 0 && (
                      <tr><td colSpan={6} className="text-center text-gray-600 dark:text-gray-300 py-8">{t('gctConfig.sinGastos')}</td></tr>
                    )}
                  </tbody>
                  <tfoot>
                    <tr className="border-t-2 border-gray-600 bg-gray-700/20">
                      <td className="px-4 py-2 font-bold text-white" colSpan={4}>{t('gctConfig.total')}</td>
                      <td className="text-right px-4 py-2 font-mono text-orange-400 font-bold">
                        {fmtEur(expenses.reduce((s, e) => s + (e.annual_amount_eur || 0), 0))}
                      </td>
                      <td></td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>
          )}

          {/* Tab Parametros */}
          {tab === 'parametros' && config && (
            <div className="bg-gray-800/50 border border-gray-700 rounded-xl p-6 max-w-2xl">
              <h3 className="text-sm font-semibold text-gray-300 uppercase tracking-wider mb-6">
                {t('gctConfig.parametrosCalculoLabel')} — {selectedDept?.department_name}
              </h3>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <ConfigField
                  label={t('gctConfig.diasTrabajoAnio')}
                  value={config.working_days}
                  onChange={v => setConfig({ ...config, working_days: v })}
                  step={0.1}
                />
                <ConfigField
                  label={t('gctConfig.horasPorDia')}
                  value={config.hours_per_day}
                  onChange={v => setConfig({ ...config, hours_per_day: v })}
                  step={0.5}
                />
                <ConfigField
                  label={t('gctConfig.factorEficiencia')}
                  value={config.efficiency_factor}
                  onChange={v => setConfig({ ...config, efficiency_factor: v })}
                  step={0.01}
                />
                <ConfigField
                  label={t('gctConfig.personalDirecto')}
                  value={config.direct_staff_count}
                  onChange={v => setConfig({ ...config, direct_staff_count: v })}
                  step={1}
                />
                <ConfigField
                  label={t('gctConfig.personalIndirecto')}
                  value={config.indirect_staff_count}
                  onChange={v => setConfig({ ...config, indirect_staff_count: v })}
                  step={1}
                />
                <ConfigField
                  label={t('gctConfig.beneficioObjetivo')}
                  value={config.profit_target_eur}
                  onChange={v => setConfig({ ...config, profit_target_eur: v })}
                  step={1000}
                />
              </div>

              {/* Cálculo en vivo */}
              <div className="mt-6 p-4 bg-gray-900/50 rounded-lg border border-gray-600">
                <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-2">{t('gctConfig.calculoTiempoReal')}</p>
                <div className="grid grid-cols-2 gap-3 text-sm">
                  <div className="text-gray-500 dark:text-gray-400">{t('gctConfig.horasFacturables')}:</div>
                  <div className="text-white font-mono font-bold text-right">
                    {(config.direct_staff_count * config.working_days * config.hours_per_day * config.efficiency_factor).toFixed(1)} h
                  </div>
                </div>
              </div>

              <button
                onClick={handleSaveConfig}
                disabled={saving}
                className="mt-6 flex items-center gap-2 px-6 py-3 bg-orange-600 hover:bg-orange-500 disabled:opacity-50 text-white rounded-lg font-medium transition-colors"
              >
                <Save className="w-4 h-4" />
                {saving ? t('gctConfig.guardando') : t('gctConfig.guardarParametros')}
              </button>
            </div>
          )}
        </>
      )}
    </div>
  )
}

/* ── Inline Edit Sub-components ── */
function StaffRow({ data, onSave, onDelete }: {
  data: StaffCost
  onSave: (s: StaffCost) => void
  onDelete: (id: string) => void
}) {
  const { t } = useTranslation()
  const [local, setLocal] = useState(data)
  const changed = JSON.stringify(local) !== JSON.stringify(data)

  useEffect(() => { setLocal(data) }, [data])

  return (
    <tr className="hover:bg-gray-700/20">
      <td className="px-4 py-2">
        <input
          type="text"
          value={local.employee_name}
          onChange={e => setLocal({ ...local, employee_name: e.target.value })}
          className="bg-transparent border-b border-transparent hover:border-gray-600 focus:border-orange-500 text-white w-full outline-none text-sm px-1 py-0.5"
        />
      </td>
      <td className="text-center px-4 py-2">
        <select
          value={local.is_direct ? 'direct' : 'indirect'}
          onChange={e => setLocal({ ...local, is_direct: e.target.value === 'direct' })}
          className="bg-gray-800 border border-gray-600 text-white rounded px-2 py-1 text-xs"
        >
          <option value="direct">{t('gctConfig.directo')}</option>
          <option value="indirect">{t('gctConfig.indirecto')}</option>
        </select>
      </td>
      <td className="text-right px-4 py-2">
        <input
          type="number"
          value={local.annual_gross_salary_eur}
          onChange={e => setLocal({ ...local, annual_gross_salary_eur: parseFloat(e.target.value) || 0 })}
          className="bg-transparent border-b border-transparent hover:border-gray-600 focus:border-orange-500 text-white w-28 text-right outline-none font-mono text-sm px-1 py-0.5"
        />
      </td>
      <td className="text-right px-4 py-2">
        <input
          type="number"
          value={local.social_security_pct}
          onChange={e => setLocal({ ...local, social_security_pct: parseFloat(e.target.value) || 0 })}
          className="bg-transparent border-b border-transparent hover:border-gray-600 focus:border-orange-500 text-white w-16 text-right outline-none font-mono text-sm px-1 py-0.5"
          step={0.5}
        />
      </td>
      <td className="text-right px-4 py-2 font-mono text-gray-500 dark:text-gray-400 text-xs">{fmtEur(data.social_security_eur)}</td>
      <td className="text-right px-4 py-2 font-mono text-orange-300 text-xs font-medium">{fmtEur(data.total_cost_eur)}</td>
      <td className="text-center px-4 py-2">
        <div className="flex items-center justify-center gap-1">
          {changed && (
            <button onClick={() => onSave(local)} className="p-1 rounded bg-green-700 hover:bg-green-600 text-white">
              <Save className="w-3 h-3" />
            </button>
          )}
          <button onClick={() => onDelete(data.id)} className="p-1 rounded bg-red-800 hover:bg-red-700 text-white">
            <Trash2 className="w-3 h-3" />
          </button>
        </div>
      </td>
    </tr>
  )
}

function AssetRow({ data, onSave, onDelete }: {
  data: Asset
  onSave: (a: Asset) => void
  onDelete: (id: string) => void
}) {
  const [local, setLocal] = useState(data)
  const changed = JSON.stringify(local) !== JSON.stringify(data)
  useEffect(() => { setLocal(data) }, [data])

  return (
    <tr className="hover:bg-gray-700/20">
      <td className="px-4 py-2">
        <input
          type="text"
          value={local.asset_name}
          onChange={e => setLocal({ ...local, asset_name: e.target.value })}
          className="bg-transparent border-b border-transparent hover:border-gray-600 focus:border-orange-500 text-white w-full outline-none text-sm px-1 py-0.5"
        />
      </td>
      <td className="text-right px-4 py-2">
        <input
          type="number"
          value={local.purchase_price_eur}
          onChange={e => setLocal({ ...local, purchase_price_eur: parseFloat(e.target.value) || 0 })}
          className="bg-transparent border-b border-transparent hover:border-gray-600 focus:border-orange-500 text-white w-28 text-right outline-none font-mono text-sm px-1 py-0.5"
        />
      </td>
      <td className="text-right px-4 py-2">
        <input
          type="number"
          value={local.useful_life_years}
          onChange={e => setLocal({ ...local, useful_life_years: parseInt(e.target.value) || 0 })}
          className="bg-transparent border-b border-transparent hover:border-gray-600 focus:border-orange-500 text-white w-16 text-right outline-none font-mono text-sm px-1 py-0.5"
          min={0}
        />
      </td>
      <td className="text-right px-4 py-2 font-mono text-purple-300 text-xs">{fmtEur(data.annual_depreciation_eur)}</td>
      <td className="text-center px-4 py-2">
        <div className="flex items-center justify-center gap-1">
          {changed && (
            <button onClick={() => onSave(local)} className="p-1 rounded bg-green-700 hover:bg-green-600 text-white">
              <Save className="w-3 h-3" />
            </button>
          )}
          <button onClick={() => onDelete(data.id)} className="p-1 rounded bg-red-800 hover:bg-red-700 text-white">
            <Trash2 className="w-3 h-3" />
          </button>
        </div>
      </td>
    </tr>
  )
}

function ExpenseRow({ data, departments, onSave, onDelete }: {
  data: Expense
  departments: DeptOption[]
  onSave: (e: Expense) => void
  onDelete: (id: string) => void
}) {
  const { t } = useTranslation()
  const [local, setLocal] = useState(data)
  const changed = JSON.stringify(local) !== JSON.stringify(data)
  useEffect(() => { setLocal(data) }, [data])

  return (
    <tr className="hover:bg-gray-700/20">
      <td className="px-4 py-2">
        <input
          type="text"
          value={local.expense_name}
          onChange={e => setLocal({ ...local, expense_name: e.target.value })}
          className="bg-transparent border-b border-transparent hover:border-gray-600 focus:border-orange-500 text-white w-full outline-none text-sm px-1 py-0.5"
        />
      </td>
      <td className="px-4 py-2">
        <select
          value={local.expense_type}
          onChange={e => setLocal({ ...local, expense_type: e.target.value })}
          className="bg-gray-800 border border-gray-600 text-white rounded px-2 py-1 text-xs"
        >
          {EXPENSE_TYPES.map(expenseType => <option key={expenseType} value={expenseType}>{expenseType}</option>)}
        </select>
      </td>
      <td className="text-center px-4 py-2">
        <select
          value={local.is_direct ? 'direct' : 'indirect'}
          onChange={e => setLocal({ ...local, is_direct: e.target.value === 'direct' })}
          className="bg-gray-800 border border-gray-600 text-white rounded px-2 py-1 text-xs"
        >
          <option value="direct">{t('gctConfig.directo')}</option>
          <option value="indirect">{t('gctConfig.indirecto')}</option>
        </select>
      </td>
      <td className="px-4 py-2">
        {/* TODO ZeroTyping: protección EmptyDropdownNotice aplicada inline — departments viene de /api/master/departments */}
        {departments.length === 0 ? (
          <EmptyDropdownNotice
            entity="departamentos"
            masterPath="/master-data"
            hint="Crea departamentos para asignar prorrateo GCT"
          />
        ) : (
          <select
            value={local.department_id ?? ''}
            onChange={e => setLocal({ ...local, department_id: e.target.value || null })}
            className="bg-gray-800 border border-gray-600 text-white rounded px-2 py-1 text-xs"
          >
            <option value="">{t('gctConfig.empresaProrrateo')}</option>
            {departments.map(d => (
              <option key={d.department_id} value={d.department_id}>{d.department_name}</option>
            ))}
          </select>
        )}
      </td>
      <td className="text-right px-4 py-2">
        <input
          type="number"
          value={local.annual_amount_eur}
          onChange={e => setLocal({ ...local, annual_amount_eur: parseFloat(e.target.value) || 0 })}
          className="bg-transparent border-b border-transparent hover:border-gray-600 focus:border-orange-500 text-white w-28 text-right outline-none font-mono text-sm px-1 py-0.5"
        />
      </td>
      <td className="text-center px-4 py-2">
        <div className="flex items-center justify-center gap-1">
          {changed && (
            <button onClick={() => onSave(local)} className="p-1 rounded bg-green-700 hover:bg-green-600 text-white">
              <Save className="w-3 h-3" />
            </button>
          )}
          <button onClick={() => onDelete(data.id)} className="p-1 rounded bg-red-800 hover:bg-red-700 text-white">
            <Trash2 className="w-3 h-3" />
          </button>
        </div>
      </td>
    </tr>
  )
}

function ConfigField({ label, value, onChange, step = 1 }: {
  label: string
  value: number
  onChange: (v: number) => void
  step?: number
}) {
  return (
    <div>
      <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{label}</label>
      <input
        type="number"
        value={value}
        onChange={e => onChange(parseFloat(e.target.value) || 0)}
        step={step}
        className="w-full bg-gray-900 border border-gray-600 focus:border-orange-500 text-white rounded-lg px-3 py-2 font-mono text-sm outline-none"
      />
    </div>
  )
}
