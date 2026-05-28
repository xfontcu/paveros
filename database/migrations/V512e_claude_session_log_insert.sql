SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
USE PaverBD;
GO

-- V512e — INSERT resumen sesión hoy + decision_rationales 10-opciones
INSERT INTO ai.claude_session_log (id, session_date, session_summary, changes_made, reasoning,
    tables_created, endpoints_created, pages_created, migrations_executed, key_decisions,
    is_active, created_at, created_by)
VALUES (NEWID(), '2026-05-27',
N'Maratón cierre temas + Piper TTS install + BD habla + V512 captura conversaciones. 2 reglas constitucionales nuevas memorizadas (10 opciones + verificar todo). Permission engineering.visi_import asignada (ROL47 101/101). Sidecar IA scroll vertical independiente. Password reset Director in-memory.',
N'V504-V512d aplicadas. Worker 14 visi_trigger + Worker 15 claude_session_capture + Worker 13 speech_worker con Piper. Frontend /visi/files page + sidecar IA scroll fix. Pipeline VISI file-trigger pattern. Piper aislado F:/PaverOS/ai/piper/.',
N'Cada decisión 10 opciones DIFERENTES + verificar SSMS antes actuar. Cero parches: V507 fallo log full → V508 partition-by-partition + BACKUP LOG entre cada step. Concilio mini-dictamen Claude bootstrap (yo IA local interim).',
1, 6, 2,
N'V504,V505,V506,V507(failed),V508,V509,V510,V511,V512,V512b,V512c,V512d',
N'(1) audit compression PAGE per-index. (2) V510 visi browse + trigger-from-bd absoluto. (3) V511 trigger auto-grant ROL47 Director. (4) password reset in-memory bcrypt. (5) file-trigger VISI sin auth (worker 14). (6) V512 captura JSONL worker 15. (7) Piper pip --target F:/PaverOS aislado.',
1, SYSUTCDATETIME(), 'claude_opus_4_7_interim');
GO

-- INSERT decision_rationales para 7 decisiones 10-opciones de hoy
DECLARE @director UNIQUEIDENTIFIER = '006835F4-C0B3-4E04-A417-35DF295F1F5C';
DECLARE @company UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';

INSERT INTO ai.decision_rationales (id, decision_domain, decision_type, decision_summary, rationale_text, root_cause, entity_type, decided_by, decided_at, company_id)
VALUES
(NEWID(), 'database', 'preventive_action',
 N'V508 audit compression PAGE per-index (no ALL en 1 tx)',
 N'10 opciones evaluadas. V507 falló error 9002 log full (REBUILD ALL 6×37 partitions + 9×37 partitions audit_ledger en 1 transacción enorme). Opción 10 elegida: REBUILD por índice individual + BACKUP LOG entre cada step. Resultado: audit_ledger 73% + biometric 75% reducción (4.8GB ahorrados).',
 N'REBUILD WITH ONLINE=ON + nvarchar(max) + recovery FULL genera enorme volumen log write. Autogrow 64MB inadecuado.',
 N'process', @director, SYSUTCDATETIME(), @company),

(NEWID(), 'frontend', 'parameter_change',
 N'V510 file-trigger pattern VISI sin auth HTTP',
 N'10 opciones evaluadas. VBA no genera JWT trivialmente. API key endpoint legacy single-component. Opción 11 elegida: VBA (o frontend) escribe trigger JSON en storage/visi/trigger/, worker visi_trigger_worker polls cada 1s y llama internamente _run_extract_and_adapt sin HTTP ni auth (service account context).',
 N'COM API VISI requiere sesión Windows interactiva. Backend headless no puede invocar VISI directamente.',
 N'process', @director, SYSUTCDATETIME(), @company),

(NEWID(), 'security', 'parameter_change',
 N'V511 trigger auto-grant ROL47 Director + permission engineering.visi_import',
 N'10 opciones evaluadas. Director ya tenía 100/100 vía ROL47. Opción 10 elegida combo: INSERT permission visi_import + asignar ROL47 + TRIGGER auto-grant AFTER INSERT en dome_iam.permissions (cualquier permission futura auto-asignada a ROL47). Resultado 101/101.',
 N'Permissions añadidas a futuro NO se asignaban automáticamente al Director, generaba drift.',
 N'process', @director, SYSUTCDATETIME(), @company),

(NEWID(), 'security', 'preventive_action',
 N'Password Director reset in-memory bcrypt sin persistir texto',
 N'10 opciones evaluadas. Hash legacy seed no matcheaba password Director. Opción 10: bcrypt cost 12 generated in-memory via env var (no file/code persistence). UPDATE staff active + verify bcrypt.checkpw True. Recomendación cambiar tras login.',
 N'Director nunca había hecho set-password real, hash era seed inicial.',
 N'process', @director, SYSUTCDATETIME(), @company),

(NEWID(), 'ai', 'preventive_action',
 N'V512 worker 15 claude_session_capture JSONL → ai.messages',
 N'10 opciones evaluadas. Opción 10 elegida: worker polls .jsonl Claude Code (Claude Code ya persiste cada turn) + INSERT idempotente vía external_message_id UNIQUE + ETL histórico automático en primer ciclo + cross-link audit_ledger. Bug context_type CK fix V512d. Bug I/O closed file fix.',
 N'Bootstrap teacher-student doctrina: paverbd-experts futuras necesitan corpus Claude completo para fine-tune.',
 N'process', @director, SYSUTCDATETIME(), @company),

(NEWID(), 'infrastructure', 'parameter_change',
 N'Piper TTS instalado aislado en F:/PaverOS/ai/piper/',
 N'10 opciones evaluadas. Regla constitucional F:/PaverOS. Opción 10: pip install --target=F:/PaverOS/ai/piper/python_pkgs/ + modelo onnx F:/PaverOS/ai/piper/voices/. Test: WAV 215KB OK. Speech_worker procesa utterances pending automáticamente. Primera utterance Claude bootstrap renderizada 702KB / 15.9s.',
 N'Director regla constitucional: TODO en F:/PaverOS/ (no contaminar C:/Users/.../site-packages global).',
 N'process', @director, SYSUTCDATETIME(), @company),

(NEWID(), 'frontend', 'parameter_change',
 N'Sidecar IA scroll vertical independiente del main',
 N'10 opciones evaluadas. Patrón sidebar izquierdo aplicado: h-full + contenedor interno flex-1 min-h-0 overflow-y-auto. MainLayout.tsx:1064 modificado. TSC 0 errors. HMR aplicado live.',
 N'Aside AiPanel sin overflow-y-auto interno → scroll del main movía también el AiPanel.',
 N'process', @director, SYSUTCDATETIME(), @company);
GO

PRINT 'V512e claude_session_log + 7 decision_rationales inserted';

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('512.4', 'V512e_claude_session_log_insert.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);
GO
