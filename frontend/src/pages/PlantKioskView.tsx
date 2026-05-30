/**
 * PlantKioskView — Terminal de taller PaverBD v27
 * Interfaz fullscreen optimizada para operarios en planta (guantes, estrés térmico).
 * Fichaje corrido por operario usando KioskPhasePanel (checkin/checkout → phase_time_logs).
 *
 * Ruta: /kiosk  (fuera de MainLayout — pantalla completa)
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { Search, Scan, Factory, AlertCircle, ChevronRight, Loader2 } from 'lucide-react'
import { useManufacturingOrders, useOFComponents } from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'
import KioskPhasePanel from '../components/KioskPhasePanel'
import clsx from 'clsx'

interface OfItem {
  id: string
  of_number: string
  status: string
  die_number?: string
  part_number?: string
  batch_size?: number
  [key: string]: unknown
}

interface OfComponent {
  id: string
  sequence?: number
  position_code?: string
  revisión_code?: string
  component_category?: string
  [key: string]: unknown
}

function LiveClock() {
  const [now, setNow] = useState(new Date())
  useEffect(() => {
    const id = setInterval(() => setNow(new Date()), 1000)
    return () => clearInterval(id)
  }, [])
  return (
    <div className="text-right">
      <p className="text-3xl font-mono font-bold tabular-nums">
        {now.toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit', second: '2-digit' })}
      </p>
      <p className="text-xs text-gray-600 dark:text-gray-300">
        {now.toLocaleDateString('es-ES', { weekday: 'long', day: 'numeric', month: 'long' })}
      </p>
    </div>
  )
}

export default function PlantKioskView() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [searchOf, setSearchOf] = useState('')
  const [submittedOf, setSubmittedOf] = useState('')
  const [selectedLineId, setSelectedLineId] = useState<string | null>(null)

  // Buscar OF por número exacto
  const { data: ofResult, isLoading: ofLoading } = useManufacturingOrders(
    submittedOf ? { of_number: submittedOf } : undefined
  )
  const ofList: OfItem[] = Array.isArray(ofResult) ? ofResult : ((ofResult as Record<string, unknown> | undefined)?.items as OfItem[]) || []
  const activeOf = ofList.find((o) => o.of_number === submittedOf)

  // Obtener componentes de la OF activa
  const { data: componentsData, isLoading: componentsLoading } = useOFComponents(activeOf?.id ?? '')
  const components = normalizeApiList<OfComponent>(componentsData)

  // Auto-selecciónar primer componente activo si solo hay uno.
  // `components` se reconstruye con normalizeApiList cada render (referencia
  // nueva), por lo que anadir `components` al array crearia un bucle. Las
  // dependencias `components.length` y `activeOf?.id` (primitivos) ya capturan
  // todos los cambios relevantes.
  useEffect(() => {
    if (components.length === 1) {
      setSelectedLineId(components[0].id)
    } else {
      setSelectedLineId(null)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [components.length, activeOf?.id])

  const selectedComponent = components.find(c => c.id === selectedLineId)

  const handleScanOf = (e: React.FormEvent) => {
    e.preventDefault()
    setSubmittedOf(searchOf.trim().toUpperCase())
    setSelectedLineId(null)
  }

  return (
    <div className="min-h-screen bg-gray-900 text-gray-100 flex flex-col">
      {/* ── HEADER ── */}
      <header className="flex items-center justify-between px-6 py-4 border-b border-gray-800">
        {/* Logo */}
        <div className="flex items-center gap-3">
          <div className="bg-paver-blue p-2 rounded-xl">
            <Factory size={28} className="text-white" />
          </div>
          <div>
            <h1 className="text-xl font-black tracking-tighter text-white">
              PAVER <span className="text-paver-blue">PLANT</span>
              <span className="text-xs bg-gray-700 px-2 py-0.5 rounded ml-2">v27</span>
            </h1>
            <p className="text-[10px] text-gray-600 dark:text-gray-300 uppercase tracking-widest font-bold">
              {t('plantKiosk.subtitle')}
            </p>
          </div>
        </div>

        {/* Operario + Reloj */}
        <div className="flex items-center gap-8">
          <div className="text-right">
            <p className="text-xs text-gray-600 dark:text-gray-300 uppercase font-bold">{t('plantKiosk.operator')}</p>
            <p className={clsx(
              'font-black text-lg',
              user ? 'text-green-400' : 'text-red-400 animate-pulse'
            )}>
              {user ? user.full_name || user.employee_code : t('plantKiosk.unidentified')}
            </p>
          </div>
          <div className="h-10 w-px bg-gray-700" />
          <LiveClock />
        </div>
      </header>

      {/* ── MAIN ── */}
      <main className="flex-1 grid grid-cols-1 lg:grid-cols-12 gap-0 overflow-hidden">

        {/* ── COLUMNA IZQUIERDA: Escáner OF + info + componentes ── */}
        <aside className="lg:col-span-4 border-r border-gray-800 p-5 space-y-5 overflow-y-auto">

          {/* Escáner OF */}
          <section>
            <p className="text-xs text-gray-600 dark:text-gray-300 uppercase font-bold mb-3 flex items-center gap-2">
              <Scan size={14} /> {t('plantKiosk.scanPlaceholder')}
            </p>
            <form onSubmit={handleScanOf} className="relative">
              <input
                type="text"
                value={searchOf}
                onChange={e => setSearchOf(e.target.value.toUpperCase())}
                placeholder={t('plantKiosk.scanPlaceholder')}
                className="w-full bg-gray-800 border-2 border-gray-700 focus:border-paver-blue rounded-xl px-4 py-4 text-2xl font-mono outline-none transition-all"
                autoFocus
              />
              <button type="submit" className="absolute right-3 top-1/2 -translate-y-1/2 bg-paver-blue hover:bg-paver-blue/80 p-2 rounded-lg transition-colors" aria-label={t('plantKioskView.searchLabel')}>
                <Search size={18} />
              </button>
            </form>
          </section>

          {/* Loading OF */}
          {submittedOf && ofLoading && (
            <div className="flex items-center justify-center py-8">
              <Loader2 size={32} className="animate-spin text-paver-blue" />
              <span className="ml-3 text-gray-500 dark:text-gray-400 text-lg">{t('plantKiosk.searching')}</span>
            </div>
          )}

          {/* OF no encontrada */}
          {submittedOf && !activeOf && !ofLoading && (
            <div className="bg-red-900/20 border border-red-800 p-4 rounded-xl flex items-center gap-3 text-red-300">
              <AlertCircle size={18} className="flex-shrink-0" />
              <p className="text-sm">OF <span className="font-mono font-bold">{submittedOf}</span> no encontrada.</p>
            </div>
          )}

          {/* Info OF */}
          {activeOf && (
            <section className="bg-gray-800 rounded-2xl p-5 border-l-4 border-paver-blue">
              <div className="flex justify-between items-start mb-4">
                <h2 className="text-3xl font-black">{activeOf.of_number}</h2>
                <span className={clsx(
                  'px-3 py-1 rounded-full text-xs font-bold uppercase',
                  activeOf.status === 'in_progress' ? 'bg-green-500/20 text-green-400' :
                  activeOf.status === 'completed'   ? 'bg-gray-500/20 text-gray-500 dark:text-gray-400' :
                                                      'bg-yellow-500/20 text-yellow-400'
                )}>
                  {activeOf.status}
                </span>
              </div>
              <div className="space-y-2 text-sm">
                <div className="flex justify-between border-b border-gray-700 pb-1.5">
                  <span className="text-gray-500 dark:text-gray-400">{t('plantKiosk.die')}</span>
                  <span className="font-mono font-bold text-paver-blue">{activeOf.die_number ?? '—'}</span>
                </div>
                <div className="flex justify-between border-b border-gray-700 pb-1.5">
                  <span className="text-gray-500 dark:text-gray-400">{t('plantKiosk.partNumber')}</span>
                  <span className="font-bold">{activeOf.part_number ?? '—'}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-gray-500 dark:text-gray-400">{t('plantKiosk.batch')}</span>
                  <span className="font-bold">{activeOf.batch_size ?? '—'} uds</span>
                </div>
              </div>
            </section>
          )}

          {/* Loading components */}
          {activeOf && componentsLoading && (
            <div className="flex items-center justify-center py-6">
              <Loader2 size={24} className="animate-spin text-paver-blue" />
              <span className="ml-2 text-gray-500 dark:text-gray-400">{t('plantKiosk.loadingComponents')}</span>
            </div>
          )}

          {/* Selector de componente */}
          {activeOf && !componentsLoading && components.length > 1 && (
            <section>
              <p className="text-xs text-gray-600 dark:text-gray-300 uppercase font-bold mb-3">
                {t('plantKiosk.selectComponent')} - {components.length}
              </p>
              <div className="space-y-2">
                {components.map((c) => (
                  <button
                    key={c.id}
                    onClick={() => setSelectedLineId(c.id)}
                    className={clsx(
                      'w-full text-left px-4 py-3 rounded-xl border-2 transition-all flex items-center justify-between',
                      selectedLineId === c.id
                        ? 'border-paver-blue bg-paver-blue/10 text-white'
                        : 'border-gray-700 bg-gray-800 text-gray-300 hover:border-gray-600'
                    )}
                  >
                    <div>
                      <p className="font-bold text-sm">{c.position_code ?? `Componente ${c.sequence}`}</p>
                      <p className="text-xs text-gray-600 dark:text-gray-300">{c.revisión_code ?? c.component_category ?? ''}</p>
                    </div>
                    <ChevronRight size={16} className={selectedLineId === c.id ? 'text-paver-blue' : 'text-gray-600'} />
                  </button>
                ))}
              </div>
            </section>
          )}

          {/* Sin componentes */}
          {activeOf && components.length === 0 && (
            <div className="text-center py-6 text-gray-600 text-sm">
              {t('plantKiosk.noComponents')}
            </div>
          )}
        </aside>

        {/* ── COLUMNA DERECHA: Fichaje de fases ── */}
        <section className="lg:col-span-8 p-5 overflow-y-auto">
          {selectedLineId && activeOf ? (
            <KioskPhasePanel
              ofId={activeOf.id}
              lineId={selectedLineId}
              componentName={selectedComponent?.position_code ?? selectedComponent?.component_category}
            />
          ) : activeOf && components.length > 1 ? (
            <div className="h-full flex flex-col items-center justify-center text-gray-600">
              <ChevronRight size={48} className="opacity-20 mb-4 rotate-180" />
              <p className="text-lg font-medium">{t('plantKiosk.selectComponentMsg')}</p>
              <p className="text-sm">{t('plantKiosk.toViewPhases')}</p>
            </div>
          ) : (
            <div className="h-full flex flex-col items-center justify-center text-gray-700">
              <Factory size={72} className="opacity-10 mb-5" />
              <p className="text-xl font-medium">{t('plantKiosk.scanPrompt')}</p>
              <p className="text-sm mt-1">{t('plantKiosk.scanPromptSub')}</p>
            </div>
          )}
        </section>
      </main>

      {/* ── FOOTER ── */}
      <footer className="border-t border-gray-800 px-6 py-2 flex justify-between items-center">
        <span className="text-[10px] text-gray-700 uppercase tracking-widest font-bold">
          PaverBD · MES · Perpetual Digital Excellence
        </span>
        <span className="text-[10px] text-gray-700 font-mono">v27</span>
      </footer>
    </div>
  )
}
