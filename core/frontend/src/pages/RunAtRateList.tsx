/**
 * RunAtRateList — Tarjetas Run-at-Rate (IATF / AIAG PPAP §2.2.10.7, V684).
 * Ola 1 (2026-06-08): conecta el backend ya existente (/api/v1/run-at-rate-cards)
 * que estaba huérfano (sin pantalla). El backend NO expone GET de listado, así que
 * esta pantalla solo permite crear una tarjeta y luego cerrarla (aprobar) viendo
 * el veredicto PASSED|FAILED que calcula el servidor.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, Fragment } from 'react'
import { Gauge, Plus, X, Save, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface RarCard {
  rar_id: string
  rar_code?: string
  status?: string
  cavities?: number
  cycle_time_seconds?: number | null
  parts_per_run?: number
  target_yield_pct?: number | null
  target_cpk?: number | null
  target_ftr_pct?: number | null
  yield_pct?: number | null
  cpk?: number | null
  ftr_pct?: number | null
  good_parts?: number | null
  scrap_parts?: number | null
  rework_parts?: number | null
  rejected_reason?: string | null
  [k: string]: unknown
}

const STATUS_LABELS: Record<string, string> = {
  DRAFT: 'Borrador', RUNNING: 'En curso', PASSED: 'Aprobada', FAILED: 'Rechazada', ABORTED: 'Abortada',
}
function statusClasses(s?: string): string {
  switch (s) {
    case 'PASSED': return 'bg-green-900/60 text-green-300'
    case 'RUNNING': return 'bg-blue-900/60 text-blue-300'
    case 'FAILED': return 'bg-red-900/60 text-red-300'
    case 'ABORTED': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

const emptyForm = {
  rar_code: '', spare_part_id: '', die_id: '', machine_id: '',
  cavities: 1, cycle_time_seconds: '', parts_per_run: '',
  target_yield_pct: 95, target_cpk: 1.33, target_ftr_pct: 90,
}
const emptyApprove = { good_parts: '', scrap_parts: '', rework_parts: 0, cpk: '', notes: '' }

export default function RunAtRateList() {
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [cards, setCards] = useState<RarCard[]>([])
  const [approveFor, setApproveFor] = useState<string | null>(null)
  const [approveForm, setApproveForm] = useState<Record<string, unknown>>({ ...emptyApprove })

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        rar_code: form.rar_code,
        spare_part_id: form.spare_part_id,
        die_id: form.die_id === '' ? null : form.die_id,
        machine_id: form.machine_id === '' ? null : form.machine_id,
        cavities: Number(form.cavities),
        cycle_time_seconds: Number(form.cycle_time_seconds),
        parts_per_run: Number(form.parts_per_run),
        target_yield_pct: Number(form.target_yield_pct),
        target_cpk: Number(form.target_cpk),
        target_ftr_pct: Number(form.target_ftr_pct),
      }
      const res = await api.post('/run-at-rate-cards', payload)
      const card = res.data as RarCard
      setCards(prev => [card, ...prev])
      setShowCreate(false); setForm({ ...emptyForm })
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Calidad (nivel 2+).')
      else if (status === 409) setError('Ese código RaR ya existe. Usa otro.')
      else setError('No se pudo crear la tarjeta Run-at-Rate.')
    } finally { setSaving(false) }
  }

  const submitApprove = async (id: string) => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        good_parts: Number(approveForm.good_parts),
        scrap_parts: Number(approveForm.scrap_parts),
        rework_parts: Number(approveForm.rework_parts || 0),
        cpk: Number(approveForm.cpk),
      }
      if (approveForm.notes) payload.notes = approveForm.notes
      const res = await api.post(`/run-at-rate-cards/${id}/approve`, payload)
      const updated = res.data as RarCard
      setCards(prev => prev.map(c => (c.rar_id === id ? updated : c)))
      setApproveFor(null); setApproveForm({ ...emptyApprove })
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Supervisión (nivel 3+).')
      else if (status === 409) setError('La tarjeta no está en estado En curso (RUNNING).')
      else setError('No se pudo aprobar la tarjeta Run-at-Rate.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Gauge className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Tarjetas Run-at-Rate</h1>
          <p className="text-xs text-gray-400">IATF / AIAG PPAP §2.2.10.7 · Validación de ritmo de producción</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva tarjeta
          </button>
        </div>
      </div>

      <div className="p-3 rounded-lg bg-gray-800/40 text-gray-400 text-xs">
        El backend no expone listado de tarjetas. Esta pantalla muestra las tarjetas creadas en esta sesión; el veredicto (Aprobada/Rechazada) lo calcula el servidor al cerrarlas.
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva tarjeta Run-at-Rate</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Código RaR
              <input className={inputCls} value={String(form.rar_code)} onChange={e => setForm({ ...form, rar_code: e.target.value })} placeholder="Ej. RAR-2026-001" />
            </label>
            <label className="text-xs text-gray-400">Recambio (spare_part_id)
              <input className={inputCls} value={String(form.spare_part_id)} onChange={e => setForm({ ...form, spare_part_id: e.target.value })} placeholder="UUID del recambio" />
            </label>
            <label className="text-xs text-gray-400">Troquel (die_id, opcional)
              <input className={inputCls} value={String(form.die_id)} onChange={e => setForm({ ...form, die_id: e.target.value })} placeholder="UUID del troquel" />
            </label>
            <label className="text-xs text-gray-400">Máquina (machine_id, opcional)
              <input className={inputCls} value={String(form.machine_id)} onChange={e => setForm({ ...form, machine_id: e.target.value })} placeholder="UUID de máquina" />
            </label>
            <label className="text-xs text-gray-400">Cavidades
              <input type="number" min={1} className={inputCls} value={String(form.cavities)} onChange={e => setForm({ ...form, cavities: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Tiempo ciclo (s)
              <input type="number" step="any" className={inputCls} value={String(form.cycle_time_seconds)} onChange={e => setForm({ ...form, cycle_time_seconds: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Piezas por corrida
              <input type="number" min={1} className={inputCls} value={String(form.parts_per_run)} onChange={e => setForm({ ...form, parts_per_run: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Target yield %
              <input type="number" step="any" className={inputCls} value={String(form.target_yield_pct)} onChange={e => setForm({ ...form, target_yield_pct: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Target Cpk
              <input type="number" step="any" className={inputCls} value={String(form.target_cpk)} onChange={e => setForm({ ...form, target_cpk: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Target FTR %
              <input type="number" step="any" className={inputCls} value={String(form.target_ftr_pct)} onChange={e => setForm({ ...form, target_ftr_pct: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear tarjeta'}
            </button>
          </div>
        </div>
      )}

      {/* Tarjetas creadas en sesión */}
      <div className="rounded-xl border border-gray-700 bg-gray-800/50 overflow-hidden">
        {cards.length === 0 ? (
          <div className="py-12 text-center text-gray-400 text-sm flex flex-col items-center gap-2">
            <CheckCircle2 size={32} className="opacity-40" /> Aún no has creado ninguna tarjeta en esta sesión.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Código</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2">Yield %</th>
                <th className="text-right px-3 py-2">Cpk</th>
                <th className="text-right px-3 py-2">FTR %</th>
                <th className="text-left px-3 py-2">Motivo rechazo</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {cards.map(c => (
                <Fragment key={c.rar_id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{c.rar_code || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(c.status)}`}>
                        {STATUS_LABELS[String(c.status)] || c.status || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right text-gray-200">{c.yield_pct != null ? `${c.yield_pct}%` : '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{c.cpk != null ? c.cpk : '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{c.ftr_pct != null ? `${c.ftr_pct}%` : '—'}</td>
                    <td className="px-3 py-2 text-red-300/80 text-xs">{c.rejected_reason || '—'}</td>
                    <td className="px-3 py-2 text-right">
                      {c.status === 'RUNNING' ? (
                        <button onClick={() => { setApproveFor(approveFor === c.rar_id ? null : c.rar_id); setApproveForm({ ...emptyApprove }) }}
                          className="text-[#c8a96e] hover:underline text-xs">Cerrar / Aprobar</button>
                      ) : <span className="text-gray-500 text-xs">—</span>}
                    </td>
                  </tr>
                  {approveFor === c.rar_id && (
                    <tr className="bg-gray-900/30">
                      <td colSpan={7} className="px-4 py-3">
                        <div className="grid grid-cols-1 sm:grid-cols-4 gap-3">
                          <label className="text-xs text-gray-400">Piezas conformes
                            <input type="number" min={0} className={inputCls} value={String(approveForm.good_parts ?? '')} onChange={e => setApproveForm({ ...approveForm, good_parts: e.target.value })} />
                          </label>
                          <label className="text-xs text-gray-400">Piezas chatarra
                            <input type="number" min={0} className={inputCls} value={String(approveForm.scrap_parts ?? '')} onChange={e => setApproveForm({ ...approveForm, scrap_parts: e.target.value })} />
                          </label>
                          <label className="text-xs text-gray-400">Piezas reprocesadas
                            <input type="number" min={0} className={inputCls} value={String(approveForm.rework_parts ?? 0)} onChange={e => setApproveForm({ ...approveForm, rework_parts: e.target.value })} />
                          </label>
                          <label className="text-xs text-gray-400">Cpk medido
                            <input type="number" step="any" className={inputCls} value={String(approveForm.cpk ?? '')} onChange={e => setApproveForm({ ...approveForm, cpk: e.target.value })} />
                          </label>
                          <label className="text-xs text-gray-400 sm:col-span-4">Notas
                            <input className={inputCls} value={String(approveForm.notes ?? '')} onChange={e => setApproveForm({ ...approveForm, notes: e.target.value })} />
                          </label>
                        </div>
                        <div className="flex justify-end mt-3">
                          <button onClick={() => void submitApprove(c.rar_id)} disabled={saving}
                            className="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                            <Save size={14} /> {saving ? 'Guardando…' : 'Cerrar tarjeta'}
                          </button>
                        </div>
                      </td>
                    </tr>
                  )}
                </Fragment>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}
