import { clsx } from 'clsx'
import type { ReactNode } from 'react'

export interface Column<T = Record<string, unknown>> {
  key: string
  label: string
  width?: string
  className?: string
  render?: (row: T) => ReactNode
}

interface Props<T = Record<string, unknown>> {
  columns: Column<T>[]
  data: T[]
  striped?: boolean
  hoverable?: boolean
  compact?: boolean
  loading?: boolean
  emptyMessage?: string
  onRowClick?: (row: T) => void
}

export default function Table<T = Record<string, unknown>>({
  columns,
  data,
  striped = true,
  hoverable = true,
  compact = false,
  loading = false,
  emptyMessage = 'No data',
  onRowClick,
}: Props<T>) {
  if (loading) {
    return (
      <div className="overflow-x-auto rounded-lg border border-corp-pale dark:border-dark-border">
        <div className="flex items-center justify-center py-12 text-gray-500 dark:text-gray-400 text-sm">
          Cargando...
        </div>
      </div>
    )
  }

  return (
    <div className="overflow-x-auto rounded-lg border border-corp-pale dark:border-dark-border">
      <table className="w-full">
        <thead>
          <tr className="border-b border-corp-pale dark:border-dark-border bg-corp-white dark:bg-dark-elevated">
            {columns.map((col) => (
              <th
                key={col.key}
                style={{ width: col.width }}
                className="px-6 py-3 text-left text-sm font-semibold text-corp-dark dark:text-dark-text uppercase tracking-wide"
              >
                {col.label}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {data.length === 0 ? (
            <tr>
              <td colSpan={columns.length} className="text-center py-12 text-gray-500 dark:text-gray-400 text-sm">
                {emptyMessage}
              </td>
            </tr>
          ) : (
            data.map((row, rowIdx) => (
              <tr
                key={rowIdx}
                onClick={onRowClick ? () => onRowClick(row) : undefined}
                className={clsx(
                  'border-b border-corp-pale dark:border-dark-border',
                  'bg-white dark:bg-dark-surface',
                  striped && rowIdx % 2 === 0 && 'bg-corp-white dark:bg-dark-elevated/50',
                  hoverable && 'hover:bg-corp-pale dark:hover:bg-dark-elevated transition-colors',
                  onRowClick && 'cursor-pointer',
                )}
              >
                {columns.map((col) => (
                  <td
                    key={`${rowIdx}-${col.key}`}
                    className={clsx(
                      'px-6 text-sm text-corp-dark dark:text-dark-text',
                      compact ? 'py-2' : 'py-3',
                      col.className,
                    )}
                  >
                    {col.render
                      ? col.render(row)
                      : String((row as Record<string, unknown>)[col.key] ?? '')}
                  </td>
                ))}
              </tr>
            ))
          )}
        </tbody>
      </table>
    </div>
  )
}
