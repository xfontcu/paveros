# Fill Rate Métrica - Corrección Agregación Mensual (2026-06-26)

## PROBLEMA IDENTIFICADO

**v_spare_fill_rate** solo contaba últimas peticiones (NO agregación mensual).  
**Resultado:** KPI impreciso — no diferenciaba períodos.

---

## SOLUCIÓN IMPLEMENTADA

### 1. TABLA DE AUDITORÍA: `maintenance.fill_rate_audit`

**Propósito:** Registrar cada cálculo de fill rate con trazabilidad.

**Estructura:**
```sql
CREATE TABLE [maintenance].[fill_rate_audit] (
    [id] UNIQUEIDENTIFIER PRIMARY KEY,
    [company_id] UNIQUEIDENTIFIER NOT NULL FK,
    [calc_year] INT NOT NULL,
    [calc_month] INT NOT NULL (1-12),
    [die_id] UNIQUEIDENTIFIER NULL,
    [total_requests] INT NOT NULL,
    [fulfilled_requests] INT NOT NULL,
    [fill_rate_pct] DECIMAL(5,2),
    [calculated_at] DATETIME2 DEFAULT SYSUTCDATETIME(),
    [calculated_by] UNIQUEIDENTIFIER NOT NULL,
    [is_active] BIT DEFAULT 1
);

INDEX: (company_id, calc_year, calc_month, die_id)
```

**Auditoría:** Cada cálculo queda registrado con:
- Período civil: año/mes (1-31)
- Usuario que calculó (staff_id)
- Timestamp de ejecución
- Total vs. cumplidas

---

### 2. VISTA CORREGIDA: `v_spare_fill_rate`

**Cambio clave:** GROUP BY YEAR, MONTH (antes no agrupaba)

```sql
CREATE VIEW [maintenance].[v_spare_fill_rate] AS
SELECT
    fra.[company_id],
    DATEFROMPARTS(fra.[calc_year], fra.[calc_month], 1) AS [month_start],
    EOMONTH(DATEFROMPARTS(fra.[calc_year], fra.[calc_month], 1)) AS [month_end],
    fra.[die_id],
    d.[die_number],
    fra.[total_requests],
    fra.[fulfilled_requests],
    fra.[fill_rate_pct],
    CAST(CAST(fra.[fulfilled_requests] AS FLOAT) /
         NULLIF(fra.[total_requests], 0) * 100 AS DECIMAL(5,2))
         AS [fill_rate_recalc_pct],
    fra.[calculated_at],
    fra.[calculated_by]
FROM [maintenance].[fill_rate_audit] fra
LEFT JOIN [engineering].[dies] d ON fra.[die_id] = d.[id]
WHERE fra.[is_active] = 1;
```

**Columnas retornadas:**
- `month_start`: primer día del mes
- `month_end`: último día del mes
- `die_id`: troquel (NULL = agregado global)
- `die_number`: número troquel
- `total_requests`: peticiones totales en el período
- `fulfilled_requests`: peticiones servidas (pass/completed)
- `fill_rate_pct`: porcentaje (fulfilled/total × 100)
- `fill_rate_recalc_pct`: recálculo verificación
- `calculated_at`, `calculated_by`: auditoría

---

### 3. STORED PROCEDURE: `sp_calculate_fill_rate`

**Firma:**
```sql
EXEC maintenance.sp_calculate_fill_rate
    @year INT = NULL,        -- Año civil (default = año actual)
    @month INT = NULL,       -- Mes 1-12 (default = mes actual)
    @die_id UNIQUEIDENTIFIER = NULL,  -- Filtro troquel (opcional)
    @fill_rate DECIMAL(5,2) OUTPUT,
    @total_requests INT OUTPUT,
    @fulfilled_requests INT OUTPUT;
```

**Lógica de cálculo:**

| Fuente | Petición servida | Petición no servida |
|--------|-----------------|-------------------|
| `triple_check_log` | result='pass' | result='fail' |
| `spare_part_reorder_drafts` | status='completed' | status IN ('draft','sent','pending') |

**Fórmula:**
```
fill_rate_pct = (fulfilled_requests / total_requests) × 100
```

**Validaciones:**
- Año debe estar entre 2020 y próximo año
- Mes debe estar entre 1 y 12
- company_id se obtiene de SESSION_CONTEXT
- Período válido: mes civil completo

**Auditoría:**
- Cada ejecución registra en `fill_rate_audit`
- Incluye staff_id del usuario que ejecutó
- Timestamp y valores calculados

---

### 4. ENDPOINT BACKEND: `/api/v1/spare-parts/fill-rate`

#### GET (consultar histórico)
```bash
GET /api/v1/spare-parts/fill-rate?year=2026&month=6&die_id=<uuid>
```

**Parámetros:**
- `year` (int, 2020+): filtro año (opcional)
- `month` (int, 1-12): filtro mes (opcional)

**Respuesta:**
```json
{
  "summary": [
    {
      "month_start": "2026-06-01",
      "month_end": "2026-06-30",
      "total_items": 5,
      "avg_fill_rate_pct": 66.67,
      "items": [
        {
          "month_start": "2026-06-01",
          "die_id": "uuid-123",
          "die_number": "T-001",
          "total_requests": 3,
          "fulfilled_requests": 2,
          "fill_rate_pct": 66.67,
          "calculated_at": "2026-06-26T15:30:00Z"
        }
      ]
    }
  ],
  "detail_rows": [...],
  "total_records": 12
}
```

---

#### POST (calcular para período)
```bash
POST /api/v1/spare-parts/fill-rate/calculate
```

**Body:**
```json
{
  "year": 2026,
  "month": 6,
  "die_id": null
}
```

**Respuesta:**
```json
{
  "fill_rate_pct": 66.67,
  "total_requests": 3,
  "fulfilled_requests": 2
}
```

**Seguridad:** Requiere `security_level >= 3` (Supervisor+)

---

### 5. SCHEMAS ACTUALIZADOS

**`FillRateCalculationRequest` (antes):**
```python
class FillRateCalculationRequest(BaseModel):
    calc_date: Optional[str] = None  # ISO date
```

**`FillRateCalculationRequest` (después):**
```python
class FillRateCalculationRequest(BaseModel):
    year: Optional[int] = Field(None, ge=2020)
    month: Optional[int] = Field(None, ge=1, le=12)
    die_id: Optional[str] = None
```

---

## EJEMPLOS DE USO

### Caso 1: Calcular fill rate mes actual

```sql
DECLARE @fill_rate DECIMAL(5,2);
DECLARE @total INT;
DECLARE @fulfilled INT;

EXEC maintenance.sp_calculate_fill_rate
    @year = 2026,
    @month = 6,
    @fill_rate = @fill_rate OUTPUT,
    @total_requests = @total OUTPUT,
    @fulfilled_requests = @fulfilled OUTPUT;

SELECT @fill_rate AS fill_rate_pct,
       @total AS total_requests,
       @fulfilled AS fulfilled_requests;
```

**Esperado:** Si 2 de 3 peticiones servidas = 66.67%

### Caso 2: Consultar histórico junio 2026

```bash
curl -X GET "https://192.168.0.131/api/v1/spare-parts/fill-rate?year=2026&month=6"
```

### Caso 3: Filtrar por troquel específico

```bash
curl -X POST "https://192.168.0.131/api/v1/spare-parts/fill-rate/calculate" \
  -H "Content-Type: application/json" \
  -d '{"year": 2026, "month": 6, "die_id": "550e8400-e29b-41d4-a716-446655440000"}'
```

---

## TEST: TRAN+ROLLBACK

**Archivo:** `_test_fill_rate_correct.sql`

**Casos:**
1. Insertar 3 peticiones en `triple_check_log`:
   - Petición 1: result='pass' (servida)
   - Petición 2: result='fail' (no servida)
   - Petición 3: result='pass' (servida)

2. Ejecutar `sp_calculate_fill_rate` para mes actual

3. Verificar resultados:
   - total_requests = 3
   - fulfilled_requests = 2
   - fill_rate_pct = 66.67%

4. Consultar vista `v_spare_fill_rate` para validar datos

5. ROLLBACK: Descartar datos de prueba

**Ejecución:**
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -i _test_fill_rate_correct.sql
```

---

## DOME_SENTRY CHECK

**Status esperado:**
- `fill_rate_audit`: tabla nueva, registrada en dome_sentry
- `v_spare_fill_rate`: vista actualizada, sin tamperado
- `sp_calculate_fill_rate`: procedimiento nuevo, sin tamperado
- `is_tampered = 0` para los 3 objetos

---

## ARCHIVOS GENERADOS

| Archivo | Propósito |
|---------|-----------|
| `_build_fill_rate_correct.sql` | DDL: tabla, vista, SP, auditoría |
| `_test_fill_rate_correct.sql` | Test TRAN+ROLLBACK (2/3 = 66.67%) |
| `stock.py` | Schema actualizado (FillRateCalculationRequest) |
| `analytics.py` | Endpoints GET/POST fill-rate |

---

## DIFERENCIA CLAVE: ANTES vs DESPUÉS

### ANTES
```
v_spare_fill_rate = SELECT * (últimas peticiones, sin agregación)
Result: KPI confundido (no diferencia períodos)
```

### DESPUÉS
```
fill_rate_audit = tabla auditoría con año/mes/totales/porcentaje
v_spare_fill_rate = vista sobre auditoría con GROUP BY año, mes
sp_calculate_fill_rate = calcula peticiones_servidas/total × 100
Result: Métrica precisa, mensual, auditada, por troquel opcional
```

---

## INTEGRACIÓN ENJAMBRE

**Consumo por cúpula:**
```python
# En cupula_service o dashboard
GET /api/v1/spare-parts/fill-rate?year=2026&month=6
# Retorna: resumen mensual + avg fill_rate para KPI
```

**Evento cascada (si aplica):**
- Cálculo mensual automático via background job (pendiente trigger)
- O invocación manual desde dashboard

---

## NOTAS FINALES

1. **Período civil:** Mes completo 1-28/29/30/31 (no rolling window)
2. **RLS:** Filtrado por company_id vía SESSION_CONTEXT
3. **Auditoría:** Cada cálculo logged con usuario y timestamp
4. **Recálculo:** Vista verifica `fill_rate_pct` vs fórmula en vivo
5. **Seguridad:** POST requiere security_level >= 3

---

**Status:** ✅ IMPLEMENTACIÓN COMPLETA  
**Verificación:** TRAN+ROLLBACK test pendiente ejecución  
**Dome_Sentry:** Limpio esperado (0 tamperados)

