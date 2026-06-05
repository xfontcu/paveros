/**
 * paverosDashboardMocks.ts
 * Datos JSON temporales para desarrollo frontend PaverOS Recambios.
 * ADR-004 §Decisiones 2, 5, 6, 8, 17, 19 — 4 categorías, consumibles directos/indirectos,
 * herramientas 3 estados, préstamos cross-empresa, IA intercambiabilidad.
 *
 * IMPORTANTE: Este archivo se elimina cuando los endpoints reales estén disponibles.
 * Todos los mocks respetan los tipos definidos en este mismo archivo.
 */

// ─── Tipos exportados ────────────────────────────────────────────────────────

export type CategoriaRecambio = 'recambio' | 'consumible' | 'herramienta' | 'utillaje_control'

export type EstadoConsumible = 'recibido' | 'abierto' | 'agotado' | 'caducado'
export type SubtipoConsumible = 'directo' | 'indirecto'

// ADR-004 Decisión 6: solo 3 estados para herramientas
export type EstadoHerramienta = 'comprado' | 'afilado' | 'desechado'

export type EstadoPrestamo = 'requested' | 'approved' | 'in_transit' | 'received' | 'overdue' | 'returned' | 'consumed'

export type TipoPropostaIA =
  | 'wear_alert'
  | 'reorder_recommendation'
  | 'scrap_recommendation'
  | 'min_max_adjustment'
  | 'interchange_candidate'

export type DecisionHumana = 'approved' | 'rejected' | 'deferred'

export interface AIProposal {
  id: string
  tipo: TipoPropostaIA
  categoria: CategoriaRecambio
  titulo: string
  resumen: string
  score_confianza: number            // 0-100
  modelo_ia: string
  fecha_creacion: string             // ISO date
  estado: 'pending' | 'decided'
  decision?: DecisionHumana
  evidence_data: Record<string, unknown>
  input_data: Record<string, unknown>
}

export interface ConsumableBatch {
  id: string
  codigo: string
  descripcion: string
  subtipo: SubtipoConsumible
  estado: EstadoConsumible
  lote_id: string                    // fabricante (directo) o PO (indirecto)
  fecha_recepcion: string
  fecha_caducidad: string | null
  cantidad_inicial: number
  cantidad_actual: number
  unidad: string
  proveedor: string
  coste_total_eur: number
}

export interface Tool {
  id: string
  codigo: string
  descripcion: string
  estado: EstadoHerramienta
  afilados_acumulados: number
  afilados_max_esperados: number
  coste_afilado_eur: number
  fecha_ultimo_afilado: string | null
  en_uso: boolean
  ubicacion: string
}

export interface ControlFixture {
  id: string
  codigo: string
  descripcion: string
  cliente: string
  pieza_vinculada: string
  operativo: boolean
  en_calibracion: boolean
  fecha_proxima_calibracion: string
  eop_date: string | null
  quality_hold: boolean
  empresa: 'Paver' | 'Relem' | 'Fontime'
}

export interface InterCompanyLoan {
  id: string
  empresa_prestamista: 'Paver' | 'Relem' | 'Fontime'
  empresa_prestataria: 'Paver' | 'Relem' | 'Fontime'
  item_codigo: string
  item_descripcion: string
  cantidad: number
  estado: EstadoPrestamo
  fecha_solicitud: string
  fecha_limite_devolucion: string
  razon_emergencia: string
  dias_restantes: number
}

export interface CategoryKPIs {
  categoria: CategoriaRecambio
  total: number
  disponibles: number
  alertas: number
  valor_stock_eur: number
  // Específicos por categoría
  extra: Record<string, number | string>
}

// ─── Datos mock: AI Proposals ────────────────────────────────────────────────

export const MOCK_AI_PROPOSALS: AIProposal[] = [
  {
    id: 'prop-001',
    tipo: 'interchange_candidate',
    categoria: 'recambio',
    titulo: 'Intercambiabilidad detectada: Punzón CRN-Ø10 ↔ Punzón CRN-Ø10-B',
    resumen: 'Análisis geométrico y metalúrgico indica compatibilidad funcional del 94% entre ambas referencias. Validar con Ingeniería antes de autorizar uso cruzado entre troqueles.',
    score_confianza: 94,
    modelo_ia: 'MC-43 PredictiveReorder v2.1',
    fecha_creacion: '2026-05-15T09:23:00Z',
    estado: 'pending',
    evidence_data: {
      similitud_geometrica: 0.96,
      similitud_material: 0.91,
      historial_fallos_A: 0,
      historial_fallos_B: 1,
      golpes_acumulados_A: 145000,
      golpes_acumulados_B: 89000,
    },
    input_data: {
      componente_a: 'PUNCH-CRN-010-STD',
      componente_b: 'PUNCH-CRN-010-B',
      troqueles_afectados: ['TRQ-0042', 'TRQ-0071'],
    },
  },
  {
    id: 'prop-002',
    tipo: 'min_max_adjustment',
    categoria: 'recambio',
    titulo: 'Ajuste Min-Max: Muelle de retorno M12 — stock mínimo insuficiente',
    resumen: 'Consumo real últimos 90 días triplica el mínimo configurado. Propuesta: elevar stock mínimo de 4 a 12 unidades. Decisión final requiere Responsable Mantenimiento Troqueles.',
    score_confianza: 88,
    modelo_ia: 'MC-43 PredictiveReorder v2.1',
    fecha_creacion: '2026-05-14T14:10:00Z',
    estado: 'pending',
    evidence_data: {
      consumo_30d: 9,
      consumo_60d: 17,
      consumo_90d: 26,
      stock_actual: 5,
      stock_minimo_actual: 4,
      stock_minimo_propuesto: 12,
      lead_time_dias: 21,
    },
    input_data: {
      recambio_codigo: 'SPR-M12-RET',
      proveedor_principal: 'Muelle Técnico SL',
    },
  },
  {
    id: 'prop-003',
    tipo: 'wear_alert',
    categoria: 'recambio',
    titulo: 'Alerta de desgaste crítico: Punzón de corte TRQ-0023/POS-04',
    resumen: 'Vida restante estimada: 8.3%. Se prevé fallo en próximas 12-18 horas de producción. Recomendación: sustituir en próxima parada programada.',
    score_confianza: 97,
    modelo_ia: 'MC-42 NonLinearWear v3.0',
    fecha_creacion: '2026-05-16T07:45:00Z',
    estado: 'pending',
    evidence_data: {
      vida_restante_pct: 8.3,
      golpes_actuales: 187400,
      golpes_maximos: 204000,
      tasa_desgaste_actual: 0.0012,
      prediccion_fallo_horas: 15,
    },
    input_data: {
      componente: 'PUNCH-CUT-04-TRQ0023',
      troquel: 'TRQ-0023',
    },
  },
  {
    id: 'prop-004',
    tipo: 'scrap_recommendation',
    categoria: 'recambio',
    titulo: 'Chatarrizacion recomendada: Punzón POS-07 TRQ-0015 — longitud bajo mínimo seguro',
    resumen: 'current_length_mm (42.1) por debajo de minimum_safe_length_mm (45.0). TR_AutoScrapBelowSafe pendiente confirmación manual por protocolo de doble verificación.',
    score_confianza: 99,
    modelo_ia: 'TR_AutoScrap v1.0',
    fecha_creacion: '2026-05-16T08:02:00Z',
    estado: 'pending',
    evidence_data: {
      longitud_actual_mm: 42.1,
      longitud_minima_segura_mm: 45.0,
      diferencia_mm: -2.9,
      ultima_medicion: '2026-05-16T07:58:00Z',
      medido_con: 'Mitutoyo 547-321',
    },
    input_data: {
      instancia_id: 'CI-TRQ0015-POS07-00A-001',
    },
  },
  {
    id: 'prop-005',
    tipo: 'reorder_recommendation',
    categoria: 'consumible',
    titulo: 'Pedido urgente: Aceite de estampación ISO VG 46 — stock crítico',
    resumen: 'Stock actual cubre solo 4.2 días de producción al ritmo actual. Lead time proveedor: 7 días. Propuesta de pedido: 200L.',
    score_confianza: 91,
    modelo_ia: 'MC-43 PredictiveReorder v2.1',
    fecha_creacion: '2026-05-15T16:30:00Z',
    estado: 'pending',
    evidence_data: {
      stock_actual_litros: 42,
      consumo_diario_litros: 10,
      dias_cobertura: 4.2,
      lead_time_dias: 7,
      pedido_propuesto_litros: 200,
      coste_estimado_eur: 340,
    },
    input_data: {
      consumible_codigo: 'CONS-OIL-VG46',
      proveedor: 'Castrol Iberia SA',
    },
  },
  {
    id: 'prop-006',
    tipo: 'wear_alert',
    categoria: 'herramienta',
    titulo: 'Herramienta próxima a limite de afilados: Broca CNC HSS Ø10',
    resumen: 'Afilados acumulados: 8/10. Próximo afilado será el último antes de desecho según vida útil catalogada. Planificar sustitución preventiva.',
    score_confianza: 85,
    modelo_ia: 'MC-42 NonLinearWear v3.0',
    fecha_creacion: '2026-05-14T11:00:00Z',
    estado: 'pending',
    evidence_data: {
      afilados_acumulados: 8,
      afilados_max: 10,
      afilados_restantes: 2,
    },
    input_data: {
      herramienta_id: 'TOOL-DRILL-HSS-010',
    },
  },
  {
    id: 'prop-007',
    tipo: 'min_max_adjustment',
    categoria: 'herramienta',
    titulo: 'Ajuste stock mínimo: Llaves Allen juego 3-19mm — rotura frecuente',
    resumen: 'Se han registrado 3 roturas en 60 días. Stock mínimo actual (1 juego) insuficiente. Propuesta: mantener 2 juegos siempre disponibles.',
    score_confianza: 79,
    modelo_ia: 'MC-43 PredictiveReorder v2.1',
    fecha_creacion: '2026-05-13T09:15:00Z',
    estado: 'pending',
    evidence_data: {
      roturas_60d: 3,
      stock_actual: 1,
      stock_minimo_actual: 1,
      stock_minimo_propuesto: 2,
    },
    input_data: {
      herramienta_id: 'TOOL-ALLEN-SET',
    },
  },
  {
    id: 'prop-008',
    tipo: 'scrap_recommendation',
    categoria: 'utillaje_control',
    titulo: 'Retirada EOP automática: Jig VW Golf VII espejo derecho',
    resumen: 'La pieza vinculada (REF-VW-GOLF7-MIR-R) fue declarada EOP el 2026-04-30. Trigger TR_ProductsEopRetireFixtures activado. Requiere confirmación para archivar.',
    score_confianza: 100,
    modelo_ia: 'TR_ProductsEopRetireFixtures v1.0',
    fecha_creacion: '2026-04-30T23:59:00Z',
    estado: 'pending',
    evidence_data: {
      pieza_eop: 'REF-VW-GOLF7-MIR-R',
      fecha_eop: '2026-04-30',
      utillaje_afectado: 'JIG-VW-G7-MIR-R',
      cliente: 'Volkswagen AG',
    },
    input_data: {
      fixture_id: 'CF-001',
    },
  },
]

// ─── Datos mock: Lotes consumibles ───────────────────────────────────────────

export const MOCK_CONSUMABLE_BATCHES: ConsumableBatch[] = [
  {
    id: 'batch-001',
    codigo: 'CONS-OIL-VG46',
    descripcion: 'Aceite de estampación ISO VG 46',
    subtipo: 'directo',
    estado: 'abierto',
    lote_id: 'FAB-CASTROL-2026-03-A',
    fecha_recepcion: '2026-03-10',
    fecha_caducidad: '2028-03-10',
    cantidad_inicial: 200,
    cantidad_actual: 42,
    unidad: 'L',
    proveedor: 'Castrol Iberia SA',
    coste_total_eur: 340.00,
  },
  {
    id: 'batch-002',
    codigo: 'CONS-LUB-CRN',
    descripcion: 'Lubricante especial recubrimiento CrN',
    subtipo: 'directo',
    estado: 'abierto',
    lote_id: 'FAB-FUCHS-2026-01-B',
    fecha_recepcion: '2026-01-20',
    fecha_caducidad: '2027-01-20',
    cantidad_inicial: 50,
    cantidad_actual: 12,
    unidad: 'L',
    proveedor: 'Fuchs Lubricants ES',
    coste_total_eur: 890.00,
  },
  {
    id: 'batch-003',
    codigo: 'CONS-RAG-IND',
    descripcion: 'Trapos industriales 10kg — absorbentes',
    subtipo: 'indirecto',
    estado: 'recibido',
    lote_id: 'PO-2026-001-LN3',
    fecha_recepcion: '2026-05-10',
    fecha_caducidad: null,
    cantidad_inicial: 5,
    cantidad_actual: 5,
    unidad: 'bolsa',
    proveedor: 'Suministros Taller SL',
    coste_total_eur: 45.00,
  },
  {
    id: 'batch-004',
    codigo: 'CONS-COOL-EMUL',
    descripcion: 'Emulsión refrigerante taladrina 8%',
    subtipo: 'directo',
    estado: 'agotado',
    lote_id: 'FAB-HOUGHTON-2026-01-A',
    fecha_recepcion: '2026-01-05',
    fecha_caducidad: '2027-06-01',
    cantidad_inicial: 100,
    cantidad_actual: 0,
    unidad: 'L',
    proveedor: 'Houghton International',
    coste_total_eur: 220.00,
  },
  {
    id: 'batch-005',
    codigo: 'CONS-GREASE-HT',
    descripcion: 'Grasa alta temperatura NLGI-2',
    subtipo: 'directo',
    estado: 'caducado',
    lote_id: 'FAB-TOTAL-2024-06-C',
    fecha_recepcion: '2024-06-15',
    fecha_caducidad: '2025-06-15',
    cantidad_inicial: 20,
    cantidad_actual: 3,
    unidad: 'kg',
    proveedor: 'TotalEnergies Lubrifiants',
    coste_total_eur: 78.00,
  },
  {
    id: 'batch-006',
    codigo: 'CONS-SOLV-IND',
    descripcion: 'Disolvente limpieza industrial sin CFC',
    subtipo: 'indirecto',
    estado: 'abierto',
    lote_id: 'PO-2026-003-LN1',
    fecha_recepcion: '2026-04-01',
    fecha_caducidad: '2026-09-30',
    cantidad_inicial: 10,
    cantidad_actual: 6,
    unidad: 'L',
    proveedor: 'QuimiTec Iberia',
    coste_total_eur: 32.00,
  },
]

// ─── Datos mock: Herramientas ─────────────────────────────────────────────────

export const MOCK_TOOLS: Tool[] = [
  {
    id: 'tool-001',
    codigo: 'TOOL-DRILL-HSS-010',
    descripcion: 'Broca CNC HSS Ø10mm',
    estado: 'afilado',
    afilados_acumulados: 8,
    afilados_max_esperados: 10,
    coste_afilado_eur: 12.50,
    fecha_ultimo_afilado: '2026-04-28',
    en_uso: true,
    ubicacion: 'Taller CNC / Cajón A-03',
  },
  {
    id: 'tool-002',
    codigo: 'TOOL-MILL-CARB-006',
    descripcion: 'Fresa carburo Ø6mm 4 filos',
    estado: 'afilado',
    afilados_acumulados: 3,
    afilados_max_esperados: 8,
    coste_afilado_eur: 18.00,
    fecha_ultimo_afilado: '2026-03-15',
    en_uso: false,
    ubicacion: 'Almacén herramientas / Estante B-2',
  },
  {
    id: 'tool-003',
    codigo: 'TOOL-ALLEN-SET',
    descripcion: 'Juego llaves Allen 3-19mm inox',
    estado: 'comprado',
    afilados_acumulados: 0,
    afilados_max_esperados: 0,
    coste_afilado_eur: 0,
    fecha_ultimo_afilado: null,
    en_uso: true,
    ubicacion: 'Puesto montaje troquel / Panel herramientas',
  },
  {
    id: 'tool-004',
    codigo: 'TOOL-CALIPER-MIT-530',
    descripcion: 'Calibre digital Mitutoyo 500-196-30',
    estado: 'comprado',
    afilados_acumulados: 0,
    afilados_max_esperados: 0,
    coste_afilado_eur: 0,
    fecha_ultimo_afilado: null,
    en_uso: true,
    ubicacion: 'Mesa metrología / Armario Calidad',
  },
  {
    id: 'tool-005',
    codigo: 'TOOL-DRILL-HSS-006',
    descripcion: 'Broca HSS Ø6mm estándar',
    estado: 'desechado',
    afilados_acumulados: 10,
    afilados_max_esperados: 10,
    coste_afilado_eur: 8.00,
    fecha_ultimo_afilado: '2026-05-01',
    en_uso: false,
    ubicacion: 'Chatarrero',
  },
  {
    id: 'tool-006',
    codigo: 'TOOL-PUNCH-PILOT-012',
    descripcion: 'Punzón piloto guía Ø12mm HSS-PM',
    estado: 'afilado',
    afilados_acumulados: 5,
    afilados_max_esperados: 12,
    coste_afilado_eur: 22.00,
    fecha_ultimo_afilado: '2026-05-05',
    en_uso: true,
    ubicacion: 'Taller troqueles / Carro TRQ-0042',
  },
  {
    id: 'tool-007',
    codigo: 'TOOL-WRENCH-TRQ-24',
    descripcion: 'Llave dinamométrica 20-120Nm 1/2"',
    estado: 'comprado',
    afilados_acumulados: 0,
    afilados_max_esperados: 0,
    coste_afilado_eur: 0,
    fecha_ultimo_afilado: null,
    en_uso: false,
    ubicacion: 'Almacén herramientas / Estante A-1',
  },
  {
    id: 'tool-008',
    codigo: 'TOOL-MILL-CARB-012',
    descripcion: 'Fresa carburo Ø12mm 2 filos para aluminio',
    estado: 'comprado',
    afilados_acumulados: 0,
    afilados_max_esperados: 6,
    coste_afilado_eur: 28.00,
    fecha_ultimo_afilado: null,
    en_uso: true,
    ubicacion: 'Taller CNC / Revólver M10',
  },
]

// ─── Datos mock: Utillajes de control ────────────────────────────────────────

export const MOCK_CONTROL_FIXTURES: ControlFixture[] = [
  {
    id: 'cf-001',
    codigo: 'JIG-VW-G7-MIR-R',
    descripcion: 'Jig verificación pieza VW Golf VII espejo derecho',
    cliente: 'Volkswagen AG',
    pieza_vinculada: 'REF-VW-GOLF7-MIR-R',
    operativo: false,
    en_calibracion: false,
    fecha_proxima_calibracion: '2026-06-30',
    eop_date: '2026-04-30',
    quality_hold: false,
    empresa: 'Paver',
  },
  {
    id: 'cf-002',
    codigo: 'FIX-MB-EQE-BRACKET',
    descripcion: 'Fixture control soporte MB EQE parachoques',
    cliente: 'Mercedes-Benz AG',
    pieza_vinculada: 'REF-MB-EQE-BRK-001',
    operativo: true,
    en_calibracion: false,
    fecha_proxima_calibracion: '2026-06-10',
    eop_date: null,
    quality_hold: false,
    empresa: 'Relem',
  },
  {
    id: 'cf-003',
    codigo: 'GAUGE-BMW-X5-DOOR',
    descripcion: 'Gauge verificación cierre puerta BMW X5 G05',
    cliente: 'BMW Group',
    pieza_vinculada: 'REF-BMW-X5G05-DOOR-SEAL',
    operativo: true,
    en_calibracion: true,
    fecha_proxima_calibracion: '2026-05-25',
    eop_date: null,
    quality_hold: false,
    empresa: 'Paver',
  },
  {
    id: 'cf-004',
    codigo: 'JIG-SEAT-LEON5-HOOD',
    descripcion: 'Jig cotas capó SEAT León V facelift',
    cliente: 'SEAT SA',
    pieza_vinculada: 'REF-SEAT-L5-HOOD-HINGE',
    operativo: true,
    en_calibracion: false,
    fecha_proxima_calibracion: '2026-05-28',
    eop_date: null,
    quality_hold: true,
    empresa: 'Fontime',
  },
  {
    id: 'cf-005',
    codigo: 'FIX-STEL-TRUCK-FRAME',
    descripcion: 'Fixture chasis Stellantis truck light frame',
    cliente: 'Stellantis NV',
    pieza_vinculada: 'REF-STEL-TRUCK-FRAME-A',
    operativo: true,
    en_calibracion: false,
    fecha_proxima_calibracion: '2026-07-15',
    eop_date: null,
    quality_hold: false,
    empresa: 'Paver',
  },
]

// ─── Datos mock: Préstamos cross-empresa ─────────────────────────────────────

export const MOCK_INTER_COMPANY_LOANS: InterCompanyLoan[] = [
  {
    id: 'loan-001',
    empresa_prestamista: 'Paver',
    empresa_prestataria: 'Relem',
    item_codigo: 'PUNCH-CRN-010-STD',
    item_descripcion: 'Punzón CrN Ø10mm — crítico parada línea',
    cantidad: 2,
    estado: 'received',
    fecha_solicitud: '2026-05-10',
    fecha_limite_devolucion: '2026-05-20',
    razon_emergencia: 'Rotura imprevista durante producción urgente cliente VW. Pedido repuesto en curso (ETA 25/05).',
    dias_restantes: 3,
  },
  {
    id: 'loan-002',
    empresa_prestamista: 'Relem',
    empresa_prestataria: 'Fontime',
    item_codigo: 'TOOL-MILL-CARB-012',
    item_descripcion: 'Fresa carburo Ø12mm aluminio',
    cantidad: 1,
    estado: 'approved',
    fecha_solicitud: '2026-05-14',
    fecha_limite_devolucion: '2026-05-21',
    razon_emergencia: 'Fresa propia en reparación, auditoría cliente mañana requiere pieza urgente.',
    dias_restantes: 4,
  },
  {
    id: 'loan-003',
    empresa_prestamista: 'Fontime',
    empresa_prestataria: 'Paver',
    item_codigo: 'CONS-OIL-VG46',
    item_descripcion: 'Aceite estampación ISO VG 46 — 20L',
    cantidad: 20,
    estado: 'requested',
    fecha_solicitud: '2026-05-16',
    fecha_limite_devolucion: '2026-05-30',
    razon_emergencia: 'Stock agotado inesperadamente. Pedido nuevo en tránsito, llegada 23/05. Solo necesitamos 20L para 7 días.',
    dias_restantes: 13,
  },
  {
    id: 'loan-004',
    empresa_prestamista: 'Paver',
    empresa_prestataria: 'Fontime',
    item_codigo: 'SPR-M12-RET',
    item_descripcion: 'Muelle retorno M12 inox — pack 5ud',
    cantidad: 5,
    estado: 'overdue',
    fecha_solicitud: '2026-04-20',
    fecha_limite_devolucion: '2026-05-05',
    razon_emergencia: 'Muelle crítico troquel parado. Urgencia nivel 1.',
    dias_restantes: -11,
  },
  {
    id: 'loan-005',
    empresa_prestamista: 'Relem',
    empresa_prestataria: 'Paver',
    item_codigo: 'TOOL-CALIPER-MIT-530',
    item_descripcion: 'Calibre Mitutoyo 500-196-30',
    cantidad: 1,
    estado: 'returned',
    fecha_solicitud: '2026-04-28',
    fecha_limite_devolucion: '2026-05-10',
    razon_emergencia: 'Calibre propio en calibración metrología. Solo para inspección recepción urgente.',
    dias_restantes: 0,
  },
]

// ─── Datos mock: KPIs por categoría ──────────────────────────────────────────

export const MOCK_CATEGORY_KPIS: Record<CategoriaRecambio, CategoryKPIs> = {
  recambio: {
    categoria: 'recambio',
    total: 412,
    disponibles: 287,
    alertas: 18,
    valor_stock_eur: 84320.50,
    extra: {
      bajo_minimo: 18,
      en_afilado: 23,
      en_reparacion: 7,
      cuarentena: 5,
      chatarra_mes: 12,
      vida_media_restante_pct: 61,
    },
  },
  consumible: {
    categoria: 'consumible',
    total: 6,
    disponibles: 4,
    alertas: 2,
    valor_stock_eur: 1605.00,
    extra: {
      proximos_caducidad_30d: 1,
      caducados: 1,
      consumo_mensual_eur: 430,
      lotes_directos: 4,
      lotes_indirectos: 2,
    },
  },
  herramienta: {
    categoria: 'herramienta',
    total: 8,
    disponibles: 5,
    alertas: 1,
    valor_stock_eur: 2340.00,
    extra: {
      en_uso: 4,
      afilados_pendientes: 2,
      desechadas_mes: 1,
      coste_afilado_promedio_eur: 17.75,
    },
  },
  utillaje_control: {
    categoria: 'utillaje_control',
    total: 5,
    disponibles: 3,
    alertas: 2,
    valor_stock_eur: 0,
    extra: {
      en_calibracion: 1,
      proximos_calibracion_30d: 2,
      eop_detectados: 1,
      quality_hold_pendientes: 1,
    },
  },
}
