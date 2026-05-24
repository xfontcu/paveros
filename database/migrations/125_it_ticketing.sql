-- ============================================================================
-- Migration 125: IT Ticketing System
-- PaverBD — Revisar y ejecutar manualmente en SSMS
-- ============================================================================

-- Crear schema it si no existe
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'it')
    EXEC('CREATE SCHEMA it');
GO

-- 1) Secuencia para codigos de ticket
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = 'seq_ticket_code' AND schema_id = SCHEMA_ID('it'))
BEGIN
    CREATE SEQUENCE it.seq_ticket_code
        AS INT START WITH 1 INCREMENT BY 1 MINVALUE 1 NO CYCLE;
END
GO

-- 2) Tabla principal de tickets IT
CREATE TABLE it.tickets (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id TINYINT DEFAULT 1,
    ticket_code VARCHAR(20) NOT NULL UNIQUE,
    title NVARCHAR(300) NOT NULL,
    description NVARCHAR(MAX) NULL,
    category VARCHAR(30) NOT NULL,
    CONSTRAINT CK_ticket_category CHECK (category IN ('hardware','software','red','acceso','bd','impresora','otro')),
    priority VARCHAR(10) DEFAULT 'media',
    CONSTRAINT CK_ticket_priority CHECK (priority IN ('baja','media','alta','critica')),
    status VARCHAR(20) DEFAULT 'abierto',
    CONSTRAINT CK_ticket_status CHECK (status IN ('abierto','asignado','en_curso','resuelto','cerrado')),
    reported_by UNIQUEIDENTIFIER NULL,
    assigned_to UNIQUEIDENTIFIER NULL,
    resolution NVARCHAR(MAX) NULL,
    resolved_at DATETIME2 NULL,
    closed_at DATETIME2 NULL,
    sla_hours INT DEFAULT 24,
    CONSTRAINT CK_ticket_sla CHECK (sla_hours > 0),
    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    is_active BIT DEFAULT 1
);
GO

-- Indices para rendimiento
CREATE INDEX IX_tickets_status ON it.tickets(status) WHERE is_active = 1;
CREATE INDEX IX_tickets_assigned ON it.tickets(assigned_to) WHERE is_active = 1;
CREATE INDEX IX_tickets_category ON it.tickets(category) WHERE is_active = 1;
CREATE INDEX IX_tickets_priority ON it.tickets(priority) WHERE is_active = 1;
CREATE INDEX IX_tickets_created ON it.tickets(created_at DESC) WHERE is_active = 1;
GO

-- 3) Tabla de comentarios de ticket
CREATE TABLE it.ticket_comments (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    ticket_id UNIQUEIDENTIFIER NOT NULL,
    author_id UNIQUEIDENTIFIER NULL,
    comment NVARCHAR(MAX) NOT NULL,
    is_internal BIT DEFAULT 0,
    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_tc_ticket FOREIGN KEY (ticket_id) REFERENCES it.tickets(id)
);
GO

CREATE INDEX IX_tc_ticket ON it.ticket_comments(ticket_id);
GO

-- 4) Vista dashboard de tickets
CREATE OR ALTER VIEW it.v_ticket_dashboard AS
SELECT
    t.id,
    t.ticket_code,
    t.title,
    t.category,
    t.priority,
    t.status,
    t.sla_hours,
    t.created_at,
    t.resolved_at,
    t.closed_at,
    t.is_active,
    -- Reporter info
    rp.full_name AS reported_by_name,
    -- Assignee info
    ag.full_name AS assigned_to_name,
    -- SLA compliance
    CASE
        WHEN t.status IN ('resuelto','cerrado') AND t.resolved_at IS NOT NULL
            THEN DATEDIFF(HOUR, t.created_at, t.resolved_at)
        ELSE DATEDIFF(HOUR, t.created_at, SYSUTCDATETIME())
    END AS elapsed_hours,
    CASE
        WHEN t.status IN ('resuelto','cerrado') AND t.resolved_at IS NOT NULL
            THEN CASE WHEN DATEDIFF(HOUR, t.created_at, t.resolved_at) <= t.sla_hours THEN 1 ELSE 0 END
        WHEN DATEDIFF(HOUR, t.created_at, SYSUTCDATETIME()) > t.sla_hours THEN 0
        ELSE 1
    END AS sla_ok,
    -- Comment count
    (SELECT COUNT(*) FROM it.ticket_comments tc WHERE tc.ticket_id = t.id) AS comment_count
FROM it.tickets t
LEFT JOIN auth.users rp ON rp.id = t.reported_by
LEFT JOIN auth.users ag ON ag.id = t.assigned_to
WHERE t.is_active = 1;
GO

-- 5) Vista resumen por categoria
CREATE OR ALTER VIEW it.v_ticket_summary AS
SELECT
    category,
    COUNT(*) AS total,
    SUM(CASE WHEN status = 'abierto' THEN 1 ELSE 0 END) AS abiertos,
    SUM(CASE WHEN status = 'asignado' THEN 1 ELSE 0 END) AS asignados,
    SUM(CASE WHEN status = 'en_curso' THEN 1 ELSE 0 END) AS en_curso,
    SUM(CASE WHEN status = 'resuelto' THEN 1 ELSE 0 END) AS resueltos,
    SUM(CASE WHEN status = 'cerrado' THEN 1 ELSE 0 END) AS cerrados,
    AVG(CASE WHEN resolved_at IS NOT NULL
        THEN CAST(DATEDIFF(MINUTE, created_at, resolved_at) AS FLOAT) / 60.0
        ELSE NULL END) AS avg_resolution_hours
FROM it.tickets
WHERE is_active = 1
GROUP BY category;
GO

-- 6) Seed: algunos tickets de ejemplo
INSERT INTO it.tickets (ticket_code, title, description, category, priority, status, sla_hours)
VALUES
    ('TK-0001', N'Monitor no enciende - Prensa 3', N'El monitor de la prensa 3 no arranca desde esta manana.', 'hardware', 'alta', 'abierto', 8),
    ('TK-0002', N'Actualizar antivirus servidores', N'Desplegar nueva version del antivirus corporativo en servidores de produccion.', 'software', 'media', 'asignado', 24),
    ('TK-0003', N'Crear acceso VPN para nuevo tecnico', N'El tecnico Carlos Garcia necesita acceso VPN para soporte remoto.', 'acceso', 'media', 'resuelto', 24),
    ('TK-0004', N'Impresora planta baja no imprime', N'La HP LaserJet de recepcion muestra error de atasco permanente.', 'impresora', 'baja', 'abierto', 48),
    ('TK-0005', N'Lentitud red WiFi oficinas', N'Toda la zona de oficinas reporta velocidad muy lenta desde las 10:00.', 'red', 'critica', 'en_curso', 4);
GO

PRINT '=== Migration 125: IT Ticketing System — COMPLETADA ===';
GO
