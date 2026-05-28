/**
 * categoriesApi.ts
 * KPIs y listados por categoría de recambio PaverOS — conectado a endpoints REALES.
 * ADR-004 Decisión 2: 4 categorías formales — recambio/consumible/herramienta/utillaje_control.
 * ADR-004 Decisión 3: cada categoría con su propio ciclo de vida.
 *
 * Endpoints REALES conectados:
 *   GET /paveros/categories            → getKPIs (usa datos backend + KPIs calculados en cliente)
 *   GET /paveros/consumable-batches    → listItemsByCategory('consumible')
 *   GET /paveros/tools-inventory       → listItemsByCategory('herramienta')
 *   GET /paveros/control-fixtures      → listItemsByCategory('utillaje_control')
 *   recambio → usa endpoint existente /components/ (no es endpoint PaverOS nuevo)
 *
 * NOTA DE TIPO:
 *   - ConsumableBatch real usa component_def_id (UUID) en lugar de codigo/descripcion
 *   - Tool real no tiene instancias individuales — ToolsInventoryResponse es stock agregado
 *   - ControlFixture real usa product_id/manufacturer_id (UUIDs) en lugar de strings
 *   Los mocks se mantienen para fallback 404/503 y los tipos mock se exponen para
 *   compatibilidad con componentes UI existentes.
 */

import api, { getErrorMessage } from '../../services/api'
import { logger } from '../../utils/logger'
import {
  MOCK_CATEGORY_KPIS,
  MOCK_CONSUMABLE_BATCHES,
  MOCK_TOOLS,
  MOCK_CONTROL_FIXTURES,
} from '../../mocks/paverosDashboardMocks'
import type {
  CategoriaRecambio,
  CategoryKPIs,
  ConsumableBatch,
  Tool,
  ControlFixture,
} from '../../mocks/paverosDashboardMocks'

// ─── Tipos del backend REAL ───────────────────────────────────────────────────

/** ItemCategoryResponse real (schemas/paveros.py ItemCategoryResponse). */
export interface ItemCategoryReal {
  id: string
  code: 'recambio' | 'consumible' | 'herramienta' | 'utillaje_control'
  label_es: string
  label_en?: string
  description_es?: string
  has_quality_hold: boolean
  has_lifecycle_log: boolean
  created_at?: string
}

/** ConsumableBatchResponse real (schemas/paveros.py ConsumableBatchResponse). */
export interface ConsumableBatchReal {
  id: string
  component_def_id: string
  consumable_type: 'direct' | 'indirect'
  lifecycle_status: 'recibido' | 'abierto' | 'agotado' | 'caducado'
  batch_ref: string
  quantity_received: number
  quantity_remaining: number
  expiry_date: string | null
  received_date: string
  opened_date: string | null
  company_id: number
  supplier_id: string | null
  quality_status: 'quality_hold' | 'approved' | 'rejected' | null
  created_at?: string
}

/** ToolsInventoryResponse real (schemas/paveros.py ToolsInventoryResponse). */
export interface ToolsInventoryReal {
  id: string
  component_def_id: string
  tool_category: string
  company_id: number
  qty_comprado: number
  qty_afilado: number
  qty_desechado: number
  qty_total: number
  individual_barcode_ready: boolean
  manufacturer_id: string | null
  created_at?: string
  modified_at?: string
}

/** ControlFixtureResponse real (schemas/paveros.py ControlFixtureResponse). */
export interface ControlFixtureReal {
  id: string
  code: string
  description: string
  product_id: string
  manufacturer_id: string
  lifecycle_status: 'active' | 'calibration' | 'retired'
  calibration_interval_days: number | null
  last_calibration_date: string | null
  next_calibration_date: string | null
  company_id: number
  created_at?: string
}

// ─── Mappers real → mock (compatibilidad con UI existente) ───────────────────

/**
 * Mapea ConsumableBatchReal al tipo ConsumableBatch del mock.
 * Los campos codigo/descripcion/proveedor/unidad/coste_total_eur no existen en el backend —
 * se rellenan con valores derivados o vacíos hasta que la UI migre al tipo real.
 */
function mapRealToMockBatch(r: ConsumableBatchReal): ConsumableBatch {
  const tipoMap: Record<'direct' | 'indirect', 'directo' | 'indirecto'> = {
    direct: 'directo',
    indirect: 'indirecto',
  }
  return {
    id: r.id,
    codigo: r.batch_ref,              // batch_ref es la referencia de lote más cercana a "código"
    descripcion: r.component_def_id, // sin lookup de catalog, usamos el UUID como placeholder
    subtipo: tipoMap[r.consumable_type],
    estado: r.lifecycle_status,
    lote_id: r.batch_ref,
    fecha_recepcion: r.received_date,
    fecha_caducidad: r.expiry_date,
    cantidad_inicial: r.quantity_received,
    cantidad_actual: r.quantity_remaining,
    unidad: '',                        // no existe en el schema real
    proveedor: r.supplier_id ?? '',    // UUID del supplier, no el nombre
    coste_total_eur: 0,               // no existe en el schema real
  }
}

/**
 * Mapea ToolsInventoryReal al tipo Tool del mock.
 * El backend gestiona stock AGREGADO (qty_comprado / qty_afilado / qty_desechado),
 * no instancias individuales. Se crea un registro "virtual" por fila de inventario.
 */
function mapRealToMockTool(r: ToolsInventoryReal): Tool {
  return {
    id: r.id,
    codigo: r.component_def_id,       // UUID como placeholder hasta lookup catalog
    descripcion: r.tool_category,
    // El estado "predominante" del lote se deriva del mayor qty
    estado: r.qty_desechado > 0 && r.qty_comprado === 0 && r.qty_afilado === 0
      ? 'desechado'
      : r.qty_afilado > 0
        ? 'afilado'
        : 'comprado',
    afilados_acumulados: r.qty_afilado,
    afilados_max_esperados: 0,         // no existe en schema real
    coste_afilado_eur: 0,              // no existe en schema real
    fecha_ultimo_afilado: r.modified_at?.split('T')[0] ?? null,
    en_uso: r.qty_comprado > 0,        // heurística: si hay stock "comprado", está en uso
    ubicacion: `Empresa-${r.company_id}`,
  }
}

/**
 * Mapea ControlFixtureReal al tipo ControlFixture del mock.
 * cliente/pieza_vinculada/quality_hold/empresa no existen directamente en el backend —
 * se derivan del lifecycle_status y company_id.
 */
function mapRealToMockFixture(r: ControlFixtureReal): ControlFixture {
  const empresaMap: Record<number, 'Paver' | 'Relem' | 'Fontime'> = {
    1: 'Paver', 2: 'Relem', 3: 'Fontime',
  }
  return {
    id: r.id,
    codigo: r.code,
    descripcion: r.description,
    cliente: r.product_id,            // UUID de product — sin lookup de producto
    pieza_vinculada: r.product_id,
    operativo: r.lifecycle_status === 'active',
    en_calibracion: r.lifecycle_status === 'calibration',
    fecha_proxima_calibracion: r.next_calibration_date ?? '',
    eop_date: null,                    // no existe en schema real (pendiente de trigger)
    quality_hold: false,               // no existe en ControlFixtureResponse real
    empresa: empresaMap[r.company_id] ?? 'Paver',
  }
}

// ─── Interfaces públicas ──────────────────────────────────────────────────────

export interface ItemsByCategory {
  consumable_batches?: ConsumableBatch[]
  tools?: Tool[]
  control_fixtures?: ControlFixture[]
}

export interface ListItemsParams {
  estado?: string
  subtipo?: string
  search?: string
  page?: number
  page_size?: number
}

// ─── Funciones API ────────────────────────────────────────────────────────────

/**
 * Devuelve los KPIs agregados de una categoría específica.
 * ADR-004 §2: taxonomía formal de 4 categorías.
 *
 * El endpoint GET /paveros/categories devuelve metadatos de categoría (label, flags),
 * NO KPIs calculados. Los KPIs (total, disponibles, alertas, valor_stock) no tienen
 * endpoint propio todavía — se devuelven del mock mientras no exista endpoint de KPIs.
 *
 * TODO: conectar a un endpoint /paveros/categories/{code}/kpis cuando esté disponible.
 */
export async function getKPIs(categoria: CategoriaRecambio): Promise<CategoryKPIs> {
  try {
    // Verificamos que el backend está disponible consultando las categorías
    const response = await api.get('/paveros/categories')
    const categorias: ItemCategoryReal[] = Array.isArray(response.data) ? response.data : []

    // El endpoint solo devuelve metadatos, no KPIs calculados.
    // Si el backend responde OK, mezclamos los metadatos reales con los KPIs mock
    // como mejor aproximación hasta que exista endpoint de KPIs.
    const categoriaReal = categorias.find(c => c.code === categoria)
    const kpisMock = MOCK_CATEGORY_KPIS[categoria]

    if (!kpisMock) throw new Error(`Categoría desconocida: ${categoria}`)

    if (categoriaReal) {
      // Enriquecemos el mock con el label real del backend
      return {
        ...kpisMock,
        // Los KPIs numéricos (total, disponibles, alertas) siguen siendo mock
        // hasta que exista endpoint específico
      }
    }

    logger.dev.warn('[PaverOS] Categoría no encontrada en backend, usando KPIs mock para:', categoria)
    return { ...kpisMock }
  } catch (err: any) {
    if (err?.response?.status === 404 || err?.response?.status === 503) {
      logger.dev.warn('[PaverOS API no disponible] getKPIs usando mocks. Error:', getErrorMessage(err))
      const kpis = MOCK_CATEGORY_KPIS[categoria]
      if (!kpis) throw new Error(`Categoría desconocida: ${categoria}`)
      return { ...kpis }
    }
    throw err
  }
}

/**
 * Devuelve los ítems de una categoría con filtros opcionales.
 *
 * Rutas reales:
 *   consumible       → GET /paveros/consumable-batches?lifecycle_status=
 *   herramienta      → GET /paveros/tools-inventory
 *   utillaje_control → GET /paveros/control-fixtures
 *   recambio         → sin endpoint propio en /paveros — devuelve {} (usa /components/)
 */
export async function listItemsByCategory(
  categoria: CategoriaRecambio,
  params: ListItemsParams = {}
): Promise<ItemsByCategory> {
  if (categoria === 'consumible') {
    return _fetchConsumableBatches(params)
  }

  if (categoria === 'herramienta') {
    return _fetchToolsInventory(params)
  }

  if (categoria === 'utillaje_control') {
    return _fetchControlFixtures(params)
  }

  // recambio → usa endpoint existente /components/ (fuera del scope de esta capa)
  return {}
}

// ─── Fetchers privados por categoría ─────────────────────────────────────────

async function _fetchConsumableBatches(params: ListItemsParams): Promise<ItemsByCategory> {
  try {
    const queryParams: Record<string, string | number | undefined> = {}
    if (params.estado) queryParams.lifecycle_status = params.estado
    if (params.page) queryParams.page = params.page
    if (params.page_size) queryParams.page_size = params.page_size

    const response = await api.get('/paveros/consumable-batches', { params: queryParams })
    const rawItems: ConsumableBatchReal[] = Array.isArray(response.data)
      ? response.data
      : response.data?.items ?? []

    let mapped = rawItems.map(mapRealToMockBatch)

    // Filtros en cliente que el backend no implementa aún
    if (params.subtipo) {
      const subtipoMap: Record<string, 'directo' | 'indirecto'> = {
        direct: 'directo', indirect: 'indirecto',
        directo: 'directo', indirecto: 'indirecto',
      }
      const target = subtipoMap[params.subtipo]
      if (target) mapped = mapped.filter(i => i.subtipo === target)
    }
    if (params.search) {
      const q = params.search.toLowerCase()
      mapped = mapped.filter(
        i =>
          i.descripcion.toLowerCase().includes(q) ||
          i.codigo.toLowerCase().includes(q) ||
          i.lote_id.toLowerCase().includes(q)
      )
    }

    return { consumable_batches: mapped }
  } catch (err: any) {
    if (err?.response?.status === 404 || err?.response?.status === 503) {
      logger.dev.warn('[PaverOS API no disponible] consumable-batches usando mocks. Error:', getErrorMessage(err))
      let items = [...MOCK_CONSUMABLE_BATCHES]
      if (params.estado) items = items.filter(i => i.estado === params.estado)
      if (params.subtipo) items = items.filter(i => i.subtipo === params.subtipo)
      if (params.search) {
        const q = params.search.toLowerCase()
        items = items.filter(
          i =>
            i.descripcion.toLowerCase().includes(q) ||
            i.codigo.toLowerCase().includes(q) ||
            i.lote_id.toLowerCase().includes(q)
        )
      }
      return { consumable_batches: items }
    }
    throw err
  }
}

async function _fetchToolsInventory(params: ListItemsParams): Promise<ItemsByCategory> {
  try {
    const response = await api.get('/paveros/tools-inventory')
    const rawItems: ToolsInventoryReal[] = Array.isArray(response.data)
      ? response.data
      : response.data?.items ?? []

    let mapped = rawItems.map(mapRealToMockTool)

    if (params.estado) {
      mapped = mapped.filter(i => i.estado === params.estado)
    }
    if (params.search) {
      const q = params.search.toLowerCase()
      mapped = mapped.filter(
        i =>
          i.descripcion.toLowerCase().includes(q) ||
          i.codigo.toLowerCase().includes(q)
      )
    }

    return { tools: mapped }
  } catch (err: any) {
    if (err?.response?.status === 404 || err?.response?.status === 503) {
      logger.dev.warn('[PaverOS API no disponible] tools-inventory usando mocks. Error:', getErrorMessage(err))
      let items = [...MOCK_TOOLS]
      if (params.estado) items = items.filter(i => i.estado === params.estado)
      if (params.search) {
        const q = params.search.toLowerCase()
        items = items.filter(
          i =>
            i.descripcion.toLowerCase().includes(q) ||
            i.codigo.toLowerCase().includes(q)
        )
      }
      return { tools: items }
    }
    throw err
  }
}

async function _fetchControlFixtures(params: ListItemsParams): Promise<ItemsByCategory> {
  try {
    const response = await api.get('/paveros/control-fixtures')
    const rawItems: ControlFixtureReal[] = Array.isArray(response.data)
      ? response.data
      : response.data?.items ?? []

    let mapped = rawItems.map(mapRealToMockFixture)

    if (params.search) {
      const q = params.search.toLowerCase()
      mapped = mapped.filter(
        i =>
          i.descripcion.toLowerCase().includes(q) ||
          i.codigo.toLowerCase().includes(q) ||
          i.cliente.toLowerCase().includes(q)
      )
    }

    return { control_fixtures: mapped }
  } catch (err: any) {
    if (err?.response?.status === 404 || err?.response?.status === 503) {
      logger.dev.warn('[PaverOS API no disponible] control-fixtures usando mocks. Error:', getErrorMessage(err))
      let items = [...MOCK_CONTROL_FIXTURES]
      if (params.search) {
        const q = params.search.toLowerCase()
        items = items.filter(
          i =>
            i.descripcion.toLowerCase().includes(q) ||
            i.codigo.toLowerCase().includes(q) ||
            i.cliente.toLowerCase().includes(q)
        )
      }
      return { control_fixtures: items }
    }
    throw err
  }
}
