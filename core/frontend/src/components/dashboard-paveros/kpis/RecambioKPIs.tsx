/**
 * RecambioKPIs.tsx
 * Delega al contenido existente de SparePartsDashboard para la categoría RECAMBIO.
 * ADR-004 Decisión 2: RECAMBIO es la categoría principal, ya tiene dashboard completo.
 * ADR-004 Principio herencia: 70% PaverBD heredado sin cambios.
 *
 * Este componente es un wrapper vacío — cuando activeCategory = 'recambio' o 'all',
 * CategoryTabsRoot renderiza directamente {children} (el dashboard actual).
 * RecambioKPIs se mantiene como placeholder para futura extensión.
 */

import { useTranslation } from 'react-i18next'
import { Package } from 'lucide-react'
import { useCategoryKPIs } from '../../../hooks/paveros/useCategoryKPIs'

/**
 * Muestra un resumen compacto de KPIs de recambios como complemento al dashboard.
 * Actualmente no se usa en el flujo principal (dashboard existente es suficiente),
 * pero está disponible para paneles secundarios o vistas de resumen grupo.
 */
export default function RecambioKPIs() {
  const { t } = useTranslation()
  const { data: kpis, isLoading } = useCategoryKPIs('recambio')

  if (isLoading) {
    return (
      <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300 py-4">
        <Package size={16} className="animate-pulse" />
        <span className="text-sm">{t('paveros.dashboard.cargandoKpis', 'Cargando KPIs...')}</span>
      </div>
    )
  }

  if (!kpis) return null

  return (
    <div className="bg-gray-900/30 border border-gray-800 rounded-xl p-3">
      <div className="flex items-center gap-2 mb-2">
        <Package size={14} className="text-blue-400" />
        <span className="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wide">
          {t('paveros.dashboard.categoriaRecambio', 'Recambios — resumen')}
        </span>
      </div>
      <p className="text-xs text-gray-600 dark:text-gray-300">
        {t('paveros.dashboard.recambiosDelegado',
          'Vista completa disponible en el panel principal.')}
      </p>
    </div>
  )
}
