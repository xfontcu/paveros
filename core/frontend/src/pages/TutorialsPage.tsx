/**
 * TutorialsPage.tsx - PaverBD
 * Lists all available interactive tutorials as cards.
 * Click to start a tutorial with step-by-step overlay.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import {
  BookOpen, CheckCircle, Play, RotateCcw, Loader2, ChevronDown,
  Home, ClipboardList, Wrench, Gauge, Package, Bot, Shield, Cog,
  BarChart3, Award,
  type LucideIcon,
} from 'lucide-react'
import api from '../services/api'
import { useTutorial } from '../contexts/TutorialContext'

interface TutorialStep {
  title: string
  description: string
  highlight?: string
  navigate?: string
  action?: 'click' | 'observe'
  position?: 'top' | 'bottom' | 'left' | 'right' | 'center'
  delay?: number
}

interface Tutorial {
  id: number
  tutorial_key: string
  title: string
  description: string
  target_page: string | null
  target_role: string | null
  total_steps: number
  steps: TutorialStep[]
  current_step: number
  is_completed: boolean
  completed_at: string | null
  started_at: string | null
}

const TUTORIAL_ICONS: Record<string, LucideIcon> = {
  primer_acceso: Home,
  crear_ot: ClipboardList,
  consultar_troquel: Wrench,
  usar_kiosco: Gauge,
  gestionar_recambios: Package,
  mantenimiento_troquel: Cog,
  reaprovisionamiento: BarChart3,
  certificados_calidad: Shield,
  prediccion_desgaste: Award,
  automatizacion_bd: Bot,
}

const TUTORIAL_COLORS: Record<string, string> = {
  primer_acceso: 'from-blue-500 to-blue-600',
  crear_ot: 'from-amber-500 to-amber-600',
  consultar_troquel: 'from-indigo-500 to-indigo-600',
  usar_kiosco: 'from-emerald-500 to-emerald-600',
  gestionar_recambios: 'from-violet-500 to-violet-600',
  mantenimiento_troquel: 'from-orange-500 to-orange-600',
  reaprovisionamiento: 'from-teal-500 to-teal-600',
  certificados_calidad: 'from-rose-500 to-rose-600',
  prediccion_desgaste: 'from-cyan-500 to-cyan-600',
  automatizacion_bd: 'from-[#c8a96e] to-amber-600',
}

export default function TutorialsPage() {
  const { t } = useTranslation()
  const [expandedIds, setExpandedIds] = useState<number[]>([])
  const queryClient = useQueryClient()
  const { startTutorial } = useTutorial()

  const toggleExpanded = (id: number) => {
    setExpandedIds(prev => prev.includes(id) ? prev.filter(x => x !== id) : [...prev, id])
  }

  const { data, isLoading } = useQuery({
    queryKey: ['tutorials'],
    queryFn: async () => {
      const res = await api.get('/tutorials')
      return res.data
    },
  })

  const tutorials: Tutorial[] = data?.tutorials || []
  const completedCount = tutorials.filter(t => t.is_completed).length

  const handleStart = (tutorial: Tutorial) => {
    startTutorial(tutorial)
  }

  const handleReset = async (tutorial: Tutorial) => {
    try {
      await api.post(`/tutorials/${tutorial.id}/reset`)
      queryClient.invalidateQueries({ queryKey: ['tutorials'] })
    } catch { /* silent */ }
  }

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-[50vh]">
        <Loader2 className="w-8 h-8 text-[#c8a96e] animate-spin" />
      </div>
    )
  }

  return (
    <div className="max-w-5xl mx-auto">
      {/* Header */}
      <div className="mb-8">
        <div className="flex items-center gap-3 mb-2">
          <div className="w-12 h-12 bg-[#c8a96e]/10 rounded-xl flex items-center justify-center">
            <BookOpen size={24} className="text-[#c8a96e]" />
          </div>
          <div>
            <h1 className="text-2xl font-bold text-gray-900">{t('tutorials.title')}</h1>
            <p className="text-sm text-gray-600 dark:text-gray-300">
              {t('tutorials.subtitle')}
            </p>
          </div>
        </div>

        {/* Progress summary */}
        <div className="mt-4 flex items-center gap-4">
          <div className="flex-1 h-2 bg-gray-100 rounded-full overflow-hidden">
            <div
              className="h-full bg-gradient-to-r from-[#c8a96e] to-amber-500 transition-all duration-500"
              style={{ width: tutorials.length > 0 ? `${(completedCount / tutorials.length) * 100}%` : '0%' }}
            />
          </div>
          <span className="text-sm text-gray-600 dark:text-gray-300 font-medium whitespace-nowrap">
            {completedCount} / {tutorials.length} {t('tutorials.completed')}
          </span>
        </div>
      </div>

      {/* Tutorial cards */}
      {tutorials.length === 0 ? (
        <div className="text-center py-16 bg-gray-50 rounded-2xl border border-gray-100">
          <BookOpen size={40} className="text-gray-300 mx-auto mb-3" />
          <p className="text-gray-500 dark:text-gray-400">{t('tutorials.noTutorials')}</p>
          <p className="text-xs text-gray-300 mt-1">{t('tutorials.runMigration')}</p>
        </div>
      ) : (
        <div className="space-y-2">
          {tutorials.map(tutorial => {
            const Icon = TUTORIAL_ICONS[tutorial.tutorial_key] || BookOpen
            const gradient = TUTORIAL_COLORS[tutorial.tutorial_key] || 'from-gray-500 to-gray-600'
            const progress = tutorial.total_steps > 0
              ? Math.round((tutorial.current_step / tutorial.total_steps) * 100)
              : 0
            const isOpen = expandedIds.includes(tutorial.id)

            return (
              <div
                key={tutorial.id}
                className={`bg-white rounded-xl border-2 overflow-hidden transition-all duration-200 ${
                  tutorial.is_completed
                    ? 'border-green-200'
                    : tutorial.started_at
                    ? 'border-[#c8a96e]/30'
                    : 'border-gray-100'
                }`}
              >
                {/* Collapsible header */}
                <button
                  onClick={() => toggleExpanded(tutorial.id)}
                  className={`w-full bg-gradient-to-r ${gradient} px-5 py-3 flex items-center gap-3 text-left transition-all`}
                >
                  <Icon size={22} className="text-white/90 flex-shrink-0" />
                  <div className="flex-1 min-w-0">
                    <h3 className="text-white font-bold text-sm truncate">{tutorial.title}</h3>
                    <p className="text-white/60 text-[11px]">{tutorial.total_steps} {t('tutorials.steps')}</p>
                  </div>
                  <div className="flex items-center gap-2 flex-shrink-0">
                    {tutorial.is_completed && (
                      <span className="flex items-center gap-1 text-[10px] bg-white/20 text-white px-2 py-0.5 rounded-full">
                        <CheckCircle size={10} /> {t('tutorials.completed')}
                      </span>
                    )}
                    {tutorial.started_at && !tutorial.is_completed && (
                      <span className="text-[10px] bg-white/20 text-white px-2 py-0.5 rounded-full">
                        {progress}%
                      </span>
                    )}
                    <ChevronDown size={16} className={`text-white/70 transition-transform duration-200 ${isOpen ? 'rotate-180' : ''}`} />
                  </div>
                </button>

                {/* Expandable body */}
                {isOpen && (
                  <div className="px-5 py-4">
                    <p className="text-sm text-gray-600 dark:text-gray-300 mb-4">{tutorial.description}</p>

                    {/* Progress bar */}
                    {tutorial.started_at && !tutorial.is_completed && (
                      <div className="mb-4">
                        <div className="flex items-center justify-between text-[10px] text-gray-500 dark:text-gray-400 mb-1">
                          <span>{t('tutorials.progress')}</span>
                          <span>{progress}%</span>
                        </div>
                        <div className="h-1.5 bg-gray-100 rounded-full overflow-hidden">
                          <div
                            className="h-full bg-[#c8a96e] rounded-full transition-all"
                            style={{ width: `${progress}%` }}
                          />
                        </div>
                      </div>
                    )}

                    {/* Steps list */}
                    {tutorial.steps && tutorial.steps.length > 0 && (
                      <div className="mb-4 space-y-1">
                        {tutorial.steps.map((step, idx) => (
                          <div key={idx} className={`flex items-start gap-2 text-xs py-1 ${
                            idx < tutorial.current_step ? 'text-green-500' : idx === tutorial.current_step ? 'text-[#c8a96e] font-medium' : 'text-gray-500 dark:text-gray-400'
                          }`}>
                            <span className={`w-5 h-5 flex-shrink-0 flex items-center justify-center rounded-full text-[10px] font-bold ${
                              idx < tutorial.current_step ? 'bg-green-100 text-green-600' : idx === tutorial.current_step ? 'bg-[#c8a96e]/15 text-[#c8a96e]' : 'bg-gray-100 text-gray-500 dark:text-gray-400'
                            }`}>
                              {idx < tutorial.current_step ? <CheckCircle size={10} /> : idx + 1}
                            </span>
                            <span className="pt-0.5">{step.title}</span>
                          </div>
                        ))}
                      </div>
                    )}

                    {/* Role badge */}
                    {tutorial.target_role && (
                      <span className="inline-block text-[10px] bg-gray-100 text-gray-600 dark:text-gray-300 px-2 py-0.5 rounded-full mb-3">
                        {tutorial.target_role}
                      </span>
                    )}

                    {/* Actions */}
                    <div className="flex items-center gap-2">
                      <button
                        onClick={() => handleStart(tutorial)}
                        className={`flex-1 flex items-center justify-center gap-1.5 px-3 py-2 text-sm font-medium rounded-lg transition-colors ${
                          tutorial.is_completed
                            ? 'bg-green-50 text-green-600 hover:bg-green-100'
                            : tutorial.started_at
                            ? 'bg-[#c8a96e] text-white hover:bg-[#b89a5e]'
                            : 'bg-gray-900 text-white hover:bg-gray-800'
                        }`}
                      >
                        <Play size={14} />
                        {tutorial.is_completed
                          ? t('tutorials.repeat')
                          : tutorial.started_at
                          ? t('tutorials.continue')
                          : t('tutorials.start')}
                      </button>
                      {tutorial.started_at && (
                        <button
                          onClick={() => handleReset(tutorial)}
                          className="p-2 text-gray-500 dark:text-gray-400 hover:text-gray-600 hover:bg-gray-100 rounded-lg transition-colors"
                          title={t('tutorials.resetProgress')}
                        >
                          <RotateCcw size={14} />
                        </button>
                      )}
                    </div>
                  </div>
                )}
              </div>
            )
          })}
        </div>
      )}

    </div>
  )
}
