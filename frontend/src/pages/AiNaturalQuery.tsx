/**
 * AiNaturalQuery — PaverBD (M37)
 * Consulta la BD en lenguaje natural via IA + sp_execute_safe_query.
 */
import { useState, useRef, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useMutation } from '@tanstack/react-query'
import { aiNaturalQuery } from '../services/api'
import { Brain, Send, Loader2, Database, Code, AlertTriangle } from 'lucide-react'

interface QueryResult {
  question: string
  sql: string
  result: Record<string, unknown>[]
  row_count: number
  execution_ms: number
  model: string
  schemas_used: string[]
  error?: string
}

export default function AiNaturalQuery() {
  const { t } = useTranslation()
  const [question, setQuestion] = useState('')
  const [history, setHistory] = useState<QueryResult[]>([])
  const [model, setModel] = useState('paverbd-experts:7b')
  const bottomRef = useRef<HTMLDivElement>(null)

  const mutation = useMutation({
    mutationFn: () => aiNaturalQuery.query(question, model),
    onSuccess: (data) => {
      setHistory(h => [...h, { ...data, question }])
      setQuestion('')
    },
    onError: (err: Error & { response?: { data?: { detail?: string } } }) => {
      setHistory(h => [...h, {
        question,
        sql: '',
        result: [],
        row_count: 0,
        execution_ms: 0,
        model,
        schemas_used: [],
        error: err.response?.data?.detail || err.message || 'Error desconocido',
      }])
    },
  })

  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [history])

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    if (!question.trim() || mutation.isPending) return
    mutation.mutate()
  }

  return (
    <div className="flex flex-col h-[calc(100vh-12rem)]">
      {/* Header */}
      <div className="flex items-center gap-3 mb-4">
        <Brain className="text-purple-600" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-900">{t('aiNaturalQuery.title')}</h1>
          <p className="text-sm text-gray-500">{t('aiNaturalQuery.subtitle')}</p>
        </div>
        <div className="ml-auto">
          <select value={model} onChange={e => setModel(e.target.value)}
            className="border rounded-lg px-3 py-2 text-sm bg-white">
            <option value="paverbd-experts:7b">paverbd-experts:7b</option>
            <option value="qwen2.5-coder:7b">qwen2.5-coder:7b</option>
            <option value="qwen2.5-coder:32b">qwen2.5-coder:32b</option>
          </select>
        </div>
      </div>

      {/* Info banner */}
      <div className="bg-purple-50 border border-purple-200 rounded-xl px-4 py-3 mb-4 flex items-start gap-3">
        <Database size={18} className="text-purple-500 mt-0.5 flex-shrink-0" />
        <div className="text-sm text-purple-800">
          <strong>Sandboxed.</strong> Solo SELECT permitido. Sin acceso a dome_iam, passwords ni datos sensibles.
          Timeout 10s. Cada consulta queda registrada en ai.query_audit_log.
        </div>
      </div>

      {/* Results area */}
      <div className="flex-1 overflow-y-auto space-y-4 mb-4">
        {history.length === 0 && (
          <div className="flex flex-col items-center justify-center h-full text-gray-400">
            <Brain size={48} className="mb-4 opacity-30" />
            <p className="text-lg">{t('aiNaturalQuery.firstQuestion')}</p>
            <div className="mt-4 grid grid-cols-1 md:grid-cols-2 gap-2 max-w-xl w-full">
              {[
                'Cuantos troqueles hay por empresa?',
                'Cual es el OEE medio por maquina esta semana?',
                'Que ordenes de trabajo estan pendientes?',
                'Cuantas piezas se han producido hoy?',
              ].map(q => (
                <button key={q} onClick={() => setQuestion(q)}
                  className="text-left px-4 py-3 bg-white border border-gray-200 rounded-xl text-sm text-gray-600 hover:border-purple-300 hover:bg-purple-50 transition-colors">
                  {q}
                </button>
              ))}
            </div>
          </div>
        )}

        {history.map((h, i) => (
          <div key={i} className="space-y-2">
            {/* Question */}
            <div className="flex justify-end">
              <div className="bg-paver-blue text-white rounded-2xl rounded-br-sm px-4 py-3 max-w-[70%] text-sm">
                {h.question}
              </div>
            </div>

            {/* Answer */}
            <div className="flex justify-start">
              <div className="bg-white border border-gray-200 rounded-2xl rounded-bl-sm px-5 py-4 max-w-[90%] space-y-3">
                {h.error ? (
                  <div className="flex items-start gap-2 text-red-600">
                    <AlertTriangle size={16} className="mt-0.5 flex-shrink-0" />
                    <span className="text-sm">{h.error}</span>
                  </div>
                ) : (
                  <>
                    {/* SQL */}
                    {h.sql && (
                      <details className="group">
                        <summary className="flex items-center gap-2 text-xs text-gray-500 cursor-pointer hover:text-gray-700">
                          <Code size={14} />
                          SQL generado ({h.execution_ms}ms)
                        </summary>
                        <pre className="mt-2 bg-gray-900 text-green-400 rounded-lg p-3 text-xs overflow-x-auto font-mono">
                          {h.sql}
                        </pre>
                      </details>
                    )}

                    {/* Metadata */}
                    <div className="flex items-center gap-3 text-xs text-gray-400">
                      <span>{h.row_count} filas</span>
                      <span>{h.model}</span>
                      {h.schemas_used?.length > 0 && (
                        <span>Schemas: {h.schemas_used.join(', ')}</span>
                      )}
                    </div>

                    {/* Result table */}
                    {h.result && h.result.length > 0 ? (
                      <div className="overflow-x-auto">
                        <table className="w-full text-xs border-collapse">
                          <thead>
                            <tr className="bg-gray-50">
                              {Object.keys(h.result[0]).map(col => (
                                <th key={col} className="px-3 py-2 text-left font-medium text-gray-600 border-b">{col}</th>
                              ))}
                            </tr>
                          </thead>
                          <tbody>
                            {h.result.slice(0, 50).map((row, ri) => (
                              <tr key={ri} className="hover:bg-gray-50 border-b border-gray-100">
                                {Object.values(row).map((v, ci) => (
                                  <td key={ci} className="px-3 py-1.5 font-mono text-gray-700 whitespace-nowrap">
                                    {v == null ? <span className="text-gray-300">NULL</span> : String(v)}
                                  </td>
                                ))}
                              </tr>
                            ))}
                          </tbody>
                        </table>
                        {h.result.length > 50 && (
                          <p className="text-xs text-gray-400 mt-2 px-3">Mostrando 50 de {h.result.length} filas</p>
                        )}
                      </div>
                    ) : (
                      <p className="text-sm text-gray-500">{t('aiNaturalQuery.noResults')}</p>
                    )}
                  </>
                )}
              </div>
            </div>
          </div>
        ))}
        <div ref={bottomRef} />
      </div>

      {/* Input */}
      <form onSubmit={handleSubmit} className="flex gap-2">
        <input
          value={question}
          onChange={e => setQuestion(e.target.value)}
          placeholder={t('aiNaturalQuery.dbPlaceholder')}
          className="flex-1 border border-gray-300 rounded-xl px-4 py-3 text-sm focus:outline-none focus:ring-2 focus:ring-purple-500 focus:border-transparent"
          disabled={mutation.isPending}
          autoFocus
        />
        <button type="submit" disabled={!question.trim() || mutation.isPending}
          className="px-5 py-3 bg-purple-600 text-white rounded-xl hover:bg-purple-700 disabled:opacity-50 disabled:cursor-not-allowed transition-colors flex items-center gap-2">
          {mutation.isPending ? <Loader2 size={18} className="animate-spin" /> : <Send size={18} />}
        </button>
      </form>
    </div>
  )
}
