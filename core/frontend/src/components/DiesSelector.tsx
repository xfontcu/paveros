/**
 * DiesSelector Component
 * Selector de Troqueles integrado con AuthContext + RLS + i18n
 *
 * Carga la lista de dies desde GET /dies/ con RLS automático (company_id del JWT).
 * El backend filtra por company_id del usuario autenticado vía cookie httpOnly.
 */

import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { ChevronDown, Search, AlertTriangle, Loader2, CheckCircle } from 'lucide-react'
import { useAuth } from '../contexts/AuthContext'
import { diesApi } from '../api/dies/diesApi'
import { logger } from '../utils/logger'
import type { Die } from '../services/types'

// ---------- Tipos ----------

export interface DiesSelectorProps {
  /** Callback al seleccionar un troquel. Recibe el die_id (UUID) y el objeto Die completo. */
  onDieSelect: (die_id: string, die: Die) => void
  /** Si false, el selector queda en modo lectura (disabled). */
  allowEdit?: boolean
  /** ID del troquel preseleccionado (controlado desde fuera). */
  selectedDieId?: string | null
  /** Modo compacto: muestra solo un <select> nativo en lugar del panel expandible. */
  compact?: boolean
  /** Clases CSS adicionales para el contenedor raíz. */
  className?: string
}

// ---------- Helpers ----------

/** Formatea un troquel en modo legible: [M-2027] - Descripción */
function formatDieLabel(die: Die): string {
  const number = die.die_number || '?'
  // description puede venir como campo libre o puede construirse desde process_type_name
  const description =
    (die as Die & { description?: string }).description ||
    die.process_type_name ||
    ''
  return description
    ? `[${number}] - ${description}`
    : `[${number}]`
}

/** Badge de status de troquel con color semántico. */
function StatusBadge({ status }: { status: string }) {
  const colorMap: Record<string, string> = {
    active:        'bg-green-100 text-green-700 border-green-200',
    design:        'bg-blue-100 text-blue-700 border-blue-200',
    manufacturing: 'bg-yellow-100 text-yellow-700 border-yellow-200',
    maintenance:   'bg-orange-100 text-orange-700 border-orange-200',
    retired:       'bg-gray-100 text-gray-600 border-gray-200',
    scrapped:      'bg-red-100 text-red-600 border-red-200',
  }
  const cls = colorMap[status] ?? 'bg-gray-100 text-gray-600 border-gray-200'
  return (
    <span className={`inline-block text-[10px] font-semibold px-1.5 py-0.5 rounded border ${cls}`}>
      {status.toUpperCase()}
    </span>
  )
}

// ---------- Componente principal ----------

export const DiesSelector: React.FC<DiesSelectorProps> = ({
  onDieSelect,
  allowEdit = true,
  selectedDieId = null,
  compact = false,
  className = '',
}) => {
  const { t } = useTranslation()
  const { user } = useAuth()

  const [dies, setDies] = useState<Die[]>([])
  const [filteredDies, setFilteredDies] = useState<Die[]>([])
  const [selectedDie, setSelectedDie] = useState<Die | null>(null)
  const [searchQuery, setSearchQuery] = useState('')
  const [isLoading, setIsLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [isOpen, setIsOpen] = useState(false)

  // Carga de dies desde el backend (RLS aplicado por cookie JWT en backend)
  const loadDies = useCallback(async () => {
    if (!user) return
    setIsLoading(true)
    setError(null)
    try {
      // GET /dies/ — RLS automático: backend filtra por company_id del JWT
      const result = await diesApi.list({ status: 'active' })
      const list: Die[] = Array.isArray(result)
        ? result
        : (result as { items?: Die[] })?.items ?? []

      // Defensa en profundidad: filtrar deleted_at y company_id en frontend
      const currentCompanyId = user.company_id
      const original = list.length
      const safe = list.filter(
        (d) =>
          !(d as Die & { deleted_at?: string }).deleted_at &&
          (!d.company_id || d.company_id === currentCompanyId)
      )
      if (safe.length < original) {
        logger.warn(
          `[SECURITY][DiesSelector] Backend devolvió ${original - safe.length} registros fuera de empresa`
        )
      }

      setDies(safe)
      setFilteredDies(safe)
    } catch (err) {
      logger.error('[DiesSelector] Error cargando troqueles:', err)
      setError(t('common.errorLoading', 'Error al cargar troqueles'))
    } finally {
      setIsLoading(false)
    }
  }, [user, t])

  // Carga inicial
  useEffect(() => {
    loadDies()
  }, [loadDies])

  // Sincronizar selección controlada desde el padre
  useEffect(() => {
    if (selectedDieId && dies.length > 0) {
      const found = dies.find((d) => d.id === selectedDieId) ?? null
      setSelectedDie(found)
    } else if (!selectedDieId) {
      setSelectedDie(null)
    }
  }, [selectedDieId, dies])

  // Filtrado por búsqueda (die_number o process_type_name)
  useEffect(() => {
    const q = searchQuery.trim().toLowerCase()
    if (!q) {
      setFilteredDies(dies)
      return
    }
    setFilteredDies(
      dies.filter(
        (d) =>
          d.die_number?.toLowerCase().includes(q) ||
          d.process_type_name?.toLowerCase().includes(q) ||
          (d as Die & { description?: string }).description?.toLowerCase().includes(q)
      )
    )
  }, [searchQuery, dies])

  const handleSelect = (die: Die) => {
    setSelectedDie(die)
    setIsOpen(false)
    setSearchQuery('')
    onDieSelect(die.id, die)
  }

  // ---------- Modo compacto: <select> nativo ----------
  if (compact) {
    return (
      <div className={`${className}`}>
        <label className="block text-xs font-semibold text-gray-700 mb-1">
          {t('dieList.title', 'Troquel')}
        </label>
        <select
          value={selectedDie?.id ?? ''}
          disabled={!allowEdit || isLoading}
          onChange={(e) => {
            const die = dies.find((d) => d.id === e.target.value)
            if (die) handleSelect(die)
          }}
          className="w-full px-3 py-2 text-sm border border-gray-300 rounded focus:ring-2 focus:ring-blue-500 disabled:bg-gray-100 disabled:cursor-not-allowed"
        >
          <option value="">{isLoading ? t('common.loading', 'Cargando...') : t('dieList.searchPlaceholder', 'Seleccionar troquel...')}</option>
          {filteredDies.map((die) => (
            <option key={die.id} value={die.id}>
              {formatDieLabel(die)}
            </option>
          ))}
        </select>
        {error && (
          <p className="text-xs text-red-600 mt-1 flex items-center gap-1">
            <AlertTriangle size={11} />
            {error}
          </p>
        )}
      </div>
    )
  }

  // ---------- Modo expandible (panel) ----------
  return (
    <div className={`bg-white rounded-lg border border-gray-200 shadow-sm ${className}`}>
      {/* Cabecera */}
      <div className="px-4 py-3 border-b border-gray-100">
        <h3 className="text-sm font-bold text-gray-900">
          {t('dieList.title', 'Troqueles')}
        </h3>
        {user && (
          <p className="text-[10px] text-gray-500 mt-0.5">
            {t('cascade.rlsAutomatic', 'RLS automático')} &mdash; {t('cascade.company', 'Empresa')} {user.company_id}
          </p>
        )}
      </div>

      {/* Error */}
      {error && (
        <div className="mx-4 mt-3 flex items-center gap-2 text-xs text-red-600 bg-red-50 border border-red-200 rounded px-3 py-2">
          <AlertTriangle size={13} />
          {error}
          <button
            onClick={loadDies}
            className="ml-auto text-red-700 underline text-[11px] hover:no-underline"
          >
            {t('common.retry', 'Reintentar')}
          </button>
        </div>
      )}

      {/* Selección actual */}
      <div className="px-4 py-3 space-y-3">
        <div>
          <label className="block text-xs font-semibold text-gray-700 mb-2">
            {t('dieDetail.informacionDelTroquel', 'Troquel seleccionado')}
          </label>

          {selectedDie ? (
            <div className="flex items-center justify-between px-3 py-2.5 bg-blue-50 border border-blue-200 rounded text-sm">
              <div>
                <span className="font-mono font-semibold text-blue-800 text-sm">
                  {selectedDie.die_number}
                </span>
                {selectedDie.process_type_name && (
                  <span className="text-gray-600 text-xs ml-2">
                    — {selectedDie.process_type_name}
                  </span>
                )}
                <div className="mt-0.5">
                  <StatusBadge status={selectedDie.status} />
                </div>
              </div>
              {allowEdit && (
                <button
                  onClick={() => {
                    setSelectedDie(null)
                    setIsOpen(true)
                  }}
                  className="text-xs text-blue-600 hover:text-blue-800 underline ml-3 flex-shrink-0"
                >
                  {t('common.change', 'Cambiar')}
                </button>
              )}
            </div>
          ) : (
            <button
              onClick={() => allowEdit && setIsOpen((prev) => !prev)}
              disabled={!allowEdit || isLoading}
              className={`
                w-full flex items-center justify-between px-3 py-2.5 text-sm border rounded
                ${allowEdit
                  ? 'border-gray-300 hover:border-blue-400 hover:bg-gray-50 cursor-pointer text-gray-700'
                  : 'border-gray-200 bg-gray-50 cursor-not-allowed text-gray-400'}
              `}
            >
              <span>
                {isLoading
                  ? t('common.loading', 'Cargando troqueles...')
                  : t('dieList.searchPlaceholder', 'Seleccionar troquel...')}
              </span>
              {isLoading ? (
                <Loader2 size={15} className="animate-spin text-gray-400" />
              ) : (
                <ChevronDown
                  size={15}
                  className={`text-gray-400 transition-transform ${isOpen ? 'rotate-180' : ''}`}
                />
              )}
            </button>
          )}
        </div>

        {/* Panel desplegable de búsqueda y selección */}
        {isOpen && allowEdit && (
          <div className="border border-gray-200 rounded-lg overflow-hidden shadow-md">
            {/* Buscador */}
            <div className="px-3 py-2 bg-gray-50 border-b border-gray-200">
              <div className="relative">
                <Search size={13} className="absolute left-2.5 top-1/2 -translate-y-1/2 text-gray-400" />
                <input
                  autoFocus
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  placeholder={t('dieList.buscarTroquel', 'Buscar troquel...')}
                  className="w-full pl-7 pr-3 py-1.5 text-sm border border-gray-300 rounded focus:outline-none focus:ring-2 focus:ring-blue-500"
                />
              </div>
            </div>

            {/* Lista de troqueles */}
            <ul className="max-h-64 overflow-y-auto divide-y divide-gray-100">
              {isLoading && (
                <li className="flex items-center justify-center gap-2 py-6 text-sm text-gray-500">
                  <Loader2 size={15} className="animate-spin" />
                  {t('common.loading', 'Cargando...')}
                </li>
              )}

              {!isLoading && filteredDies.length === 0 && (
                <li className="py-6 text-center text-sm text-gray-500">
                  {searchQuery
                    ? t('dieList.empty', 'No se encontraron troqueles')
                    : t('dieList.empty', 'No hay troqueles disponibles')}
                </li>
              )}

              {!isLoading &&
                filteredDies.map((die) => {
                  const isSelected = selectedDie?.id === die.id
                  return (
                    <li key={die.id}>
                      <button
                        onClick={() => handleSelect(die)}
                        className={`
                          w-full text-left px-4 py-2.5 flex items-center justify-between gap-3
                          hover:bg-blue-50 transition-colors
                          ${isSelected ? 'bg-blue-50' : 'bg-white'}
                        `}
                      >
                        <div className="min-w-0">
                          <div className="flex items-center gap-2">
                            <span className="font-mono font-semibold text-sm text-gray-900">
                              {die.die_number}
                            </span>
                            <StatusBadge status={die.status} />
                          </div>
                          {die.process_type_name && (
                            <p className="text-xs text-gray-500 truncate mt-0.5">
                              {die.process_type_name}
                            </p>
                          )}
                          {die.press_line_name && (
                            <p className="text-[10px] text-gray-400 truncate">
                              {die.press_line_name}
                            </p>
                          )}
                        </div>
                        {isSelected && (
                          <CheckCircle size={15} className="text-blue-500 flex-shrink-0" />
                        )}
                      </button>
                    </li>
                  )
                })}
            </ul>

            {/* Pie: contador de resultados */}
            {!isLoading && filteredDies.length > 0 && (
              <div className="px-3 py-1.5 bg-gray-50 border-t border-gray-200 text-[10px] text-gray-500">
                {filteredDies.length === dies.length
                  ? t('common.total', '{{count}} troqueles', { count: dies.length })
                  : t('common.filtered', '{{filtered}} de {{total}}', {
                      filtered: filteredDies.length,
                      total: dies.length,
                    })}
              </div>
            )}
          </div>
        )}
      </div>

      {/* Info RLS */}
      <div className="px-4 py-2 border-t border-gray-100 bg-gray-50">
        <p className="text-[10px] text-gray-400">
          RLS: company_id = {user?.company_id ?? '—'} &nbsp;|&nbsp; {dies.length} {t('dieList.title', 'troqueles').toLowerCase()} {t('common.loaded', 'cargados')}
        </p>
      </div>
    </div>
  )
}

export default DiesSelector
