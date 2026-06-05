/**
 * KanbanCard - PaverBD
 * Draggable card representing a single operation in the Kanban board.
 */
import { clsx } from 'clsx'
import { Clock, Wrench, GripVertical } from 'lucide-react'
import { Badge } from '../ui'

export interface KanbanCardData {
  id: string
  wo_number: string
  die_number?: string
  component_position?: string
  phase_name: string
  estimated_minutes: number
  priority: number
  sequence: number
  status?: string
}

interface Props {
  card: KanbanCardData
  onDragStart: (e: React.DragEvent, card: KanbanCardData) => void
}

const priorityColors: Record<number, string> = {
  1: 'border-l-red-500',
  2: 'border-l-orange-500',
  3: 'border-l-yellow-500',
  4: 'border-l-blue-500',
  5: 'border-l-gray-500',
}

export default function KanbanCard({ card, onDragStart }: Props) {
  return (
    <div
      draggable
      onDragStart={e => onDragStart(e, card)}
      className={clsx(
        'bg-white/5 border border-white/10 rounded-lg p-3 cursor-grab active:cursor-grabbing',
        'hover:bg-white/10 transition-all border-l-4',
        priorityColors[card.priority] || 'border-l-gray-500',
        'group'
      )}
    >
      <div className="flex items-start justify-between gap-2 mb-2">
        <div className="flex items-center gap-1.5">
          <GripVertical size={12} className="text-gray-600 opacity-0 group-hover:opacity-100 transition-opacity" />
          <span className="text-xs font-mono font-semibold text-paver-gold">{card.wo_number}</span>
        </div>
        <Badge value={String(card.priority)} type="priority" />
      </div>

      <p className="text-sm text-gray-200 font-medium mb-1.5">{card.phase_name}</p>

      <div className="flex items-center flex-wrap gap-x-3 gap-y-1 text-xs text-gray-500 dark:text-gray-400">
        {card.die_number && (
          <span className="flex items-center gap-1">
            <Wrench size={10} /> {card.die_number}
          </span>
        )}
        {card.component_position && (
          <span className="font-mono">{card.component_position}</span>
        )}
        <span className="flex items-center gap-1">
          <Clock size={10} /> {card.estimated_minutes} min
        </span>
      </div>
    </div>
  )
}
