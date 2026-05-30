/**
 * MeetingDetail - Objetos Vinculados Tab
 */
import { useNavigate } from 'react-router-dom'
import { Link2 } from 'lucide-react'
import { Card } from '../ui'
import { useMeetingLinkedObjects } from '../../hooks/useApi'
import { extractItems } from '../../services/api'

export default function ObjetosTab({ meetingId }: { meetingId: string }) {
  const navigate = useNavigate()
  const { data: linkedRaw } = useMeetingLinkedObjects(meetingId)
  const linkedObjects = extractItems<Record<string, unknown>>(linkedRaw)

  const typeLabels: Record<string, string> = {
    die: 'Troquel', manufacturing_order: 'OF', product: 'Producto', customer: 'Cliente',
    component: 'Componente', work_order: 'OT', machine: 'Máquina',
    troquel: 'Troquel', pieza: 'Pieza', cliente: 'Cliente', of: 'OF', ot: 'OT',
    proyecto: 'Proyecto', proveedor: 'Proveedor', maquina: 'Máquina', fase: 'Fase',
  }

  const navigateTo = (type: string, objId: string) => {
    if (type === 'die' || type === 'troquel') navigate(`/dies/${objId}`)
    else if (type === 'manufacturing_order' || type === 'of') navigate(`/manufacturing-orders/${objId}`)
    else if (type === 'product' || type === 'pieza') navigate(`/products/${objId}`)
    else if (type === 'work_order' || type === 'ot') navigate(`/work-orders/${objId}`)
    else if (type === 'component' || type === 'componente') navigate(`/components/${objId}`)
    else if (type === 'machine' || type === 'maquina') navigate(`/machines/${objId}`)
  }

  return (
    <Card title={`Objetos Vinculados (${linkedObjects.length})`} icon={<Link2 size={18} />}>
      {linkedObjects.length === 0 ? (
        <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">Sin objetos vinculados</p>
      ) : (
        <div className="divide-y divide-gray-100">
          {linkedObjects.map((obj, idx) => {
            const type = String(obj.entity_type || obj.object_type)
            return (
              <div key={idx} className="flex items-center justify-between py-3">
                <div>
                  <span className="text-xs font-medium text-gray-600 dark:text-gray-300 uppercase">{typeLabels[type] || type}</span>
                  <p className="text-sm font-medium text-gray-800">{String(obj.object_name || obj.entity_id || obj.object_id)}</p>
                </div>
                <button
                  onClick={() => navigateTo(type, String(obj.entity_id || obj.object_id))}
                  className="text-xs text-paver-blue hover:underline"
                >
                  Ver
                </button>
              </div>
            )
          })}
        </div>
      )}
    </Card>
  )
}
