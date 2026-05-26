/**
 * AndonPanel — Kiosko de operario para llamar Andon.
 *
 * 6 categorías de evento + selector de urgencia + mensaje opcional.
 * Diseño touch-friendly kiosko: botones grandes, slate-900, uppercase.
 */
import { useState } from 'react'
import {
  Wrench, ShieldAlert, Package, Hammer, AlertTriangle, HelpCircle,
} from 'lucide-react'
import AndonCallButton, { type AndonUrgency } from '../components/AndonCallButton'
import { useAndonCall } from '../hooks/useAndonActive'
import { getErrorMessage } from '../services/api'

// ── Constantes ───────────────────────────────────────────────────────────────

interface Category {
  id: string
  label: string
  icon: JSX.Element
  defaultUrgency: AndonUrgency
}

const CATEGORIES: Category[] = [
  { id: 'machine_breakdown',  label: 'Avería Máquina',    icon: <Wrench className="h-10 w-10" />,      defaultUrgency: 'high' },
  { id: 'quality_issue',      label: 'Problema Calidad',  icon: <ShieldAlert className="h-10 w-10" />, defaultUrgency: 'medium' },
  { id: 'material_shortage',  label: 'Falta Material',    icon: <Package className="h-10 w-10" />,     defaultUrgency: 'medium' },
  { id: 'tooling_issue',      label: 'Problema Útil',     icon: <Hammer className="h-10 w-10" />,      defaultUrgency: 'medium' },
  { id: 'safety_concern',     label: 'Seguridad',         icon: <AlertTriangle className="h-10 w-10" />, defaultUrgency: 'critical' },
  { id: 'help_required',      label: 'Necesito Ayuda',    icon: <HelpCircle className="h-10 w-10" />,  defaultUrgency: 'low' },
]

const URGENCIES: { value: AndonUrgency; label: string; cls: string }[] = [
  { value: 'info',     label: 'Informativo', cls: 'bg-slate-600 text-white' },
  { value: 'low',      label: 'Bajo',        cls: 'bg-green-700 text-white' },
  { value: 'medium',   label: 'Medio',       cls: 'bg-yellow-500 text-slate-900' },
  { value: 'high',     label: 'Alto',        cls: 'bg-orange-600 text-white' },
  { value: 'critical', label: 'CRÍTICO',     cls: 'bg-red-700 text-white font-black' },
]

// ── Componente ────────────────────────────────────────────────────────────────

export default function AndonPanel() {
  const [selectedCategory, setSelectedCategory] = useState<string | null>(null)
  const [urgency, setUrgency] = useState<AndonUrgency>('medium')
  const [message, setMessage] = useState('')
  const [feedback, setFeedback] = useState<string | null>(null)

  const { mutate: callAndon, isPending } = useAndonCall()

  function handleCategorySelect(cat: Category) {
    setSelectedCategory(cat.id)
    setUrgency(cat.defaultUrgency)
    setFeedback(null)
  }

  function handleCall() {
    if (!selectedCategory) return

    callAndon(
      {
        event_category: selectedCategory,
        urgency,
        message: message.trim() || undefined,
      },
      {
        onSuccess: () => {
          setFeedback('Andon registrado, supervisor avisado')
          setSelectedCategory(null)
          setMessage('')
          setTimeout(() => setFeedback(null), 6000)
        },
        onError: (err) => {
          setFeedback(`Error: ${getErrorMessage(err)}`)
        },
      },
    )
  }

  const selectedCat = CATEGORIES.find(c => c.id === selectedCategory)

  return (
    <div className="min-h-screen bg-slate-900 text-white p-6 flex flex-col gap-6">

      {/* Cabecera */}
      <div className="text-center">
        <h1 className="text-4xl font-black uppercase tracking-widest text-white">
          LLAMADA ANDON
        </h1>
        <p className="text-slate-400 text-lg mt-1 uppercase tracking-wide">
          Selecciona el tipo de incidencia
        </p>
      </div>

      {/* Feedback */}
      {feedback && (
        <div className={`rounded-xl p-4 text-center text-2xl font-bold uppercase tracking-wide ${
          feedback.startsWith('Error') ? 'bg-red-800 text-white' : 'bg-green-700 text-white'
        }`}>
          {feedback}
        </div>
      )}

      {/* Grid de categorías */}
      <div className="grid grid-cols-2 gap-4 sm:grid-cols-3">
        {CATEGORIES.map(cat => (
          <button
            key={cat.id}
            type="button"
            onClick={() => handleCategorySelect(cat)}
            className={[
              'flex flex-col items-center justify-center gap-3',
              'min-h-[130px] rounded-xl border-2 p-4',
              'font-black uppercase tracking-wide text-xl transition-all duration-150',
              'select-none focus:outline-none focus:ring-4 focus:ring-white/20 active:scale-95',
              selectedCategory === cat.id
                ? 'bg-blue-600 border-blue-300 text-white scale-105 shadow-lg shadow-blue-500/30'
                : 'bg-slate-800 border-slate-600 text-slate-200 hover:bg-slate-700',
            ].join(' ')}
          >
            {cat.icon}
            <span className="text-center leading-tight">{cat.label}</span>
          </button>
        ))}
      </div>

      {/* Selector urgencia */}
      {selectedCategory && (
        <>
          <div>
            <p className="text-slate-400 uppercase tracking-widest text-sm mb-3">
              Urgencia
            </p>
            <div className="flex gap-3 flex-wrap">
              {URGENCIES.map(u => (
                <button
                  key={u.value}
                  type="button"
                  onClick={() => setUrgency(u.value)}
                  className={[
                    'px-5 py-3 rounded-lg text-lg font-bold uppercase tracking-wide',
                    'border-2 transition-all duration-100 select-none',
                    urgency === u.value
                      ? `${u.cls} border-white scale-105 shadow-md`
                      : 'bg-slate-800 border-slate-600 text-slate-300 hover:bg-slate-700',
                  ].join(' ')}
                >
                  {u.label}
                </button>
              ))}
            </div>
          </div>

          {/* Mensaje opcional */}
          <div>
            <p className="text-slate-400 uppercase tracking-widest text-sm mb-2">
              Mensaje (opcional)
            </p>
            <textarea
              value={message}
              onChange={e => setMessage(e.target.value)}
              maxLength={500}
              rows={3}
              placeholder="Describe el problema brevemente..."
              className="w-full rounded-xl bg-slate-800 border-2 border-slate-600 text-white
                         text-xl p-4 placeholder-slate-500 focus:outline-none focus:border-blue-400
                         resize-none"
            />
          </div>

          {/* Botón de llamada */}
          <AndonCallButton
            label={`LLAMAR — ${selectedCat?.label ?? ''}`}
            urgency={urgency}
            onClick={handleCall}
            loading={isPending}
          />
        </>
      )}
    </div>
  )
}
