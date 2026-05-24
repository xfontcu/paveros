-- Migration 192: Add UNIQUE constraint on email column
-- Purpose: Prevent duplicate email registrations (race condition fix)
-- Date: 2026-04-16
-- Author: FASE 2 Implementation (FIX 2.9)

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

-- Add UNIQUE constraint on email for active staff only
-- This prevents two active users from having the same email address
IF NOT EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE name = 'uk_staff_email_active'
    AND type = 'UQ'
)
BEGIN
    ALTER TABLE box00_adn.staff
    ADD CONSTRAINT uk_staff_email_active UNIQUE (email)
    WHERE is_active = 1;

    PRINT 'Migration 192: Added UNIQUE constraint uk_staff_email_active on email column';
END
ELSE
BEGIN
    PRINT 'Migration 192: Constraint uk_staff_email_active already exists';
END

GO
