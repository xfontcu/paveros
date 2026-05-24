-- ============================================================================
-- Migration 120: Design Project Management (Oficina Tecnica)
-- PaverBD — Revisar y ejecutar manualmente en SSMS
-- ============================================================================

-- 1) Tabla principal: proyectos de diseno
CREATE TABLE engineering.design_projects (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id TINYINT NOT NULL DEFAULT 1,
    project_code VARCHAR(20) NOT NULL UNIQUE,
    title NVARCHAR(300) NOT NULL,
    description NVARCHAR(MAX) NULL,
    customer_id UNIQUEIDENTIFIER NULL,
    die_id UNIQUEIDENTIFIER NULL,
    product_id UNIQUEIDENTIFIER NULL,

    project_type VARCHAR(20) NOT NULL DEFAULT 'troquel_nuevo',
    CONSTRAINT CK_dp_project_type CHECK (project_type IN ('troquel_nuevo','modificacion','reparacion','estudio')),

    status VARCHAR(20) NOT NULL DEFAULT 'pendiente',
    CONSTRAINT CK_dp_status CHECK (status IN ('pendiente','en_diseno','revision','aprobado','en_fabricacion','completado','cancelado')),

    priority INT NOT NULL DEFAULT 3,
    CONSTRAINT CK_dp_priority CHECK (priority BETWEEN 1 AND 5),

    lead_designer_id UNIQUEIDENTIFIER NULL,

    -- Planning
    estimated_hours DECIMAL(8,1) NULL,
    actual_hours DECIMAL(8,1) DEFAULT 0,
    deadline DATE NULL,
    started_at DATETIME2 NULL,
    completed_at DATETIME2 NULL,

    -- Budget link
    budget_id UNIQUEIDENTIFIER NULL,
    feasibility_id UNIQUEIDENTIFIER NULL,

    created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    created_by UNIQUEIDENTIFIER NULL,
    modified_at DATETIME2 NULL,
    is_active BIT DEFAULT 1
);
GO

-- 2) Tareas de diseno
CREATE TABLE engineering.design_tasks (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    project_id UNIQUEIDENTIFIER NOT NULL,
    task_order INT NOT NULL,
    task_name NVARCHAR(200) NOT NULL,
    task_type VARCHAR(30) NOT NULL,
    CONSTRAINT CK_dtask_type CHECK (task_type IN ('estudio_banda','diseno_3d','planos_2d','simulacion','revision','cam','documentacion')),

    assigned_to UNIQUEIDENTIFIER NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'pendiente',
    CONSTRAINT CK_dtask_status CHECK (status IN ('pendiente','en_curso','revision','completada','bloqueada')),

    estimated_hours DECIMAL(6,1) NULL,
    actual_hours DECIMAL(6,1) DEFAULT 0,
    deadline DATE NULL,
    started_at DATETIME2 NULL,
    completed_at DATETIME2 NULL,

    notes NVARCHAR(MAX) NULL,
    review_by UNIQUEIDENTIFIER NULL,
    review_result VARCHAR(12) NULL,
    CONSTRAINT CK_dtask_review CHECK (review_result IS NULL OR review_result IN ('aprobado','rechazado','con_cambios')),
    review_notes NVARCHAR(1000) NULL,
    review_at DATETIME2 NULL,

    is_active BIT DEFAULT 1,
    created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),

    CONSTRAINT FK_dtask_project FOREIGN KEY (project_id) REFERENCES engineering.design_projects(id)
);
GO

-- 3) Imputacion de horas
CREATE TABLE engineering.design_time_entries (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    task_id UNIQUEIDENTIFIER NOT NULL,
    designer_id UNIQUEIDENTIFIER NOT NULL,
    date DATE NOT NULL,
    hours DECIMAL(4,1) NOT NULL,
    CONSTRAINT CK_dte_hours CHECK (hours > 0 AND hours <= 24),
    description NVARCHAR(500) NULL,
    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),

    CONSTRAINT FK_dte_task FOREIGN KEY (task_id) REFERENCES engineering.design_tasks(id)
);
GO

-- 4) Vista resumen proyecto con progreso de tareas
CREATE VIEW engineering.v_design_project_summary AS
SELECT
    p.id, p.project_code, p.title, p.project_type, p.status, p.priority,
    p.estimated_hours, p.actual_hours, p.deadline,
    p.customer_id, p.die_id, p.product_id,
    s.first_name + ' ' + s.last_name AS lead_designer_name,
    COUNT(t.id) AS total_tasks,
    SUM(CASE WHEN t.status = 'completada' THEN 1 ELSE 0 END) AS completed_tasks,
    SUM(ISNULL(t.actual_hours, 0)) AS total_actual_hours,
    CASE WHEN COUNT(t.id) > 0
         THEN CAST(SUM(CASE WHEN t.status='completada' THEN 1 ELSE 0 END) * 100.0 / COUNT(t.id) AS DECIMAL(5,1))
         ELSE 0 END AS progress_pct,
    p.created_at,
    p.is_active
FROM engineering.design_projects p
LEFT JOIN engineering.design_tasks t ON t.project_id = p.id AND t.is_active = 1
LEFT JOIN box00_adn.staff s ON s.id = p.lead_designer_id
WHERE p.is_active = 1
GROUP BY p.id, p.project_code, p.title, p.project_type, p.status, p.priority,
         p.estimated_hours, p.actual_hours, p.deadline, p.customer_id, p.die_id, p.product_id,
         s.first_name, s.last_name, p.created_at, p.is_active;
GO

-- Indices
CREATE INDEX IX_dp_status ON engineering.design_projects(status) WHERE is_active = 1;
CREATE INDEX IX_dp_lead ON engineering.design_projects(lead_designer_id) WHERE is_active = 1;
CREATE INDEX IX_dtask_project ON engineering.design_tasks(project_id) WHERE is_active = 1;
CREATE INDEX IX_dtask_assigned ON engineering.design_tasks(assigned_to) WHERE is_active = 1;
CREATE INDEX IX_dte_task ON engineering.design_time_entries(task_id);
CREATE INDEX IX_dte_designer ON engineering.design_time_entries(designer_id);
GO

PRINT '=== Migration 120: Design Project Management OK ===';
GO
