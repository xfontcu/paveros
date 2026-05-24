/* Migration 191: Create SEQUENCE for atomic OF number generation
   Date: 2026-04-16
   Purpose: Enable atomic, race-condition-free OF number generation

   Previously: SELECT MAX(id) + 1 could duplicate in concurrency
   Now: SQL Server SEQUENCE guarantees uniqueness
*/

-- ============================================================================
-- CREATE SEQUENCE for manufacturing_orders.of_number
-- ============================================================================

-- Drop if exists (idempotent)
IF OBJECT_ID('maintenance.seq_manufacturing_orders', 'SQ') IS NOT NULL
    DROP SEQUENCE maintenance.seq_manufacturing_orders;

-- Create sequence: starts at 1, increments by 1, caches 10 for performance
CREATE SEQUENCE maintenance.seq_manufacturing_orders
    START WITH 1
    INCREMENT BY 1
    MINVALUE 1
    MAXVALUE 2147483647  -- 2^31 - 1 (max int32)
    CYCLE OFF            -- Do not wrap around
    CACHE 10;            -- Cache 10 values for performance

-- Verification query (check after migration)
-- SELECT NEXT VALUE FOR maintenance.seq_manufacturing_orders;
-- SELECT NEXT VALUE FOR maintenance.seq_manufacturing_orders;
-- SELECT NEXT VALUE FOR maintenance.seq_manufacturing_orders;

-- Expected output: 1, 2, 3 (sequential increments)

PRINT 'Migration 191: SEQUENCE maintenance.seq_manufacturing_orders created successfully';
