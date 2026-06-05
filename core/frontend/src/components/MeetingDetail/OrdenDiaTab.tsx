/**
 * MeetingDetail - Orden del Dia (Agenda) Tab
 */
import { useState } from 'react'
import { Plus, Clock, Sparkles, ListOrdered, Loader2 } from 'lucide-react'
import { Button, Card } from '../ui'
import { useMeetingAgenda, useAddAgendaItem } from '../../hooks/useApi'
import clsx from 'clsx'
import { extractItems } from '../../services/api'

export default function OrdenDiaTab({ meetingId }: { meetingId: string }) {
  const { data: agendaRaw, isLoading } = useMeetingAgenda(meetingId)
  const addItemMut = useAddAgendaItem()

  const items = extractItems<Record<string, unknown>>(agendaRaw, 'agenda_items')

  const [showForm, setShowForm] = useState(false)
  const [newItem, setNewItem] = useState({ title: '', description: '', duration_min: '' })

  const handleCreate = () => {
    if (!newItem.title.trim()) return
    const payload: Record<string, unknown> = { title: newItem.title.trim() }
    if (newItem.description.trim()) payload.description = newItem.description.trim()
    if (newItem.duration_min) payload.duration_min = parseInt(newItem.duration_min)
    addItemMut.mutate({ id: meetingId, data: payload }, {
      onSuccess: () => { setNewItem({ title: '', description: '', duration_min: '' }); setShowForm(false) },
    })
  }

  const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
    pendiente:  { label: 'Pendiente',  bg: 'bg-gray-100',   text: 'text-gray-600' },
    en_curso:   { label: 'En curso',   bg: 'bg-blue-100',   text: 'text-blue-700' },
    completado: { label: 'Completado', bg: 'bg-green-100',  text: 'text-green-700' },
    aplazado:   { label: 'Aplazado',   bg: 'bg-yellow-100', text: 'text-yellow-700' },
    cancelado:  { label: 'Cancelado',  bg: 'bg-red-100',    text: 'text-red-700' },
  }

  const totalMin = items.reduce((sum, it) => sum + (Number(it.duration_min) || 0), 0)

  return (
    <Card title={`Orden del Dia (${items.length} puntos)`} icon={<ListOrdered size={18} />}>
      <div className="space-y-3">
        {isLoading ? (
          <div className="flex items-center justify-center py-8">
            <Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={24} />
          </div>
        ) : items.length === 0 && !showForm ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">Sin puntos en el orden del dia</p>
        ) : (
          <>
            {totalMin > 0 && (
              <div className="text-xs text-gray-600 dark:text-gray-300 text-right">
                Duracion estimada: {totalMin} min ({Math.floor(totalMin / 60)}h {totalMin % 60}m)
              </div>
            )}
            {items.map((item, idx) => {
              const st = String(item.status || 'pendiente')
              const stCfg = statusConfig[st] || statusConfig.pendiente
              return (
                <div key={idx} className="flex items-start gap-3 p-3 border border-gray-100 rounded-lg">
                  <div className="flex-shrink-0 w-8 h-8 rounded-full bg-paver-blue/10 flex items-center justify-center">
                    <span className="text-sm font-bold text-paver-blue">{Number(item.sort_order) || idx + 1}</span>
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2 mb-0.5">
                      <p className="text-sm font-medium text-gray-800">{String(item.title)}</p>
                      <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                        {stCfg.label}
                      </span>
                    </div>
                    {Boolean(item.description) && (
                      <p className="text-xs text-gray-600 dark:text-gray-300">{String(item.description)}</p>
                    )}
                    <div className="flex gap-3 mt-1 text-xs text-gray-500 dark:text-gray-400">
                      {Boolean(item.duration_min) && (
                        <span className="flex items-center gap-1"><Clock size={10} /> {Number(item.duration_min)} min</span>
                      )}
                      {Boolean(item.outcome) && (
                        <span className="text-green-600">Resultado: {String(item.outcome)}</span>
                      )}
                      {Boolean(item.ai_notes) && (
                        <span className="flex items-center gap-1 text-purple-500"><Sparkles size={10} /> Notas IA</span>
                      )}
                    </div>
                  </div>
                </div>
              )
            })}
          </>
        )}

        {/* New item form */}
        {showForm && (
          <div className="border border-paver-blue/20 bg-paver-blue/5 rounded-lg p-4 space-y-3">
            <input
              type="text"
              value={newItem.title}
              onChange={e => setNewItem(prev => ({ ...prev, title: e.target.value }))}
              placeholder="Titulo del punto..."
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <input
                type="text"
                value={newItem.description}
                onChange={e => setNewItem(prev => ({ ...prev, description: e.target.value }))}
                placeholder="Descripción (opcional)..."
                className="sm:col-span-2 px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
              <input
                type="number"
                value={newItem.duration_min}
                onChange={e => setNewItem(prev => ({ ...prev, duration_min: e.target.value }))}
                placeholder="Min"
                className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
            </div>
            <div className="flex gap-2 justify-end">
              <Button variant="ghost" size="sm" onClick={() => setShowForm(false)}>Cancelar</Button>
              <Button variant="primary" size="sm" loading={addItemMut.isPending} disabled={!newItem.title.trim()} onClick={handleCreate}>
                Anadir Punto
              </Button>
            </div>
          </div>
        )}

        {!showForm && (
          <Button variant="secondary" size="sm" icon={<Plus size={14} />} onClick={() => setShowForm(true)}>
            Anadir punto
          </Button>
        )}
      </div>
    </Card>
  )
}
