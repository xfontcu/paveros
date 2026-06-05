/**
 * useI18nOverrides — Hook global para overrides de labels multiidioma
 * ════════════════════════════════════════════════════════════════════
 *
 * Carga /api/v1/i18n/overrides?language_code=<actual> una vez por idioma
 * y cachea en memoria. Expone:
 *   - resolveLabel(entityType, fieldKey, fallback): devuelve el texto custom
 *     si existe override en el idioma activo, sino fallback.
 *   - saveOverride(entityType, fieldKey, newLabel): upsert y refresh.
 *   - refresh(): fuerza recarga del idioma actual.
 *
 * Uso:
 *   const { resolveLabel, saveOverride } = useI18nOverrides()
 *   const label = resolveLabel('crud.suppliers.column', 'name', 'Nombre')
 */
import { useState, useEffect, useCallback, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import api, { getErrorMessage } from '../services/api'
import { logger } from '../utils/logger'

interface I18nOverride {
  id: string
  entity_type: string
  field_key: string
  language_code: string
  custom_label: string
  company_id: string | null
  is_active: boolean
}

// Cache global en memoria (compartido entre componentes)
// Map<languageCode, Map<`${entity_type}::${field_key}`, custom_label>>
const _cache: Map<string, Map<string, string>> = new Map()
const _loading: Set<string> = new Set()
const _listeners: Set<() => void> = new Set()

function notifyAll() {
  _listeners.forEach((l) => l())
}

async function fetchOverrides(languageCode: string): Promise<void> {
  if (_cache.has(languageCode) || _loading.has(languageCode)) return
  _loading.add(languageCode)
  try {
    const { data } = await api.get<{ items: I18nOverride[] }>('/i18n/overrides', {
      params: { language_code: languageCode },
    })
    const map = new Map<string, string>()
    for (const o of data.items ?? []) {
      map.set(`${o.entity_type}::${o.field_key}`, o.custom_label)
    }
    _cache.set(languageCode, map)
    notifyAll()
  } catch (err) {
    // Silencioso: si falla, fallback al default
    logger.warn('[useI18nOverrides] fetch failed:', getErrorMessage(err))
    _cache.set(languageCode, new Map())
  } finally {
    _loading.delete(languageCode)
  }
}

export function useI18nOverrides() {
  const { i18n } = useTranslation()
  const languageCode = (i18n.language || 'es').split('-')[0]
  const [, tick] = useState(0)

  // Registrar listener para re-render cuando cambie cache
  useEffect(() => {
    const forceUpdate = () => tick((t) => t + 1)
    _listeners.add(forceUpdate)
    return () => {
      _listeners.delete(forceUpdate)
    }
  }, [])

  // Lazy load al montar
  useEffect(() => {
    void fetchOverrides(languageCode)
  }, [languageCode])

  const resolveLabel = useCallback(
    (entityType: string, fieldKey: string, fallback: string): string => {
      const map = _cache.get(languageCode)
      if (!map) return fallback
      return map.get(`${entityType}::${fieldKey}`) ?? fallback
    },
    [languageCode]
  )

  const saveOverride = useCallback(
    async (entityType: string, fieldKey: string, newLabel: string): Promise<void> => {
      await api.put('/i18n/overrides', {
        entity_type: entityType,
        field_key: fieldKey,
        language_code: languageCode,
        custom_label: newLabel,
      })
      // Actualizar cache local inmediatamente
      const map = _cache.get(languageCode) ?? new Map<string, string>()
      map.set(`${entityType}::${fieldKey}`, newLabel)
      _cache.set(languageCode, map)
      notifyAll()
    },
    [languageCode]
  )

  const refresh = useCallback(async (): Promise<void> => {
    _cache.delete(languageCode)
    await fetchOverrides(languageCode)
  }, [languageCode])

  return useMemo(
    () => ({ resolveLabel, saveOverride, refresh, languageCode }),
    [resolveLabel, saveOverride, refresh, languageCode]
  )
}
