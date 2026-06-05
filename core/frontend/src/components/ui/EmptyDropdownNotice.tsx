/**
 * EmptyDropdownNotice — Audit #44 fallback dropdowns vacíos
 *
 * Director 2026-05-30 + audit dropdowns frontend: cuando un dropdown
 * driven-by-API tiene 0 items, mostrar mensaje claro + redirect a master data
 * en lugar de option vacía silenciosa (operario bloqueado).
 *
 * Uso:
 *   {items.length === 0 ? (
 *     <EmptyDropdownNotice
 *       entity="troqueles"
 *       masterPath="/dies/new"
 *       hint="Crea el primer troquel desde aquí"
 *     />
 *   ) : (
 *     <select>...</select>
 *   )}
 */
import { AlertCircle, ArrowRight } from 'lucide-react'
import { Link } from 'react-router-dom'

interface EmptyDropdownNoticeProps {
  /** Nombre del entity vacío (plural, e.g. "troqueles", "materiales") */
  entity: string
  /** Ruta master data o crear nuevo (e.g. "/dies/new", "/master-data") */
  masterPath: string
  /** Mensaje hint contextual (opcional) */
  hint?: string
  /** Compact mode (inline en form, sin padding grande) */
  compact?: boolean
}

export function EmptyDropdownNotice({
  entity, masterPath, hint, compact = true,
}: EmptyDropdownNoticeProps) {
  const padding = compact ? 'px-3 py-2' : 'px-4 py-3'
  return (
    <div className={`flex items-start gap-2 ${padding} bg-amber-50 dark:bg-amber-900/20 border border-amber-200 dark:border-amber-700 rounded-md`}>
      <AlertCircle size={16} className="text-amber-600 dark:text-amber-300 flex-shrink-0 mt-0.5" />
      <div className="flex-1 min-w-0">
        <div className="text-sm font-medium text-amber-800 dark:text-amber-200">
          No hay {entity} disponibles
        </div>
        {hint && (
          <div className="text-xs text-amber-700 dark:text-amber-300 mt-0.5">
            {hint}
          </div>
        )}
        <Link
          to={masterPath}
          className="inline-flex items-center gap-1 mt-1.5 text-xs font-medium text-paver-blue hover:underline"
        >
          Ir a {masterPath.includes('/master') ? 'master data' : 'crear'}
          <ArrowRight size={12} />
        </Link>
      </div>
    </div>
  )
}
