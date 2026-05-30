/**
 * AiContextButton - Boton contextual de IA para modulos
 * Permite hacer consultas rapidas de IA sobre datos del modulo actual.
 */
import { useState } from 'react'
import api from '../services/api'
import { Sparkles, Loader2, X, Bot } from 'lucide-react'
import { clsx } from 'clsx'

interface AiContextButtonProps {
  module: string
  entityId?: string
  action?: 'analyze' | 'predict' | 'recommend' | 'explain' | 'summary'
  label?: string
  className?: string
  size?: 'sm' | 'md'
}

export default function AiContextButton({
  module,
  entityId,
  action = 'analyze',
  label,
  className,
  size = 'sm',
}: AiContextButtonProps) {
  const [loading, setLoading] = useState(false)
  const [result, setResult] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)

  const actionLabels: Record<string, string> = {
    analyze: 'Analizar con IA',
    predict: 'Predicción IA',
    recommend: 'Recomendación IA',
    explain: 'Explicar con IA',
    summary: 'Resumen IA',
  }

  async function handleClick() {
    if (loading) return
    setLoading(true)
    setError(null)
    setResult(null)

    try {
      const res = await api.post('/ai/contextual-query', {
        module,
        action,
        entity_id: entityId || null,
      })
      setResult(res.data.content)
    } catch (err: unknown) {
      const axiosErr = err as { response?: { data?: { detail?: string } } }
      setError(axiosErr?.response?.data?.detail || 'IA no disponible. Verifica Ollama.')
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="relative inline-block">
      <button
        onClick={handleClick}
        disabled={loading}
        className={clsx(
          'inline-flex items-center gap-1.5 rounded-lg font-medium transition-all',
          'bg-gradient-to-r from-paver-blue/10 to-indigo-50 text-paver-blue',
          'hover:from-paver-blue/20 hover:to-indigo-100 hover:shadow-sm',
          'disabled:opacity-50 disabled:cursor-wait',
          'border border-paver-blue/20',
          size === 'sm' ? 'px-2.5 py-1.5 text-xs' : 'px-3.5 py-2 text-sm',
          className
        )}
      >
        {loading ? <Loader2 size={size === 'sm' ? 13 : 15} className="animate-spin" /> : <Sparkles size={size === 'sm' ? 13 : 15} />}
        {label || actionLabels[action]}
      </button>

      {/* Popup resultado */}
      {(result || error) && (
        <div className="absolute right-0 top-full mt-2 z-50 w-80 max-w-[90vw] bg-white rounded-xl shadow-xl border border-gray-200 overflow-hidden">
          <div className="flex items-center justify-between bg-paver-blue/5 px-3 py-2 border-b border-gray-100">
            <div className="flex items-center gap-1.5">
              <Bot size={14} className="text-paver-blue" />
              <span className="text-xs font-semibold text-paver-blue">IA PaverBD</span>
            </div>
            <button onClick={() => { setResult(null); setError(null) }} className="p-0.5 hover:bg-gray-200 rounded">
              <X size={12} className="text-gray-500 dark:text-gray-400" />
            </button>
          </div>
          <div className="px-3 py-3 max-h-64 overflow-y-auto">
            {error ? (
              <p className="text-xs text-red-500">{error}</p>
            ) : (
              <p className="text-xs text-gray-700 whitespace-pre-wrap leading-relaxed">{result}</p>
            )}
          </div>
        </div>
      )}
    </div>
  )
}
