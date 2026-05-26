-- ============================================================================
-- ARCHIVO: logistica.sql
-- DOMINIO: Logística — Almacén productos terminados, picking, packing, envíos,
--          devoluciones, contenedores, ubicaciones almacén, inventario
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Cierra obsesiones de los expertos:
--   #9 Logística y Cadena Suministro — Respeto al Tiempo y Espacio
--   #30 Organizador Industrial — Fluidez del Proceso
--   #35 Mejora Continua MTM — Economía de Movimientos
-- ============================================================================
-- ESQUEMAS CUBIERTOS: logistics
-- Generado: 2026-05-11
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCION 1: LOGISTICS — Operativa diaria (11 tablas + 1 vista)
-- ============================================================================

-- ── Almacén & Inventario ────────────────────────────────────────────────────
-- logistics.warehouse_locations    — Ubicaciones almacén (pasillo, estantería, hueco)
--                                    Code formato: A-01-03-B (zona-pasillo-estanteria-altura)
-- logistics.stock_inventory        — Inventario actual por ubicación + producto
-- logistics.finished_goods_inventory — Inventario producto terminado (separado de WIP)

-- ── Picking & Packing ──────────────────────────────────────────────────────
-- logistics.picking_orders         — Órdenes de picking (qué + dónde + a quién)
--                                    Optimización ruta para carretillero (#9 + #30 + #35).
-- logistics.packing_lists          — Listas de embalaje (qué va en qué caja/palet)

-- ── Envíos ─────────────────────────────────────────────────────────────────
-- logistics.shipment_orders        — Cabecera envío (cliente, fecha, transportista)
-- logistics.shipment_lines         — Líneas envío (producto + cantidad + lote)
-- logistics.shipments_v2           — Versión 2 unificada (legacy migration target)
-- logistics.delivery_schedules     — Calendario entregas planificadas

-- ── Contenedores & Trazabilidad ────────────────────────────────────────────
-- logistics.container_tracking     — Tracking contenedores con barcode/RFID

-- ── Devoluciones ───────────────────────────────────────────────────────────
-- logistics.returns                — Devoluciones de cliente (RMA con motivo)

-- ── Vistas ─────────────────────────────────────────────────────────────────
-- logistics.v_finished_goods_stock — Stock producto terminado consolidado

-- ============================================================================
-- SECCION 2: ENLACES CRUZADOS
-- ============================================================================

-- commercial.client_orders          → logistics.shipment_orders (1:N)
-- commercial.delivery_notes         ↔ logistics.shipments_v2
-- maintenance.manufacturing_orders  → logistics.finished_goods_inventory (al cerrar OF)
-- master.materials                  → logistics.stock_inventory (cualquier item)
-- engineering.dies                  → logistics.stock_inventory (puede haber troqueles en almacén)
-- maintenance.stock_movements       ↔ logistics.stock_inventory (todo movimiento queda registrado)
-- box00_adn.staff                   ↔ logistics.picking_orders (operario asignado)

-- ============================================================================
-- SECCION 3: MIGRACIONES ORIGEN
-- ============================================================================

-- V121 finished_goods_warehouse    — finished_goods_inventory, v_finished_goods_stock
-- V128 shipping                    — shipment_orders, shipment_lines, packing_lists
-- (logistics base sin migración numerada — schema legacy V100-V110)

-- ============================================================================
-- SECCION 4: PUNTOS DE OBSESION (cobertura experto)
-- ============================================================================

-- ⚠️ #9 Logística Tiempo y Espacio       — Estructura BD lista. FALTA:
--                                          - Optimización ruta picking (algoritmo)
--                                          - Integración con WCS (Warehouse Control System)
--                                          - RF guns / barcode scanners físicos
-- ⚠️ #30 Organizador Industrial Fluidez   — Cubierto BD, FALTA UI rebalanceo automático
-- ⚠️ #35 MTM Economía Movimientos         — Tablas existen, FALTA estudio MTM real

-- GAPS pendientes:
-- - Sistema WCS (Warehouse Control System) integrado
-- - RFID gateway en muelles de carga (hardware)
-- - Algoritmo TSP/VRP para optimización picking
-- - Integración carriers (Seur, MRW) vía API

PRINT '=== logistica.sql cargado — inventario completo ===';
GO
