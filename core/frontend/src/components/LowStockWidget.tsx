import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { AlertTriangle, Link as LinkIcon } from 'lucide-react'
import { useNavigate } from 'react-router-dom'
import api from '../services/api'

interface LowStockPart {
  id: string
  smart_code_canonical?: string
  position_code?: string
  current_quantity: number
  min_stock_level: number
  reorder_quantity: number
  unit_cost_eur?: number
  component_id?: string
}

export function LowStockWidget() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [parts, setParts] = useState<LowStockPart[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    // Fetch spare parts with low stock (< reorder_threshold)
    api.get('/spare-parts', {
      params: {
        status: 'low_stock',
        limit: 5,
        sort: '-shortage_level'
      }
    })
      .then(r => {
        const items = r.data?.items || r.data?.spare_parts || []
        setParts(Array.isArray(items) ? items.slice(0, 5) : [])
      })
      .catch(() => setParts([]))
      .finally(() => setLoading(false))
  }, [])

  const getCriticalityLevel = (current: number, min: number) => {
    if (current <= 0) return 'critical'
    if (current < min / 2) return 'critical'
    return 'warning'
  }

  const getCriticalityBadge = (level: string) => {
    return level === 'critical'
      ? 'bg-red-100 text-red-700'
      : 'bg-yellow-100 text-yellow-700'
  }

  return (
    <div className="bg-white rounded-xl shadow-sm border border-gray-200 overflow-hidden">
      <div className="flex items-center justify-between px-5 py-3 bg-gradient-to-r from-orange-50 to-red-50 border-b border-orange-200">
        <div className="flex items-center gap-2">
          <AlertTriangle size={20} className="text-orange-600" />
          <h3 className="font-semibold text-gray-800">
            {t('dashboard.lowStockWidget.title', 'Recambios bajo mínimo')}
          </h3>
        </div>
        {parts.length > 0 && (
          <button
            onClick={() => navigate('/spare-parts?filter=low_stock')}
            className="text-xs text-orange-600 hover:text-orange-700 font-medium underline"
          >
            {t('dashboard.lowStockWidget.viewAll', 'Ver todos')}
          </button>
        )}
      </div>

      <div className="divide-y divide-gray-100">
        {loading ? (
          <div className="p-4 text-center text-sm text-gray-500">
            {t('common.loading', 'Cargando...')}
          </div>
        ) : parts.length === 0 ? (
          <div className="p-4 text-center text-sm text-green-600 bg-green-50">
            <CheckCircle2 size={16} className="inline mr-2" />
            {t('dashboard.lowStockWidget.empty', 'Todos los recambios en stock')}
          </div>
        ) : (
          parts.map((part, idx) => {
            const level = getCriticalityLevel(part.current_quantity, part.min_stock_level)
            const shortage = part.min_stock_level - part.current_quantity

            return (
              <div
                key={idx}
                className={`p-3 border-l-4 ${
                  level === 'critical' ? 'border-l-red-600 bg-red-50' : 'border-l-yellow-500 bg-yellow-50'
                } transition-colors hover:opacity-80`}
              >
                <div className="flex items-start justify-between gap-2 mb-1">
                  <div className="flex-1 min-w-0">
                    <p className="text-sm font-mono font-semibold text-gray-800 truncate">
                      {part.smart_code_canonical || part.position_code || `Part-${part.id.slice(0, 8)}`}
                    </p>
                  </div>
                  <span className={`px-2 py-0.5 rounded text-xs font-semibold whitespace-nowrap ${getCriticalityBadge(level)}`}>
                    {level === 'critical'
                      ? t('dashboard.lowStockWidget.critical', 'Crítico')
                      : t('dashboard.lowStockWidget.warning', 'Advertencia')}
                  </span>
                </div>

                <div className="flex items-center justify-between text-xs text-gray-700 mb-2">
                  <div className="flex items-center gap-3">
                    <span>
                      <span className="font-semibold text-red-700">{part.current_quantity}</span>
                      <span className="text-gray-600"> / {part.min_stock_level} min</span>
                    </span>
                    {part.unit_cost_eur && (
                      <span className="text-gray-600">
                        {(part.unit_cost_eur * shortage).toFixed(2)}€ falta
                      </span>
                    )}
                  </div>
                  <span className="text-gray-600">
                    Lote: {part.reorder_quantity}
                  </span>
                </div>

                {/* Progress bar */}
                <div className="w-full bg-gray-200 rounded-full h-2 mb-2 overflow-hidden">
                  <div
                    className={`h-full transition-all ${
                      level === 'critical' ? 'bg-red-600' : 'bg-yellow-500'
                    }`}
                    style={{ width: `${Math.min((part.current_quantity / part.min_stock_level) * 100, 100)}%` }}
                  />
                </div>

                {/* Link to detail */}
                {part.component_id && (
                  <button
                    onClick={() => navigate(`/components/${part.component_id}`)}
                    className="flex items-center gap-1 text-xs text-blue-600 hover:text-blue-700 font-medium transition-colors"
                  >
                    <LinkIcon size={12} />
                    {t('common.viewDetails', 'Ver detalles')}
                  </button>
                )}
              </div>
            )
          })
        )}
      </div>
    </div>
  )
}

// Fallback icon if needed
function CheckCircle2({ size, className }: { size: number; className?: string }) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={2}
      className={className}
    >
      <path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm-2 15l-5-5 1.41-1.41L10 14.17l7.59-7.59L19 8l-9 9z" />
    </svg>
  )
}
