/**
 * NexusAiWidgetsBar — Barra widgets contextuales per rol (ADR-015 sec 4)
 * ════════════════════════════════════════════════════════════════════
 *
 * Renderiza widgets de `ui.ai_widget_contexts` filtrados por role_key del
 * usuario actual. Cada widget se renderiza según widget_type:
 *   - progress_bar: barra de progreso (golpes restantes, etc.)
 *   - alert_list:   lista de alertas críticas
 *   - predictive:   métrica predictiva con threshold ambar/rojo
 *   - metric:       KPI numérico simple
 *
 * Se ancla en el panel IA lateral existente (NO sustituye AiPanel chat,
 * lo complementa arriba con los widgets per rol).
 *
 * MVP: carcasa renderiza título + tipo + valor placeholder. La conexión
 * real con `data_source` se hace en próxima fase (SSE / endpoints).
 */
import { useTranslation } from 'react-i18next'
import { useAuth } from '../../contexts/AuthContext'
import { useAiWidgets, type AiWidgetContext } from '../../hooks/useAiWidgets'
import { TrendingUp, AlertTriangle, BarChart3, Bell } from 'lucide-react'

function getRoleKey(user: { security_level?: number; role_code?: string } | null): string | null {
  if (!user) return null
  // Mapeo simplificado security_level → role_key inicial
  // En F3 (poblado real V405) se hará vía dome_iam.role_templates
  if (user.role_code) return user.role_code.toUpperCase()
  const level = user.security_level ?? 0
  if (level >= 7) return 'DIRECTOR'
  if (level >= 5) return 'ADMIN'
  if (level >= 4) return 'MANAGER'
  if (level >= 3) return 'SUPERVISOR'
  if (level >= 2) return 'TECHNICIAN'
  return 'OPERATOR'
}

function WidgetIcon({ type }: { type: AiWidgetContext['widget_type'] }) {
  switch (type) {
    case 'progress_bar': return <TrendingUp className="w-4 h-4 text-paver-gold" />
    case 'alert_list':   return <AlertTriangle className="w-4 h-4 text-amber-500" />
    case 'predictive':   return <Bell className="w-4 h-4 text-blue-500" />
    case 'metric':       return <BarChart3 className="w-4 h-4 text-green-500" />
  }
}

function WidgetCard({ widget }: { widget: AiWidgetContext }) {
  const { t } = useTranslation()
  // MVP: placeholder — F3 conecta data_source real
  return (
    <div
      key={widget.id}
      className="p-2 bg-gray-50 dark:bg-dark-elevated rounded border border-gray-200 dark:border-dark-border"
      data-widget-type={widget.widget_type}
      data-widget-source={widget.data_source}
    >
      <div className="flex items-center gap-1.5 mb-1">
        <WidgetIcon type={widget.widget_type} />
        <span className="text-xs font-medium text-gray-700 dark:text-dark-text">
          {t(widget.title_i18n_key, widget.title_i18n_key)}
        </span>
      </div>
      <div className="text-[10px] text-gray-500 dark:text-dark-muted">
        {widget.data_source}
        <span className="ml-2 text-gray-500 dark:text-gray-400">
          {t('nexus_widget.refresh_every', 'refresh')} {widget.refresh_seconds}s
        </span>
      </div>
    </div>
  )
}

export default function NexusAiWidgetsBar() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const roleKey = getRoleKey(user)
  const { data: widgets = [], isLoading } = useAiWidgets(roleKey)

  if (isLoading || widgets.length === 0) return null

  return (
    <section
      className="px-3 py-2 border-b border-gray-200 dark:border-dark-border bg-white dark:bg-dark-bg"
      aria-label={t('nexus_widget.section_label', 'Widgets Nexus AI')}
    >
      <h3 className="text-[10px] uppercase tracking-wider text-gray-400 dark:text-dark-muted mb-2">
        {t('nexus_widget.title', 'Vista contextual')} · {roleKey}
      </h3>
      <div className="flex flex-col gap-2">
        {widgets.map((w) => (
          <WidgetCard key={w.id} widget={w} />
        ))}
      </div>
    </section>
  )
}
