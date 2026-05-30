/**
 * KanbanBoard - PaverBD
 * Tablero Kanban con vista por maquina o por operario.
 * Drag & drop para reasignar Operaciónes.
 */
import { useState, useCallback, useMemo } from 'react'
import { clsx } from 'clsx'
import { LayoutDashboard, Monitor, User, Filter } from 'lucide-react'
// UI components available if needed
import TutorialTooltip from '../components/TutorialTooltip'
import KanbanColumn from '../components/kanban/KanbanColumn'
import type { KanbanColumnData } from '../components/kanban/KanbanColumn'
import type { KanbanCardData } from '../components/kanban/KanbanCard'
import { useKanbanByMachine, useKanbanByOperator, useKanbanReorder } from '../hooks/useApi'
import { useTranslation } from 'react-i18next'

type ViewMode = 'machine' | 'operator'

const priorityOptions = [
  { value: '', label: 'Todas' },
  { value: '1', label: 'Critica' },
  { value: '2', label: 'Alta' },
  { value: '3', label: 'Media' },
  { value: '4', label: 'Baja' },
]

export default function KanbanBoard() {
  const { t } = useTranslation()
  const [viewMode, setViewMode] = useState<ViewMode>('machine')
  const [priorityFilter, setPriorityFilter] = useState('')
  const [dateFrom, setDateFrom] = useState('')
  const [dateTo, setDateTo] = useState('')

  const params = useMemo(() => {
    const p: Record<string, unknown> = {}
    if (priorityFilter) p.priority = Number(priorityFilter)
    if (dateFrom) p.date_from = dateFrom
    if (dateTo) p.date_to = dateTo
    return p
  }, [priorityFilter, dateFrom, dateTo])

  const { data: machineData, isLoading: machineLoading } = useKanbanByMachine(
    viewMode === 'machine' ? params : undefined
  )
  const { data: operatorData, isLoading: operatorLoading } = useKanbanByOperator(
    viewMode === 'operator' ? params : undefined
  )
  const reorderMutation = useKanbanReorder()

  const isLoading = viewMode === 'machine' ? machineLoading : operatorLoading
  const rawData = viewMode === 'machine' ? machineData : operatorData

  // Normalize API response to columns
  const columns: KanbanColumnData[] = useMemo(() => {
    if (!rawData) return []
    const rd = rawData as Record<string, unknown> | undefined
    const items = Array.isArray(rawData) ? rawData : (Array.isArray(rd?.columns) ? rd.columns : Array.isArray(rd?.items) ? rd.items : [])
    return items.map((col: Record<string, unknown>) => ({
      id: String(col.id || col.machine_id || col.operator_id || ''),
      name: String(col.name || col.machine_name || col.operator_name || 'Sin asignar'),
      code: String(col.code || col.machine_code || ''),
      total_load_minutes: (col.total_load_minutes ?? col.load_minutes ?? 0) as number,
      capacity_minutes: (col.capacity_minutes ?? 480) as number, // Default 8h
      cards: (Array.isArray(col.cards) ? col.cards : Array.isArray(col.operations) ? col.operations : []).map((card: Record<string, unknown>) => ({
        id: String(card.id || card.operation_id || ''),
        wo_number: String(card.wo_number || card.work_order_number || ''),
        die_number: String(card.die_number || ''),
        component_position: String(card.component_position || card.position || ''),
        phase_name: String(card.phase_name || card.operation_name || ''),
        estimated_minutes: (card.estimated_minutes ?? 0) as number,
        priority: (card.priority ?? 3) as number,
        sequence: (card.sequence ?? 0) as number,
        status: String(card.status || ''),
      })),
    }))
  }, [rawData])

  // Drag state
  const [draggedCard, setDraggedCard] = useState<KanbanCardData | null>(null)
  const [dragSourceColumn, setDragSourceColumn] = useState<string>('')

  const handleDragStart = useCallback((e: React.DragEvent, card: KanbanCardData) => {
    setDraggedCard(card)
    // Find which column this card belongs to
    const sourceCol = columns.find(col => col.cards.some(c => c.id === card.id))
    setDragSourceColumn(sourceCol?.id || '')
    e.dataTransfer.effectAllowed = 'move'
    e.dataTransfer.setData('text/plain', card.id)
  }, [columns])

  const handleDrop = useCallback((targetColumnId: string, newSequence: number) => {
    if (!draggedCard) return

    const payload: Record<string, unknown> = {
      operation_id: draggedCard.id,
      new_sequence: newSequence,
    }

    if (targetColumnId !== dragSourceColumn) {
      // Moved to different column
      if (viewMode === 'machine') {
        payload.new_machine_id = targetColumnId
      } else {
        payload.new_operator_id = targetColumnId
      }
    }

    reorderMutation.mutate(payload)
    setDraggedCard(null)
    setDragSourceColumn('')
  }, [draggedCard, dragSourceColumn, viewMode, reorderMutation])

  return (
    <div className="h-full flex flex-col -m-4 lg:-m-5">
      {/* Top bar */}
      <div className="flex flex-wrap items-center gap-3 px-4 lg:px-5 py-3 border-b border-white/10 bg-paver-dark/50">
        {/* Title */}
        <div className="flex items-center gap-2 mr-4">
          <LayoutDashboard className="text-paver-gold" size={20} />
          <h1 className="text-lg font-bold text-white">{t('kanban.title')}</h1>
        </div>

        {/* View mode toggle */}
        <div className="flex bg-white/5 rounded-lg border border-white/10 overflow-hidden">
          <button
            onClick={() => setViewMode('machine')}
            className={clsx(
              'flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium transition-colors',
              viewMode === 'machine'
                ? 'bg-paver-gold text-black'
                : 'text-gray-500 dark:text-gray-400 hover:text-white'
            )}
          >
            <Monitor size={13} /> {t('kanbanBoard.porMaquina')}
          </button>
          <button
            onClick={() => setViewMode('operator')}
            className={clsx(
              'flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium transition-colors',
              viewMode === 'operator'
                ? 'bg-paver-gold text-black'
                : 'text-gray-500 dark:text-gray-400 hover:text-white'
            )}
          >
            <User size={13} /> {t('kanbanBoard.porOperario')}
          </button>
        </div>

        {/* Filters */}
        <div className="flex items-center gap-2 ml-auto">
          <Filter size={14} className="text-gray-600 dark:text-gray-300" />
          <select
            value={priorityFilter}
            onChange={e => setPriorityFilter(e.target.value)}
            className="px-2 py-1.5 bg-white/5 border border-white/10 rounded-lg text-xs text-white focus:outline-none focus:ring-1 focus:ring-paver-gold/30"
          >
            {priorityOptions.map(p => (
              <option key={p.value} value={p.value} className="bg-slate-900">{p.label}</option>
            ))}
          </select>
          <input
            type="date"
            value={dateFrom}
            onChange={e => setDateFrom(e.target.value)}
            placeholder={t('kanbanBoard.fromPlaceholder')}
            className="px-2 py-1.5 bg-white/5 border border-white/10 rounded-lg text-xs text-white focus:outline-none focus:ring-1 focus:ring-paver-gold/30 w-32"
          />
          <input
            type="date"
            value={dateTo}
            onChange={e => setDateTo(e.target.value)}
            placeholder={t('kanbanBoard.toPlaceholder')}
            className="px-2 py-1.5 bg-white/5 border border-white/10 rounded-lg text-xs text-white focus:outline-none focus:ring-1 focus:ring-paver-gold/30 w-32"
          />
        </div>
      </div>

      {/* Board */}
      <div className="flex-1 overflow-x-auto overflow-y-hidden px-4 lg:px-5 py-4">
        {isLoading ? (
          <div className="flex items-center justify-center h-full">
            <div className="text-center">
              <div className="animate-spin h-8 w-8 border-3 border-paver-gold border-t-transparent rounded-full mx-auto mb-3" />
              <p className="text-sm text-gray-600 dark:text-gray-300">{t('kanbanBoard.cargando')}</p>
            </div>
          </div>
        ) : columns.length === 0 ? (
          <div className="flex items-center justify-center h-full">
            <div className="text-center">
              <LayoutDashboard size={40} className="text-gray-700 mx-auto mb-3" />
              <p className="text-sm text-gray-600 dark:text-gray-300">
                {t('kanbanBoard.sinDatos')}
              </p>
            </div>
          </div>
        ) : (
          <div className="flex gap-4 h-full pb-2">
            {columns.map(col => (
              <KanbanColumn
                key={col.id}
                column={col}
                onDragStart={handleDragStart}
                onDrop={handleDrop}
              />
            ))}
          </div>
        )}
      </div>

      {/* Reorder indicator */}
      {reorderMutation.isPending && (
        <div className="fixed bottom-6 right-6 bg-paver-gold text-black px-4 py-2 rounded-lg shadow-lg text-sm font-medium flex items-center gap-2 z-50">
          <div className="animate-spin h-4 w-4 border-2 border-black border-t-transparent rounded-full" />
          {t('kanbanBoard.actualizando')}
        </div>
      )}

      <TutorialTooltip
        page="kanban"
        message={t('kanbanBoard.tutorial')}
        position="bottom-right"
      />
    </div>
  )
}
