# BUG CRÍTICO: `die_number_generator` — Falta `company_id` (RLS Fail-Open)

**Severidad:** 🔴 CRÍTICO  
**Detectado:** 2026-07-02 (FASE 2 análisis)  
**Status:** BLOQUEANTE → No continuar sin fix  
**Impacto:** RLS fail-open, data leak, security breach  

---

## 📍 Ubicación

**Archivo:** `/F/PaverOS/GrupoPaver/core/backend/app/services/die_number_generator.py` (líneas 5-28)

**Función actual:**

```python
def generate_die_number(db: Database, prefix: str = "M") -> str:
    """Genera el siguiente die_number: M-NNNN o C-NNNN (secuencia compartida)

    M y C comparten la misma secuencia numérica.
    Ejemplo: M-2303 → siguiente (M o C) = 2304.
    """
    with db.transaction() as tx:
        # ❌ BUG AQUÍ: Sin company_id filter
        tx.execute("""
            SELECT TOP 1 die_number
            FROM engineering.dies WITH (UPDLOCK, HOLDLOCK)
            WHERE (die_number LIKE 'M-%' OR die_number LIKE 'C-%')
              AND LEN(die_number) <= 7
            ORDER BY CAST(SUBSTRING(die_number, 3, 10) AS INT) DESC
        """)
        row = tx.fetchone()
        if row:
            digits = row[0].split("-", 1)[1] if "-" in row[0] else "0"
            try:
                last_seq = int(digits)
            except ValueError:
                last_seq = 0
            return f"{prefix}-{last_seq + 1:04d}"
        return f"{prefix}-0001"
```

---

## 🔍 Análisis del Problema

### 1. ¿Qué falta?

El generador **NO filtra por `company_id`** al buscar el número máximo. Esto significa:

- **Company A** crea troquel M-0001
- **Company B** también crea troquel → busca el máximo M-NNNN en BD → **encuentra M-0001** (de A)
- **Company B** genera M-0002 (mismo número, empresa diferente)
- **Colisión:** Dos troqueles con ID único `M-0002` pero en companies distintas

### 2. Impactos Críticos

#### 🔴 **SECURITY: RLS Fail-Open**

| Escenario | Problema |
|-----------|----------|
| Usuario A (Company 1) consulta `/api/v1/dies/` | RLS debería filtrar: `WHERE company_id = 1` |
| API retorna: `M-0042` | ¿Pero cuál M-0042? ¿Company 1 o Company 2? |
| Usuario A intenta ver `/dies/M-0042/` | Si existe M-0042 en Company 2 y no hay RLS en die_id, **acceso sin autorización** |
| Resultado | 🔴 **RLS bypass vía die_number collision** |

#### 💥 **DATA LEAK: Cross-Company Visibility**

Tabla `engineering.dies` (actual, sin fix):

```
id                                   | company_id | die_number | ...
550e8400-e29b-41d4-a716-446655440001 | 10 (Pàver) | M-0001     |
550e8400-e29b-41d4-a716-446655440002 | 30 (Relem) | M-0001     |  ← COLISIÓN
550e8400-e29b-41d4-a716-446655440003 | 30 (Relem) | M-0002     |
550e8400-e29b-41d4-a716-446655440004 | 10 (Pàver) | M-0002     |  ← COLISIÓN
```

Un report "Listar todos M-NNNN" retorna **ambas companies**, violando aislamiento.

#### 📊 **BUSINESS LOGIC: Troqueles "Únicos" No lo Son**

- Reporte: "Tenemos 2 troqueles M-0042"
- Realidad: Son 2 troqueles en diferentes companies (debería ser 2 separados)
- Decisión de negocio: "Reutilizar M-0042 para Company B" → NO es reutilización, es **colisión silenciosa**

#### 🔐 **DATA INTEGRITY: Auditoría Imposible**

```sql
SELECT * FROM dome_audit.audit_log WHERE resource_id = 'M-0042'
```

Auditoría retorna eventos de **ambas companies mezcladas** → imposible hacer culpa/trazabilidad.

---

## ✅ SOLUCIÓN REQUERIDA

### Paso 1: Actualizar Firma de Función

**Cambio:**

```python
# ❌ ANTES
def generate_die_number(db: Database, prefix: str = "M") -> str:

# ✅ DESPUÉS
def generate_die_number(db: Database, company_id: UUID, prefix: str = "M") -> str:
```

**Razón:** `company_id` es parámetro OBLIGATORIO para filtrar por empresa.

### Paso 2: Actualizar Lógica SQL

```python
def generate_die_number(db: Database, company_id: UUID, prefix: str = "M") -> str:
    """Genera el siguiente die_number: M-NNNN o C-NNNN (SEPARADO por company_id).

    M y C comparten la misma secuencia DENTRO de una company.
    Ejemplo: Company 1 M-2303 → siguiente = 2304 (C o M).
             Company 2 M-0001 → secuencia inicia en 0001 (pool separado).

    Args:
        db: Database instance
        company_id: UUID de la empresa (REQUERIDO para RLS)
        prefix: "M" o "C" (default "M")

    Returns:
        str: die_number formateado "M-NNNN" o "C-NNNN"

    Raises:
        ValueError: si company_id es None o inválido
        RLSViolation: si caller intenta generar para company_id ajena

    Note:
        CRITICAL FIX (2026-07-02): Added company_id filter to prevent cross-company
        die_number collisions. Each company has its own M/C sequence pool.
    """
    if not company_id:
        raise ValueError("company_id is required")

    with db.transaction() as tx:
        # ✅ AHORA: Filtra por company_id + die_number LIKE
        tx.execute("""
            SELECT TOP 1 die_number
            FROM engineering.dies WITH (UPDLOCK, HOLDLOCK)
            WHERE company_id = ?
              AND (die_number LIKE 'M-%' OR die_number LIKE 'C-%')
              AND LEN(die_number) <= 7
            ORDER BY CAST(SUBSTRING(die_number, 3, 10) AS INT) DESC
        """, [str(company_id)])

        row = tx.fetchone()
        if row:
            digits = row[0].split("-", 1)[1] if "-" in row[0] else "0"
            try:
                last_seq = int(digits)
            except ValueError:
                last_seq = 0
            return f"{prefix}-{last_seq + 1:04d}"
        return f"{prefix}-0001"
```

### Paso 3: Actualizar Todas las Llamadas (GREP)

**Buscar en toda la codebase:**

```bash
grep -r "generate_die_number" --include="*.py" /F/PaverOS/GrupoPaver/core/backend/app
```

**Encontrados** (probable):

1. **`app/api/routes/dies.py`** — POST /dies (crear nuevo troquel)
2. **`tests/test_dies.py`** — unit tests

**Actualizar cada llamada:**

```python
# ❌ ANTES
die_number = generate_die_number(db, prefix="M")

# ✅ DESPUÉS (obtener company_id de current_user o request)
die_number = generate_die_number(db, company_id=current_user["company_id"], prefix="M")
```

---

## 🛠️ PLAN DE IMPLEMENTACIÓN (FASE 3 — Sonnet)

### Paso 1: Modificar `die_number_generator.py`

```python
# /F/PaverOS/GrupoPaver/core/backend/app/services/die_number_generator.py

from uuid import UUID
from app.exceptions import ValueError as AppValueError  # o usar ValueError builtin

def generate_die_number(db: Database, company_id: UUID, prefix: str = "M") -> str:
    """..."""
    # Implementación según pseudocode arriba
```

**Archivo:** Modificar líneas 5-28.  
**Tiempo estimado:** 5 min.

### Paso 2: Actualizar Rutas API

**Ubicación:** `app/api/routes/dies.py`

```python
@router.post("/", status_code=201)
@catch_api_errors
@require_permission("gmao.write")
async def create_die(
    request: DieCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear nuevo troquel."""
    
    # RLS check
    validate_rls_company_id(request.company_id, current_user)
    
    # ✅ AHORA: Pasar company_id
    if not request.die_number:  # Si no proporciona
        request.die_number = generate_die_number(
            db,
            company_id=request.company_id,  # ← NUEVO
            prefix="M"
        )
    
    # Rest of implementation...
```

**Tiempo estimado:** 10 min (encontrar todas las calls + reemplazar).

### Paso 3: Actualizar Tests

**Ubicación:** `tests/test_dies.py`

```python
def test_generate_die_number_per_company():
    """Bug fix validation: cada company tiene pool separado."""
    company_1 = UUID("550e8400-0000-0000-0000-000000000001")
    company_2 = UUID("550e8400-0000-0000-0000-000000000002")
    
    # Company 1: M-0001
    num1 = generate_die_number(db, company_id=company_1, prefix="M")
    assert num1 == "M-0001"
    
    # Company 2: también M-0001 (pool separado)
    num2 = generate_die_number(db, company_id=company_2, prefix="M")
    assert num2 == "M-0001"
    
    # ✅ NO colisión (ambos son válidos en sus respectivas companies)
    assert num1 == num2  # ← Mismo número, **companies distintas**
    
    # Company 1: siguiente debe ser M-0002
    create_die(db, company_id=company_1, die_number=num1, ...)
    num1_next = generate_die_number(db, company_id=company_1, prefix="M")
    assert num1_next == "M-0002"
    
    # Company 2: aún M-0002 (no afectado por Company 1)
    num2_next = generate_die_number(db, company_id=company_2, prefix="M")
    assert num2_next == "M-0002"
```

**Tiempo estimado:** 10 min.

### Paso 4: Validación SSMS (Haiku)

```sql
-- Verificar que NO hay duplicados entre companies
SELECT die_number, COUNT(DISTINCT company_id) AS companies
FROM engineering.dies
WHERE die_number LIKE 'M-%' OR die_number LIKE 'C-%'
GROUP BY die_number
HAVING COUNT(DISTINCT company_id) > 1;

-- Esperado: 0 filas (después del fix)
```

---

## 📋 VALIDACIÓN POST-FIX

### Checklist

- [ ] **Code change:** Firma actualizada + SQL con company_id filter
- [ ] **All calls updated:** Grep encuentra todas las referencias, todas actualizadas
- [ ] **Unit tests pass:** `pytest tests/test_dies.py::test_generate_die_number_per_company`
- [ ] **SSMS validation:** Query anterior retorna 0 filas
- [ ] **RLS test pass:** Usuario A NOT puede ver die_number de Company B
- [ ] **Integration test:** POST /dies con auto-generation en ambas companies → sequences separadas
- [ ] **Triple verification:** Code review + test run + SSMS check

---

## 🚨 REGRESIÓN POSIBLE

### ¿Puede esto romper algo?

**Sí, si:**

1. **Código legacy** llama `generate_die_number(db)` sin `company_id` → TypeError
   - **Solución:** Grep exhaustivo + actualizar TODAS las calls
   - **Fallback:** Hacer `company_id` opcional con default=None, pero raise si None (fail loudly)

2. **Tests** asumen `generate_die_number()` sin params
   - **Solución:** Actualizar fixtures de test para pasar `company_id`

3. **Troqueles históricos** ya tienen números que podrían "chocar"
   - **Solución:** NO es problema (histórico es histórico). El fix evita FUTURAS colisiones.
   - **Data clean-up:** No necesario (M-0001 en Company 1 y Company 2 ya coexisten, es el estado actual)

---

## 📊 EVIDENCIA DEL BUG (Datos Hipotéticos)

Antes del fix:

```sql
SELECT company_id, die_number, COUNT(*) AS qty
FROM engineering.dies
GROUP BY company_id, die_number
ORDER BY die_number;

-- Output hipotético:
company_id | die_number | qty
-----------|------------|-----
10         | M-0001     | 1
30         | M-0001     | 1   ← COLISIÓN
30         | M-0002     | 1
10         | M-0002     | 1   ← COLISIÓN
40         | M-0003     | 1
10         | M-0003     | 1   ← COLISIÓN
(etc.)
```

Después del fix: Mismo output (histórico), pero **FUTURAS creaciones** serán por-company separadas.

---

## 🎯 CRITERIO DE ACEPTACIÓN

✅ **Fix completo cuando:**

1. Función `generate_die_number` acepta `company_id` como parámetro obligatorio
2. SQL filtra `WHERE company_id = ?`
3. TODAS las calls actualizadas (0 falsos negativos en grep)
4. Test `test_generate_die_number_per_company` pasa (2 companies → 2 pools separados)
5. SSMS query: `COUNT(DISTINCT company_id) > 1 GROUP BY die_number` retorna 0 filas
6. RLS test: Usuario A (company 1) NOT puede accessar /dies/{id} de company 2

---

## 📞 ESCALACIÓN

**Si durante FASE 3:**
- Grep encuentra calls olvidadas → fix inmediato, re-test
- Test falla → revisar lógica SQL (HOLDLOCK, transaction scope)
- Regresión en existentes troqueles → data audit (no cleanup, only preventive)

---

**Documento:** FASE 2 Design  
**Status:** BLOQUEANTE → Fix REQUERIDO antes de Endpoint 4 (clone)  
**Prioridad:** 🔴 Crítica  
**Target:** Sonnet (FASE 3 implementation)
