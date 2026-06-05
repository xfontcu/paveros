/**
 * KioskSpareCheck — A8: Spare parts check from production kiosk.
 * Shows die components stock status with location info.
 * Quick "Registrar cambio" micro-modal.
 */
import { useState, useEffect } from 'react'
import { Package, AlertTriangle, MapPin, RefreshCw, X, Wrench } from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const WEAR_CLASS_STYLES: Record<string, string> = {
  A: 'bg-red-500/20 text-red-300 border-red-500/30',
  B: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
}

interface KioskSpareCheckProps {
  dieId: string
  dieName?: string
  onClose: () => void
}

export default function KioskSpareCheck({ dieId, dieName, onClose }: KioskSpareCheckProps) {
  const [components, setComponents] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [changeModal, setChangeModal] = useState<R | null>(null)
  const [changeReason, setChangeReason] = useState('Desgaste normal')
  const [changing, setChanging] = useState(false)

  useEffect(() => {
    if (!dieId) return
    setLoading(true)
    api.get(`/spare-parts/kiosk-check/${dieId}`)
      .then(res => setComponents(res.data || []))
      .catch(err => setError(getErrorMessage(err)))
      .finally(() => setLoading(false))
  }, [dieId])

  const handleRegisterChange = async () => {
    if (!changeModal) return
    setChanging(true)
    try {
      // Find first available spare for this component
      const sparesRes = await api.get('/spare-parts/', {
        params: { die_id: dieId, status: 'disponible' }
      })
      const available = (sparesRes.data || []).find(
        (sp: R) => sp.component_def_id === changeModal.component_def_id
      )
      if (!available) {
        setError('No hay recambio disponible para este componente')
        setChanging(false)
        return
      }
      await api.post('/spare-parts/kiosk-change', {
        spare_id: available.id,
        quantity: 1,
        reason: changeReason,
      })
      // Refresh
      const res = await api.get(`/spare-parts/kiosk-check/${dieId}`)
      setComponents(res.data || [])
      setChangeModal(null)
      setChangeReason('Desgaste normal')
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setChanging(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 backdrop-blur-sm">
      <div className="bg-gray-900 border border-gray-700 rounded-2xl shadow-2xl w-full max-w-2xl mx-4 max-h-[85vh] overflow-hidden flex flex-col">
        {/* Header */}
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-800">
          <div className="flex items-center gap-3">
            <Package size={24} className="text-blue-400" />
            <div>
              <h2 className="text-lg font-bold text-white">Recambios Troquel</h2>
              <p className="text-sm text-gray-500 dark:text-gray-400">{dieName || dieId}</p>
            </div>
          </div>
          <button onClick={onClose} className="p-2 hover:bg-gray-800 rounded-lg text-gray-500 dark:text-gray-400" aria-label="Cerrar">
            <X size={20} />
          </button>
        </div>

        {/* Content */}
        <div className="flex-1 overflow-y-auto p-4 space-y-2">
          {loading && (
            <div className="text-center py-12 text-gray-600 dark:text-gray-300">
              <RefreshCw size={24} className="animate-spin inline mr-2" /> Consultando stock...
            </div>
          )}

          {error && (
            <div className="bg-red-900/30 border border-red-500/40 rounded-lg p-3 text-red-300 text-sm">{error}</div>
          )}

          {!loading && components.length === 0 && (
            <div className="text-center py-12 text-gray-600 dark:text-gray-300">
              No hay componentes de desgaste (clase A/B) para este troquel.
            </div>
          )}

          {components.map((comp: R) => {
            const isLow = comp.stock_status === 'bajo'
            const noStock = comp.stock_status === 'sin_stock'

            return (
              <div
                key={comp.component_def_id || comp.position_code}
                className={`rounded-xl border p-4 ${
                  noStock ? 'border-red-500/40 bg-red-900/10' :
                  isLow ? 'border-yellow-500/40 bg-yellow-900/10' :
                  'border-gray-800 bg-gray-900/50'
                }`}
              >
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-3">
                    <span className={`px-1.5 py-0.5 rounded text-[10px] font-bold border ${WEAR_CLASS_STYLES[comp.wear_class] || ''}`}>
                      {comp.wear_class}
                    </span>
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="text-white font-semibold text-base">
                          {comp.readable_name || comp.component_category}
                        </span>
                        <span className="text-gray-600 dark:text-gray-300 text-xs font-mono">{comp.position_code}</span>
                      </div>
                    </div>
                  </div>

                  <div className="flex items-center gap-3">
                    {/* Stock count */}
                    <div className="text-right">
                      <span className={`text-2xl font-bold ${
                        noStock ? 'text-red-400' : isLow ? 'text-yellow-400' : 'text-green-400'
                      }`}>
                        {comp.available_count}
                      </span>
                      <span className="text-sm text-gray-600 dark:text-gray-300 ml-1">uds</span>
                    </div>

                    {/* Action button — kiosk sized (big, touch-friendly) */}
                    {comp.available_count > 0 && (
                      <button
                        onClick={() => setChangeModal(comp)}
                        className="px-4 py-3 rounded-xl bg-blue-600 hover:bg-blue-500 text-white text-sm font-medium flex items-center gap-2 active:scale-95 transition-transform"
                      >
                        <Wrench size={16} /> Cambiar
                      </button>
                    )}
                  </div>
                </div>

                {/* Location info */}
                {comp.locations && (
                  <div className="flex items-center gap-1 mt-2 text-xs text-gray-500 dark:text-gray-400">
                    <MapPin size={12} /> {comp.locations}
                  </div>
                )}

                {/* No stock warning */}
                {noStock && (
                  <div className="flex items-center gap-2 mt-2 text-red-400 text-sm font-medium">
                    <AlertTriangle size={16} /> Sin recambio — avisar a mantenimiento
                  </div>
                )}
              </div>
            )
          })}
        </div>

        {/* Change micro-modal */}
        {changeModal && (
          <div className="absolute inset-0 flex items-center justify-center bg-black/50">
            <div className="bg-gray-900 border border-gray-600 rounded-2xl p-6 w-full max-w-md mx-4 space-y-4">
              <h3 className="text-lg font-bold text-white flex items-center gap-2">
                <Wrench size={20} className="text-blue-400" />
                Registrar Cambio
              </h3>
              <p className="text-sm text-gray-500 dark:text-gray-400">
                Componente: <span className="text-white font-medium">{changeModal.readable_name} ({changeModal.position_code})</span>
              </p>
              <div>
                <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">Motivo</label>
                <select
                  value={changeReason}
                  onChange={e => setChangeReason(e.target.value)}
                  className="w-full px-4 py-3 bg-gray-800 border border-gray-700 rounded-xl text-white text-base"
                >
                  <option value="Desgaste normal">Desgaste normal</option>
                  <option value="Rotura">Rotura</option>
                  <option value="Desgaste prematuro">Desgaste prematuro</option>
                  <option value="Defecto dimensional">Defecto dimensional</option>
                  <option value="Preventivo">Preventivo</option>
                </select>
              </div>
              <div className="flex gap-3 pt-2">
                <button
                  onClick={() => setChangeModal(null)}
                  className="flex-1 px-4 py-3 rounded-xl bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700 text-base"
                >
                  Cancelar
                </button>
                <button
                  onClick={handleRegisterChange}
                  disabled={changing}
                  className="flex-1 px-4 py-3 rounded-xl bg-blue-600 text-white hover:bg-blue-500 text-base font-medium disabled:opacity-50 flex items-center justify-center gap-2"
                >
                  {changing ? <RefreshCw size={16} className="animate-spin" /> : <Wrench size={16} />}
                  Confirmar
                </button>
              </div>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}
