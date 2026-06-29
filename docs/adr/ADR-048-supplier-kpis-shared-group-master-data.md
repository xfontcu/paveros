# ADR-048 — `supply.supplier_performance` y `supply.supplier_materials` son datos compartidos del Grupo (sin RLS por empresa)

- **Estado**: ACEPTADO
- **Fecha**: 2026-06-20
- **Decisor**: Xavier Fontcuberta (Director, L6) — única autoridad (obsesión #38)
- **Contexto del hallazgo**: Panel adversarial de 47 expertos (6 lentes), sesión campaña 5xx full-surface (2026-06-19/20), lente Multi-tenancy/RLS (Tribunal III — RGPD #18, Ciberseguridad #3).

## Contexto

El panel marcó (CONCERNS) que las tablas `supply.supplier_performance` (KPIs por periodo: `on_time_delivery_pct`, `quality_ppm`, `total_value_eur`, `overall_score`) y `supply.supplier_materials` **no tienen columna `company_id` ni política RLS**. En el código se asumían "shared master data" únicamente mediante comentarios (`supply_chain.py:200, :318`), sin respaldo arquitectónico. Biblia 4 ("NUNCA RLS ausente") exige una decisión explícita registrada, no un comentario.

## Decisión

Los proveedores y sus KPIs de desempeño/materiales son **catálogo y datos maestros del GRUPO**, compartidos entre las empresas del holding (20 Pàver, 30 Relem, 40 Fontime). Modelado correcto: **sin `company_id` y sin RLS por empresa**, igual que `master.suppliers`, `master.materials` y demás `master.*`.

Razón de negocio: el Grupo gestiona la relación con proveedores de forma centralizada; la homologación, scorecards y KPIs de un proveedor son únicos a nivel de Grupo (no se duplican ni aíslan por empresa). Aislarlos por empresa fragmentaría el catálogo maestro y rompería la consolidación de compras.

## Consecuencias

- ✅ Se confirma el modelado actual; el comentario de código queda respaldado por esta ADR (sign-off del Director). El concern del panel queda **resuelto con decisión documentada**.
- ✅ Coherente con `master.suppliers` (que tampoco tiene `company_id`).
- ⚠️ Si en el futuro se requiriese aislamiento por empresa de KPIs de proveedor (p.ej. precios negociados confidenciales por filial), **revisar esta ADR** y añadir `company_id` + RLS (`fn_rls_filter_by_company_guid`) en ambas tablas + sus vistas (`v_supplier_scorecard`).
- No aplica a datos transaccionales por-empresa (pedidos, facturas internas), que sí llevan `company_id`/RLS.

## Relacionado
- Campaña 5xx full-surface (V786/V787), panel 47-expertos. Memoria: `sesion-resumen-2026-06-19`.
- Biblia 4 (multi-tenancy), obsesiones #3 #18 #38.
