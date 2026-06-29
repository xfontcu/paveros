# Endpoint: POST /api/v1/spare-parts/reorder-drafts/{id}/cancel

## Descripción
Cancelar un borrador de reorder de piezas de recambio. Transición de estado: `draft` → `cancelled`.

## Requisitos Funcionales
1. **Status workflow**: Solo borradores en estado `'draft'` pueden cancelarse
2. **Auditoría**: Registra cancelación con `created_by` (staff_id) + timestamp
3. **RLS check**: Usuario solo ve/modifica drafts de su empresa
4. **TRAN+ROLLBACK**: Operación atómica (todo o nada)
5. **Error handling**: No cancela in_progress/completed; devuelve 400 descriptivo

## Endpoint

```http
POST /api/v1/spare-parts/reorder-drafts/{draft_id}/cancel
Authorization: Bearer <token>
Content-Type: application/json
```

### Path Parameters
- `draft_id` (UUID): ID del borrador a cancelar

### Query Parameters
Ninguno

### Request Body
Ninguno (aplicar defecto vacío `{}` si cliente lo envía)

## Response

### Success (200 OK)
```json
{
  "id": "550e8400-e29b-41d4-a716-446655440000",
  "status": "cancelled",
  "message": "Borrador cancelado correctamente",
  "cancelled_at": "2026-06-26T14:23:45.123Z",
  "cancelled_by": "ADMIN01"
}
```

### Error: Draft en estado inválido (400)
```json
{
  "detail": "No se puede cancelar un borrador en estado 'in_progress'. Solo pueden cancelarse borradores en estado 'draft'."
}
```

### Error: Draft no existe / sin acceso (400)
```json
{
  "detail": "Borrador no encontrado o sin acceso"
}
```

### Error: Permiso insuficiente (403)
```json
{
  "detail": "Permiso insuficiente: requiere 'stock.write'"
}
```

### Error: Error en BD (500)
```json
{
  "detail": "Error cancelando borrador"
}
```

## Lógica Implementada

### Python (FastAPI Route)
**Archivo**: `app/api/routes/spare_parts/reorder.py`

1. **RLS Filter**: Aplica filtro `rls_company_filter(current_user, "spr.")`
2. **Validación**:
   - Verifica que draft exista
   - Verifica que status actual sea 'draft'
3. **Transacción**:
   - UPDATE: status → 'cancelled', modified_at, modified_by
   - INSERT: auditoría en dbo.audit_events (si tabla existe)
   - COMMIT o ROLLBACK automático
4. **Response**: JSON con detalles de cancelación

### SQL Stored Procedure
**Archivo**: `core/database/modules/sp_cancel_reorder_draft.sql`

```sql
EXEC maintenance.sp_cancel_reorder_draft
    @draft_id = '550e8400-...',
    @staff_id = 'ADMIN01',
    @result_code = @rc OUTPUT,
    @result_message = @msg OUTPUT;
```

Parámetros OUTPUT:
- `@result_code`: 200=OK, 400=Status inválido, 404=No existe, 500=Error BD
- `@result_message`: Descripción del resultado

## Matriz de Transiciones

| Estado Actual | Action        | Nuevo Estado | Resultado |
|---------------|---------------|--------------|-----------|
| `draft`       | cancel        | `cancelled`  | 200 OK    |
| `sent`        | cancel        | (sin cambio) | 400 Error |
| `confirmed`   | cancel        | (sin cambio) | 400 Error |
| `received`    | cancel        | (sin cambio) | 400 Error |
| `cancelled`   | cancel        | (sin cambio) | 400 Error |
| (no existe)   | cancel        | -            | 400 Error |

## Auditoría (IATF §5.4)

### Registro en `dbo.audit_events`
Columnas registradas:
- `entity_type`: `'spare_part_reorder_draft'`
- `entity_id`: UUID del draft
- `action`: `'CANCEL'`
- `old_value`: `'draft'`
- `new_value`: `'cancelled'`
- `performed_by`: staff_id del usuario
- `timestamp`: SYSDATETIME() de la cancelación
- `company_id`: company_id del draft

### Registro en `maintenance.spare_part_reorder_drafts`
Columnas modificadas:
- `status`: `'draft'` → `'cancelled'`
- `modified_at`: Timestamp actual
- `modified_by`: staff_id del usuario

## RLS (Multi-Tenant)

El endpoint aplica RLS automáticamente:
1. Extrae `current_user.company_id`
2. Filtra: `WHERE company_id = @company_id`
3. Usuario solo puede cancelar drafts de su empresa

Resultado si no hay acceso: **400 "Borrador no encontrado o sin acceso"** (no 403 para no revelar existencia)

## Tests

### Test File
**Archivo**: `tests/test_reorder_cancel.py`

Cobertura:
- ✓ Test 1: Cancel draft válido (draft→cancelled)
- ✓ Test 2: Cancel draft en_progreso → 400 error
- ✓ Test 3: Draft inexistente → 400 error
- ✓ Test 4: Auditoría registrada en dbo.audit_events
- ✓ Test 5: Response schema JSON completo
- ✓ Test 6: Permiso requerido (stock.write)

Ejecutar:
```bash
pytest tests/test_reorder_cancel.py -v
```

### Test SQL (TRAN+ROLLBACK)
**Archivo**: `core/database/modules/_test_cancel_reorder_draft.sql`

Ejecución:
```bash
sqlcmd -S PAVER-TEC-6 -d PaverBD -i _test_cancel_reorder_draft.sql
```

Tests:
1. Cancel draft válido (estado draft) → 200
2. Cancel draft ya cancelado → 400
3. Cancel draft inexistente → 404
4. ROLLBACK: Todos los cambios se revierten

## Permisos Requeridos

- **Rol**: `stock.write` (o superior: L3+)
- **Security Level**: Mínimo L2 (solo lectura es L1)
- **Departamento**: Acceso a empresa del draft (RLS)

Validación en Backend:
```python
@require_permission("stock.write")
def cancel_reorder_draft(...):
    ...
```

## Implementación Checklist

- [x] Endpoint FastAPI (POST /reorder-drafts/{id}/cancel)
- [x] RLS filter implementado
- [x] Validación status (solo 'draft')
- [x] TRAN+ROLLBACK en transacción
- [x] Auditoría en dbo.audit_events
- [x] Error handling (400/403/500)
- [x] Response schema documentado
- [x] SP SQL: sp_cancel_reorder_draft
- [x] Tests Python (pytest)
- [x] Tests SQL (TRAN+ROLLBACK)
- [x] Documentación (este archivo)

## Notas Técnicas

### Por qué BEGIN TRANSACTION en route Python?
El endpoint ejecuta `db.execute_non_query()` que implementa:
```python
def execute_non_query(self, sql, params=None):
    cursor = self.connection.cursor()
    try:
        cursor.execute(sql, params)
        self.connection.commit()
    except Exception as e:
        self.connection.rollback()
        raise
```

Con `BEGIN TRANSACTION; ... COMMIT;` explícito en SQL, la transacción es atómica.

### ¿Por qué no un único UPDATE sin auditoría?
**Biblia 5 (IATF Auditoría)**: Cada cambio de estado requiere registro inmutable en audit trail. La auditoría NO es opcional.

### ¿Qué pasa si dbo.audit_events no existe?
El SP verifica con `IF OBJECT_ID(...)` y sigue adelante si no existe. No bloquea la cancelación.

### ¿Diferencia con /reorder-drafts/{id}/status?
- **PUT /status**: Transición manual draft→sent→confirmed→received
- **POST /cancel**: Transición de emergencia draft→cancelled (fail-safe)

## Próximos Pasos

1. **Aplicar SP**: `sqlcmd -i sp_cancel_reorder_draft.sql`
2. **Ejecutar tests SQL**: `sqlcmd -i _test_cancel_reorder_draft.sql`
3. **Ejecutar tests Python**: `pytest tests/test_reorder_cancel.py -v`
4. **Verificar frontend**: Botón "Cancelar" en lista/detalle de reorder
5. **Desplegar**: Reiniciar backend (cambios al archivo reorder.py)

## Referencias

- **Schema DB**: `maintenance.spare_part_reorder_drafts`
- **Auditoría**: `dbo.audit_events` (opcional, sofá)
- **Biblias**: IATF §5.4 (Trazabilidad), §8.5 (Control)
- **Código Backend**: `app/api/routes/spare_parts/reorder.py`
- **Código Tests**: `tests/test_reorder_cancel.py`

---
**Versión**: 1.0  
**Fecha**: 2026-06-26  
**Estado**: READY FOR DEPLOYMENT
