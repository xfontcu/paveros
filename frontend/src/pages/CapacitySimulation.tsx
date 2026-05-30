/**
 * CapacitySimulation.tsx - PaverBD
 * Simulación avanzada de planificación de capacidad con IA 32B/7B.
 * Envía datos reales de OEE, máquinas y troqueles a Ollama para proyección.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import {
  TrendingUp, Factory, Wrench, Target, Cpu, Loader2,
  AlertTriangle, BarChart3, Send,
} from 'lucide-react'
import { useCapacitySimulation } from '../hooks/useApi'

interface SimResult {
  simulation: string
  model: string
  parameters: {
    period_months: number
    target_oee: number
    new_dies: number
    new_machines: number
  }
  data_used: {
    oee: Array<Record<string, unknown>>
    machines: { total: number; active: number }
    dies: { total: number; active: number }
  }
  error?: string
}

export default function CapacitySimulation() {
  const { t } = useTranslation()
  const mutation = useCapacitySimulation()

  const [periodMonths, setPeriodMonths] = useState(12)
  const [targetOee, setTargetOee] = useState(80)
  const [newDies, setNewDies] = useState(0)
  const [newMachines, setNewMachines] = useState(0)
  const [question, setQuestion] = useState('')

  const result = mutation.data as SimResult | undefined
  const isLoading = mutation.isPending

  const handleSimulate = () => {
    mutation.mutate({
      period_months: periodMonths,
      target_oee: targetOee,
      new_dies: newDies,
      new_machines: newMachines,
      question: question || undefined,
    })
  }

  return (
    <div className="max-w-6xl mx-auto space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <div className="w-10 h-10 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-xl flex items-center justify-center">
          <TrendingUp className="w-5 h-5 text-white" />
        </div>
        <div>
          <h1 className="text-2xl font-bold text-gray-800">
            {t('capacitySimulation.title', 'Simulación de Capacidad')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">
            {t('capacitySimulation.subtitle', 'Proyección con IA avanzada (32B) sobre datos reales de producción')}
          </p>
        </div>
      </div>

      {/* Form */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-200 p-6">
        <h2 className="text-lg font-semibold text-gray-700 mb-4 flex items-center gap-2">
          <Target className="w-5 h-5 text-indigo-500" />
          {t('capacitySimulation.parameters', 'Parámetros de simulación')}
        </h2>

        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
          {/* Period */}
          <div>
            <label className="block text-sm font-medium text-gray-600 mb-1">
              {t('capacitySimulation.period', 'Período (meses)')}
            </label>
            <input
              type="number"
              min={1}
              max={60}
              value={periodMonths}
              onChange={e => setPeriodMonths(Number(e.target.value))}
              className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 text-sm"
            />
          </div>

          {/* Target OEE */}
          <div>
            <label className="block text-sm font-medium text-gray-600 mb-1">
              {t('capacitySimulation.targetOee', 'OEE objetivo (%)')}
            </label>
            <input
              type="number"
              min={50}
              max={99}
              value={targetOee}
              onChange={e => setTargetOee(Number(e.target.value))}
              className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 text-sm"
            />
          </div>

          {/* New Dies */}
          <div>
            <label className="block text-sm font-medium text-gray-600 mb-1 flex items-center gap-1">
              <Wrench className="w-3.5 h-3.5" />
              {t('capacitySimulation.newDies', 'Nuevos troqueles')}
            </label>
            <input
              type="number"
              min={0}
              max={100}
              value={newDies}
              onChange={e => setNewDies(Number(e.target.value))}
              className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 text-sm"
            />
          </div>

          {/* New Machines */}
          <div>
            <label className="block text-sm font-medium text-gray-600 mb-1 flex items-center gap-1">
              <Factory className="w-3.5 h-3.5" />
              {t('capacitySimulation.newMachines', 'Nuevas máquinas')}
            </label>
            <input
              type="number"
              min={0}
              max={50}
              value={newMachines}
              onChange={e => setNewMachines(Number(e.target.value))}
              className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 text-sm"
            />
          </div>
        </div>

        {/* Optional question */}
        <div className="mb-4">
          <label className="block text-sm font-medium text-gray-600 mb-1">
            {t('capacitySimulation.question', 'Pregunta adicional (opcional)')}
          </label>
          <input
            type="text"
            value={question}
            onChange={e => setQuestion(e.target.value)}
            placeholder={t('capacitySimulation.questionPlaceholder', 'Ej: Qué pasa si añadimos un turno de noche?')}
            className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 text-sm"
          />
        </div>

        <button
          onClick={handleSimulate}
          disabled={isLoading}
          className="flex items-center gap-2 px-5 py-2.5 bg-gradient-to-r from-indigo-600 to-purple-600 text-white rounded-lg hover:from-indigo-700 hover:to-purple-700 disabled:opacity-50 transition-all text-sm font-medium shadow-sm"
        >
          {isLoading ? (
            <>
              <Loader2 className="w-4 h-4 animate-spin" />
              {t('capacitySimulation.simulating', 'Simulando...')}
            </>
          ) : (
            <>
              <Send className="w-4 h-4" />
              {t('capacitySimulation.simulate', 'Simular')}
            </>
          )}
        </button>
      </div>

      {/* Error */}
      {result?.error && (
        <div className="bg-red-50 border border-red-200 text-red-700 px-4 py-3 rounded-xl flex items-center gap-2">
          <AlertTriangle className="w-5 h-5 flex-shrink-0" />
          <span className="text-sm">{result.error}</span>
        </div>
      )}

      {/* Results */}
      {result && !result.error && (
        <>
          {/* KPI Cards */}
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
            <div className="bg-white rounded-xl shadow-sm border border-gray-200 p-4">
              <div className="flex items-center gap-2 mb-1">
                <Cpu className="w-4 h-4 text-indigo-500" />
                <span className="text-xs font-medium text-gray-600 dark:text-gray-300 uppercase">Modelo IA</span>
              </div>
              <p className="text-sm font-semibold text-gray-800">{result.model}</p>
            </div>

            <div className="bg-white rounded-xl shadow-sm border border-gray-200 p-4">
              <div className="flex items-center gap-2 mb-1">
                <Factory className="w-4 h-4 text-blue-500" />
                <span className="text-xs font-medium text-gray-600 dark:text-gray-300 uppercase">
                  {t('capacitySimulation.machines', 'Máquinas')}
                </span>
              </div>
              <p className="text-sm font-semibold text-gray-800">
                {result.data_used.machines.active} / {result.data_used.machines.total}
                <span className="text-xs text-gray-500 dark:text-gray-400 ml-1">activas</span>
              </p>
            </div>

            <div className="bg-white rounded-xl shadow-sm border border-gray-200 p-4">
              <div className="flex items-center gap-2 mb-1">
                <Wrench className="w-4 h-4 text-amber-500" />
                <span className="text-xs font-medium text-gray-600 dark:text-gray-300 uppercase">
                  {t('capacitySimulation.dies', 'Troqueles')}
                </span>
              </div>
              <p className="text-sm font-semibold text-gray-800">
                {result.data_used.dies.active} / {result.data_used.dies.total}
                <span className="text-xs text-gray-500 dark:text-gray-400 ml-1">activos</span>
              </p>
            </div>

            <div className="bg-white rounded-xl shadow-sm border border-gray-200 p-4">
              <div className="flex items-center gap-2 mb-1">
                <BarChart3 className="w-4 h-4 text-green-500" />
                <span className="text-xs font-medium text-gray-600 dark:text-gray-300 uppercase">OEE Datos</span>
              </div>
              <p className="text-sm font-semibold text-gray-800">
                {(result.data_used.oee?.length ?? 0)} meses
              </p>
            </div>
          </div>

          {/* Simulation Output */}
          <div className="bg-white rounded-xl shadow-sm border border-gray-200 p-6">
            <h2 className="text-lg font-semibold text-gray-700 mb-4 flex items-center gap-2">
              <TrendingUp className="w-5 h-5 text-indigo-500" />
              {t('capacitySimulation.results', 'Resultados de la simulación')}
            </h2>
            <div className="prose prose-sm max-w-none">
              <pre className="whitespace-pre-wrap text-sm text-gray-700 bg-gray-50 rounded-lg p-4 border border-gray-100 leading-relaxed font-sans">
                {result.simulation}
              </pre>
            </div>
          </div>
        </>
      )}
    </div>
  )
}
