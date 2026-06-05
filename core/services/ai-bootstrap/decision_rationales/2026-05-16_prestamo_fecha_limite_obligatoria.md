---
type: decision_rationale
category: recambios
subcategory: cross_empresa_devolucion
date: 2026-05-16
director_response: "si"
question: "¿Todo préstamo cross-empresa requiere fecha límite de devolución OBLIGATORIA?"
decision: FECHA_LIMITE_DEVOLUCION_OBLIGATORIA
related: [[2026-05-16_prestamo_cross_empresa]]
---

# Decisión: Fecha límite devolución obligatoria en préstamos cross-empresa

## Pregunta
"¿Todo préstamo cross-empresa requiere fecha límite de devolución OBLIGATORIA (o pago si se consume antes)?"

## Respuesta Director
**"si"**

## Decisión vinculante

PaverOS: `master.inter_company_loans.expected_return_date` es **NOT NULL OBLIGATORIO** en todo préstamo.

## Implementación BD PaverOS

```sql
-- Refuerzo NOT NULL
ALTER TABLE master.inter_company_loans
ALTER COLUMN expected_return_date DATE NOT NULL;

-- Constraint: fecha futura razonable (no pasada, no más de 6 meses)
ALTER TABLE master.inter_company_loans ADD CONSTRAINT chk_return_date_reasonable
CHECK (
    expected_return_date > CAST(requested_at AS DATE)
    AND DATEDIFF(MONTH, requested_at, expected_return_date) <= 6
);
```

### Job nocturno: detecta vencidos
```sql
CREATE PROCEDURE sp_mark_overdue_loans AS
BEGIN
    UPDATE master.inter_company_loans
    SET loan_status = 'overdue'
    WHERE expected_return_date < CAST(SYSUTCDATETIME() AS DATE)
    AND loan_status IN ('approved','in_transit','received')
    AND returned_at IS NULL
    AND consumed_at IS NULL;
    
    -- Notificaciones automáticas
    EXEC sp_notify_overdue_loans @loan_ids = ...;
END;
```

### Escalado por antigüedad
```sql
-- Día 1 overdue: notificación al borrower (Responsable Mantenimiento)
-- Día 7 overdue: notificación al lender (Responsable Mantenimiento) 
-- Día 14 overdue: notificación al Director Operaciones de ambas empresas
-- Día 30 overdue: escalado a Dirección Grupo Páver
```

### Recordatorios automáticos pre-vencimiento
- 7 días antes: recordatorio al borrower
- 1 día antes: alerta urgente

## Plazos típicos sugeridos (no obligatorios)

| Tipo recambio | Plazo recomendado |
|---|---|
| Emergencia (rotura inesperada) | 7 días (sustituir asap) |
| Préstamo planificado | 30 días |
| Utillaje compartido temporal | 90 días |
| Casos especiales | Hasta 6 meses (constraint máximo) |

## Lecciones

- Sin fecha límite → préstamos eternos → stock fantasma → grietas auditoría
- Auto-detección + escalado evita olvidos humanos
- Máximo 6 meses fuerza revisión: si necesita más, debe ser transferencia formal, no préstamo

Ver también [[2026-05-16_prestamo_cross_empresa]] (workflow completo).
