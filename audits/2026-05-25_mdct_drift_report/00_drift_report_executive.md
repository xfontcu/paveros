# Reporte Forense Drift MDCT 4.3.1

**Fecha**: 2026-05-25
**Migraciones aplicadas**: V476 (clasificación auto) + V477 (TRIGGER)
**Tabla auditada**: `engineering.die_components` (1226 filas activas)
**Manual referencia**: MDCT v6.4 sección 4.3.1

---

## Resumen ejecutivo

| Estado | Componentes | % |
|---|---|---|
| Coherentes (MDCT ✓ vs legacy_category ✓) | 305 | 24.9% |
| **Drift** (MDCT vs legacy_category divergentes) | **243** | **19.8%** |
| **UNKNOWN** (position_code fuera 1000-3999) | **678** | **55.3%** |
| Total | 1226 | 100% |

**Hallazgo crítico**: solo el **24.9%** de los componentes en BD cumplen la especificación MDCT 4.3.1 sin discrepancia. El **75.1%** requiere revisión Ingeniería.

---

## (A) Top 12 troqueles con drift+unknown

| Troquel | Total | Drift | Unknown | Coherente |
|---|---|---|---|---|
| **M-2395** | 34 | 28 | 0 | 6 |
| M-2006 | 23 | 4 | 14 | 5 |
| M-2044 | 23 | 4 | 14 | 5 |
| M-2011 | 23 | 4 | 14 | 5 |
| M-2050 | 23 | 4 | 14 | 5 |
| M-2045 | 23 | 4 | 14 | 5 |
| M-2034 | 23 | 4 | 14 | 5 |
| M-2012 | 23 | 4 | 14 | 5 |
| M-2032 | 23 | 4 | 14 | 5 |
| M-2022 | 23 | 4 | 14 | 5 |
| M-2024 | 23 | 4 | 14 | 5 |
| M-2038 | 23 | 4 | 14 | 5 |

**Patrón**: M-2006..M-2050 (excepto M-2395) tienen exactamente 23 componentes con 4 drift + 14 UNKNOWN. Indica **seed/test data** poblado con misma plantilla. M-2395 es real (34 componentes, todos drift de tipo "punch en rango Placa").

---

## (B) Drift por categoría legacy vs MDCT

| Legacy `component_category` | MDCT `mdct_subcategory` | Drift count |
|---|---|---|
| `punch` (punzón) | **Placa** (rango 1000-1099) | **172** |
| `die` (matriz) | **Postizo Doblado** (rango 1200-1499) | **57** |
| `stripper` (pisador) | **Placa** (rango 1000-1099) | **12** |
| `die` (matriz) | **Punzón** (rango 3200-3499) | **2** |

**Lectura**:
- **172 punches catalogados en posiciones de Placa Inferior (10xx)** ← según MDCT 4.3.1 las placas empiezan en 1001. Esos punches están físicamente en placa inferior (drift codificación).
- **57 dies (matrices) en rango Postizo Doblado** (12xx-14xx) ← matriz en sub-zona doblado intermedia.
- **12 strippers (pisadores) en rango Placa Inferior** ← pisadores no deberían tener position_code 1000s según manual.
- **2 dies en rango Punzón Superior (32xx)** ← matrices en zona alta del troquel.

---

## (C) UNKNOWN: codificaciones fuera del rango MDCT 4.3.1

678 componentes (55.3%) con `position_code` NO numérico 1000-3999:

| Primera letra | Longitud | Cantidad | Sample |
|---|---|---|---|
| `P` (placas?) | 4 | 150 | P001..P003 |
| `R` (regletas?) | 4 | 100 | R001..R002 |
| `D` (dies?) | 4 | 100 | D001..D002 |
| `C` (casquillos?) | 4 | 100 | C001..C002 |
| `G` (guías?) | 4 | 50 | G001 |
| `E` (ejectores?) | 4 | 50 | E001 |
| `S` (strippers?) | 4 | 50 | S001 |
| `L` (lift?) | 4 | 50 | L001 |
| `H` (holders?) | 4 | 25 | H001 |
| `9` (testing 999x?) | 4 | 3 | 9991..9993 |

**Lectura**:
- Letra+3-dígitos = **Smart-Coding paralelo** documentado en memoria `paverbd-manual-mdct`. Convención que coexiste con MDCT pero NO está autorizada por el manual.
- 999x = bodies de **test/seed** que se deberían eliminar o etiquetar.

---

## Decisiones para Ingeniería

1. **¿Migrar los 678 UNKNOWN al esquema MDCT 4.3.1?** Mapping sugerido:
   - `P001..Pnnn` → `1001..10nn` (Placa Inferior)
   - `C001..Cnnn` → `1500..15nn` (Normalizado guiado)
   - `G001..Gnnn` → `1500..15nn` (Normalizado guiado)
   - `S001..Snnn` → no tiene rango propio en MDCT (pisadores no tienen rango específico → consensuar)
   - `999x` → eliminar (seed test)
2. **¿Corregir los 172 punches en rango Placa?** Si son punches reales, deberían estar en 3200-3499 (Superior Punzón).
3. **¿Aceptar drift como excepción documentada?** Si M-2395 representa convención real Páver, actualizar MDCT v6.5 para incluir esta variante en 4.3.1.

---

## SQL para drill-down forense

```sql
-- Drift detalle por troquel
SELECT d.die_number, dc.position_code, dc.component_category AS legacy,
       dc.mdct_layer, dc.mdct_subcategory
FROM engineering.die_components dc
JOIN engineering.dies d ON d.id = dc.die_id
WHERE dc.is_active = 1 AND dc.mdct_drift_flag = 1
ORDER BY d.die_number, dc.position_code;

-- UNKNOWN por troquel
SELECT d.die_number, dc.position_code, dc.component_category
FROM engineering.die_components dc
JOIN engineering.dies d ON d.id = dc.die_id
WHERE dc.is_active = 1 AND dc.mdct_layer = 'UNKNOWN'
ORDER BY d.die_number, dc.position_code;
```
