/**
 * useAiWidgets — Hook para Widget Nexus AI contextual per rol
 * ════════════════════════════════════════════════════════════
 *
 * ADR-015 Frontend Adaptive Architecture (sección 4 doc Director).
 * Consulta `/api/v1/ui/ai-widgets?role=<role_key>` y devuelve el
 * catálogo de widgets a renderizar en el panel Nexus AI esquina
 * superior derecha.
 *
 * Tipos widget:
 *   - progress_bar: barra invertida golpes restantes (operario prensa)
 *   - alert_list:   alertas BOM incompat (ingeniero)
 *   - predictive:   deriva ETA marítima/aduana (comercial)
 *   - metric:       KPI numérico real-time
 */
import { useQuery } from '@tanstack/react-query'
import api from '../services/api'

export type AiWidgetType = 'progress_bar' | 'alert_list' | 'predictive' | 'metric'

export interface AiWidgetContext {
  id: string
  role_key: string
  widget_type: AiWidgetType
  data_source: string
  refresh_seconds: number
  color_threshold_amber: string | null
  color_threshold_red: string | null
  title_i18n_key: string
  sort_order: number
}

/**
 * Hook: devuelve widgets ordenados por sort_order para el rol indicado.
 *
 * @param roleKey  Ej 'OPERATOR_PRESS', 'ENGINEER_DESIGN', 'COMMERCIAL'.
 *                 Si null/undefined, no fetch.
 */
export function useAiWidgets(roleKey: string | null | undefined) {
  return useQuery<AiWidgetContext[]>({
    queryKey: ['ui', 'ai-widgets', roleKey ?? ''],
    enabled: Boolean(roleKey),
    queryFn: async () => {
      const { data } = await api.get<{ items: AiWidgetContext[] } | AiWidgetContext[]>(
        '/ui/ai-widgets',
        { params: { role_key: roleKey } }
      )
      return Array.isArray(data) ? data : data.items
    },
    staleTime: 1000 * 60,
  })
}
