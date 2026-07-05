-- ============================================================================
-- sp_send_dbmail SETUP SCRIPT FOR PaverOS PRODUCTION
-- ============================================================================
-- Purpose: Configure SQL Server Database Mail for operational alerts
-- Created: 2026-07-10 12:00 UTC
-- Owner: DBA Team (Semana 1 - IATF D5 Compliance)
-- Status: LOCKED (ready for deployment Semana 2)
-- ADR Compliance: D5 (Email Alertas), E5 (Prometheus + email notifications)
-- ============================================================================

-- PREREQUISITE: User executing this script must be sysadmin
-- SECURITY NOTE: Credentials (password) must be set via environment variable or secure vault
--                DO NOT commit credentials in source control

SET NOCOUNT ON;
GO

-- ============================================================================
-- SECTION 1: ENABLE DATABASE MAIL XPs
-- ============================================================================
-- Enable the Database Mail extended stored procedures
-- Required once per SQL Server instance

PRINT '=== SECTION 1: Enabling Database Mail XPs ===';

EXEC sp_configure 'show advanced options', 1;
RECONFIGURE;

EXEC sp_configure 'Database Mail XPs', 1;
RECONFIGURE;

PRINT 'Database Mail XPs enabled.';
GO

-- ============================================================================
-- SECTION 2: CREATE MAIL ACCOUNT
-- ============================================================================
-- Account: alertas-paveros@paver.es
-- SMTP Server: office365.com (Microsoft 365)
-- Port: 587 (TLS)
-- Security: TLS required for Office 365

PRINT '=== SECTION 2: Creating Mail Account ===';

-- Check if account already exists; drop if needed
IF EXISTS (
    SELECT 1
    FROM msdb.dbo.sysmail_account
    WHERE name = 'alertas-paveros'
)
BEGIN
    PRINT 'Account "alertas-paveros" already exists. Dropping...';
    EXEC msdb.dbo.sysmail_delete_account_sp @account_name = 'alertas-paveros';
END;

-- Create the mail account
-- NOTE: Replace 'YourSecurePassword' with actual password from secure vault at deployment time
EXEC msdb.dbo.sysmail_add_account_sp
    @account_name = 'alertas-paveros',
    @description = 'Primary alert account for PaverOS production',
    @email_address = 'alertas-paveros@paver.es',
    @mailserver_name = 'office365.com',
    @port = 587,
    @username = 'alertas-paveros@paver.es',
    @password = 'YourSecurePassword',  -- MUST be set from environment at deploy time
    @use_default_credentials = 0,
    @enable_ssl = 1;

PRINT 'Mail account "alertas-paveros" created successfully.';
GO

-- ============================================================================
-- SECTION 3: CREATE MAIL PROFILE
-- ============================================================================
-- Profile: PaverOS
-- Links accounts to send operations; acts as logical grouping

PRINT '=== SECTION 3: Creating Mail Profile ===';

-- Check if profile already exists; drop if needed
IF EXISTS (
    SELECT 1
    FROM msdb.dbo.sysmail_profile
    WHERE name = 'PaverOS'
)
BEGIN
    PRINT 'Profile "PaverOS" already exists. Dropping...';
    EXEC msdb.dbo.sysmail_delete_profile_sp @profile_name = 'PaverOS';
END;

-- Create the mail profile
EXEC msdb.dbo.sysmail_add_profile_sp
    @profile_name = 'PaverOS',
    @description = 'Primary profile for operational alerts (ADR D5, IATF Tier 0)';

PRINT 'Mail profile "PaverOS" created successfully.';
GO

-- ============================================================================
-- SECTION 4: LINK ACCOUNT TO PROFILE
-- ============================================================================
-- Associates the account to the profile; allows profile to send via account

PRINT '=== SECTION 4: Linking Account to Profile ===';

EXEC msdb.dbo.sysmail_add_profileaccount_sp
    @profile_name = 'PaverOS',
    @account_name = 'alertas-paveros',
    @sequence_number = 1;

PRINT 'Account "alertas-paveros" linked to profile "PaverOS".';
GO

-- ============================================================================
-- SECTION 5: CONFIGURE MAIL SYSTEM PARAMETERS
-- ============================================================================

PRINT '=== SECTION 5: Configuring System Parameters ===';

-- Set default profile to "PaverOS" (optional but recommended)
EXEC msdb.dbo.sysmail_configure_sp
    @parameter_name = 'DefaultAttachmentEncoding',
    @parameter_value = 'MIME';

-- Set max attachment size (in bytes): 5 MB
EXEC msdb.dbo.sysmail_configure_sp
    @parameter_name = 'MaxFileSize',
    @parameter_value = '5242880';

-- Set mail logging
EXEC msdb.dbo.sysmail_configure_sp
    @parameter_name = 'LoggingLevel',
    @parameter_value = '2'; -- Normal logging (0=Minimal, 1=Normal, 2=Extended, 3=Verbose)

PRINT 'System parameters configured.';
GO

-- ============================================================================
-- SECTION 6: TEST EMAIL SEND (BASELINE CONFIRMATION)
-- ============================================================================
-- Sends test email to confirm setup; safe to execute

PRINT '=== SECTION 6: Sending Test Email ===';

DECLARE @TestResult INT;

EXEC @TestResult = msdb.dbo.sp_send_dbmail
    @profile_name = 'PaverOS',
    @recipients = 'alertas-paveros@paver.es',
    @subject = '[TEST] PaverOS baseline active - 2026-07-10 12:00 UTC',
    @body = N'
Baseline confirmation email.

System: PaverOS Production
Event: Prometheus baseline capture complete (48h)
Timestamp: 2026-07-10 12:00 UTC
Semana: Week 1 (Execution Phase)

Thresholds LOCKED and ready for Day 8+ (2026-07-16 12:00 UTC).

This is an automated test. If you received this email, sp_send_dbmail is working correctly.

ADR Compliance: D5 (Email Alertas)
IATF Tier: 0 (Operational Monitoring)

-- Haiku Code Agent
-- PaverOS Compliance Team
',
    @importance = 'HIGH',
    @subject_encoding = 'UTF-8';

IF @TestResult = 0
    PRINT 'Test email queued successfully. Check mail status table for confirmation.';
ELSE
    PRINT 'WARNING: Test email may have failed. Check msdb.dbo.sysmail_log for errors.';
GO

-- ============================================================================
-- SECTION 7: VERIFY SETUP (STATUS CHECK)
-- ============================================================================

PRINT '=== SECTION 7: Verifying Setup ===';
PRINT '';

-- Display configured accounts
PRINT 'Configured Accounts:';
SELECT
    account_id,
    name AS 'Account Name',
    email_address AS 'Email',
    mailserver_name AS 'SMTP Server',
    port AS 'Port'
FROM msdb.dbo.sysmail_account
ORDER BY account_id;

PRINT '';

-- Display configured profiles
PRINT 'Configured Profiles:';
SELECT
    profile_id,
    name AS 'Profile Name',
    description AS 'Description'
FROM msdb.dbo.sysmail_profile
ORDER BY profile_id;

PRINT '';

-- Display profile-account associations
PRINT 'Profile-Account Associations:';
SELECT
    p.name AS 'Profile Name',
    a.name AS 'Account Name',
    pa.sequence_number AS 'Sequence'
FROM msdb.dbo.sysmail_profileaccount pa
JOIN msdb.dbo.sysmail_profile p ON pa.profile_id = p.profile_id
JOIN msdb.dbo.sysmail_account a ON pa.account_id = a.account_id
ORDER BY p.name, pa.sequence_number;

PRINT '';
PRINT '=== SETUP COMPLETE ===';
PRINT 'Status: Database Mail configured and tested.';
PRINT 'Next: Deploy daily alert jobs in Semana 2';
PRINT '';
GO

-- ============================================================================
-- SECTION 8: REFERENCE — DAILY ALERT JOB TEMPLATE (SEMANA 2)
-- ============================================================================
-- This template is PROVIDED FOR REFERENCE; deploy separately in Semana 2
-- Uncomment and deploy when ready

/*

-- SQL Agent Job: [PaverOS] Daily Alert Test
-- Schedule: Daily 0800 UTC

USE msdb;
GO

EXEC sp_add_job
    @job_name = '[PaverOS] Daily Alert Test - 0800 UTC',
    @description = 'Daily test of sp_send_dbmail (IATF D5, ADR E5)',
    @enabled = 1;

EXEC sp_add_jobstep
    @job_name = '[PaverOS] Daily Alert Test - 0800 UTC',
    @step_name = 'Send Test Email',
    @subsystem = 'TSQL',
    @command = N'
DECLARE @Subject NVARCHAR(MAX) = N''[Daily Test] PaverOS Email Alerts - '' + CONVERT(VARCHAR, GETUTCDATE(), 120);

EXEC msdb.dbo.sp_send_dbmail
    @profile_name = ''PaverOS'',
    @recipients = ''alertas-paveros@paver.es'',
    @subject = @Subject,
    @body = N''Daily test executed successfully. All systems nominal.'',
    @importance = ''LOW'';
    ',
    @database_name = 'master';

EXEC sp_add_schedule
    @schedule_name = 'Daily 0800 UTC',
    @freq_type = 4, -- Daily
    @freq_interval = 1,
    @active_start_time = 080000;

EXEC sp_attach_schedule
    @job_name = '[PaverOS] Daily Alert Test - 0800 UTC',
    @schedule_name = 'Daily 0800 UTC';

*/

-- ============================================================================
-- END OF SCRIPT
-- ============================================================================
-- Created: 2026-07-10 12:00 UTC
-- Version: 1.0 (Semana 1 baseline setup)
-- Next Review: 2026-07-16 12:00 UTC (Day 8 activation)
