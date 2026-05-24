-- Migration 193: Create SEQUENCE for atomic incident number generation
-- Purpose: Prevent race condition in incident number generation (SELECT MAX+1 not atomic)
-- Date: 2026-04-16
-- Author: FASE 2 Implementation (FIX 2.12)

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

-- Create SEQUENCE for incident numbers
-- Atomic generation: no two concurrent requests can get same sequence value
IF NOT EXISTS (
    SELECT 1 FROM sys.sequences
    WHERE name = 'seq_incident_numbers'
    AND schema_id = SCHEMA_ID('maintenance')
)
BEGIN
    CREATE SEQUENCE maintenance.seq_incident_numbers
        START WITH 1
        INCREMENT BY 1
        CACHE 10
        NO CYCLE;

    PRINT 'Migration 193: Created SEQUENCE maintenance.seq_incident_numbers';
END
ELSE
BEGIN
    PRINT 'Migration 193: SEQUENCE maintenance.seq_incident_numbers already exists';
END

GO
