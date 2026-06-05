/**
 * KanbanColumn - PaverBD
 * Single column with header, load bar, and droppable area for Kanban cards.
 */
import { useState, useCallback } from 'react'
import { clsx } from 'clsx'
import KanbanCard from './KanbanCard'
import type { KanbanCardData } from './KanbanCard'

export interface KanbanColumnData {
  id: string
  name: string
  code?: string
  total_load_minutes: number
  capacity_minutes: number
  cards: KanbanCardData[]
}

interface Props {
  column: KanbanColumnData
  onDragStart: (e: React.DragEvent, card: KanbanCardData) => void
  onDrop: (columnId: string, sequence: number) => void
}

function LoadBar({ load, capacity }: { load: number; capacity: number }) {
  const pct = capacity > 0 ? Math.min((load / capacity) * 100, 100) : 0
  const color = pct < 70 ? 'bg-green-500' : pct < 90 ? 'bg-yellow-500' : 'bg-red-500'

  return (
    <div className="w-full h-2 bg-white/10 rounded-full overflow-hidden" title={`${Math.round(pct)}% carga (${load}/${capacity} min)`}>
      <div
        className={clsx('h-full rounded-full transition-all duration-300', color)}
        style={{ width: `${pct}%` }}
      />
    </div>
  )
}

export default function KanbanColumn({ column, onDragStart, onDrop }: Props) {
  const [dragOver, setDragOver] = useState(false)

  const handleDragOver = useCallback((e: React.DragEvent) => {
    e.preventDefault()
    e.dataTransfer.dropEffect = 'move'
    setDragOver(true)
  }, [])

  const handleDragLeave = useCallback(() => {
    setDragOver(false)
  }, [])

  const handleDrop = useCallback((e: React.DragEvent) => {
    e.preventDefault()
    setDragOver(false)
    // Default: drop at end of column
    const nextSeq = column.cards.length > 0
      ? Math.max(...column.cards.map(c => c.sequence)) + 1
      : 1
    onDrop(column.id, nextSeq)
  }, [column, onDrop])

  const loadPct = column.capacity_minutes > 0
    ? Math.round((column.total_load_minutes / column.capacity_minutes) * 100)
    : 0

  return (
    <div className="flex-shrink-0 w-72 flex flex-col bg-white/[0.02] border border-white/10 rounded-xl overflow-hidden">
      {/* Header */}
      <div className="px-3 py-3 border-b border-white/10 space-y-2">
        <div className="flex items-center justify-between">
          <div className="min-w-0">
            <h3 className="text-sm font-semibold text-white truncate">{column.name}</h3>
            {column.code && (
              <p className="text-[10px] font-mono text-gray-600 dark:text-gray-300">{column.code}</p>
            )}
          </div>
          <div className="flex items-center gap-1.5 flex-shrink-0">
            <span className="text-[10px] text-gray-500 dark:text-gray-400">{loadPct}%</span>
            <span className="text-xs font-medium text-gray-500 dark:text-gray-400 bg-white/5 px-1.5 py-0.5 rounded">
              {column.cards.length}
            </span>
          </div>
        </div>
        <LoadBar load={column.total_load_minutes} capacity={column.capacity_minutes} />
      </div>

      {/* Card area */}
      <div
        onDragOver={handleDragOver}
        onDragLeave={handleDragLeave}
        onDrop={handleDrop}
        className={clsx(
          'flex-1 p-2 space-y-2 overflow-y-auto min-h-[200px] transition-colors',
          dragOver && 'bg-paver-gold/5 ring-1 ring-inset ring-paver-gold/20'
        )}
      >
        {column.cards.length === 0 ? (
          <div className="flex items-center justify-center h-full text-xs text-gray-600">
            Sin Operaciónes
          </div>
        ) : (
          column.cards.map(card => (
            <KanbanCard key={card.id} card={card} onDragStart={onDragStart} />
          ))
        )}
      </div>
    </div>
  )
}
