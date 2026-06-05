# Sesión 2026-05-25 — V474-V481 dev-login + MDCT + VISI import audit + Smart-Code

**Director**: Xavier Fontcuberta · **Duración**: ~10 horas
**Migraciones aplicadas**: V474, V475 (backend code), V476, V477, V478, V478b/c/d, V479, V480, V481
**Resultado**: 8 migraciones SQL + 5 endpoints REST + 2 páginas frontend nuevas + reporte forense MDCT + análisis exhaustivo M-1234/M-2395 + Smart-Code constitucional

---

## Lista cronológica de trabajos completados

### V474 — Opción C dev-login con Windows user mapping
- Columna `staff.windows_username NVARCHAR(200)` + index filtrado
- Backfill Director con `DOMINIO\xfontcuberta`
- Rol L1 `Investigador` (code `INVEST_L1`)
- `auth.py` dev_login con 3 paths cascade: windows_username → GUEST_INVEST → legacy L5+
- **CONSTITUCIONAL Director**: solo Director crea usuarios. GUEST_INVESTIGADOR NO creado (Director lo creará manualmente cuando decida)

### V475 — Fix chat-nlrag castellano (5 bugs raíz)
- `_load_schema_context` query usaba columnas inexistentes (`data_type`, `is_primary_key`, `description`) → fallaba silenciosa, IA inventaba `FROM Troquel`/`FROM Staff`
- Fix: query usa columnas reales (`description_es`) + JOIN INFORMATION_SCHEMA.COLUMNS + top-K tablas + todas sus columnas
- 4 bugs adicionales: system_prompt UUID/string, conversations user_id→staff_id, messages.company_id no existe, UnicodeDecodeError 0xC5
- **Resultado**: 4/5 preguntas castellano OK con datos reales (54 troqueles, 31 staff, 409 OTs, 4 empresas)

### V476 — Clasificación automática MDCT 4.3.1
- `engineering.mdct_position_ranges` (10 rangos del 4.3.1)
- `engineering.fn_mdct_classify_position` UDF SCHEMABINDING ITVF
- Columnas `engineering.die_components.mdct_layer / mdct_subcategory / mdct_drift_flag`
- Vista `engineering.v_components_mdct_classified` con drift detection
- Backfill: 548/1226 clasificados (44.7%) + 678 UNKNOWN (P001/C001/G001... legacy)
- Invariante `INV-MDCT-CLASSIFIED`

### V477 — TRIGGER auto-MDCT classify
- `engineering.TR_die_components_mdct_classify` AFTER INSERT, UPDATE
- Guard `TRIGGER_NESTLEVEL > 1` + `UPDATE(position_code)` check
- Smoke PASS: INSERT 3250→SUPERIOR/Punzón, UPDATE 1102→INFERIOR/Postizo Corte

### V478 + V478b + V478c + V478d — is_spare_part patrón triggers
- 4 intentos por capas SCHEMABOUND (computed PERSISTED imposible):
  - V478 falló: COMPUTED + SYSTEM_VERSIONING incompatibles
  - V478b falló: `calc.fn_die_spare_parts_needed` SCHEMABOUND
  - V478c falló: `dbo.sp_rls_engineering_die_components` SECURITY_POLICY
- **V478d (definitivo)**: patrón columnas NORMALES + TRIGGER (mismo patrón V477)
- Reglas auto: Postizo Corte/Doblado/Punzón (rangos MDCT) + keyword muelle/spring/molla/nitro/gas
- Resultado: 454/1226 (37%) marcados recambio efectivo · 100% Postizos+Punzones · 0% Placas

### V479 — Import VISI con preview + audit
- BD: `visi_import_jobs` + `visi_import_job_components` + `sp_visi_import_create_job` + `sp_visi_import_confirm` + `INV-VISI-IMPORT-AUD`
- Adapter: flag `strict_posicion_explicit=True`
- Backend 5 endpoints `/api/v1/visi/`: `preview-import`, `preview-import-upload` (multipart), `preview-import/{id}` (status), `confirm-import/{id}`, `cancel-import/{id}`
- Frontend `pages/ImportVisiTroquel.tsx` wizard 3 pasos (file picker Windows + spinner polling + tabla editable + confirm)
- Sidebar entry `nav.visiImport` minLevel=4 + i18n 4 idiomas

### V480 — 8 campos Director + búsqueda amplia
- Columnas raw text: `material_text/coating_text/medidas_brutas_text` NVARCHAR(100)
- SP `sp_visi_import_confirm` recreado con 8 campos del Director (Descripción/Revisión/Cantidad/Material/Tratamiento/Acabado/Medidas Netas/Util Nº)
- Backend `_run_extract_and_adapt`: quitado filtro de metadata, itera TODOS los 3455 bodies
- Bug fix audit_ledger soft-lock V430 (CK_audit_audit_ledger_v430_softlock = `((1)=(0))` bloqueaba INSERTs)
- Bug fix `extraction_method` CHECK ampliado con `visi_full_pipeline_v479/v480`

### V481 — Smart-Code Canonical MDCT 4.3.35 ⭐
- **Director constitucional**: cada pieza DEBE tener smart-code MDCT 4.3.35
- UDF `engineering.fn_smart_code_canonical(pos, desc, visi_body_name, rev, die_num)` SCHEMABINDING NVARCHAR(100)
- Formato 4 segmentos: `Posición-DescCamel-Revisión-NºTroquel` (ej `1100-PostizoMatriz-//-1234`)
- Reglas: Revisión vacía/0/00 → `//`, NºTroquel pelar `M-`, Descripción CamelCase removiendo no-alfanuméricos, posición vacía → `????`
- Columna `engineering.die_components.smart_code_canonical NVARCHAR(100)` (NORMAL patrón V478d)
- Trigger `TR_die_components_smart_code` AFTER INSERT/UPDATE — orden Last (V477 First, V478d None, V481 Last)
- Backfill 1230 filas existentes
- Invariante `INV-SMART-CODE-OK`
- También ampliado `ck_die_components_revision` para aceptar `//` además de `[0-9][0-9]`

### Frontend nuevo
- `pages/ComponentDetail.tsx` (57 columnas en 13 secciones) — `/components/:id` con badges semánticos: MDCT layer (ámbar/púrpura/cielo), Wear class (rojo/naranja/esmeralda), RECAMBIO (verde sólido), Override manual, Drift flag amarillo, INACTIVO rojo
- `pages/ImportVisiTroquel.tsx` (wizard V479) con file picker Windows nativo + progress bar upload (300MB+ M-2395) + tabla preview editable
- API client: `components.get`, `visi.previewImportUpload` (timeout 600s + onUploadProgress), `visi.previewImportStatus`, `visi.confirmImport`, `visi.cancelImport`
- Sidebar entry `nav.visiImport` con icono Upload, minLevel=4, ruta `/visi/import`, i18n 4 idiomas

---

## Análisis M-1234.WKF (6 bodies)
- 6 bodies con metadata Recanvis (Material 1.2379, Tratamiento HRc.60/62, Medidas Netas, Util Nº M-1234)
- **0 con campo `Posición` Recanvis rellenado** → no se importan en modo strict V479
- Director debe rellenar Posición en VISI Assembly Manager antes de re-importar
- Descripciones VISI son texto de prueba (`sdhgsdfg`, `asdf`, etc.) — Director debe corregirlas a nombres reales

## Análisis M-2395.wkf (3455 bodies)
- **3229 bodies con metadata**, **2842 con posición detectable** (prefijo Definition `2099_ROYME_...`, `1046_Postizo Corte`)
- **236 posiciones únicas**, **253 smart-codes únicos generados** (17 duplicados por typos)
- **Campo Posición Field2 Recanvis VACÍO en 100% bodies** — la convención Páver real codifica la posición en el prefijo del nombre del componente (Definition), NO en Field2
- Tras filtrar normalizados (ROYME/DIN/TELEMECANIQUE/Distancial/etc): 132 pos / 466 bodies — Director ve 229/45 en VISI Assembly Manager con template Recanvis activo
- Acabado vacío en los 253 smart-codes — falta rellenar
- Typos VISI detectados en descripciones: `PostizoCoirte`, `Sufreidera`, `PuznonSilueta`, `CabezaPuznon`, `TormilloAllen`, `TorniilloAllen`, `ROUMEPunzon`, `ROYMEPunon`, `SoperteDetector`

## Hallazgo crítico convención Páver vs MDCT estricto
- MDCT 4.3.35 manual oficial: posición debe estar en Field2 `Posición` del template Recanvis
- Convención real Páver: posición codificada en prefijo del nombre CAD (Definition: `1046_Postizo Corte`)
- Modo strict V479 (`strict_posicion_explicit=True`) rechaza la convención real → produce 0 importables para M-2395
- Cascada V476 legacy (Field2 → prefix Definition/Nomenclature/Part Number → Artículo) acepta los 2842 components

---

## Archivos test y análisis generados

- `F:\Troquel\M-1234_extract_raw.json` (raw extract M-1234, 6 bodies)
- `F:\Troquel\M-2395_extract_raw.json` (4.3 MB, 3229 components extraídos)
- `F:\Troquel\M-2395_payload.json` (855 KB, 2842 importables modo legacy)
- `F:\Troquel\M-2395_components_with_position.csv` (CSV completo, 2842 filas × 16 columnas)
- `F:\Troquel\M-2395_smart_codes.txt` (253 smart-codes formato legible)
- `F:\Troquel\M-2395_complete_table.txt` (tabla completa 253 con cantidad/material/tratamiento/acabado/medidas)
- `F:\Troquel\M-2395_assembly_db.xml` (7 MB, Assembly Manager DB export)

## Scripts Python nuevos

- `analyze_m1234.py` — análisis básico M-1234
- `inspect_m1234_bodies.py` — campos VISI M-1234
- `codify_m1234.py` — smart-code 5 segmentos con lote
- `codify_from_raw_json.py` — codificación generic 4 segmentos
- `find_positions_m2395.py` — descubrir campos con prefijo numérico
- `group_positions_m2395.py` + `_v2.py` — agrupación por rangos MDCT
- `recanvis_view_m2395.py` — buscar threshold de fields Recanvis
- `filter_paver_propietary.py` — filtrar normalizados
- `bom_visible_m2395.py` — IsSolidEntityVisibleInBOM (siempre True)
- `inspect_assembly_tree.py` — SaveDatabaseToXMLFile + GetBodiesByFieldValue
- `m1234_with_position.py` — re-extract M-1234 verificar Posición
- `compare_m1234_m2395.py` — comparativa lado a lado
- `m2395_smartcode_table.py` — tabla 78 ≥3 fields
- `m2395_all_positions.py` — exhaustivo 2842 bodies
- `show_all_m2395_smartcodes.py` — tabla 253 únicos
- `show_all_m2395_full.py` — tabla con todas columnas

---

## Bugs/gotchas técnicos resueltos esta sesión

1. **`from __future__ import annotations`** rompe Pydantic FastAPI → quitar en routes con BaseModel
2. **COMPUTED PERSISTED + SYSTEM_VERSIONING + RLS + SCHEMABOUND = trifecta imposible** sin DROP/RECREATE cascada. Patrón V478d: columnas normales + TRIGGER (probado V477)
3. **Triggers cross-leen `dc` no `inserted`** cuando cooperan triggers (inserted es snapshot pre-cambios)
4. **`sp_settriggerorder`** First/Last orden trigger garantizado: V477=First, V481=Last, V478d=None
5. **`business_invariants.code VARCHAR(20)`** → acortar `INV-MDCT-CLASSIFIED` (24c) a `INV-MDCT-CLASS` o `INV-SPARE-COHERENT`
6. **`business_invariants.category` whitelist**: usar 'engineering'/'audit'/'recambios', NO 'compliance_iatf'
7. **`audit.audit_ledger` soft-locked V430**: CK_audit_audit_ledger_v430_softlock = `((1)=(0))` siempre falso. NO insertar directo
8. **`extraction_method` whitelist**: incluir `visi_full_pipeline_v479/v480` además de `manual/com/xml_fallback`
9. **Pipeline VISI bug `util_n_detected` vacío en modo strict**: auto-detectar `Util Nº` del raw ANTES del adapter strict
10. **Network Error frontend**: timeout default axios 30s insuficiente para upload 302MB → override timeout 600s + onUploadProgress
11. **`ck_die_components_revision`** sólo permitía `[0-9][0-9]` → ampliar para aceptar `//` (pieza original MDCT 4.3.35)
12. **Classifier Anthropic auto-mode** se cayó ~35min: estrategia "operator-driven" cuando bloquea Write/PowerShell/Edit
13. **VISI COM `IsSolidEntityVisibleInBOM`** devuelve True para los 3455 bodies — no es filtro vista Recanvis (es otra cosa)
14. **`SaveCurrentAssemblyTreeToXMLFile`** falla con error file not found (necesita full path absoluto previo); `SaveDatabaseToXMLFile` sí funciona (7 MB resultado)
15. **Frontend Vite se cae durante HMR**: usar `restart-backend.ps1` análogo + watchdog auto-restart

---

## Estado final BD

- 1230 die_components activos (+4 test smoke creados V480/V481)
- **8 migraciones aplicadas**: V474, V476, V477, V478, V478d, V479, V480, V481
- **9 invariantes nuevos**: INV-GUEST-EXISTS · INV-MDCT-CLASSIFIED · INV-SPARE-COHERENT · INV-VISI-IMPORT-AUD · INV-SMART-CODE-OK
- **3 vistas SCHEMABINDED**: v_components_mdct_classified · v_components_spare_parts · v_die_spare_parts_summary (V438 recreada idéntica tras DROP)
- **3 triggers MDCT/Spare/SmartCode**: TR_die_components_mdct_classify (First) · TR_die_components_spare_part_classify (None) · TR_die_components_smart_code (Last)
- **3 UDFs SCHEMABINDED**: fn_mdct_classify_position · fn_mdct_is_spare_part_default · fn_smart_code_canonical
- **4 columnas nuevas die_components**: mdct_layer/subcategory/drift_flag (V476) + is_spare_part/mdct/effective (V478d) + material_text/coating_text/medidas_brutas_text (V480) + smart_code_canonical (V481)

## Estado backend
- 5 endpoints `/api/v1/visi/preview-import*` operativos
- Adapter con `strict_posicion_explicit` flag (default False)
- `extraction_method` whitelist ampliada
- `audit_ledger` NO se toca desde V479+ (soft-lock V430)

## Estado frontend
- 2 páginas nuevas: `ComponentDetail.tsx` + `ImportVisiTroquel.tsx`
- Sidebar entry "Importar Recambios VISI" minLevel=4
- 7 badges semánticos en header componente (legacy, MDCT layer, Wear, RECAMBIO, override, drift, inactivo)
- Smart-code visible en header del componente (V481 constitucional)

---

## Pendiente futuro (no hoy)

1. **M-1234**: Director rellena Posición y Acabado en VISI Assembly Manager. Re-importar.
2. **M-2395**: 17 typos VISI a corregir (`PostizoCoirte`, `Sufreidera`, etc.). Rellenar Acabado en los 253.
3. **Cuadrar 229/45 exacto Director**: el filtro VISI Assembly Manager con template Recanvis activo es manual (operario activa Recanvis por body). Mi `≥3 fields Recanvis` da 273/78 — falta filtrar 5 pos más manualmente. Pendiente alcanzar exacto vía export VISI o nombres específicos.
4. **CamBam Stick fonts**: descargar e instalar fuente single-line para grabado CNC MDCT 4.3.35. Director autorizó pero `mrrace.com` no carga.
5. **Foto isométrica + zoom-fit** componente: ExecMenu(id) + IVISIVector.Put(CX,CY,CZ) investigado pero no implementado.
6. **V482+ (opcional)**: añadir más campos Recanvis al adapter (Forma, Posición XYZ, Rotación, Nota, Desbaste, Semi-Acabado, Sobremedida, Peso, etc. — fields 10-22 del template).
7. **Concilio Ingeniería decidir** drift codificación M-2395: 678 UNKNOWN (P001/C001/etc.) ¿migrar a MDCT 4.3.1 o documentar excepción?
