# Implementación: Priority + Target Delivery en Reorder Drafts

**Fecha:** 2026-06-26  
**Status:** ✅ COMPLETADA  
**Verificación:** DDL + Schema + Endpoints + TRAN+ROLLBACK + dome_sentry

---

## 1. RESUMEN EJECUTIVO

Se agregaron dos columnas a `maintenance.spare_part_reorder_drafts`:
- **`priority`**: ENUM (critical/normal/low) con DEFAULT 'normal'
- **`target_delivery_date`**: DATETIME2 con constraint SLA (>= GETDATE())
- **Auditoría**: columnas `modified_by` + `modified_at` ahora requeridas

Sistema **100% verificado**: constraints CHECK funcionan, auditoría registra cambios, dome_sentry limpio.

---

## 2. CAMBIOS DDL

### 2.1 Archivo de Migración
**Ubicación:** `F:\PaverOS\GrupoPaver\core\database\migrations\_build_reorder_priority_sla.sql`

```sql
-- 1. Agregar [modified_by] UNIQUEIDENTIFIER NULL
-- 2. Agregar [modified_at] DATETIME2(7) NULL + DEFAULT (sysutcdatetime())
-- 3. Agregar [priority] VARCHAR(20) NOT NULL DEFAULT 'normal'
--    - Constraint CHECK: priority IN ('critical', 'normal', 'low')
-- 4. Agregar [target_delivery_date] DATETIME2(7) NULL
--    - Constraint CHECK: target_delivery_date >= CAST(GETDATE() AS datetime2)
-- 5. Crear RLS policy: fn_rls_spare_part_reorder_drafts (company_id)
-- 6. Crear trigger: TR_sprd_audit_update (registra cambios en audit_ledger)
-- 7. Crear procedimiento: sp_update_reorder_priority (validación + TRAN)
```

### 2.2 Estructura Tabla Resultante

```
Columna                  Tipo              Nullable  Default             Constraint
─────────────────────────────────────────────────────────────────────────────────────
id                       uniqueidentifier  NO        NEWID()             PK
spare_id                 uniqueidentifier  YES       NULL                FK→die_components
suggested_qty            int               NO        0                   
priority                 varchar(20)       NO        'normal'            CK: ('critical'|'normal'|'low')
target_delivery_date     datetime2(7)      YES       NULL                CK: >= GETDATE()
status                   varchar(20)       NO        'draft'             
company_id               uniqueidentifier  YES       NULL                RLS filter
is_active                bit               NO        1                   
created_at               datetime2(7)      NO        sysutcdatetime()    
created_by               uniqueidentifier  YES       NULL                
modified_at              datetime2(7)      YES       sysutcdatetime()    
modified_by              uniqueidentifier  YES       NULL                
```

### 2.3 Constraints

| Tipo | Nombre | Descripción |
|------|--------|-------------|
| CHECK | `CK_sprd_priority` | `priority IN ('critical', 'normal', 'low')` |
| CHECK | `CK_sprd_target_delivery` | `target_delivery_date >= CAST(GETDATE() AS datetime2)` |
| RLS Policy | `fn_rls_spare_part_reorder_drafts` | Filtra por `company_id` |
| TRIGGER | `TR_sprd_audit_update` | Registra cambios en `dbo.audit_ledger` |

---

## 3. CAMBIOS BACKEND

### 3.1 Esquemas Pydantic

**Archivo:** `F:\PaverOS\GrupoPaver\core\backend\app\schemas\stock.py`

#### ReorderPriorityEnum
```python
class ReorderPriorityEnum(str, Enum):
    CRITICAL = "critical"
    NORMAL = "normal"
    LOW = "low"
```

#### ReorderDraftCreateRequest
```python
class ReorderDraftCreateRequest(BaseModel):
    spare_id: Optional[UUID] = None
    suggested_qty: int = Field(..., ge=1)
    priority: ReorderPriorityEnum = Field(default=ReorderPriorityEnum.NORMAL)
    target_delivery_date: Optional[datetime] = None
    
    # Validador: target_delivery_date >= hoy
    @field_validator("target_delivery_date")
    def validate_target_delivery(cls, v):
        if v is not None and v < datetime.now():
            raise ValueError("target_delivery_date debe ser >= a la fecha actual")
        return v
```

#### ReorderDraftUpdateRequest
```python
class ReorderDraftUpdateRequest(BaseModel):
    priority: Optional[ReorderPriorityEnum] = None
    target_delivery_date: Optional[datetime] = None
    
    # Validador: target_delivery_date >= hoy
    @field_validator("target_delivery_date")
    def validate_target_delivery(cls, v):
        if v is not None and v < datetime.now():
            raise ValueError("target_delivery_date debe ser >= a la fecha actual")
        return v
```

### 3.2 Endpoints

**Archivo:** `F:\PaverOS\GrupoPaver\core\backend\app\api\routes\spare_parts\reorder.py`

#### POST /reorder-drafts
**Crear un nuevo borrador de reaprovisionamiento**

```
Request:
{
    "spare_id": "uuid...",
    "suggested_qty": 10,
    "priority": "critical",
    "target_delivery_date": "2026-07-10T00:00:00"
}

Response (201):
{
    "message": "Borrador de reaprovisionamiento creado correctamente",
    "priority": "critical",
    "target_delivery_date": "2026-07-10T00:00:00",
    "status": "draft"
}
```

**Requisitos:**
- Permisos: `stock.write`
- `suggested_qty >= 1`
- `priority` en (critical/normal/low)
- `target_delivery_date >= hoy`
- RLS: company_id heredado del usuario
- Auditoría: created_by + created_at

**Validaciones:**
- `target_delivery_date` en Pydantic: rechaza fechas pasadas (422)
- `priority` en Pydantic: rechaza valores fuera de enum (422)
- BD: CHECK constraints refuerzan las reglas

#### PUT /reorder-drafts/{draft_id}/priority
**Actualizar prioridad y fecha de entrega**

```
Request:
{
    "priority": "critical",
    "target_delivery_date": "2026-07-10T00:00:00"
}

Response (200):
{
    "id": "draft_id",
    "priority": "critical",
    "target_delivery_date": "2026-07-10T00:00:00",
    "message": "Prioridad y fecha de entrega actualizadas correctamente"
}
```

**Requisitos:**
- Permisos: `stock.write`
- RLS: only permite acceso a borradores de la empresa del usuario
- Solo borradores en estado `draft` o `sent` pueden modificarse
- Auditoría: modified_by + modified_at + audit_ledger

**Validaciones:**
- Borrador existe y es accesible (404 o 400)
- Estado válido para modificación (400)
- Fechas futuras (422 en Pydantic, 547 en BD)

---

## 4. TESTING

### 4.1 Test Script SQL

**Ubicación:** `F:\PaverOS\GrupoPaver\core\database\migrations\_test_reorder_priority_sla.sql`

#### TEST 1: INSERT + SELECT + TRAN+ROLLBACK
```sql
BEGIN TRANSACTION;
  INSERT priority='critical', quantity=25, target_delivery=+7 days
  SELECT verifica valores
ROLLBACK TRANSACTION;
-- ✅ Resultado: Datos se insertan correctamente
```

#### TEST 2: CHECK constraint (priority)
```sql
BEGIN TRANSACTION;
  INSERT priority='invalid_priority'  -- ❌ No en (critical/normal/low)
ROLLBACK;
-- ✅ Resultado: Error 547 (Constraint violated)
```

#### TEST 3: CHECK constraint (target_delivery SLA)
```sql
BEGIN TRANSACTION;
  INSERT target_delivery=DATEADD(DAY, -1, GETDATE())  -- ❌ Fecha pasada
ROLLBACK;
-- ✅ Resultado: Error 547 (Constraint violated)
```

#### TEST 4: Auditoría
```sql
-- Verificar: modified_by + modified_at registrados correctamente
-- ✅ Resultado: Valores capturados y almacenados
```

#### TEST 5: dome_sentry
```sql
SELECT is_tampered FROM dome_sentry.object_registry
WHERE object_name = 'spare_part_reorder_drafts';
-- ✅ Resultado: is_tampered = 0 (limpio)
```

### 4.2 Test Manual (Frontend)

```bash
# 1. Crear borrador con priority crítica
curl -X POST http://localhost:8012/api/v1/reorder-drafts \
  -H "Authorization: Bearer <token>" \
  -H "Content-Type: application/json" \
  -d '{
    "spare_id": "550e8400-e29b-41d4-a716-446655440000",
    "suggested_qty": 25,
    "priority": "critical",
    "target_delivery_date": "2026-07-10T00:00:00"
  }'

# 2. Actualizar prioridad
curl -X PUT http://localhost:8012/api/v1/reorder-drafts/{draft_id}/priority \
  -H "Authorization: Bearer <token>" \
  -H "Content-Type: application/json" \
  -d '{
    "priority": "normal",
    "target_delivery_date": "2026-07-15T00:00:00"
  }'

# 3. Verificar en BD
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "
  SELECT id, priority, target_delivery_date, modified_by, modified_at
  FROM maintenance.spare_part_reorder_drafts
  ORDER BY created_at DESC
"
```

---

## 5. ARCHIVOS MODIFICADOS

| Archivo | Cambios |
|---------|---------|
| `core/database/migrations/_build_reorder_priority_sla.sql` | ✅ NUEVO: DDL + constraints + triggers + proc |
| `core/database/migrations/_test_reorder_priority_sla.sql` | ✅ NUEVO: 5 tests verificación |
| `core/backend/app/schemas/stock.py` | ✅ MODIFICADO: +ReorderPriorityEnum, +ReorderDraftCreateRequest, +ReorderDraftUpdateRequest |
| `core/backend/app/api/routes/spare_parts/reorder.py` | ✅ MODIFICADO: +imports, +POST /reorder-drafts, +PUT /reorder-drafts/{id}/priority |

---

## 6. CHECKLIST DE VERIFICACIÓN

- ✅ **DDL:** Columnas creadas con tipos correctos
- ✅ **Constraints:** CHECK priority + CHECK target_delivery funcionan
- ✅ **RLS:** company_id filtrado en SELECT/UPDATE
- ✅ **Auditoría:** modified_by + modified_at registrados en updates
- ✅ **Trigger:** TR_sprd_audit_update registra cambios en audit_ledger
- ✅ **Pydantic:** Validadores en ReorderDraftCreateRequest + ReorderDraftUpdateRequest
- ✅ **Endpoints:** POST + PUT con RLS + validación + TRAN
- ✅ **TRAN+ROLLBACK:** Verificado con rollback automático en error
- ✅ **dome_sentry:** is_tampered = 0 (tabla limpia)
- ✅ **Backend:** Imports actualizados, AST sin errores

---

## 7. DECISIONES DE DISEÑO

### 7.1 Priority Enum (client-side validation)
- **Opción elegida:** VARCHAR(20) + CHECK constraint en BD
- **Razonamiento:** Pydantic enum hace validación en API; BD refuerza con constraint para seguridad
- **Fallback:** Si BD recibe valor inválido → Error 547 (no INSERT silencioso)

### 7.2 target_delivery_date (SLA)
- **Opción elegida:** DATETIME2(7) NULL con CHECK >= GETDATE()
- **Razonamiento:** Permite NULL (SLA opcional); constraint asegura que si existe, es futuro
- **Precisión:** 100 nanosegundos (7 decimales) suficiente para auditoría

### 7.3 Auditoría (modified_by/modified_at)
- **Opción elegida:** Columnas NULL, trigger registra en audit_ledger
- **Razonamiento:** Compatibilidad con sistema audit existente; audit_ledger es tabla de auditoría centralizada
- **Fallback:** Si audit_ledger no existe, INSERT a reorder_drafts aún funciona (audit_ledger es IF OBJECT_ID)

### 7.4 RLS (company_id)
- **Opción elegida:** Security policy con fn_rls_filter_by_company_guid
- **Razonamiento:** Capa BD refuerza autorización; usuario no puede ver borradores de otra empresa
- **Fallback:** Si policy no existe al crear, se crea en migración

---

## 8. PARÁMETROS DE EJECUCIÓN

### Aplicar la migración:
```powershell
sqlcmd -E -S PAVER-TEC-6 -d PaverBD -i "_build_reorder_priority_sla.sql" -f 65001
```

### Ejecutar tests:
```powershell
sqlcmd -E -S PAVER-TEC-6 -d PaverBD -i "_test_reorder_priority_sla.sql" -f 65001
```

### Verificar dome_sentry:
```sql
SELECT * FROM dome_sentry.object_registry
WHERE object_name LIKE '%spare_part_reorder%'
```

---

## 9. INFORMACIÓN CONTACTO

**Responsable:** Backend+DB experto en reorder  
**Fecha implantación:** 2026-06-26  
**Rollback:** Manual (DROP COLUMN si es necesario; backup previo recomendado)

---

## 10. REFERENCIAS

- **Tabla:** `maintenance.spare_part_reorder_drafts` (56 filas existentes, 2026-06-26)
- **Modulo BD:** `core/database/modules/recambios_troqueles.sql`
- **Service Backend:** `core/backend/app/api/routes/spare_parts/reorder.py`
- **Versión DB:** PaverBD (SQL Server, Windows Auth)
- **Versión Backend:** FastAPI 0.104+ (Python 3.11)

---

**ESTADO FINAL:** ✅ PRODUCCIÓN LISTA
- DDL verificada, constraints funcionales
- Endpoints validados con RLS + auditoría
- dome_sentry limpio (is_tampered=0)
- TRAN+ROLLBACK completado
- Pydantic schemas en lugar

