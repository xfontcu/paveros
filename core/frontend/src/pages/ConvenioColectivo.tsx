/**
 * ConvenioColectivo - Gestión del Convenio Colectivo Siderometalúrgico
 * XX Convenio Colectivo Industria Siderometalúrgica Provincia de Barcelona
 * Vigencia: 2025-2027 | DOGC 13/02/2026 | Cód. 08002545011994
 * Acceso: Nivel 3+ (lectura), Nivel 4+ (asignación y datos salariales)
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { Users, TrendingUp, DollarSign, ChevronDown, ChevronUp, Save, Search, X } from 'lucide-react'
import { Card, Button, StatsCard } from '../components/ui'
import { PageHeader } from '../components/ui/PageHeader'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'

import { convenio } from '../services/api'
import { useAuth } from '../contexts/AuthContext'

// ── Types ────────────────────────────────────────────────────────

interface SalaryGroup {
  id: string
  group_code: string
  group_name: string
  category_description: string | null
  base_salary_annual_eur: number
  extra_payments_count: number
  extra_payment_amount_eur: number
  total_annual_eur: number
  effective_date: string
  expiry_date: string | null
  convenio_reference: string | null
  is_active: boolean
}

interface StaffBreakdownRow {
  staff_id: string
  employee_code: string
  full_name: string
  department_id: string | null
  department_name: string | null
  group_code: string | null
  group_name: string | null
  base_salary_annual_eur: number | null
  extra_payments_count: number | null
  extra_payment_amount_eur: number | null
  convenio_total_annual_eur: number | null
  voluntary_monthly_eur: number
  voluntary_annual_eur: number
  gross_annual_eur: number | null
  convenio_reference: string | null
  convenio_effective_date: string | null
  convenio_expiry_date: string | null
}

interface Summary {
  global: {
    total_staff: number
    staff_with_group: number
    total_convenio_eur: number
    total_empresa_eur: number
    total_voluntary_eur: number
    pct_voluntary_avg: number
  }
  by_department: {
    department_name: string
    staff_count: number
    convenio_total_eur: number
    empresa_total_eur: number
    voluntary_total_eur: number
  }[]
  by_group: {
    group_code: string
    group_name: string
    staff_count: number
    min_gross_annual_eur: number
    max_gross_annual_eur: number
    avg_gross_annual_eur: number
    total_gross_annual_eur: number
  }[]
  convenio_info: {
    name: string
    reference: string
    effective_date: string
    expiry_date: string
    increment_2025: string
    increment_2026: string
    increment_2027: string
    total_increment: string
    extra_payments: number
    extra_payment_months: string
  }
}

// ── Helpers ──────────────────────────────────────────────────────

function fmt(val: number | null | undefined, decimals = 2): string {
  if (val == null) return '—'
  return new Intl.NumberFormat('es-ES', {
    minimumFractionDigits: decimals,
    maximumFractionDigits: decimals,
  }).format(val)
}

function fmtEur(val: number | null | undefined): string {
  if (val == null) return '—'
  return `${fmt(val)} €`
}

// ── Sub-components ───────────────────────────────────────────────

function SalaryGroupsTable({ groups }: { groups: SalaryGroup[] }) {
  const { t } = useTranslation()
  const [expanded, setExpanded] = useState<string | null>(null)

  return (
    <div className="overflow-x-auto">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b border-gray-200 bg-gray-50">
            <th className="px-4 py-3 text-left font-semibold text-gray-600">{t('convenioColectivo.group')}</th>
            <th className="px-4 py-3 text-left font-semibold text-gray-600">{t('convenioColectivo.name')}</th>
            <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.baseSalaryAnnual')}</th>
            <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.extraPayments')}</th>
            <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.paymentAmount')}</th>
            <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.totalAnnual')}</th>
            <th className="px-4 py-3 text-center font-semibold text-gray-600">{t('convenioColectivo.effectiveness')}</th>
            <th className="px-4 py-3" />
          </tr>
        </thead>
        <tbody>
          {groups.map((g) => (
            <>
              <tr
                key={g.id}
                className="border-b border-gray-100 hover:bg-blue-50 transition-colors cursor-pointer"
                onClick={() => setExpanded(expanded === g.id ? null : g.id)}
              >
                <td className="px-4 py-3">
                  <span className="inline-block px-2 py-0.5 text-xs font-semibold bg-blue-100 text-blue-800 rounded">{g.group_code}</span>
                </td>
                <td className="px-4 py-3 font-medium text-gray-900">{g.group_name}</td>
                <td className="px-4 py-3 text-right text-gray-700">{fmtEur(g.base_salary_annual_eur)}</td>
                <td className="px-4 py-3 text-right text-gray-700">{g.extra_payments_count}</td>
                <td className="px-4 py-3 text-right text-gray-700">{fmtEur(g.extra_payment_amount_eur)}</td>
                <td className="px-4 py-3 text-right font-semibold text-green-700">{fmtEur(g.total_annual_eur)}</td>
                <td className="px-4 py-3 text-center text-gray-600 dark:text-gray-300 text-xs">
                  {g.effective_date} — {g.expiry_date ?? t('convenioColectivo.active')}
                </td>
                <td className="px-4 py-3 text-gray-500 dark:text-gray-400">
                  {expanded === g.id ? <ChevronUp size={16} /> : <ChevronDown size={16} />}
                </td>
              </tr>
              {expanded === g.id && g.category_description && (
                <tr key={`${g.id}-desc`} className="bg-blue-50">
                  <td colSpan={8} className="px-6 py-3 text-sm text-gray-600 italic">
                    {g.category_description}
                  </td>
                </tr>
              )}
            </>
          ))}
        </tbody>
      </table>
    </div>
  )
}

interface InlineEditState {
  salary_group_id: string
  voluntary_improvement_monthly_eur: number | null
}

function StaffBreakdownTable({
  rows,
  groups,
  page,
  totalPages,
  onPageChange,
  onSearch,
  search,
  onAssign,
  isMutating,
  canEdit,
}: {
  rows: StaffBreakdownRow[]
  groups: SalaryGroup[]
  page: number
  totalPages: number
  onPageChange: (p: number) => void
  onSearch: (s: string) => void
  search: string
  onAssign: (staffId: string, data: InlineEditState) => void
  isMutating: boolean
  canEdit: boolean
}) {
  const { t } = useTranslation()
  const [editing, setEditing] = useState<{ id: string; state: InlineEditState } | null>(null)

  function startEdit(row: StaffBreakdownRow) {
    const groupId = groups.find((g) => g.group_code === row.group_code)?.id ?? ''
    setEditing({
      id: row.staff_id,
      state: {
        salary_group_id: groupId,
        voluntary_improvement_monthly_eur: row.voluntary_monthly_eur || null,
      },
    })
  }

  function saveEdit(staffId: string) {
    if (!editing) return
    onAssign(staffId, editing.state)
    setEditing(null)
  }

  return (
    <div className="space-y-3">
      {/* Search bar */}
      <div className="flex items-center gap-2">
        <div className="relative flex-1 max-w-xs">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
          <input
            type="text"
            placeholder={t('convenioColectivo.buscarEmpleado')}
            value={search}
            onChange={(e) => onSearch(e.target.value)}
            className="pl-9 pr-8 py-2 w-full border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-blue-300"
          />
          {search && (
            <button
              onClick={() => onSearch('')}
              className="absolute right-2 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400 hover:text-gray-600"
            >
              <X size={14} />
            </button>
          )}
        </div>
        {canEdit && (
          <span className="text-xs text-gray-500 dark:text-gray-400">{t('convenioColectivo.clickRowToEdit')}</span>
        )}
      </div>

      <div className="overflow-x-auto">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-gray-200 bg-gray-50">
              <th className="px-4 py-3 text-left font-semibold text-gray-600">{t('convenioColectivo.employee')}</th>
              <th className="px-4 py-3 text-left font-semibold text-gray-600">{t('convenioColectivo.department')}</th>
              <th className="px-4 py-3 text-left font-semibold text-gray-600">{t('convenioColectivo.group')}</th>
              <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.convenioAnnual')}</th>
              <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.monthlyImprovement')}</th>
              <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.totalAnnualCost')}</th>
              {canEdit && <th className="px-4 py-3 text-center font-semibold text-gray-600">{t('convenioColectivo.actions')}</th>}
            </tr>
          </thead>
          <tbody>
            {rows.map((row) => {
              const isEditing = editing?.id === row.staff_id
              return (
                <tr
                  key={row.staff_id}
                  className={`border-b border-gray-100 hover:bg-yellow-50 transition-colors ${canEdit ? 'cursor-pointer' : ''}`}
                  onClick={() => canEdit && !isEditing && startEdit(row)}
                >
                  <td className="px-4 py-3">
                    <div className="font-medium text-gray-900">{row.full_name}</div>
                    <div className="text-xs text-gray-500 dark:text-gray-400">{row.employee_code}</div>
                  </td>
                  <td className="px-4 py-3 text-gray-600">{row.department_name ?? '—'}</td>
                  <td className="px-4 py-3">
                    {isEditing ? (
                      groups.filter(g => g.is_active !== false).length === 0 ? (
                        <EmptyDropdownNotice
                          entity="grupos salariales activos"
                          masterPath="/convenio-colectivo"
                          hint="Activa grupos salariales antes de asignar"
                        />
                      ) : (
                        <select
                          value={editing.state.salary_group_id}
                          onChange={(e) =>
                            setEditing({ ...editing, state: { ...editing.state, salary_group_id: e.target.value } })
                          }
                          onClick={(e) => e.stopPropagation()}
                          className="border border-blue-300 rounded px-2 py-1 text-sm focus:outline-none focus:ring-1 focus:ring-blue-400"
                        >
                          <option value="">{t('convenioColectivo.unassigned')}</option>
                          {/* Defense in depth: only active groups for assignment (V4) */}
                          {groups.filter(g => g.is_active !== false).map((g) => (
                            <option key={g.id} value={g.id}>
                              {g.group_code} — {g.group_name}
                            </option>
                          ))}
                        </select>
                      )
                    ) : row.group_code ? (
                      <span className="inline-block px-2 py-0.5 text-xs font-semibold bg-blue-100 text-blue-800 rounded">{row.group_code}</span>
                    ) : (
                      <span className="text-gray-500 dark:text-gray-400 text-xs">{t('convenioColectivo.unassigned')}</span>
                    )}
                  </td>
                  <td className="px-4 py-3 text-right text-gray-700">
                    {fmtEur(row.convenio_total_annual_eur)}
                  </td>
                  <td className="px-4 py-3 text-right">
                    {isEditing ? (
                      <input
                        type="number"
                        min={0}
                        step={0.01}
                        value={editing.state.voluntary_improvement_monthly_eur ?? ''}
                        onChange={(e) =>
                          setEditing({
                            ...editing,
                            state: {
                              ...editing.state,
                              voluntary_improvement_monthly_eur: e.target.value ? parseFloat(e.target.value) : null,
                            },
                          })
                        }
                        onClick={(e) => e.stopPropagation()}
                        placeholder={t('convenioColectivo.placeholder000')}
                        className="w-28 border border-blue-300 rounded px-2 py-1 text-sm text-right focus:outline-none focus:ring-1 focus:ring-blue-400"
                      />
                    ) : (
                      <span className={row.voluntary_monthly_eur > 0 ? 'text-green-600 font-medium' : 'text-gray-500 dark:text-gray-400'}>
                        {row.voluntary_monthly_eur > 0 ? fmtEur(row.voluntary_monthly_eur) : '—'}
                      </span>
                    )}
                  </td>
                  <td className="px-4 py-3 text-right font-semibold text-blue-800">
                    {fmtEur(row.gross_annual_eur)}
                  </td>
                  {canEdit && (
                    <td className="px-4 py-3 text-center" onClick={(e) => e.stopPropagation()}>
                      {isEditing ? (
                        <div className="flex gap-1 justify-center">
                          <Button
                            size="sm"
                            variant="primary"
                            onClick={() => saveEdit(row.staff_id)}
                            disabled={isMutating || !editing.state.salary_group_id}
                          >
                            <Save size={13} className="mr-1" />
                            {t('convenioColectivo.save')}
                          </Button>
                          <Button
                            size="sm"
                            variant="ghost"
                            onClick={() => setEditing(null)}
                          >
                            <X size={13} />
                          </Button>
                        </div>
                      ) : null}
                    </td>
                  )}
                </tr>
              )
            })}
            {rows.length === 0 && (
              <tr>
                <td colSpan={canEdit ? 7 : 6} className="text-center py-12 text-gray-500 dark:text-gray-400">
                  {t('convenioColectivo.noEmployeesFound')}
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>

      {/* Pagination */}
      {totalPages > 1 && (
        <div className="flex justify-center gap-2 pt-2">
          <Button size="sm" variant="ghost" disabled={page <= 1} onClick={() => onPageChange(page - 1)}>
            {t('convenioColectivo.previous')}
          </Button>
          <span className="flex items-center px-3 text-sm text-gray-600">
            {t('convenioColectivo.pageOfTotal', { page, total: totalPages })}
          </span>
          <Button size="sm" variant="ghost" disabled={page >= totalPages} onClick={() => onPageChange(page + 1)}>
            {t('convenioColectivo.next')}
          </Button>
        </div>
      )}
    </div>
  )
}

// ── Main Page ─────────────────────────────────────────────────────

export default function ConvenioColectivo() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const canEdit = (user?.security_level ?? 0) >= 4
  const canView = (user?.security_level ?? 0) >= 3

  const qc = useQueryClient()
  const [page, setPage] = useState(1)
  const [search, setSearch] = useState('')
  const [activeSection, setActiveSection] = useState<'grupos' | 'empleados' | 'resumen'>('grupos')
  const [bulkGroupId, setBulkGroupId] = useState('')
  const [bulkMsg, setBulkMsg] = useState('')

  // Queries
  const { data: groupsData, isLoading: loadingGroups } = useQuery({
    queryKey: ['convenio-salary-groups'],
    queryFn: () => convenio.salaryGroups(),
    enabled: canView,
  })

  const { data: breakdownData, isLoading: loadingBreakdown } = useQuery({
    queryKey: ['convenio-staff-breakdown', page, search],
    queryFn: () => convenio.staffBreakdown({ page, page_size: 50, search: search || undefined }),
    enabled: canEdit,
  })

  const { data: summaryData, isLoading: loadingSummary } = useQuery({
    queryKey: ['convenio-summary'],
    queryFn: () => convenio.summary(),
    enabled: canEdit,
  })

  // Mutation: assign salary group
  const assignMutation = useMutation({
    mutationFn: ({ staffId, data }: { staffId: string; data: { salary_group_id: string; voluntary_improvement_monthly_eur?: number | null } }) =>
      convenio.assignGroup(staffId, data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['convenio-staff-breakdown'] })
      qc.invalidateQueries({ queryKey: ['convenio-summary'] })
    },
  })

  // Mutation: bulk assign
  const bulkMutation = useMutation({
    mutationFn: (salaryGroupId: string) =>
      convenio.bulkAssign(salaryGroupId, { only_unassigned: true }),
    onSuccess: (data: { message?: string; affected?: number }) => {
      setBulkMsg(data.message ?? `${data.affected} empleados asignados`)
      qc.invalidateQueries({ queryKey: ['convenio-staff-breakdown'] })
      qc.invalidateQueries({ queryKey: ['convenio-summary'] })
      setTimeout(() => setBulkMsg(''), 5000)
    },
  })

  const groups: SalaryGroup[] = groupsData?.data ?? []
  const staffRows: StaffBreakdownRow[] = breakdownData?.data ?? []
  const totalPages: number = breakdownData?.pages ?? 1
  const summary: Summary | null = summaryData ?? null

  const info = summary?.convenio_info

  // ── Render ────────────────────────────────────────────────────

  return (
    <div className="p-6 space-y-6 max-w-screen-xl mx-auto">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('convenio.title')}
        subtitle={<>{t('convenio.subtitle')}</>}
        badges={info ? <>
          <span className="inline-block px-2 py-1 text-xs font-semibold bg-green-100 text-green-800 rounded">
            {t('convenioColectivo.activeFrom', { from: info.effective_date, to: info.expiry_date })}
          </span>
          <span className="inline-block px-2 py-1 text-xs font-semibold bg-blue-100 text-blue-800 rounded">
            {t('convenioColectivo.totalIncrementLabel', { total: info.total_increment, y2025: info.increment_2025, y2026: info.increment_2026, y2027: info.increment_2027 })}
          </span>
          <span className="inline-block px-2 py-1 text-xs font-semibold bg-gray-100 text-gray-600 rounded">
            {t('convenioColectivo.extraPaymentsLabel', { count: info.extra_payments, months: info.extra_payment_months })}
          </span>
        </> : undefined}
      />

      {/* Reference bar */}
      {info && (
        <div className="bg-blue-50 border border-blue-100 rounded-xl px-4 py-3 text-sm text-blue-700">
          <span className="font-semibold">{t('convenioColectivo.officialReference')}:</span> {info.reference}
        </div>
      )}

      {/* Global stats (solo nivel 4+) */}
      {canEdit && summary?.global && (
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          <StatsCard
            label={t('convenio.assignedEmployees')}
            value={`${summary.global.staff_with_group} / ${summary.global.total_staff}`}
            icon={<Users size={20} />}
            color="blue"
          />
          <StatsCard
            label={t('convenio.totalConvenioCost')}
            value={fmtEur(summary.global.total_convenio_eur)}
            icon={<DollarSign size={20} />}
            color="blue"
          />
          <StatsCard
            label={t('convenio.totalCompanyCost')}
            value={fmtEur(summary.global.total_empresa_eur)}
            icon={<TrendingUp size={20} />}
            color="green"
          />
          <StatsCard
            label={t('convenio.voluntaryImprovementPct')}
            value={`${fmt(summary.global.pct_voluntary_avg, 1)} %`}
            icon={<TrendingUp size={20} />}
            color="orange"
          />
        </div>
      )}

      {/* Section tabs */}
      <div className="flex gap-1 border-b border-gray-200">
        {(['grupos', 'empleados', 'resumen'] as const).map((sectionKey) => {
          if ((sectionKey === 'empleados' || sectionKey === 'resumen') && !canEdit) return null
          return (
            <button
              key={sectionKey}
              onClick={() => setActiveSection(sectionKey)}
              className={`px-5 py-2.5 text-sm font-medium capitalize transition-colors border-b-2 -mb-px ${
                activeSection === sectionKey
                  ? 'border-blue-600 text-blue-700'
                  : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700'
              }`}
            >
              {sectionKey === 'grupos' ? t('convenio.salaryGroups') : sectionKey === 'empleados' ? t('convenio.employees') : t('convenio.summaryByDept')}
            </button>
          )
        })}
      </div>

      {/* ── Section: Grupos Salariales ── */}
      {activeSection === 'grupos' && (
        <Card>
          <div className="p-4 border-b border-gray-100 flex items-center justify-between">
            <h2 className="font-semibold text-gray-800">{t('convenio.professionalGroups')}</h2>
            <span className="inline-block px-2 py-0.5 text-xs font-semibold bg-gray-100 text-gray-600 rounded">{t('convenioColectivo.sevenGroups')}</span>
          </div>
          {loadingGroups ? (
            <div className="flex justify-center py-12">
              <div className="animate-spin h-8 w-8 border-2 border-blue-500 border-t-transparent rounded-full" />
            </div>
          ) : (
            <SalaryGroupsTable groups={groups} />
          )}
        </Card>
      )}

      {/* ── Section: Empleados ── */}
      {activeSection === 'empleados' && canEdit && (
        <Card>
          <div className="p-4 border-b border-gray-100 flex items-center justify-between">
            <h2 className="font-semibold text-gray-800">{t('convenio.salaryGroupAssignment')}</h2>
            <span className="text-xs text-gray-500 dark:text-gray-400">
              {t('convenioColectivo.activeEmployeesCount', { count: breakdownData?.total ?? 0 })}
            </span>
          </div>

          {/* Bulk assign panel */}
          {summary?.global && summary.global.staff_with_group < summary.global.total_staff && (
            <div className="px-4 pt-4">
              <div className="flex items-center gap-3 bg-yellow-50 border border-yellow-200 rounded-lg p-3">
                <Users size={18} className="text-yellow-600 shrink-0" />
                <span className="text-sm text-yellow-800">
                  {t('convenioColectivo.unassignedEmployeesCount', { count: summary.global.total_staff - summary.global.staff_with_group })}
                </span>
                {groups.filter(g => g.is_active !== false).length === 0 ? (
                  <EmptyDropdownNotice
                    entity="grupos salariales activos"
                    masterPath="/convenio-colectivo"
                    hint="Activa grupos antes de hacer asignación masiva"
                  />
                ) : (
                  <select
                    value={bulkGroupId}
                    onChange={(e) => setBulkGroupId(e.target.value)}
                    className="border border-yellow-300 rounded px-2 py-1 text-sm focus:outline-none focus:ring-1 focus:ring-yellow-400"
                  >
                    <option value="">{t('convenioColectivo.selectGroup')}</option>
                    {/* Defense in depth: only active groups for bulk assignment (V4) */}
                    {groups.filter(g => g.is_active !== false).map((g) => (
                      <option key={g.id} value={g.id}>{g.group_code} — {g.group_name}</option>
                    ))}
                  </select>
                )}
                <Button
                  size="sm"
                  variant="primary"
                  disabled={!bulkGroupId || bulkMutation.isPending}
                  onClick={() => { if (bulkGroupId) bulkMutation.mutate(bulkGroupId) }}
                >
                  {bulkMutation.isPending ? t('convenioColectivo.assigning') : t('convenioColectivo.assignAllUnassigned')}
                </Button>
                {bulkMsg && <span className="text-sm text-green-600 font-medium">{bulkMsg}</span>}
              </div>
            </div>
          )}

          <div className="p-4">
            {loadingBreakdown ? (
              <div className="flex justify-center py-12">
                <div className="animate-spin h-8 w-8 border-2 border-blue-500 border-t-transparent rounded-full" />
              </div>
            ) : (
              <StaffBreakdownTable
                rows={staffRows}
                groups={groups}
                page={page}
                totalPages={totalPages}
                onPageChange={setPage}
                onSearch={(s) => { setSearch(s); setPage(1) }}
                search={search}
                onAssign={(staffId, data) => assignMutation.mutate({ staffId, data })}
                isMutating={assignMutation.isPending}
                canEdit={canEdit}
              />
            )}
          </div>
        </Card>
      )}

      {/* ── Section: Resumen por departamento ── */}
      {activeSection === 'resumen' && canEdit && (
        <div className="space-y-4">
          {/* Por departamento */}
          <Card>
            <div className="p-4 border-b border-gray-100">
              <h2 className="font-semibold text-gray-800">{t('convenio.costByDepartment')}</h2>
            </div>
            {loadingSummary ? (
              <div className="flex justify-center py-12">
                <div className="animate-spin h-8 w-8 border-2 border-blue-500 border-t-transparent rounded-full" />
              </div>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="border-b border-gray-200 bg-gray-50">
                      <th className="px-4 py-3 text-left font-semibold text-gray-600">{t('convenioColectivo.department')}</th>
                      <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.employees')}</th>
                      <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.convenioCost')}</th>
                      <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.voluntaryImprovements')}</th>
                      <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.companyCost')}</th>
                    </tr>
                  </thead>
                  <tbody>
                    {(summary?.by_department ?? []).map((d) => (
                      <tr key={d.department_name} className="border-b border-gray-100 hover:bg-blue-50">
                        <td className="px-4 py-3 font-medium text-gray-900">{d.department_name}</td>
                        <td className="px-4 py-3 text-right text-gray-600">{d.staff_count}</td>
                        <td className="px-4 py-3 text-right text-gray-700">{fmtEur(d.convenio_total_eur)}</td>
                        <td className="px-4 py-3 text-right text-green-600">
                          {d.voluntary_total_eur > 0 ? fmtEur(d.voluntary_total_eur) : '—'}
                        </td>
                        <td className="px-4 py-3 text-right font-semibold text-blue-800">{fmtEur(d.empresa_total_eur)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </Card>

          {/* Por grupo salarial */}
          <Card>
            <div className="p-4 border-b border-gray-100">
              <h2 className="font-semibold text-gray-800">{t('convenio.distributionBySalaryGroup')}</h2>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-200 bg-gray-50">
                    <th className="px-4 py-3 text-left font-semibold text-gray-600">{t('convenioColectivo.group')}</th>
                    <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.employees')}</th>
                    <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.minGrossAnnual')}</th>
                    <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.maxGrossAnnual')}</th>
                    <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.average')}</th>
                    <th className="px-4 py-3 text-right font-semibold text-gray-600">{t('convenioColectivo.totalCost')}</th>
                  </tr>
                </thead>
                <tbody>
                  {(summary?.by_group ?? []).map((g) => (
                    <tr key={g.group_code} className="border-b border-gray-100 hover:bg-blue-50">
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-2">
                          {g.group_code !== t('convenioColectivo.unassigned') ? (
                            <span className="inline-block px-2 py-0.5 text-xs font-semibold bg-blue-100 text-blue-800 rounded">{g.group_code}</span>
                          ) : (
                            <span className="inline-block px-2 py-0.5 text-xs font-semibold bg-gray-100 text-gray-600 rounded">{g.group_code}</span>
                          )}
                          <span className="text-gray-600 text-xs">{g.group_name}</span>
                        </div>
                      </td>
                      <td className="px-4 py-3 text-right text-gray-600">{g.staff_count}</td>
                      <td className="px-4 py-3 text-right text-gray-700">{fmtEur(g.min_gross_annual_eur)}</td>
                      <td className="px-4 py-3 text-right text-gray-700">{fmtEur(g.max_gross_annual_eur)}</td>
                      <td className="px-4 py-3 text-right text-gray-700">{fmtEur(g.avg_gross_annual_eur)}</td>
                      <td className="px-4 py-3 text-right font-semibold text-blue-800">{fmtEur(g.total_gross_annual_eur)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </Card>
        </div>
      )}

      {!canView && (
        <Card>
          <div className="p-12 text-center text-gray-500 dark:text-gray-400">
            {t('convenio.accessRestricted')}
          </div>
        </Card>
      )}
    </div>
  )
}
