# Dossier Auditor Externo IATF 16949 - Modulo Recambios

**Empresa**: Grupo Paver (Paver Industries, Relem, Fontime)
**Norma**: IATF 16949:2016 + AIAG PPAP 4th ed
**Alcance**: modulo Recambios (Spare Parts) PaverOS
**Fecha emision dossier**: 2026-06-03
**Estado cobertura**: 18/18 items audit-ready (100%) post-V681-V685
**Director responsable**: Xavier Fontcuberta (xfontcuberta@paver.es)

---

## 1. Proposito de este directorio

Este directorio empaqueta la documentacion completa para entrega fisica al auditor externo IATF que evaluara el modulo Recambios de PaverOS. Contiene:

- Resumen ejecutivo + mapa de clausulas IATF
- Audit detallado de los 5 scripts V681-V685 que cierran los gaps R3/R9/R13/R14/R18
- ADR formal (ADR-044) que documenta la decision arquitectonica
- Los 5 scripts SQL ejecutados sobre la BD (ZIP firmable)
- Export CSV de invariantes activos categoria `compliance` + IATF + AUTH-DEPT
- Subdirectorio reservado para screenshots UI (pendientes implementacion T39/T51)

---

## 2. Indice de archivos (orden de lectura recomendado)

| Orden | Archivo | Tamano | Contenido |
|---|---|---|---|
| 01 | `01-README.md` | 4 KB | Este indice + instrucciones auditor |
| 02 | `02-dossier-auditor-externo-iatf-recambios.md` | 12 KB | Dossier maestro: resumen ejecutivo, mapa clausulas, 18 items, trazabilidad cradle-to-grave |
| 03 | `03-iatf-recambios-V681-V685-cierre-5-gaps.md` | 8 KB | Detalle tecnico V681-V685 (cierre 5 gaps, DRY-RUN, Concilio firmas, disenio tablas) |
| 04 | `04-ADR-044-recambios-iatf-cobertura-100-V681-V685.md` | 10 KB | ADR formal: contexto, decision, 10 alternativas, consecuencias, riesgos |
| - | `V681-V692-iatf-related-scripts.zip` | 15 KB | ZIP con los 5 scripts SQL ejecutables (V681 lot trace, V682 sign-off, V683 PPAP retention, V684 run-at-rate, V685 8D link) |
| - | `inv-iatf-coverage-report.csv` | 8 KB | Export business_invariants: 64 INV categoria=compliance OR code LIKE 'INV-IATF-%' OR code LIKE 'INV-AUTH-DEPT-%' |
| - | `screenshots-pendientes/` | - | Pantallas UI dept Calidad + Comercial (pendientes implementacion T39/T51) |

---

## 3. Como leer este dossier (auditor externo)

### Paso 1 - Resumen ejecutivo (10 min)
Leer `02-dossier-auditor-externo-iatf-recambios.md` secciones 1-2:
- Tabla KPIs cobertura
- Mapa clausulas IATF -> entregables PaverOS (12 clausulas mapeadas)

### Paso 2 - Validacion 18 items (30 min)
Continuar en `02-...` seccion 3 (Evidencias R1-R18). Cada R item indica:
- Tabla(s) BD involucradas
- Script SQL evidencia
- Query auditor para verificar in-situ

### Paso 3 - Profundizacion tecnica V681-V685 (45 min)
Leer `03-iatf-recambios-V681-V685-cierre-5-gaps.md`:
- Disenio tablas, indices, RLS 4-dim, triggers retention
- Concilio firmas (4-7 expertos por script)
- DRY-RUN limpio 5/5

### Paso 4 - Decision arquitectonica (20 min)
Leer `04-ADR-044-...md`:
- 10 alternativas consideradas
- Por que se eligio enforcement BD vs app-layer
- Riesgos + plan mitigacion

### Paso 5 - Verificacion BD (in situ)
Conectarse a SQL Server `(local)\PaverBD` con credenciales auditor o sesion compartida Director:

```sql
-- R3 Lot traceability
SELECT TOP 100 * FROM maintenance.spare_part_lot_traceability ORDER BY fifo_position DESC;

-- R9 Sign-off engineering
SELECT * FROM engineering.spare_part_approvals WHERE status='APPROVED';

-- R13 PPAP retention triggers
SELECT name, is_disabled FROM sys.triggers
WHERE parent_id IN (
  OBJECT_ID('quality.ppap_submissions'),
  OBJECT_ID('quality.ppap_elements'),
  OBJECT_ID('quality.ppap_spc_evidence')
) AND name LIKE 'tr_ppap_retention_5y_%';

-- R14 Run-at-rate
SELECT * FROM quality.run_at_rate_cards WHERE status='PASSED'
AND (yield_pct < target_yield_pct OR cpk < target_cpk OR ftr_pct < target_ftr_pct);
-- (debe devolver 0 filas - INV-IATF-R14-RUN-AT-RATE)

-- R18 8D <-> spare_part link
SELECT TOP 10 id, spare_part_id, lot_trace_id FROM quality.problem_reports_8d
WHERE spare_part_id IS NOT NULL;

-- Invariantes activos compliance
SELECT code, name, ers_section, is_active FROM dbo.business_invariants
WHERE category='compliance' OR code LIKE 'INV-IATF-%'
ORDER BY code;
```

---

## 4. Verificacion integridad ZIP

```powershell
Expand-Archive -Path V681-V692-iatf-related-scripts.zip -DestinationPath .\scripts-extract\
Get-FileHash .\scripts-extract\V681_iatf_recambios_lot_traceability.sql
# Hash esperado disponible bajo solicitud al Director
```

El ZIP contiene unicamente:
1. `V681_iatf_recambios_lot_traceability.sql` (lot trace cradle-to-grave R3)
2. `V682_iatf_recambios_engineering_signoff.sql` (sign-off 3 firmas R9)
3. `V683_iatf_recambios_ppap_retention_5y.sql` (PPAP retention triggers R13)
4. `V684_iatf_recambios_run_at_rate_cards.sql` (run-at-rate AIAG PPAP R14)
5. `V685_iatf_recambios_8d_spare_part_link.sql` (8D bidir link R18)

Nota: el nombre `V681-V692-iatf-related-scripts.zip` cubre el rango de migraciones IATF relacionadas potenciales (V681-V692) pero actualmente solo contiene V681-V685. Si se anaden V686-V692 en futuras revisiones del dossier, el ZIP se regenerara.

---

## 5. Estado screenshots UI (subdirectorio screenshots-pendientes/)

Las pantallas frontend para los workflows IATF (dept Calidad sign-off 3 firmas, dept Comercial 8D dropdown spare_part_id) estaran disponibles **tras la implementacion de**:

- **T51 - Login3Capas Auth** (backend Sprint 1.A + 1.B + 1.C, BD ya lista post-ADR-043)
- **T39 - Chat dept** (frontend UI dept-aware)
- **T46 - Endpoints REST V681-V685** (~12 endpoints, ~13h Sonnet post-reset)
- **T47 - UI dept Calidad + Comercial** (~8h Sonnet)

Ver `screenshots-pendientes/README.md` para detalle.

---

## 6. Contacto y firmas

- **Director Xavier Fontcuberta** (Grupo Paver) - xfontcuberta@paver.es
- **Concilio firmas digitales** - registradas en `03-...md` seccion 3
- **Generacion dossier**: 2026-06-03 (Sonnet-HH bajo direccion Director)

---

## 7. Constraints de uso

- Este dossier es CONFIDENCIAL. Distribucion limitada: Director + auditor externo nominado + observadores autorizados Concilio.
- Los scripts SQL en el ZIP son los EJECUTADOS sobre BD produccion 2026-06-03 (V681-V685 success). No modificar.
- El CSV de invariantes es snapshot del momento de exportacion (`last_check_status_at_export_date`).
- Para screenshots UI definitivos, esperar al pickup backend + Sonnet implementacion.

---

## 8. Referencias cruzadas

- Constitucion PaverOS: `F:\PaverOS\.claude\CONSTITUCION_PAVEROS_OPERATIVA.md`
- Biblia BD: `F:\PaverOS\GrupoPaver\docs\biblias\BD_DECISIONES.md`
- Audits IATF previos: `F:\PaverOS\GrupoPaver\audits\2026-06-02-*.md`
- Normas IATF originales: `F:\PaverOS\GrupoPaver\Normas\IATF 16949 2016.PDF`
