/**
 * EngineeringWorkflowDashboard - PaverBD Migration 106
 * Engineering workflow KPIs: feasibility studies, drawings, budgets, BOM→WO.
 */
import { useState, useEffect, useCallback } from 'react'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import {
  FileSearch, Image, Calculator, Wrench,
  CheckCircle, Clock, AlertTriangle, RefreshCw,
  ArrowRight, Package,
} from 'lucide-react'
import { engineeringWorkflowApi } from '../services/api'

interface DashboardData {
  feasibility: Record<string, number>
  drawings: Record<string, number>
  budgets: Record<string, number>
  work_orders: Record<string, number>
}

export default function EngineeringWorkflowDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [data, setData] = useState<DashboardData | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    setLoading(true)
    try {
      const res = await engineeringWorkflowApi.workflowDashboard()
      setData(res)
      setError('')
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Error loading dashboard')
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  const KpiCard = ({ icon: Icon, title, value, subtitle, color, onClick }: {
    icon: typeof FileSearch; title: string; value: number | string; subtitle: string; color: string; onClick?: () => void
  }) => (
    <div
      onClick={onClick}
      className={`bg-white rounded-xl shadow-sm border p-5 hover:shadow-md transition-shadow ${onClick ? 'cursor-pointer' : ''}`}
    >
      <div className="flex items-start justify-between mb-3">
        <div className={`w-10 h-10 rounded-lg flex items-center justify-center ${color}`}>
          <Icon className="w-5 h-5 text-white" />
        </div>
        {onClick && <ArrowRight className="w-4 h-4 text-gray-300" />}
      </div>
      <p className="text-2xl font-bold text-gray-900">{value}</p>
      <p className="text-sm font-medium text-gray-700 mt-1">{title}</p>
      <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{subtitle}</p>
    </div>
  )

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <RefreshCw className="w-6 h-6 animate-spin text-paver-blue" />
      </div>
    )
  }

  const fs = data?.feasibility || {}
  const dw = data?.drawings || {}
  const bg = data?.budgets || {}
  const wo = data?.work_orders || {}

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">
            {t('engineeringWorkflow.title')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">
            {t('engineeringWorkflow.subtitle')}
          </p>
        </div>
        <button
          onClick={load}
          className="px-3 py-2 text-sm bg-white border rounded-lg hover:bg-gray-50 flex items-center gap-2"
        >
          <RefreshCw className="w-4 h-4" /> {t('common.refresh')}
        </button>
      </div>

      {error && (
        <div className="bg-red-50 border border-red-200 rounded-lg p-3 text-sm text-red-700">{error}</div>
      )}

      {/* KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <KpiCard
          icon={FileSearch}
          title={t('engineeringWorkflow.feasibilityStudies')}
          value={fs.in_progress ?? 0}
          subtitle={`${fs.approved ?? 0} ${t('engineeringWorkflow.approved')} / ${fs.total ?? 0} total`}
          color="bg-blue-500"
          onClick={() => navigate('/engineering/feasibility')}
        />
        <KpiCard
          icon={Image}
          title={t('engineeringWorkflow.drawings')}
          value={dw.draft ?? 0}
          subtitle={`${dw.in_review ?? 0} ${t('engineeringWorkflow.inReview')} / ${dw.approved ?? 0} ${t('engineeringWorkflow.approved')}`}
          color="bg-purple-500"
          onClick={() => navigate('/engineering/drawings')}
        />
        <KpiCard
          icon={Calculator}
          title={t('engineeringWorkflow.budgets')}
          value={bg.draft ?? 0}
          subtitle={`${bg.approved ?? 0} ${t('engineeringWorkflow.approved')} | avg ${(bg.avg_budget_eur ?? 0).toLocaleString('es-ES', { maximumFractionDigits: 0 })} EUR`}
          color="bg-emerald-500"
          onClick={() => navigate('/engineering/budgets')}
        />
        <KpiCard
          icon={Wrench}
          title={t('engineeringWorkflow.fabWos')}
          value={wo.pending ?? 0}
          subtitle={`${wo.in_progress ?? 0} ${t('engineeringWorkflow.inProgress')} / ${wo.total_fab_wos ?? 0} total`}
          color="bg-orange-500"
        />
      </div>

      {/* Quick Actions */}
      <div className="bg-white rounded-xl shadow-sm border p-5">
        <h2 className="text-lg font-semibold text-gray-900 mb-4">
          {t('engineeringWorkflow.quickActions')}
        </h2>
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
          <button
            onClick={() => navigate('/engineering/feasibility')}
            className="flex items-center gap-3 px-4 py-3 rounded-lg border hover:bg-blue-50 hover:border-blue-300 transition-colors text-left"
          >
            <FileSearch className="w-5 h-5 text-blue-500 flex-shrink-0" />
            <div>
              <p className="text-sm font-medium text-gray-800">{t('engineeringWorkflow.newFeasibility')}</p>
              <p className="text-xs text-gray-500 dark:text-gray-400">{t('engineeringWorkflow.newFeasibilityDesc')}</p>
            </div>
          </button>
          <button
            onClick={() => navigate('/engineering/drawings')}
            className="flex items-center gap-3 px-4 py-3 rounded-lg border hover:bg-purple-50 hover:border-purple-300 transition-colors text-left"
          >
            <Image className="w-5 h-5 text-purple-500 flex-shrink-0" />
            <div>
              <p className="text-sm font-medium text-gray-800">{t('engineeringWorkflow.manageDrawings')}</p>
              <p className="text-xs text-gray-500 dark:text-gray-400">{t('engineeringWorkflow.manageDrawingsDesc')}</p>
            </div>
          </button>
          <button
            onClick={() => navigate('/engineering/budgets')}
            className="flex items-center gap-3 px-4 py-3 rounded-lg border hover:bg-emerald-50 hover:border-emerald-300 transition-colors text-left"
          >
            <Calculator className="w-5 h-5 text-emerald-500 flex-shrink-0" />
            <div>
              <p className="text-sm font-medium text-gray-800">{t('engineeringWorkflow.autoBudget')}</p>
              <p className="text-xs text-gray-500 dark:text-gray-400">{t('engineeringWorkflow.autoBudgetDesc')}</p>
            </div>
          </button>
          <button
            onClick={() => navigate('/engineering/budgets')}
            className="flex items-center gap-3 px-4 py-3 rounded-lg border hover:bg-orange-50 hover:border-orange-300 transition-colors text-left"
          >
            <Package className="w-5 h-5 text-orange-500 flex-shrink-0" />
            <div>
              <p className="text-sm font-medium text-gray-800">{t('engineeringWorkflow.bomToWo')}</p>
              <p className="text-xs text-gray-500 dark:text-gray-400">{t('engineeringWorkflow.bomToWoDesc')}</p>
            </div>
          </button>
        </div>
      </div>

      {/* Feasibility result breakdown */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <div className="bg-white rounded-xl shadow-sm border p-5">
          <h3 className="text-base font-semibold text-gray-900 mb-3">
            {t('engineeringWorkflow.feasibilityResults')}
          </h3>
          <div className="space-y-2">
            <div className="flex items-center justify-between py-2 px-3 rounded-lg bg-green-50">
              <span className="flex items-center gap-2 text-sm">
                <CheckCircle className="w-4 h-4 text-green-500" />
                {t('engineeringWorkflow.feasible')}
              </span>
              <span className="text-sm font-bold text-green-700">{fs.feasible ?? 0}</span>
            </div>
            <div className="flex items-center justify-between py-2 px-3 rounded-lg bg-red-50">
              <span className="flex items-center gap-2 text-sm">
                <AlertTriangle className="w-4 h-4 text-red-500" />
                {t('engineeringWorkflow.notFeasible')}
              </span>
              <span className="text-sm font-bold text-red-700">{fs.not_feasible ?? 0}</span>
            </div>
            <div className="flex items-center justify-between py-2 px-3 rounded-lg bg-yellow-50">
              <span className="flex items-center gap-2 text-sm">
                <Clock className="w-4 h-4 text-yellow-500" />
                {t('engineeringWorkflow.pending')}
              </span>
              <span className="text-sm font-bold text-yellow-700">{fs.in_progress ?? 0}</span>
            </div>
          </div>
        </div>

        <div className="bg-white rounded-xl shadow-sm border p-5">
          <h3 className="text-base font-semibold text-gray-900 mb-3">
            {t('engineeringWorkflow.drawingStatus')}
          </h3>
          <div className="space-y-2">
            <div className="flex items-center justify-between py-2 px-3 rounded-lg bg-gray-50">
              <span className="text-sm text-gray-600">{t('engineeringWorkflow.draft')}</span>
              <span className="text-sm font-bold text-gray-800">{dw.draft ?? 0}</span>
            </div>
            <div className="flex items-center justify-between py-2 px-3 rounded-lg bg-blue-50">
              <span className="text-sm text-blue-600">{t('engineeringWorkflow.inReview')}</span>
              <span className="text-sm font-bold text-blue-800">{dw.in_review ?? 0}</span>
            </div>
            <div className="flex items-center justify-between py-2 px-3 rounded-lg bg-green-50">
              <span className="text-sm text-green-600">{t('engineeringWorkflow.approved')}</span>
              <span className="text-sm font-bold text-green-800">{dw.approved ?? 0}</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}
