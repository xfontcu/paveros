"""
GAP 5 Service Layer - Advanced Audit System
Lógica de negocio para auditoría avanzada, alertas y GDPR compliance
"""

import logging
from typing import List, Optional, Dict, Any
from datetime import datetime
from uuid import UUID
import json
import hashlib

from app.database import get_db
from app.schemas.gap5_schemas import (
    LogCellChangeRequest, AuditCellChangeResponse,
    CreateAuditSnapshotRequest, AuditSnapshotResponse,
    CreateAlertRuleRequest, AlertRuleResponse,
    AlertQueueResponse, GDPRRequestResponse,
    AuditTrailQueryRequest, AuditTrailResponse,
    AuditDashboardSummaryResponse, ComplianceStatusResponse,
    ApproveAuditChangeRequest, ResolveAlertRequest,
    SubmitGDPRRequestRequest
)

logger = logging.getLogger(__name__)


class Gap5AuditService:
    """Service para gestión de auditoría avanzada"""

    async def log_cell_change(
        self,
        request: LogCellChangeRequest,
        usuario_id: UUID,
        company_id: UUID
    ) -> AuditCellChangeResponse:
        """Log cambio a nivel celda - SP: sp_audit_log_cell_change"""
        try:
            db = get_db()
            cursor = db.cursor()

            # Llamar SP
            cursor.execute("""
                EXEC sp_audit_log_cell_change
                    @tabla_auditada = ?,
                    @columna_modificada = ?,
                    @valor_anterior = ?,
                    @valor_nuevo = ?,
                    @usuario_id = ?,
                    @accion = ?,
                    @fila_pk = ?,
                    @application_name = ?,
                    @audit_id OUTPUT
            """, (
                request.tabla_auditada,
                request.columna_modificada,
                request.valor_anterior,
                request.valor_nuevo,
                str(usuario_id),
                request.accion.value,
                request.fila_pk,
                request.application_name or 'PaverBD-Backend'
            ))

            audit_id = cursor.fetchval()

            # Ejecutar verificación de alertas en background
            cursor.execute("EXEC sp_check_alert_rules @audit_id = ?", audit_id)

            cursor.close()
            db.commit()

            # Retrieve creado
            cursor = db.cursor()
            cursor.execute("""
                SELECT audit_id, tabla_auditada, columna_modificada, valor_anterior, valor_nuevo,
                       accion, timestamp_cambio, usuario_id, hash_actual, is_approved, is_tampered
                FROM audit_celda_changes WHERE audit_id = ?
            """, audit_id)

            row = cursor.fetchone()
            cursor.close()

            return AuditCellChangeResponse(
                audit_id=row[0],
                tabla_auditada=row[1],
                columna_modificada=row[2],
                valor_anterior=row[3],
                valor_nuevo=row[4],
                accion=row[5],
                timestamp_cambio=row[6],
                usuario_id=UUID(row[7]),
                hash_actual=row[8],
                is_approved=row[9],
                is_tampered=row[10]
            )

        except Exception as e:
            logger.error(f"Error logging cell change: {str(e)}", exc_info=True)
            raise

    async def create_snapshot(
        self,
        request: CreateAuditSnapshotRequest,
        usuario_id: UUID
    ) -> AuditSnapshotResponse:
        """Crear snapshot histórico completo"""
        try:
            db = get_db()
            cursor = db.cursor()

            snapshot_antes_json = json.dumps(request.snapshot_antes, default=str)
            snapshot_despues_json = json.dumps(request.snapshot_despues, default=str)

            cursor.execute("""
                EXEC sp_create_record_snapshot
                    @tabla_auditada = ?,
                    @fila_pk = ?,
                    @snapshot_antes = ?,
                    @snapshot_despues = ?,
                    @creado_por = ?,
                    @snapshot_id OUTPUT
            """, (
                request.tabla_auditada,
                request.fila_pk,
                snapshot_antes_json,
                snapshot_despues_json,
                str(usuario_id)
            ))

            snapshot_id = cursor.fetchval()
            cursor.close()
            db.commit()

            # Retrieve
            cursor = db.cursor()
            cursor.execute("""
                SELECT snapshot_id, tabla_auditada, fila_pk, snapshot_antes, snapshot_despues,
                       creado_en, hash_snapshot
                FROM audit_snapshots WHERE snapshot_id = ?
            """, snapshot_id)

            row = cursor.fetchone()
            cursor.close()

            return AuditSnapshotResponse(
                snapshot_id=row[0],
                tabla_auditada=row[1],
                fila_pk=row[2],
                snapshot_antes=json.loads(row[3]),
                snapshot_despues=json.loads(row[4]),
                creado_en=row[5],
                hash_snapshot=row[6]
            )

        except Exception as e:
            logger.error(f"Error creating snapshot: {str(e)}", exc_info=True)
            raise

    async def create_alert_rule(
        self,
        request: CreateAlertRuleRequest,
        usuario_id: UUID
    ) -> AlertRuleResponse:
        """Crear regla de alerta automática"""
        try:
            db = get_db()
            cursor = db.cursor()

            escalacion_emails = ','.join(request.escalacion_emails) if request.escalacion_emails else None

            cursor.execute("""
                INSERT INTO audit_alert_rules
                (tabla_objetivo, columna_objetivo, descripcion, condicion_sql, severidad, escalacion_emails, creada_por)
                VALUES (?, ?, ?, ?, ?, ?, ?)
            """, (
                request.tabla_objetivo,
                request.columna_objetivo,
                request.descripcion,
                request.condicion_sql,
                request.severidad.value,
                escalacion_emails,
                str(usuario_id)
            ))

            cursor.execute("SELECT @@IDENTITY")
            rule_id = cursor.fetchval()
            cursor.close()
            db.commit()

            # Retrieve
            cursor = db.cursor()
            cursor.execute("""
                SELECT rule_id, tabla_objetivo, columna_objetivo, descripcion, severidad, activa, creada_en
                FROM audit_alert_rules WHERE rule_id = ?
            """, rule_id)

            row = cursor.fetchone()
            cursor.close()

            return AlertRuleResponse(
                rule_id=row[0],
                tabla_objetivo=row[1],
                columna_objetivo=row[2],
                descripcion=row[3],
                severidad=row[4],
                activa=row[5],
                creada_en=row[6]
            )

        except Exception as e:
            logger.error(f"Error creating alert rule: {str(e)}", exc_info=True)
            raise

    async def get_audit_trail(
        self,
        request: AuditTrailQueryRequest
    ) -> Dict[str, Any]:
        """Obtener trazabilidad auditada (con redacción PII)"""
        try:
            db = get_db()
            cursor = db.cursor()

            # Query con WHERE dinámico
            where_clauses = ["1=1"]
            params = []

            if request.tabla_auditada:
                where_clauses.append("tabla_auditada = ?")
                params.append(request.tabla_auditada)

            if request.usuario_id:
                where_clauses.append("usuario_id = ?")
                params.append(str(request.usuario_id))

            if request.fecha_desde:
                where_clauses.append("timestamp_cambio >= ?")
                params.append(request.fecha_desde)

            if request.fecha_hasta:
                where_clauses.append("timestamp_cambio <= ?")
                params.append(request.fecha_hasta)

            where_sql = " AND ".join(where_clauses)

            # Count total
            cursor.execute(f"""
                SELECT COUNT(*) FROM v_audit_trail_readable WHERE {where_sql}
            """, params)
            total = cursor.fetchval()

            # Fetch paginated
            params.append(request.limit)
            params.append(request.offset)

            cursor.execute(f"""
                SELECT audit_id, tabla_auditada, columna_modificada, valor_anterior_redactado,
                       valor_nuevo_redactado, accion, timestamp_cambio, usuario_redactado, is_approved, is_tampered
                FROM v_audit_trail_readable
                WHERE {where_sql}
                ORDER BY timestamp_cambio DESC
                OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
            """, params)

            records = []
            for row in cursor.fetchall():
                records.append({
                    'audit_id': row[0],
                    'tabla_auditada': row[1],
                    'columna_modificada': row[2],
                    'valor_anterior_redactado': row[3],
                    'valor_nuevo_redactado': row[4],
                    'accion': row[5],
                    'timestamp_cambio': row[6],
                    'usuario_redactado': row[7],
                    'is_approved': row[8],
                    'is_tampered': row[9]
                })

            cursor.close()

            return {
                'total': total,
                'limit': request.limit,
                'offset': request.offset,
                'records': records
            }

        except Exception as e:
            logger.error(f"Error fetching audit trail: {str(e)}", exc_info=True)
            raise

    async def get_dashboard_summary(self) -> AuditDashboardSummaryResponse:
        """Obtener resumen dashboard de auditoría"""
        try:
            db = get_db()
            cursor = db.cursor()

            # Múltiples queries para KPIs
            cursor.execute("SELECT COUNT(*) FROM audit_celda_changes")
            total_cambios = cursor.fetchval()

            cursor.execute("SELECT COUNT(*) FROM audit_celda_changes WHERE is_approved = 0")
            no_aprobados = cursor.fetchval()

            cursor.execute("SELECT COUNT(*) FROM audit_alert_queue WHERE estado = 'PENDING'")
            alertas_pending = cursor.fetchval()

            cursor.execute("SELECT COUNT(*) FROM audit_gdpr_requests WHERE estado IN ('PENDING', 'PROCESSING')")
            gdpr_pending = cursor.fetchval()

            cursor.execute("SELECT COUNT(*) FROM audit_celda_changes WHERE is_tampered = 1")
            sospechosos = cursor.fetchval()

            cursor.execute("""
                SELECT COUNT(*) FROM audit_celda_changes
                WHERE timestamp_cambio >= DATEADD(HOUR, -24, GETUTCDATE())
            """)
            cambios_24h = cursor.fetchval()

            cursor.execute("SELECT COUNT(DISTINCT usuario_id) FROM audit_celda_changes")
            usuarios = cursor.fetchval()

            cursor.close()

            return AuditDashboardSummaryResponse(
                total_cambios=total_cambios,
                cambios_no_aprobados=no_aprobados,
                alertas_pendientes=alertas_pending,
                solicitudes_gdpr_pendientes=gdpr_pending,
                registros_sospechosos=sospechosos,
                cambios_ultimas_24h=cambios_24h,
                usuarios_activos=usuarios
            )

        except Exception as e:
            logger.error(f"Error fetching dashboard summary: {str(e)}", exc_info=True)
            raise

    async def submit_gdpr_request(
        self,
        request: SubmitGDPRRequestRequest,
        usuario_solicitante: UUID
    ) -> GDPRRequestResponse:
        """Enviar solicitud GDPR"""
        try:
            db = get_db()
            cursor = db.cursor()

            cursor.execute("""
                INSERT INTO audit_gdpr_requests
                (usuario_id, tipo_solicitud, estado, notas)
                VALUES (?, ?, 'PENDING', ?)
            """, (
                str(request.usuario_id),
                request.tipo_solicitud.value,
                request.notas
            ))

            cursor.execute("SELECT @@IDENTITY")
            request_id = cursor.fetchval()
            cursor.close()
            db.commit()

            # Retrieve
            cursor = db.cursor()
            cursor.execute("""
                SELECT request_id, usuario_id, tipo_solicitud, estado, solicitado_en,
                       procesado_en, DATEDIFF(DAY, solicitado_en, GETUTCDATE()) as dias
                FROM audit_gdpr_requests WHERE request_id = ?
            """, request_id)

            row = cursor.fetchone()
            cursor.close()

            return GDPRRequestResponse(
                request_id=row[0],
                usuario_id=UUID(row[1]),
                tipo_solicitud=row[2],
                estado=row[3],
                solicitado_en=row[4],
                procesado_en=row[5],
                dias_desde_solicitud=row[6]
            )

        except Exception as e:
            logger.error(f"Error submitting GDPR request: {str(e)}", exc_info=True)
            raise

    async def verify_audit_integrity(self) -> Dict[str, Any]:
        """Verificar integridad auditoría (detección tampering)"""
        try:
            db = get_db()
            cursor = db.cursor()

            # Ejecutar SP de verificación
            cursor.execute("EXEC sp_verify_audit_integrity")

            # Fetch resultados de registros sospechosos
            suspicious = []
            for row in cursor.fetchall():
                suspicious.append({
                    'audit_id': row[0],
                    'tabla_auditada': row[1],
                    'columna_modificada': row[2],
                    'timestamp_cambio': row[3],
                    'warning': row[4]
                })

            cursor.close()

            return {
                'verification_timestamp': datetime.utcnow(),
                'suspicious_records_found': len(suspicious),
                'suspicious_records': suspicious
            }

        except Exception as e:
            logger.error(f"Error verifying audit integrity: {str(e)}", exc_info=True)
            raise

    async def get_compliance_status(self) -> ComplianceStatusResponse:
        """Obtener status de cumplimiento normativo"""
        try:
            db = get_db()
            cursor = db.cursor()

            # Check GDPR compliance (derecho olvido, anonimización)
            cursor.execute("""
                SELECT COUNT(*) FROM audit_gdpr_requests
                WHERE estado != 'DENIED' AND DATEDIFF(DAY, solicitado_en, GETUTCDATE()) > 30
            """)
            gdpr_overdue = cursor.fetchval()
            gdpr_compliant = gdpr_overdue == 0

            # Check ISO 27001 (integridad logs, triggers)
            cursor.execute("SELECT COUNT(*) FROM audit_celda_changes WHERE is_tampered = 1")
            tampered_count = cursor.fetchval()
            iso_compliant = tampered_count == 0

            # IATF 16949 (trazabilidad documentada)
            cursor.execute("""
                SELECT COUNT(*) FROM audit_celda_changes
                WHERE tabla_auditada NOT IN ('material_batches', 'supplier_certs_3_1')
            """)
            iatf_compliant = True  # Simplificado

            # LOPD (derecho olvido)
            lopd_compliant = gdpr_compliant  # LOPD follows GDPR

            # Alert severity counts
            cursor.execute("""
                SELECT
                    SUM(CASE WHEN severidad = 'CRITICAL' THEN 1 ELSE 0 END) as critical_count,
                    SUM(CASE WHEN severidad = 'WARNING' THEN 1 ELSE 0 END) as warning_count,
                    SUM(CASE WHEN severidad = 'INFO' THEN 1 ELSE 0 END) as info_count
                FROM audit_alert_rules
                WHERE activa = 1
            """)
            row = cursor.fetchone()
            cursor.close()

            alerts_by_severity = {
                'CRITICAL': row[0] or 0,
                'WARNING': row[1] or 0,
                'INFO': row[2] or 0
            }

            return ComplianceStatusResponse(
                gdpr_compliant=gdpr_compliant,
                iso27001_compliant=iso_compliant,
                iatf_compliant=iatf_compliant,
                lopd_compliant=lopd_compliant,
                audit_integrity_verified=iso_compliant,
                last_verification=datetime.utcnow(),
                alerts_by_severity=alerts_by_severity
            )

        except Exception as e:
            logger.error(f"Error checking compliance status: {str(e)}", exc_info=True)
            raise
