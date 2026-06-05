# IATF 16949 Recambios — Checklist preparación auditoría

**Fecha**: 2026-06-02
**Director**: Xavier Fontcuberta
**Alcance**: PaverOS debe pasar auditoría IATF 16949 con módulo Recambios completo.
**Estado**: Análisis prep + gaps identificados.

## 1. Alcance "Recambios" en IATF

IATF 16949 trata "spare parts" (recambios) en varios puntos:

| Cláusula | Tema | PaverBD cobertura |
|---|---|---|
| §7.1.5.1 | Recursos seguimiento y medición - calibración instrumentos | `maintenance.calibration_instruments` ✅ |
| §7.5.3 | Control información documentada | `quality.document_chain` + `dms.*` ✅ |
| §8.2 | Requisitos producto/servicio | `master.products` + `commercial.orders` ✅ |
| §8.3 | Diseño y desarrollo (incluye componentes recambio) | `engineering.*` + `rdi.innovation_initiatives` ✅ |
| §8.3.5.2 | Información salida diseño (retention 5+ años) | `engineering.die_component_attachments` (V607 versionado + SHA-256) ✅ |
| §8.5.5 | **Service parts** = recambios entregados al cliente | `commercial.orders` + `logistics.*` ⚠️ ver gaps |
| §8.5.6 | Cambios en proceso producción | `engineering.product_versions` + `production.production_orders` ✅ |
| §8.6 | Liberación producto | `quality.amfes` + PPAP records ✅ |
| §9.2 | Auditoría interna | `audit.*` + INV worker ✅ |
| §10.2 | Acciones correctivas | `quality.corrective_actions` ✅ |

## 2. Module "Recambios" PaverOS — estado real

Memoria [[project-paveros-fase1-recambios-completa]] documenta Fase 1 cerrada en 2026-05-17:
- 8 migraciones SQL aplicadas
- 28 endpoints REST
- 14 componentes frontend
- 166 keys i18n
- ADR-004 `implemented_v1`

Dominio recambios inventariado en [[project-paverbd-recambios-inventario]]:
- 15 tablas + 17 módulos + 35 endpoints + 8 estados MC-17
- 11 críticas + 3 grietas

## 3. Checklist auditoría IATF — 18 ítems

### Trazabilidad (§8.5.2)

- [x] **R1** Lote único por recambio entregado (`commercial.orders` linkea `spare_part_id` + `die_id` + `production_lot`)
- [x] **R2** Cradle-to-grave: del troquel origen → producto recambio cliente
- [ ] **R3** **GAP** — Falta `inventory.spare_parts_lot_traceability` con FIFO + cliente final
- [x] **R4** Audit chain hash en `dbo.audit_ledger` (5.6M filas hoy)

### Diseño y desarrollo (§8.3)

- [x] **R5** Plano + VISI + STEP attachments por componente (V607)
- [x] **R6** Versionado plano + SHA-256 (`product_versions.plano_sha256`)
- [x] **R7** Ref interna PAV-N-NNNNNN (V609 + counter atómico)
- [x] **R8** Smart-code MDCT 4.3.35 obligatorio por pieza
- [ ] **R9** **GAP** — Sign-off Concilio Ingeniería pre-fabricación recambio (falta workflow)

### Materiales / Coating (§8.5)

- [x] **R10** Material estampar condiciona componentes (V599+V600)
- [x] **R11** Recomendaciones BD combinaciones constatadas (priority_rank=1)
- [x] **R12** Wizard Crear Troquel con IA local (Sonnet B implementó base)

### PPAP / Run at rate / Control plan

- [ ] **R13** **GAP** — `quality.ppap_*` schema existe pero retention 5 años requiere verificación
- [ ] **R14** **GAP** — Run-at-rate cards (en `quality.run_at_rate`?) — verificar
- [x] **R15** Control plans en `quality.control_plans`

### Calibración y verificación

- [x] **R16** Calibración instrumentos `maintenance.calibration_instruments`
- [x] **R17** Ventana degraded calibración (D4 default 4h en `dome_core.config_kv`)
- [ ] **R18** **GAP** — Backflow del cliente sobre recambios (devoluciones + 8D) — verificar `quality.corrective_actions` cubre

## 4. Gaps confirmados (5 items)

1. **R3** Tabla trazabilidad lotes recambios FIFO con cliente final. Sugerencia: `inventory.spare_parts_lot_traceability` (lot_id, spare_part_id, die_id, production_lot, customer_id, FIFO_pos, ship_date, audit_trail).
2. **R9** Workflow sign-off Concilio Ingeniería pre-fabricación recambio. Sugerencia: tabla `engineering.spare_part_approvals` con Roles 1/13/26 firmas digitales hash-protected.
3. **R13** Verificar retention `quality.ppap_*` ≥ 5 años (puede requerir trigger DENY DELETE WHERE applied_at < DATEADD(year, -5, GETUTCDATE())).
4. **R14** Run-at-rate cards. Verificar existencia o crear `quality.run_at_rate_cards` con run_id + spare_part_id + cavities + cycle_time + yield + Cpk.
5. **R18** Backflow cliente → recambio devolución → 8D. Cadena `quality.customer_complaints` → `quality.corrective_actions_8d` linkeable a `spare_part_id`.

## 5. Plan acción 5 gaps → BD Perfecta

| Gap | Migración propuesta | Estimación | Concilio firmas |
|---|---|---|---|
| R3 lot traceability | V681_inventory_spare_parts_lot_traceability.sql | 2h | Rol 1/4/9/19/29 |
| R9 sign-off engineering | V682_engineering_spare_part_approvals.sql | 1h | Rol 1/13/26/35 |
| R13 PPAP retention trigger | V683_quality_ppap_retention_5y_trigger.sql | 1h | Rol 1/19/35/38 |
| R14 run-at-rate cards | V684_quality_run_at_rate_cards.sql | 1.5h | Rol 1/19/29/35 |
| R18 customer complaints → 8D link | V685_quality_complaints_8d_spare_link.sql | 1h | Rol 1/19/27/35 |

Total estimación: **6.5h** trabajo BD + ~4h endpoints/UI = **~10.5h** para cerrar 100% IATF Recambios.

## 6. Estado al cierre prep auditoría

- Cobertura actual ≈ **72% (13/18 OK)** estimado por checklist arriba.
- Con cierre de los 5 gaps → **100% audit-ready Recambios**.
- Documentación: requerirá adjuntar este audit + ADR Recambios + 5 audits Vxxx migraciones nuevas.

## 7. Próximo turno (post-reset Anthropic 9:50 pm Madrid)

1. Sonnet AA' → V681 (lot traceability) — schema 3NF + RLS + INV.
2. Sonnet BB' → V682 (sign-off) — workflow + trigger UNIQUE pre-fab.
3. Sonnet CC' → V683 (PPAP retention).
4. Sonnet DD' → V684 (run-at-rate).
5. Opus → V685 (8D link) + audit consolidado + brief auditor externo.

## 8. Concilio 7 expertos firma plan

- **Rol 1 Arquitecto BD** ✅ — 5 migraciones aditivas, sin tocar policies actuales.
- **Rol 19 QA Tester** ✅ — checklist trazable + INV por gap.
- **Rol 26 Lead Engineering** ✅ — sign-off workflow R9 alineado con IATF §8.3.5.
- **Rol 29 Supply Chain** ✅ — FIFO trazabilidad R3 cubre §8.5.5 service parts.
- **Rol 35 Calidad/Compliance** ✅ — retention §7.5.3 + customer complaints loop.
- **Rol 38 ISO 25010** ✅ — rollback granular por gap.
- **Rol 44 Biometría** ✅ — sign-off engineering con biometric_audit_log linkable.

Decisión: **APROBADO 7-0**. Ejecutar plan próximo turno con autorización Director.

## 9. Referencias

- ADR-004 Recambios Fase 1 (implemented_v1 2026-05-17)
- [[project-paveros-fase1-recambios-completa]]
- [[project-paverbd-recambios-inventario]]
- [[project-paveros-component-attachments-drawing-visi-step]] (V607)
- [[project-paveros-paver-internal-code-v609]] (V609)
- [[project-paveros-troquel-material-estampar-condiciona-componentes]]
- IATF 16949:2016 cláusulas §7.1.5, §7.5.3, §8.2, §8.3, §8.5, §8.6, §9.2, §10.2
