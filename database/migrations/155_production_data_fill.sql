-- ══════════════════════════════════════════════════════════════════════
-- MIGRACIÓN 155: Datos realistas sistema productivo
-- Rellena tablas vacías con datos coherentes de producción engrasada
-- ══════════════════════════════════════════════════════════════════════
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @s1 UNIQUEIDENTIFIER, @s2 UNIQUEIDENTIFIER, @s3 UNIQUEIDENTIFIER;
DECLARE @die1 UNIQUEIDENTIFIER, @die2 UNIQUEIDENTIFIER, @m1 UNIQUEIDENTIFIER;
DECLARE @comp UNIQUEIDENTIFIER, @supp1 UNIQUEIDENTIFIER, @prj1 UNIQUEIDENTIFIER;
SELECT TOP 1 @s1=id FROM box00_adn.staff WHERE is_active=1 ORDER BY NEWID();
SELECT TOP 1 @s2=id FROM box00_adn.staff WHERE is_active=1 AND id!=@s1 ORDER BY NEWID();
SELECT TOP 1 @s3=id FROM box00_adn.staff WHERE is_active=1 AND id!=@s1 AND id!=@s2 ORDER BY NEWID();
SELECT TOP 1 @die1=id FROM engineering.dies WHERE is_active=1 ORDER BY NEWID();
SELECT TOP 1 @die2=id FROM engineering.dies WHERE is_active=1 AND id!=@die1 ORDER BY NEWID();
SELECT TOP 1 @m1=id FROM master.machines WHERE is_active=1 ORDER BY NEWID();
SELECT TOP 1 @comp=id FROM box00_adn.companies;
SELECT TOP 1 @supp1=id FROM master.suppliers WHERE is_active=1 ORDER BY NEWID();
SELECT TOP 1 @prj1=id FROM engineering.design_projects ORDER BY created_at DESC;

-- 1. design_tasks
IF NOT EXISTS (SELECT 1 FROM engineering.design_tasks) AND @prj1 IS NOT NULL
INSERT INTO engineering.design_tasks (id,project_id,task_order,task_name,task_type,assigned_to,status,estimated_hours,actual_hours,started_at,completed_at,is_active,created_at) VALUES
(NEWID(),@prj1,1,N'Estudio banda','estudio_banda',@s1,'completada',40,45,DATEADD(DAY,-100,GETDATE()),DATEADD(DAY,-90,GETDATE()),1,GETDATE()),
(NEWID(),@prj1,2,N'Diseno 3D VISI','diseno_3d',@s2,'completada',160,175,DATEADD(DAY,-89,GETDATE()),DATEADD(DAY,-50,GETDATE()),1,GETDATE()),
(NEWID(),@prj1,3,N'Simulacion FEM','simulacion',@s1,'completada',32,28,DATEADD(DAY,-49,GETDATE()),DATEADD(DAY,-40,GETDATE()),1,GETDATE()),
(NEWID(),@prj1,4,N'Planos 2D','planos_2d',@s3,'completada',80,88,DATEADD(DAY,-39,GETDATE()),DATEADD(DAY,-20,GETDATE()),1,GETDATE()),
(NEWID(),@prj1,5,N'Programa CAM','cam',@s2,'en_curso',24,12,DATEADD(DAY,-10,GETDATE()),NULL,1,GETDATE());
PRINT 'design_tasks: 5';

-- 2. design_time_entries
DECLARE @task1 UNIQUEIDENTIFIER;
SELECT TOP 1 @task1=id FROM engineering.design_tasks;
IF @task1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM engineering.design_time_entries)
INSERT INTO engineering.design_time_entries (id,task_id,designer_id,date,hours,description,created_at)
SELECT NEWID(),@task1,@s1,DATEADD(DAY,-v.n,GETDATE()),CAST(4+ABS(CHECKSUM(NEWID()))%5 AS DECIMAL(4,1)),N'Trabajo diseno',GETDATE()
FROM (SELECT TOP 10 ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) as n FROM sys.objects) v;
PRINT 'time_entries: 10';

-- 3. die_drawings
IF NOT EXISTS (SELECT 1 FROM engineering.die_drawings)
INSERT INTO engineering.die_drawings (id,company_id,die_id,drawing_code,revision,title,file_path,file_type,status,has_gdt,approved_by,approved_at,created_at,is_active,confidentiality_level) VALUES
(NEWID(),20,@die1,'DWG-045-001',3,N'Plano conjunto troquel VW','./storage/drawings/DWG-045-001.pdf','pdf','aprobado',1,@s1,DATEADD(DAY,-30,GETDATE()),GETDATE(),1,'C2'),
(NEWID(),20,@die1,'DWG-045-002',2,N'Plano detalle punzon pos 3','./storage/drawings/DWG-045-002.pdf','pdf','aprobado',1,@s2,DATEADD(DAY,-25,GETDATE()),GETDATE(),1,'C2'),
(NEWID(),20,@die1,'DWG-045-003',1,N'Modelo 3D STEP','./storage/drawings/DWG-045-003.step','step','aprobado',0,@s1,DATEADD(DAY,-28,GETDATE()),GETDATE(),1,'C3'),
(NEWID(),20,@die2,'DWG-078-001',1,N'Plano conjunto Seat','./storage/drawings/DWG-078-001.pdf','pdf','revision',1,NULL,NULL,GETDATE(),1,'C2');
PRINT 'die_drawings: 4';

-- 4. adjustment_diaries
IF NOT EXISTS (SELECT 1 FROM engineering.adjustment_diaries)
INSERT INTO engineering.adjustment_diaries (id,die_id,machine_id,adjustment_type,parameter_name,value_before,value_after,unit,reason,result_quality,matricero_id,adjusted_at,know_how_rating,created_at) VALUES
(NEWID(),@die1,@m1,'HEIGHT',N'Shut height','380.5','380.2','mm',N'Compensar desgaste','IMPROVED',@s1,DATEADD(DAY,-5,GETDATE()),4,GETDATE()),
(NEWID(),@die1,@m1,'SPRING',N'Muelle retorno P4','40kN','50kN','kN',N'Rotura muelle','IMPROVED',@s2,DATEADD(DAY,-3,GETDATE()),5,GETDATE()),
(NEWID(),@die1,@m1,'PRESSURE',N'Presion cojin','8.5','9.0','bar',N'Marca embuticion','SAME',@s1,DATEADD(DAY,-1,GETDATE()),3,GETDATE());
PRINT 'adjustment_diaries: 3';

-- 5. quality.certificates
IF NOT EXISTS (SELECT 1 FROM quality.certificates)
INSERT INTO quality.certificates (id,company_id,certificate_type,certificate_number,supplier_id,issue_date,expiry_date,verified_by,verified_at,verification_status,created_at,is_active) VALUES
(NEWID(),20,'material_cert',N'CERT-MAT-2026-001',@supp1,'2026-01-15','2027-01-15',@s1,DATEADD(DAY,-60,GETDATE()),'verified',GETDATE(),1),
(NEWID(),20,'heat_treatment',N'CERT-TT-2026-001',@supp1,'2026-02-10','2027-02-10',@s2,DATEADD(DAY,-30,GETDATE()),'verified',GETDATE(),1),
(NEWID(),20,'coating',N'CERT-PVD-2026-001',@supp1,'2026-03-01','2027-03-01',@s1,DATEADD(DAY,-10,GETDATE()),'verified',GETDATE(),1),
(NEWID(),20,'dimensional',N'CERT-DIM-2026-001',NULL,'2026-03-20','2027-03-20',@s2,DATEADD(DAY,-5,GETDATE()),'verified',GETDATE(),1),
(NEWID(),20,'coa',N'CERT-COA-2026-001',@supp1,'2026-03-25',NULL,NULL,NULL,'pending',GETDATE(),1);
PRINT 'certificates: 5';

-- 6. purchase_order_drafts
DECLARE @comp_def UNIQUEIDENTIFIER, @spare1 UNIQUEIDENTIFIER;
SELECT TOP 1 @comp_def=id FROM engineering.die_components WHERE is_active=1 ORDER BY NEWID();
SELECT TOP 1 @spare1=id FROM maintenance.spare_parts WHERE is_active=1 ORDER BY NEWID();
IF NOT EXISTS (SELECT 1 FROM maintenance.purchase_order_drafts)
INSERT INTO maintenance.purchase_order_drafts (id,company_id,component_def_id,spare_id,supplier_id,quantity_needed,unit_cost_eur,urgency,status,trigger_reason,current_stock,min_stock_level,reorder_quantity,supplier_lead_days,estimated_delivery,created_at,is_active) VALUES
(NEWID(),20,@comp_def,@spare1,@supp1,5,45.00,'high','draft','reorder_point',2,5,10,14,DATEADD(DAY,14,GETDATE()),GETDATE(),1),
(NEWID(),20,@comp_def,NULL,@supp1,3,120.00,'critical','sent','stockout',0,3,5,7,DATEADD(DAY,7,GETDATE()),GETDATE(),1);
PRINT 'purchase_order_drafts: 2';

-- 7. HIM tasks
DECLARE @him1 UNIQUEIDENTIFIER;
SELECT TOP 1 @him1=id FROM maintenance.him_sheets ORDER BY NEWID();
IF @him1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM maintenance.him_tasks)
INSERT INTO maintenance.him_tasks (id,him_id,task_order,operator_id,task_date,started_at,ended_at,task_type,task_description,created_at,is_active) VALUES
(NEWID(),@him1,1,@s1,'2026-03-25',DATEADD(DAY,-5,GETDATE()),DATEADD(DAY,-5,DATEADD(HOUR,2,GETDATE())),'desmontaje',N'Desmontaje troquel en prensa',GETDATE(),1),
(NEWID(),@him1,2,@s2,'2026-03-25',DATEADD(DAY,-5,DATEADD(HOUR,2,GETDATE())),DATEADD(DAY,-5,DATEADD(HOUR,4,GETDATE())),'limpieza',N'Limpieza y desengrase completo',GETDATE(),1),
(NEWID(),@him1,3,@s1,'2026-03-26',DATEADD(DAY,-4,GETDATE()),DATEADD(DAY,-4,DATEADD(HOUR,3,GETDATE())),'sustitucion_pieza',N'Cambio punzon posicion 3',GETDATE(),1),
(NEWID(),@him1,4,@s2,'2026-03-26',DATEADD(DAY,-4,DATEADD(HOUR,3,GETDATE())),DATEADD(DAY,-4,DATEADD(HOUR,5,GETDATE())),'montaje',N'Montaje y ajuste troquel',GETDATE(),1),
(NEWID(),@him1,5,@s3,'2026-03-27',DATEADD(DAY,-3,GETDATE()),DATEADD(DAY,-3,DATEADD(HOUR,1,GETDATE())),'tryout_prensa',N'Prueba validacion: 50 golpes',GETDATE(),1);
PRINT 'him_tasks: 5';

-- 8. compliance.is_training_records
DECLARE @comp_uuid UNIQUEIDENTIFIER;
SELECT TOP 1 @comp_uuid=id FROM box00_adn.companies;
IF NOT EXISTS (SELECT 1 FROM compliance.is_training_records)
INSERT INTO compliance.is_training_records (id,staff_id,training_code,training_title,training_type,training_date,duration_hours,trainer,score,passed,valid_until,company_id,is_active,created_at)
SELECT NEWID(),s.id,'IST-'+RIGHT('000'+CAST(ROW_NUMBER() OVER(ORDER BY s.id) AS VARCHAR),3),
       N'Seguridad informacion',
       CASE ABS(CHECKSUM(NEWID()))%3 WHEN 0 THEN 'annual' WHEN 1 THEN 'phishing_sim' ELSE 'gdpr' END,
       DATEADD(DAY,-ABS(CHECKSUM(NEWID()))%90,GETDATE()),
       CAST(2+ABS(CHECKSUM(NEWID()))%6 AS DECIMAL(4,1)),
       N'Responsable SI',CAST(70+ABS(CHECKSUM(NEWID()))%30 AS DECIMAL(5,2)),
       1,DATEADD(YEAR,1,GETDATE()),@comp_uuid,1,GETDATE()
FROM (SELECT TOP 30 id FROM box00_adn.staff WHERE is_active=1) s;
PRINT 'is_training_records: 30';

-- 9. nexus.ai_training_datasets
IF NOT EXISTS (SELECT 1 FROM nexus.ai_training_datasets)
INSERT INTO nexus.ai_training_datasets (id,dataset_name,source_type,row_count,quality_score,is_approved,model_name,created_at,company_id) VALUES
(NEWID(),N'OEE shifts 6 meses','production',4296,0.95,1,'die_wear_predictor',GETDATE(),20),
(NEWID(),N'Work orders historico','production',408,0.88,1,'maintenance_estimator',GETDATE(),20),
(NEWID(),N'SPC readings steel','production',12500,0.92,1,'quality_drift_detector',GETDATE(),20),
(NEWID(),N'Vibration sensor data','production',8400,0.85,1,'machine_failure_classifier',GETDATE(),20);
PRINT 'ai_training_datasets: 4';

PRINT '=== Migracion 155 completada ===';
