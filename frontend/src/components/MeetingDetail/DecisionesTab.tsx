/**
 * MeetingDetail - Decisiones Tab
 */
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { Lightbulb, Plus, Link2 } from 'lucide-react'
import { Button, Card } from '../ui'
import { useMeetingDecisions, useCreateMeetingDecision } from '../../hooks/useApi'
import { extractItems } from '../../services/api'

export default function DecisionesTab({ meetingId }: { meetingId: string }) {
  const navigate = useNavigate()
  const { data: decisionsRaw } = useMeetingDecisions(meetingId)
  const createMut = useCreateMeetingDecision()

  const decisions = extractItems<Record<string, unknown>>(decisionsRaw)

  const [showForm, setShowForm] = useState(false)
  const [newDecision, setNewDecision] = useState({ description: '', knowledge_entry_id: '' })

  const handleCreate = () => {
    if (!newDecision.description.trim()) return
    const payload: Record<string, unknown> = { description: newDecision.description.trim() }
    if (newDecision.knowledge_entry_id) payload.knowledge_entry_id = newDecision.knowledge_entry_id
    createMut.mutate({ id: meetingId, data: payload }, {
      onSuccess: () => { setNewDecision({ description: '', knowledge_entry_id: '' }); setShowForm(false) },
    })
  }

  return (
    <Card title={`Decisiones (${decisions.length})`} icon={<Lightbulb size={18} />}>
      <div className="space-y-3">
        {decisions.length === 0 && !showForm && (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">Sin decisiones registradas</p>
        )}

        {decisions.map((d, idx) => (
          <div key={idx} className="border border-gray-100 rounded-lg p-4">
            <p className="text-sm text-gray-800 mb-2">{String(d.decision_text || d.description)}</p>
            {Boolean(d.decision_domain) && (
              <span className="inline-flex px-2 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-600 mr-2">
                {String(d.decision_domain)}
              </span>
            )}
            {Boolean(d.generated_entry_id || d.knowledge_entry_id) && (
              <button
                onClick={() => navigate(`/knowledge/${d.generated_entry_id || d.knowledge_entry_id}`)}
                className="text-xs text-paver-blue hover:underline flex items-center gap-1"
              >
                <Link2 size={10} />
                Ver Know-How vinculado
              </button>
            )}
            {Boolean(d.created_at) && (
              <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">
                {new Date(String(d.created_at)).toLocaleDateString('es-ES')}
                {Boolean(d.creado_por) && ` - ${String(d.creado_por)}`}
              </p>
            )}
          </div>
        ))}

        {showForm && (
          <div className="border border-paver-blue/20 bg-paver-blue/5 rounded-lg p-4 space-y-3">
            <textarea
              value={newDecision.description}
              onChange={e => setNewDecision(prev => ({ ...prev, description: e.target.value }))}
              placeholder="Describe la decision tomada..."
              rows={3}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
            />
            <input
              type="text"
              value={newDecision.knowledge_entry_id}
              onChange={e => setNewDecision(prev => ({ ...prev, knowledge_entry_id: e.target.value }))}
              placeholder="ID del Know-How vinculado (opcional)..."
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
            <div className="flex gap-2 justify-end">
              <Button variant="ghost" size="sm" onClick={() => setShowForm(false)}>Cancelar</Button>
              <Button variant="primary" size="sm" loading={createMut.isPending} disabled={!newDecision.description.trim()} onClick={handleCreate}>
                Registrar Decision
              </Button>
            </div>
          </div>
        )}

        {!showForm && (
          <Button variant="secondary" size="sm" icon={<Plus size={14} />} onClick={() => setShowForm(true)}>
            Anadir decision
          </Button>
        )}
      </div>
    </Card>
  )
}
