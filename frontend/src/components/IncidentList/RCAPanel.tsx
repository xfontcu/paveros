/**
 * IncidentList - RCA Panel (Análisis de Causa Raíz)
 */
import { useState, useMemo } from 'react'
import {
  useIncidentRCA, useCreateRCA, useValidateRCA,
} from '../../hooks/useApi'
import {
  X, GitBranch, Plus, AlertTriangle,
} from 'lucide-react'
import { SeverityBadge, StatusBadge } from './Badges'
import RCACard from './RCACard'
import {
  type Incident, type RCAAnalysis,
  incidentTypeLabels, rcaMethodologyLabels,
} from './types'
import { extractItems } from '../../services/api'

export default function RCAPanel({ incident, onClose }: { incident: Incident; onClose: () => void }) {
  const { data: rcaRaw, isLoading: rcaLoading } = useIncidentRCA(incident.id)
  const createRCA = useCreateRCA()
  const validateRCA = useValidateRCA()
  const [showCreateRCA, setShowCreateRCA] = useState(false)
  const [newMethodology, setNewMethodology] = useState('5_whys')
  const [expandedRCA, setExpandedRCA] = useState<string | null>(null)

  const rcaList = useMemo(() => {
    return extractItems<RCAAnalysis>(rcaRaw)
  }, [rcaRaw])

  const handleCreateRCA = () => {
    createRCA.mutate(
      { incidentId: incident.id, data: { methodology: newMethodology } },
      { onSuccess: () => { setShowCreateRCA(false); setNewMethodology('5_whys') } }
    )
  }

  return (
    <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
      {/* Panel header */}
      <div className="flex items-center justify-between px-4 py-3 border-b border-gray-100 bg-gray-50/50">
        <div className="flex items-center gap-2">
          <GitBranch size={18} className="text-paver-blue" />
          <div>
            <h3 className="text-sm font-bold text-gray-800">Análisis Causa Raíz</h3>
            <p className="text-[11px] text-gray-600 dark:text-gray-300 font-mono">{incident.incident_number}</p>
          </div>
        </div>
        <button onClick={onClose} className="p-1 hover:bg-gray-200 rounded transition-colors" aria-label="Cerrar">
          <X size={16} className="text-gray-600 dark:text-gray-300" />
        </button>
      </div>

      {/* Incident summary */}
      <div className="px-4 py-3 border-b border-gray-100 space-y-1.5">
        <div className="flex items-center gap-2">
          <SeverityBadge severity={incident.severity} />
          <StatusBadge status={incident.status} />
        </div>
        {incident.description && (
          <p className="text-xs text-gray-600 line-clamp-2">{incident.description}</p>
        )}
        <div className="flex items-center gap-3 text-[11px] text-gray-600 dark:text-gray-300">
          <span>Tipo: {incidentTypeLabels[incident.incident_type] || incident.incident_type}</span>
          {incident.downtime_minutes != null && <span>Downtime: {incident.downtime_minutes} min</span>}
        </div>
      </div>

      {/* RCA content */}
      <div className="p-4 space-y-3 max-h-[60vh] overflow-y-auto">
        {rcaLoading ? (
          <div className="flex justify-center py-8">
            <svg className="animate-spin h-6 w-6 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : rcaList.length === 0 ? (
          <div className="text-center py-6 text-gray-500 dark:text-gray-400">
            <GitBranch size={32} className="mx-auto mb-2 opacity-40" />
            <p className="text-sm">Sin análisis RCA</p>
            <p className="text-[11px]">Cree un análisis para investigar la causa raíz</p>
          </div>
        ) : (
          rcaList.map(rca => (
            <RCACard
              key={rca.id}
              rca={rca}
              incidentId={incident.id}
              isExpanded={expandedRCA === rca.id}
              onToggle={() => setExpandedRCA(expandedRCA === rca.id ? null : rca.id)}
              onValidate={() => validateRCA.mutate(rca.id)}
              isValidating={validateRCA.isPending}
            />
          ))
        )}

        {/* Create RCA button or form */}
        {!showCreateRCA ? (
          <button
            onClick={() => setShowCreateRCA(true)}
            className="w-full flex items-center justify-center gap-2 px-3 py-2.5 border-2 border-dashed border-gray-200 rounded-lg text-sm text-gray-600 dark:text-gray-300 hover:border-paver-blue hover:text-paver-blue transition-colors"
          >
            <Plus size={16} />
            Nuevo Análisis RCA
          </button>
        ) : (
          <div className="border border-gray-200 rounded-lg p-3 space-y-3 bg-gray-50">
            <p className="text-sm font-medium text-gray-700">Nueva Investigación RCA</p>
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">Métodologia IATF 16949</label>
              <select
                value={newMethodology}
                onChange={e => setNewMethodology(e.target.value)}
                className="w-full px-2 py-1.5 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                {Object.entries(rcaMethodologyLabels).map(([val, { label }]) => (
                  <option key={val} value={val}>{label}</option>
                ))}
              </select>
            </div>
            <div className="flex justify-end gap-2">
              <button
                onClick={() => setShowCreateRCA(false)}
                className="px-3 py-1.5 text-xs text-gray-600 dark:text-gray-300 hover:bg-gray-200 rounded transition-colors"
              >
                Cancelar
              </button>
              <button
                onClick={handleCreateRCA}
                disabled={createRCA.isPending}
                className="flex items-center gap-1.5 px-3 py-1.5 bg-paver-blue text-white rounded text-xs font-medium hover:bg-paver-blue/90 transition-colors disabled:opacity-50"
              >
                {createRCA.isPending ? (
                  <svg className="animate-spin h-3 w-3" viewBox="0 0 24 24">
                    <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                    <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                  </svg>
                ) : <Plus size={12} />}
                Crear
              </button>
            </div>
            {createRCA.isError && (
              <p className="text-xs text-red-600 flex items-center gap-1">
                <AlertTriangle size={11} /> Error al crear análisis
              </p>
            )}
          </div>
        )}
      </div>
    </div>
  )
}
