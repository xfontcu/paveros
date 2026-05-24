/*
 * Migration 148 — Cleanup Duplicate Indexes
 *
 * Audit found 14 index pairs with identical key columns.
 * After analysis: 5 are truly redundant (identical or strictly subsumed).
 * The other 9 have different filters or INCLUDE columns → kept.
 *
 * Drops:
 *   1. dome_iam.login_attempts.IX_login_attempts_date   (identical to ix_login_attempts_time)
 *   2. logistics.shipment_lines.IX_sl_shipment           (identical to IX_shipment_lines_shipment_id)
 *   3. logistics.warehouse_locations.UX_warehouse_location_code_company
 *      (filtered UQ on is_active=1, redundant with stricter unfiltered UQ uq_location_code)
 *   4. nexus.event_bus.IX_nexus_event_status             (no filter/includes, covered by 2 filtered indexes)
 *   5. rrhh.calendar_days.IX_calendar_days_date          (identical to ix_calday_date)
 */

-- 1. dome_iam.login_attempts — two identical indexes on (attempted_at)
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_login_attempts_date' AND object_id = OBJECT_ID('dome_iam.login_attempts'))
    DROP INDEX IX_login_attempts_date ON dome_iam.login_attempts;
GO

-- 2. logistics.shipment_lines — two identical indexes on (shipment_id)
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_sl_shipment' AND object_id = OBJECT_ID('logistics.shipment_lines'))
    DROP INDEX IX_sl_shipment ON logistics.shipment_lines;
GO

-- 3. logistics.warehouse_locations — filtered UQ redundant with unfiltered UQ
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_warehouse_location_code_company' AND object_id = OBJECT_ID('logistics.warehouse_locations'))
    DROP INDEX UX_warehouse_location_code_company ON logistics.warehouse_locations;
GO

-- 4. nexus.event_bus — unfiltered (status,emitted_at) with no INCLUDE, covered by:
--    IX_event_bus_pending (filter='pending', 3 includes)
--    IX_event_bus_pending_fifo (filter IN('pending','failed'), 5 includes)
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_nexus_event_status' AND object_id = OBJECT_ID('nexus.event_bus'))
    DROP INDEX IX_nexus_event_status ON nexus.event_bus;
GO

-- 5. rrhh.calendar_days — two identical indexes on (day_date)
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_calendar_days_date' AND object_id = OBJECT_ID('rrhh.calendar_days'))
    DROP INDEX IX_calendar_days_date ON rrhh.calendar_days;
GO

PRINT '=== Migration 148: 5 duplicate indexes dropped ==='
GO
