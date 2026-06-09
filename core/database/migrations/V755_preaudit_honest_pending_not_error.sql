/* ============================================================================
   V755 — Pre-auditoría: conteo HONESTO + "falta información" ≠ error
   ----------------------------------------------------------------------------
   Directriz Director (2026-06-08): un campo/registro vacío NO es un error;
   el sistema debe NOTIFICAR que falta información (estado PENDIENTE, accionable).
   Además el motor sólo debe contar como evidencia lo COMPLETADO/APROBADO
   (un borrador vacío is_demo_data=0 no puede poner la norma en verde).

   Cambios (sólo datos en ai.norm_rules; sin DDL; reversible):
     1) Refina check_sql de las 10 evidencias que tienen señal de
        "completado/aprobado" para contar sólo lo aprobado/cerrado/con resultado.
        (4 evidencias sin esa señal — SPC, Trazabilidad, ECN, NC — siguen por
         existencia real; política: no crear shells vacíos para ellas.)
     2) severity='info' en las 14 evidencias (falta = pendiente, NO error).
        PA-ISO27-HASH se queda como integridad real (severity 'high').
     3) friendly_message + help_suggestion: QUÉ falta y CÓMO completarlo.

   Semántica del motor (sin cambiar sp_run_preaudit): last_status='GAP' pasa a
   significar "PENDIENTE / falta información" (neutro, accionable), distinto de
   'ERROR' (fallo técnico del check). El frontend lo muestra en ámbar "Pendiente".

   Backup recomendado antes de aplicar. Read+Edit nunca Set-Content.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRAN;

DECLARE @now DATETIME2 = SYSUTCDATETIME();

/* -- helper inline: cada UPDATE fija check_sql (si aplica) + severity + mensajes -- */

-- 1) IATF Plan de Control (8.5.1.1) — completado = aprobado
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.control_plan_headers WHERE ISNULL(is_demo_data,1)=0 AND approved_at IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta un Plan de Control APROBADO con datos reales para la pieza/troquel.',
  help_suggestion  = N'Calidad → Planes de Control: crea el plan de la pieza y apruébalo. Mientras esté en borrador, figura como pendiente.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-IATF-CP';

-- 2) IATF Informe Dimensional (8.6.2) — completado = con resultado
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.dimensional_reports WHERE ISNULL(is_demo_data,1)=0 AND result IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta un Informe Dimensional con resultado real.',
  help_suggestion  = N'Calidad → Informes Dimensionales: registra las mediciones y el veredicto (OK/NOK). Sin resultado, figura como pendiente.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-IATF-DIM';

-- 3) IATF Homologación / liberación (8.6) — completado = aprobado
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.homologation_checklists WHERE ISNULL(is_demo_data,1)=0 AND approved_at IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta una Homologación/liberación de pieza aprobada.',
  help_suggestion  = N'Calidad → Homologación: completa el checklist de liberación y apruébalo.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-IATF-HOMOL';

-- 4) IATF MSA / Capacidad (7.1.5.1.1) — completado = aprobado
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.capability_studies WHERE ISNULL(is_demo_data,1)=0 AND approved_by IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta un estudio MSA/Capacidad aprobado (Gage R&R, Cpk…).',
  help_suggestion  = N'Calidad/Metrología → MSA y Estudios de Capacidad: registra el estudio, sus resultados y apruébalo.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-IATF-MSA';

-- 5) IATF PFMEA/AMFE (8.3.3.3) — completado = aprobado
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.fmea_headers WHERE ISNULL(is_demo_data,1)=0 AND approved_at IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta un AMFE/PFMEA aprobado del proceso/producto.',
  help_suggestion  = N'Calidad → AMFE: completa los modos de fallo (S/O/D, RPN) y aprueba el documento.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-IATF-PFMEA';

-- 6) IATF PPAP (8.3.4.4) — completado = aprobado
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.ppap_submissions WHERE ISNULL(is_demo_data,1)=0 AND approved_by IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta un PPAP aprobado (aprobación de pieza).',
  help_suggestion  = N'Calidad → PPAP: completa los elementos del expediente y registra la aprobación del cliente.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-IATF-PPAP';

-- 7) IATF Run at Rate (8.5.1) — completado = aprobado (PASSED/FAILED cerrado)
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.run_at_rate_cards WHERE ISNULL(is_demo_data,1)=0 AND approved_at IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta un Run-at-Rate cerrado (corrida a ritmo de serie).',
  help_suggestion  = N'Producción/Calidad → Run at Rate: lanza la corrida y ciérrala (PASSED/FAILED) con sus métricas.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-IATF-RAR';

-- 8) IATF SPC (9.1.1.1) — sin columna de aprobación: existencia real (no shells vacíos)
UPDATE ai.norm_rules SET
  severity = 'info',
  friendly_message = N'Falta control estadístico de proceso (SPC) con datos reales.',
  help_suggestion  = N'Calidad → SPC: crea las cartas de control de las características clave y registra lecturas.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-IATF-SPC';

-- 9) IATF Trazabilidad (8.5.2) — existencia real del histórico de ciclo de vida
UPDATE ai.norm_rules SET
  severity = 'info',
  friendly_message = N'Falta trazabilidad real de componentes (histórico de ciclo de vida).',
  help_suggestion  = N'Mantenimiento/Producción: registra el ciclo de vida de los componentes (instalación, retirada, lote).',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-IATF-TRACE';

-- 10) ISO9001 8D (10.2.3) — completado = aprobado/cerrado
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.eight_d_workflow WHERE ISNULL(is_demo_data,1)=0 AND approved_at IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta una acción correctiva 8D cerrada.',
  help_suggestion  = N'Calidad → 8D: completa las disciplinas D1–D8 y cierra el informe.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-ISO9-8D';

-- 11) ISO9001 Reclamaciones cliente (9.1.2) — completado = cerrada
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.customer_claims WHERE ISNULL(is_demo_data,1)=0 AND closed_at IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta el registro/cierre de reclamaciones de cliente.',
  help_suggestion  = N'Calidad → Reclamaciones: registra las reclamaciones y ciérralas con su resolución.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-ISO9-CLAIM';

-- 12) ISO9001 Revisiones de diseño (8.3) — completado = con resultado
UPDATE ai.norm_rules SET
  check_sql = N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM engineering.design_reviews WHERE ISNULL(is_demo_data,1)=0 AND result IS NOT NULL',
  severity = 'info',
  friendly_message = N'Falta una revisión de diseño con resultado.',
  help_suggestion  = N'Ingeniería → Revisiones de Diseño: registra la revisión y su resultado/decisión.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-ISO9-DESIGN';

-- 13) ISO9001 Control de cambios de ingeniería / ECN (8.5.6) — existencia real
UPDATE ai.norm_rules SET
  severity = 'info',
  friendly_message = N'Falta control de cambios de ingeniería (ECN) con datos reales.',
  help_suggestion  = N'Ingeniería → Cambios de Ingeniería (ECN): registra las modificaciones de troquel/producto.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-ISO9-ECN';

-- 14) ISO9001 No conformidades (10.2) — existencia real (NC registrada = proceso activo)
UPDATE ai.norm_rules SET
  severity = 'info',
  friendly_message = N'Falta el registro de no conformidades.',
  help_suggestion  = N'Calidad → No Conformidades: registra las NC detectadas y su tratamiento.',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-ISO9-NC';

-- 15) ISO27001 Integridad cadena hash (A.8.15) — esto SÍ es integridad real, NO pendiente
UPDATE ai.norm_rules SET
  severity = 'critical',
  friendly_message = N'Integridad de la cadena hash del registro de auditoría.',
  help_suggestion  = N'Si aparecen huecos, revisar el watchdog de la cadena hash (no es falta de datos, es integridad).',
  modified_at=@now, modified_by=N'V755'
WHERE rule_code='PA-ISO27-HASH';

/* -- registro en migration_history (idempotente) -- */
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='755')
    INSERT INTO dbo.migration_history (version, script_name, checksum)
    VALUES ('755', 'V755_preaudit_honest_pending_not_error.sql', 'V755-PREAUDIT-HONEST-PENDING-NOT-ERROR');

COMMIT TRAN;

/* -- verificación post (informativa) -- */
SELECT rule_code, severity, last_status, LEFT(friendly_message,60) AS falta
FROM ai.norm_rules WHERE rule_code LIKE 'PA-%' ORDER BY rule_code;
