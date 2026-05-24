-- Migration 211: Data Validation Constraints (Negative value prevention, date ranges, enum validation)
-- Date: 2026-04-18
-- Purpose: Enforce data integrity through CHECK constraints and uniqueness rules

-- ============================================================================
-- PART 1: NEGATIVE VALUE PREVENTION
-- ============================================================================

-- Stock quantities cannot be negative
ALTER TABLE maintenance.stock_movements
ADD CONSTRAINT CK_stock_movements_qty_positive CHECK (quantity_moved >= 0);

-- Stock levels in inventory
ALTER TABLE maintenance.stock_levels
ADD CONSTRAINT CK_stock_levels_qty_positive CHECK (current_quantity >= 0);

-- Journal entry amounts must be non-negative
ALTER TABLE accounting.linea_asiento
ADD CONSTRAINT CK_linea_asiento_debe_positive CHECK (debe >= 0),
ADD CONSTRAINT CK_linea_asiento_haber_positive CHECK (haber >= 0);

-- Production quantities
ALTER TABLE production.production_orders
ADD CONSTRAINT CK_po_quantity_positive CHECK (quantity_planned > 0);

-- Pricing amounts
ALTER TABLE commercial.quotation_lines
ADD CONSTRAINT CK_quotation_line_price_positive CHECK (unit_price >= 0);

ALTER TABLE commercial.quotation_lines
ADD CONSTRAINT CK_quotation_line_total_positive CHECK (total_amount >= 0);

ALTER TABLE commercial.invoices
ADD CONSTRAINT CK_invoice_amount_positive CHECK (total_amount >= 0);

-- Work order cost estimates
ALTER TABLE maintenance.work_orders
ADD CONSTRAINT CK_wo_estimated_cost_positive CHECK (estimated_cost >= 0);

-- Staff salary/payroll
ALTER TABLE rrhh.payroll_records
ADD CONSTRAINT CK_payroll_gross_positive CHECK (gross_amount >= 0),
ADD CONSTRAINT CK_payroll_net_positive CHECK (net_amount >= 0),
ADD CONSTRAINT CK_payroll_deductions_positive CHECK (ISNULL(deductions, 0) >= 0);

-- ============================================================================
-- PART 2: DATE RANGE VALIDATION (end_date >= start_date)
-- ============================================================================

-- Work orders: completion_date must be after/equal to start_date
ALTER TABLE maintenance.work_orders
ADD CONSTRAINT CK_wo_date_range CHECK (ISNULL(completion_date, GETDATE()) >= start_date);

-- Production orders: due_date must be after start_date
ALTER TABLE production.production_orders
ADD CONSTRAINT CK_po_date_range CHECK (due_date >= start_date);

-- Projects: end_date >= start_date
ALTER TABLE engineering.projects
ADD CONSTRAINT CK_project_date_range CHECK (ISNULL(end_date, GETDATE()) >= start_date);

-- Contracts: end_date >= start_date
ALTER TABLE master.contracts
ADD CONSTRAINT CK_contract_date_range CHECK (ISNULL(end_date, GETDATE()) >= start_date);

-- Supplier contracts
ALTER TABLE supply.supplier_contracts
ADD CONSTRAINT CK_supplier_contract_date_range CHECK (ISNULL(end_date, GETDATE()) >= start_date);

-- Customer contracts
ALTER TABLE commercial.customer_contracts
ADD CONSTRAINT CK_customer_contract_date_range CHECK (ISNULL(end_date, GETDATE()) >= start_date);

-- Accounting periods: end_date >= start_date
ALTER TABLE accounting.periodos
ADD CONSTRAINT CK_period_date_range CHECK (fecha_fin >= fecha_inicio);

-- Training sessions
ALTER TABLE rrhh.training_sessions
ADD CONSTRAINT CK_training_date_range CHECK (end_date >= start_date);

-- Leave requests
ALTER TABLE rrhh.leave_requests
ADD CONSTRAINT CK_leave_date_range CHECK (end_date >= start_date);

-- ============================================================================
-- PART 3: ENUM VALIDATION (allowed values only)
-- ============================================================================

-- Dies status: DRAFT, APPROVED, IN_USE, ARCHIVED
ALTER TABLE engineering.dies
ADD CONSTRAINT CK_dies_status CHECK (status IN ('DRAFT', 'APPROVED', 'IN_USE', 'ARCHIVED'));

-- Documents status: DRAFT, SUBMITTED, APPROVED, LIVE, ARCHIVED
ALTER TABLE maintenance.documents
ADD CONSTRAINT CK_document_status CHECK (status IN ('DRAFT', 'SUBMITTED', 'APPROVED', 'LIVE', 'ARCHIVED'));

-- Work orders status: PENDING, IN_PROGRESS, QUALITY_CHECK, COMPLETED, CANCELLED, ARCHIVED
ALTER TABLE maintenance.work_orders
ADD CONSTRAINT CK_wo_status CHECK (status IN ('PENDING', 'IN_PROGRESS', 'QUALITY_CHECK', 'COMPLETED', 'CANCELLED', 'ARCHIVED'));

-- Production orders status
ALTER TABLE production.production_orders
ADD CONSTRAINT CK_po_status CHECK (status IN ('PENDING', 'IN_PROGRESS', 'QUALITY_CHECK', 'COMPLETED', 'CANCELLED', 'ARCHIVED'));

-- Quotation status
ALTER TABLE commercial.quotations
ADD CONSTRAINT CK_quotation_status CHECK (status IN ('DRAFT', 'SENT', 'ACCEPTED', 'REJECTED', 'EXPIRED'));

-- Invoice status
ALTER TABLE commercial.invoices
ADD CONSTRAINT CK_invoice_status CHECK (status IN ('DRAFT', 'ISSUED', 'PAID', 'OVERDUE', 'CANCELLED'));

-- Quality inspections status
ALTER TABLE quality.inspections
ADD CONSTRAINT CK_inspection_status CHECK (status IN ('PENDING', 'IN_PROGRESS', 'PASSED', 'FAILED', 'ON_HOLD'));

-- Asiento (journal entry) status for PGC 2007 compliance
ALTER TABLE accounting.asiento
ADD CONSTRAINT CK_asiento_estado CHECK (estado IN ('BORRADOR', 'REGISTRADO', 'REVERSADO', 'CERRADO'));

-- ============================================================================
-- PART 4: UNIQUENESS CONSTRAINTS (prevent duplicates)
-- ============================================================================

-- Prevent duplicate period closes (only one CLOSED period per fiscal year per company)
ALTER TABLE accounting.periodos
ADD CONSTRAINT UQ_period_closed_once UNIQUE (company_id, fiscal_year, CASE WHEN estado = 'CERRADO' THEN 1 ELSE NULL END);

-- Prevent duplicate work order component instances (each instance used only once per WO)
ALTER TABLE maintenance.work_order_components
ADD CONSTRAINT UQ_wo_component_instance UNIQUE (work_order_id, component_instance_id);

-- Prevent duplicate quotation lines (line_no unique per quotation)
ALTER TABLE commercial.quotation_lines
ADD CONSTRAINT UQ_quotation_line_no UNIQUE (quotation_id, line_number);

-- Prevent duplicate invoice lines
ALTER TABLE commercial.invoice_lines
ADD CONSTRAINT UQ_invoice_line_no UNIQUE (invoice_id, line_number);

-- Prevent duplicate component definitions per machine type
ALTER TABLE engineering.die_components
ADD CONSTRAINT UQ_die_component_def UNIQUE (die_id, component_definition_id);

-- ============================================================================
-- PART 5: VERIFICATION QUERIES
-- ============================================================================

-- Find records that would violate negative constraints (if any exist)
SELECT 'CONSTRAINT_CHECK' AS check_type, 'Negative Stock' AS description, COUNT(*) AS violations
FROM maintenance.stock_movements
WHERE quantity_moved < 0
UNION ALL
SELECT 'CONSTRAINT_CHECK', 'Negative Journal Amount', COUNT(*)
FROM accounting.linea_asiento
WHERE debe < 0 OR haber < 0
UNION ALL
SELECT 'CONSTRAINT_CHECK', 'Date Range Violation (WO)', COUNT(*)
FROM maintenance.work_orders
WHERE completion_date IS NOT NULL AND completion_date < start_date;

PRINT 'Migration 211: Data validation constraints applied successfully'
