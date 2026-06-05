---
type: decision_rationale
category: recambios
subcategory: cross_empresa
date: 2026-05-16
director_response: "si"
question: "¿Una empresa puede prestar un recambio a otra empresa del Grupo en caso de emergencia, dejando registro auditable?"
decision: PRESTAMO_CROSS_EMPRESA_PERMITIDO
related: [[../knowledge_base/ingenieria/00_modelo_organizativo]], [[../knowledge_base/recambios/06_decisiones_pendientes]]
---

# Decisión: Préstamo cross-empresa permitido y auditable

## Pregunta
"¿Una empresa (ej: Páver) puede prestar un recambio a otra empresa del Grupo (ej: Relem) en caso de emergencia, dejando registro auditable del préstamo?"

## Respuesta Director
**"si"**

## Decisión vinculante

PaverOS permite **préstamos cross-empresa** entre las 3 empresas operativas del Grupo Páver (Páver=20, Relem=30, Fontime=40) con trazabilidad completa.

## Implementación BD PaverOS

```sql
CREATE TABLE master.inter_company_loans (
    loan_id UNIQUEIDENTIFIER PK DEFAULT NEWSEQUENTIALID(),
    
    -- Quién presta, quién recibe
    lender_company_id UNIQUEIDENTIFIER NOT NULL FK → nexus.companies,
    borrower_company_id UNIQUEIDENTIFIER NOT NULL FK → nexus.companies,
    
    -- Qué se presta
    item_id UNIQUEIDENTIFIER NOT NULL FK → master.items, -- recambio/herramienta/consumible
    instance_id UNIQUEIDENTIFIER NULL FK → engineering.component_instances, -- si tiene barcode
    batch_id UNIQUEIDENTIFIER NULL FK → master.consumable_batches, -- si es consumible
    quantity DECIMAL(18,4) NOT NULL,
    
    -- Workflow estados
    loan_status NVARCHAR(20) NOT NULL DEFAULT 'requested' 
        CHECK IN ('requested','approved','in_transit','received','returned','consumed_paid','overdue','cancelled'),
    
    -- Trazabilidad solicitud
    requested_by UNIQUEIDENTIFIER NOT NULL FK → master.users,
    requested_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    request_reason NVARCHAR(500) NOT NULL, -- razón emergencia
    
    -- Trazabilidad aprobación
    approved_by_lender UNIQUEIDENTIFIER NULL FK → master.users, -- Responsable Mantenimiento empresa que presta
    approved_at DATETIME2 NULL,
    
    -- Trazabilidad transferencia física
    shipped_at DATETIME2 NULL,
    received_at DATETIME2 NULL,
    
    -- Trazabilidad devolución (si aplica)
    expected_return_date DATE NULL,
    returned_at DATETIME2 NULL,
    
    -- Si se consumió → reembolso económico interno
    consumed_at DATETIME2 NULL,
    consumed_cost_eur DECIMAL(18,2) NULL,
    internal_invoice_id UNIQUEIDENTIFIER NULL FK → commercial.internal_invoices,
    
    -- Constraints
    CONSTRAINT chk_different_companies CHECK (lender_company_id != borrower_company_id),
    CONSTRAINT chk_consumption_paid CHECK (
        loan_status != 'consumed_paid' OR 
        (consumed_at IS NOT NULL AND consumed_cost_eur IS NOT NULL AND internal_invoice_id IS NOT NULL)
    )
);

CREATE INDEX ix_loans_lender ON master.inter_company_loans(lender_company_id, loan_status);
CREATE INDEX ix_loans_borrower ON master.inter_company_loans(borrower_company_id, loan_status);
CREATE INDEX ix_loans_overdue ON master.inter_company_loans(expected_return_date) WHERE loan_status IN ('received', 'in_transit');
```

## RLS especial para préstamos

```sql
-- Cuando un recambio está prestado, ambas empresas (lender + borrower) pueden verlo
CREATE OR ALTER FUNCTION security.fn_can_see_item(@item_id UNIQUEIDENTIFIER, @user_company_id UNIQUEIDENTIFIER)
RETURNS BIT AS BEGIN
    DECLARE @can_see BIT = 0;
    
    -- Caso 1: el item es propiedad de la empresa del usuario
    IF EXISTS (SELECT 1 FROM master.items WHERE item_id = @item_id AND owner_company_id = @user_company_id)
        SET @can_see = 1;
    
    -- Caso 2: el item está actualmente prestado a la empresa del usuario
    IF EXISTS (
        SELECT 1 FROM master.inter_company_loans
        WHERE item_id = @item_id 
        AND borrower_company_id = @user_company_id
        AND loan_status IN ('approved','in_transit','received')
    )
        SET @can_see = 1;
    
    RETURN @can_see;
END;
```

## Workflow operativo

```
1. Mantenimiento Relem detecta rotura urgente
       ↓
2. Mantenimiento Relem busca en stock Páver/Fontime (cross-empresa visible)
       ↓
3. Encuentra disponible en Páver → solicita préstamo (status='requested')
       ↓
4. Notificación al Responsable Mantenimiento Páver
       ↓
5. Responsable Páver aprueba (status='approved') o rechaza
       ↓
6. Logística Páver envía → status='in_transit'
       ↓
7. Logística Relem recibe → status='received'
       ↓
8. Relem usa el recambio en su troquel
       ↓
9a. Si recambio reutilizable (ej: utillaje): Relem lo devuelve → status='returned'
9b. Si recambio se consume (ej: punzón gastado): Relem reporta consumo + sistema genera factura interna → status='consumed_paid'

10. Alerta automática si expected_return_date pasa sin returned_at → status='overdue'
```

## Notificaciones automáticas

- Al lender: "Tu recambio X prestado a Y, fecha límite Z"
- 7 días antes expected_return: recordatorio
- Si overdue: alerta diaria + escalado a Dirección si > 30 días

## Cumplimiento contable

- Si consumed → generar factura interna entre empresas (consolidación Grupo)
- Si returned → no factura, solo movimiento stock
- Audit trail completo para consolidación Grupo Páver (Comercial / Finanzas)

## Lecciones

- Cross-empresa SÍ pero con responsabilidad clara (lender approva, borrower paga si consume)
- RLS dinámico permite visibilidad temporal sin romper aislamiento por empresa
- Factura interna entre empresas formaliza el coste (importante para Grupo consolidado)

## Decisión derivada PENDIENTE
- ¿Préstamos requieren fecha límite devolución obligatoria o pueden ser indefinidos?
- (Próxima pregunta SÍ/NO)

Ver también [[../knowledge_base/ingenieria/00_modelo_organizativo]] (asimetría RLS), [[../knowledge_base/recambios/06_decisiones_pendientes]] (bloque I).
