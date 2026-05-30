/**
 * PgoWidget.tsx - PaverBD
 * Sprint 3 / M-20
 *
 * Widget de reconocimiento PGO para el portal de inicio.
 * Muestra:
 *  - Operario del mes (más horas sin NCR)
 *  - Mejor calidad (menos quality_flags)
 *  - Mayor aportación Know-How (más entries en knowledge)
 *  - Badges recientes del equipo
 */
import { usePgoRankings } from '../hooks/useApi'
import {
  Trophy, Star, BookOpen, Award, User, Loader2,
} from 'lucide-react'

interface PgoOperatorRank {
  full_name?: string
  hours?: number
  total_hours?: number
  ncr_count?: number
  flag_count?: number
  entries?: number
  entries_count?: number
}

interface PgoBadge {
  id: string | number
  full_name: string
  badge_name: string
  reason?: string
}

interface PgoRankingsData {
  best_operator?: PgoOperatorRank
  best_quality?: PgoOperatorRank
  best_knowhow?: PgoOperatorRank
  recent_badges?: PgoBadge[]
}

export default function PgoWidget() {
  const { data, isLoading, isError } = usePgoRankings()

  const d = data as PgoRankingsData | undefined

  if (isLoading) {
    return (
      <div className="bg-white rounded-xl border border-gray-100 shadow-sm p-6">
        <div className="flex items-center justify-center py-8">
          <Loader2 className="w-6 h-6 text-paver-gold animate-spin" />
        </div>
      </div>
    )
  }

  if (isError || !d) {
    return null // No mostrar nada si no hay datos
  }

  const bestOperator = d.best_operator
  const bestQuality = d.best_quality
  const bestKnowhow = d.best_knowhow
  const recentBadges: PgoBadge[] = d.recent_badges || []

  // Si no hay datos PGO, no mostrar
  if (!bestOperator && !bestQuality && !bestKnowhow && recentBadges.length === 0) {
    return null
  }

  return (
    <div className="bg-gradient-to-br from-paver-gold/5 to-amber-50 rounded-xl border border-paver-gold/20 shadow-sm p-6">
      {/* Header */}
      <div className="flex items-center gap-2 mb-4">
        <div className="w-8 h-8 bg-paver-gold/20 rounded-lg flex items-center justify-center">
          <Trophy size={18} className="text-paver-gold" />
        </div>
        <div>
          <h2 className="text-sm font-bold text-gray-800 uppercase tracking-wider">
            Reconocimiento PGO
          </h2>
          <p className="text-[10px] text-gray-500 dark:text-gray-400">Último mes</p>
        </div>
      </div>

      {/* Rankings grid */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 mb-4">
        {/* Operario del mes */}
        {bestOperator && (
          <div className="bg-white rounded-lg border border-gray-100 p-4">
            <div className="flex items-center gap-2 mb-2">
              <div className="w-7 h-7 bg-amber-100 rounded-full flex items-center justify-center">
                <Star size={14} className="text-amber-600" />
              </div>
              <span className="text-[10px] font-bold text-amber-600 uppercase tracking-wider">
                Operario del Mes
              </span>
            </div>
            <div className="flex items-center gap-2">
              <div className="w-8 h-8 bg-paver-blue/10 rounded-full flex items-center justify-center">
                <User size={16} className="text-paver-blue" />
              </div>
              <div className="min-w-0">
                <p className="text-sm font-semibold text-gray-800 truncate">
                  {bestOperator.full_name}
                </p>
                <p className="text-[10px] text-gray-500 dark:text-gray-400">
                  {bestOperator.total_hours?.toFixed(1)}h sin NCR
                </p>
              </div>
            </div>
          </div>
        )}

        {/* Mejor calidad */}
        {bestQuality && (
          <div className="bg-white rounded-lg border border-gray-100 p-4">
            <div className="flex items-center gap-2 mb-2">
              <div className="w-7 h-7 bg-green-100 rounded-full flex items-center justify-center">
                <Trophy size={14} className="text-green-600" />
              </div>
              <span className="text-[10px] font-bold text-green-600 uppercase tracking-wider">
                Mejor Calidad
              </span>
            </div>
            <div className="flex items-center gap-2">
              <div className="w-8 h-8 bg-green-50 rounded-full flex items-center justify-center">
                <User size={16} className="text-green-600" />
              </div>
              <div className="min-w-0">
                <p className="text-sm font-semibold text-gray-800 truncate">
                  {bestQuality.full_name}
                </p>
                <p className="text-[10px] text-gray-500 dark:text-gray-400">
                  {bestQuality.flag_count} flags calidad
                </p>
              </div>
            </div>
          </div>
        )}

        {/* Mayor aportacion Know-How */}
        {bestKnowhow && (
          <div className="bg-white rounded-lg border border-gray-100 p-4">
            <div className="flex items-center gap-2 mb-2">
              <div className="w-7 h-7 bg-blue-100 rounded-full flex items-center justify-center">
                <BookOpen size={14} className="text-blue-600" />
              </div>
              <span className="text-[10px] font-bold text-blue-600 uppercase tracking-wider">
                Mayor Aportación
              </span>
            </div>
            <div className="flex items-center gap-2">
              <div className="w-8 h-8 bg-blue-50 rounded-full flex items-center justify-center">
                <User size={16} className="text-blue-600" />
              </div>
              <div className="min-w-0">
                <p className="text-sm font-semibold text-gray-800 truncate">
                  {bestKnowhow.full_name}
                </p>
                <p className="text-[10px] text-gray-500 dark:text-gray-400">
                  {bestKnowhow.entries_count} aportaciones
                </p>
              </div>
            </div>
          </div>
        )}
      </div>

      {/* Badges recientes */}
      {recentBadges.length > 0 && (
        <div>
          <h3 className="text-[10px] font-bold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-2">
            Badges Recientes
          </h3>
          <div className="flex flex-wrap gap-2">
            {recentBadges.map((badge) => (
              <div
                key={badge.id}
                className="flex items-center gap-1.5 bg-white rounded-full border border-gray-100 px-3 py-1"
                title={badge.reason || ''}
              >
                <Award size={12} className="text-paver-gold flex-shrink-0" />
                <span className="text-[11px] font-medium text-gray-700 truncate max-w-[120px]">
                  {badge.full_name}
                </span>
                <span className="text-[10px] text-gray-500 dark:text-gray-400">
                  {badge.badge_name}
                </span>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  )
}
