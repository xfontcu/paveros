/**
 * MasterDataSelect — Wrapper generico Zero-Typing para tablas maestras
 *
 * Sprint Wrappers Pilar 2 Zero-Typing (Sonnet Z01, 2026-06-03).
 *
 * Objetivo: reemplazar los ~130 <input type="text"> libres detectados por
 * Sonnet YY por un <Select> alimentado desde una tabla maestra del backend.
 * Cumple norma constitucional Zero-Typing (feedback_zero_typing_constitutional):
 * los empleados NUNCA escriben texto libre, solo eligen desde tabla maestra.
 *
 * Diferencias con DropdownWithAddButton (NO duplica, complementa):
 *   - DropdownWithAddButton: <select> nativo + modal de alta inline. Requiere
 *     que el caller proporcione `items` ya cargados y `onAdd` para el modal.
 *   - MasterDataSelect: antd <Select> con showSearch + fetch automatico del
 *     endpoint + cache TTL + filterBy. NO incluye modal de alta (responsabilidad
 *     del modulo maestros). Pensado para uso masivo en formularios existentes
 *     que hoy tienen un <input type="text">.
 *
 * Patron de uso:
 *   <MasterDataSelect endpoint="materials" value={form.material_id}
 *     onChange={v => setForm(f => ({ ...f, material_id: v }))} />
 *
 *   // O con endpoint absoluto + filterBy:
 *   <MasterDataSelect endpoint="/api/v1/masters/staff"
 *     filterBy={{ department_id: deptId, status: 'active' }}
 *     value={staffId} onChange={setStaffId} />
 *
 * Cache: Map<key, {data, ts}> donde key = `${endpoint}::${JSON.stringify(filterBy||{})}`.
 * TTL por defecto 5 min. Cache compartido a nivel de modulo (no por instancia).
 *
 * zeroTypingExempt: marcado explicito para los pocos casos donde un select
 * de tabla maestra NO aplica (e.g., nombre de cliente externo nuevo). El
 * helper `linter Zero-Typing` (Sonnet YY) busca este flag para no emitir warning.
 */
import { useEffect, useMemo, useRef, useState } from 'react'
import { Select, Spin } from 'antd'
import type { DefaultOptionType } from 'antd/es/select'
import { api } from '../../api/common/httpClient'

// ---------------------------------------------------------------------------
// Cache compartido a nivel de modulo
// ---------------------------------------------------------------------------

interface CacheEntry {
  data: unknown[]
  ts: number
}

const _cache = new Map<string, CacheEntry>()

/** Limpia toda la cache (util en tests + tras login/logout) */
export function clearMasterDataCache(): void {
  _cache.clear()
}

function _cacheKey(endpoint: string, filterBy?: Record<string, unknown>): string {
  return `${endpoint}::${JSON.stringify(filterBy ?? {})}`
}

// ---------------------------------------------------------------------------
// Tipos
// ---------------------------------------------------------------------------

export interface MasterDataSelectProps {
  /**
   * Endpoint del que se cargan las opciones.
   * - Si contiene `?` o `/` se usa directo (e.g., '/api/v1/masters/staff').
   * - Caso contrario se prefija con '/masters/' (resource id, e.g., 'materials').
   *   Notar: el api axios ya tiene baseURL '/api/v1', asi que el prefijo final
   *   sera '/api/v1/masters/materials'.
   */
  endpoint: string
  /** Nombre del campo id en la respuesta (default 'id') */
  valueField?: string
  /** Nombre del campo label visible (default 'name') */
  labelField?: string
  value?: string | number | null
  onChange?: (value: string | number | null, option: DefaultOptionType | null) => void
  placeholder?: string
  allowClear?: boolean
  disabled?: boolean
  required?: boolean
  /** TTL del cache en ms (default 5 min). 0 = no cache. */
  cacheTimeMs?: number
  /** Query params a incluir en la peticion. Tambien forma parte de la cacheKey. */
  filterBy?: Record<string, unknown>
  /** Render personalizado de cada opcion (opcional; default label plano) */
  optionRender?: (item: Record<string, unknown>) => React.ReactNode
  /** Filtra label/role en showSearch */
  searchFields?: string[]
  className?: string
  style?: React.CSSProperties
  'data-testid'?: string
  /**
   * Marca explicita de que en este caso EXCEPCIONAL no hay tabla maestra
   * disponible. Sonnet YY usa este flag para suprimir el warning Zero-Typing.
   * Por defecto false (sin excepcion).
   */
  zeroTypingExempt?: boolean
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function _resolveUrl(endpoint: string): string {
  // Si contiene `/` o `?` se asume URL ya resuelta (relativa o absoluta al baseURL).
  // En caso de empezar con '/api/v1/' lo recortamos porque axios `api` ya lo aplica.
  if (endpoint.startsWith('/api/v1/')) return endpoint.substring('/api/v1'.length)
  if (endpoint.includes('/') || endpoint.includes('?')) return endpoint
  return `/masters/${endpoint}`
}

function _extractItems(data: unknown): Record<string, unknown>[] {
  if (!data) return []
  if (Array.isArray(data)) return data as Record<string, unknown>[]
  if (typeof data === 'object' && data !== null && 'items' in data) {
    const items = (data as { items: unknown }).items
    return Array.isArray(items) ? (items as Record<string, unknown>[]) : []
  }
  return []
}

// ---------------------------------------------------------------------------
// Componente
// ---------------------------------------------------------------------------

const DEFAULT_CACHE_MS = 5 * 60 * 1000

export function MasterDataSelect({
  endpoint,
  valueField = 'id',
  labelField = 'name',
  value,
  onChange,
  placeholder = 'Seleccionar...',
  allowClear = true,
  disabled = false,
  required = false,
  cacheTimeMs = DEFAULT_CACHE_MS,
  filterBy,
  optionRender,
  searchFields,
  className,
  style,
  'data-testid': dataTestId,
  zeroTypingExempt = false,
}: MasterDataSelectProps) {
  const [items, setItems] = useState<Record<string, unknown>[]>([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)

  // Serializamos filterBy para que el efecto sea estable
  const filterByKey = useMemo(() => JSON.stringify(filterBy ?? {}), [filterBy])
  // Mantenemos la referencia mas reciente sin re-disparar el efecto
  const filterByRef = useRef(filterBy)
  filterByRef.current = filterBy

  useEffect(() => {
    let cancelled = false
    const url = _resolveUrl(endpoint)
    const key = _cacheKey(endpoint, filterByRef.current)

    // Cache hit?
    if (cacheTimeMs > 0) {
      const cached = _cache.get(key)
      if (cached && Date.now() - cached.ts < cacheTimeMs) {
        setItems(cached.data as Record<string, unknown>[])
        setLoading(false)
        setError(null)
        return () => {
          cancelled = true
        }
      }
    }

    setLoading(true)
    setError(null)
    api
      .get<unknown>(url, { params: filterByRef.current })
      .then((resp) => {
        if (cancelled) return
        const list = _extractItems(resp.data)
        _cache.set(key, { data: list, ts: Date.now() })
        setItems(list)
      })
      .catch((err: unknown) => {
        if (cancelled) return
        const msg =
          err instanceof Error
            ? err.message
            : typeof err === 'object' && err !== null && 'message' in err
            ? String((err as { message: unknown }).message)
            : 'Error cargando datos'
        setError(msg)
        setItems([])
      })
      .finally(() => {
        if (!cancelled) setLoading(false)
      })

    return () => {
      cancelled = true
    }
  }, [endpoint, filterByKey, cacheTimeMs])

  const options: DefaultOptionType[] = useMemo(
    () =>
      items.map((item) => {
        const id = item[valueField] as string | number
        const label = String(item[labelField] ?? '')
        return {
          value: id,
          label: optionRender ? (optionRender(item) as React.ReactNode) : label,
          // searchValue: labels concatenados para que showSearch matche
          // contra cualquier campo en searchFields (default solo label).
          'data-search': (searchFields ?? [labelField])
            .map((f) => String(item[f] ?? ''))
            .join(' ')
            .toLowerCase(),
        }
      }),
    [items, valueField, labelField, optionRender, searchFields],
  )

  const handleChange = (
    newValue: string | number,
    option?: DefaultOptionType | DefaultOptionType[],
  ) => {
    if (!onChange) return
    const single = Array.isArray(option) ? (option[0] ?? null) : (option ?? null)
    onChange(newValue ?? null, single ?? null)
  }

  // Caso error: render visible + select deshabilitado
  if (error) {
    return (
      <div data-testid={dataTestId} data-zero-typing-exempt={zeroTypingExempt || undefined}>
        <Select
          value={value ?? undefined}
          disabled
          status="error"
          placeholder={placeholder}
          style={style}
          className={className}
        />
        <p role="alert" className="text-xs text-red-500 mt-1" data-testid="master-data-select-error">
          {error}
        </p>
      </div>
    )
  }

  return (
    <Select
      data-testid={dataTestId}
      data-zero-typing-exempt={zeroTypingExempt || undefined}
      showSearch
      value={value ?? undefined}
      onChange={handleChange}
      placeholder={placeholder}
      allowClear={allowClear}
      disabled={disabled}
      loading={loading}
      notFoundContent={loading ? <Spin size="small" /> : null}
      options={options}
      optionFilterProp="data-search"
      filterOption={(input: any, option: any) => {
        const searchable = (option as DefaultOptionType & { 'data-search'?: string })['data-search'] ?? ''
        return searchable.includes(input.toLowerCase())
      }}
      status={required && (value === null || value === undefined || value === '') ? 'warning' : undefined}
      style={style}
      className={className}
    />
  )
}

export default MasterDataSelect
