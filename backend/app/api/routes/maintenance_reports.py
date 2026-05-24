"""
Maintenance Reports API Routes
Endpoints para servir reportes de mantenimiento desde la BD
"""

from fastapi import APIRouter, HTTPException, Depends
from datetime import datetime
from typing import Optional
import logging

from app.database import get_db
from app.api.dependencies import get_current_user
from app.middleware.rate_limit import limiter
from app.middleware.auth import verify_token  # stub creado para desbloquear imports

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/maintenance", tags=["maintenance"])


# Stub minimo de RateLimiter (clase preexistente no encontrada en codebase).
# Se mantiene compatibilidad con los decoradores @rate_limiter.limit() que usan
# las funciones de este modulo, sin imponer rate limiting real (ya hay limiter
# global en middleware). TODO: revisar si debe usar app.middleware.rate_limit.limiter.
class _RateLimiterStub:
    def __init__(self, calls: int = 100, period: int = 60):
        self.calls = calls
        self.period = period

    def limit(self):
        def decorator(func):
            return func
        return decorator


rate_limiter = _RateLimiterStub(calls=100, period=60)

# ────────────────────────────────────────────────────────────────────────────
# Tipos de respuesta
# ────────────────────────────────────────────────────────────────────────────

from pydantic import BaseModel

class MaintenanceStatus(BaseModel):
    lastUpdate: str
    weekStart: str
    weekEnd: str
    overallStatus: str
    totalTasks: int
    successTasks: int
    failedTasks: int
    warningTasks: int
    indexStatus: str
    statsStatus: str
    dbccStatus: str
    logStatus: str
    tempdbStatus: str
    tempdUse: Optional[float]
    logUse: Optional[float]
    criticalIncident: bool
    hasErrors: bool
    hasWarnings: bool
    totalDuration: float
    avgDuration: float
    observations: Optional[str]
    recommendations: Optional[str]

class WeeklyReport(BaseModel):
    date: str
    weekStart: str
    weekEnd: str
    status: str
    totalTasks: int
    successTasks: int
    failedTasks: int
    warningTasks: int
    successPct: str
    duration: float
    hasCritical: bool
    observations: Optional[str]

class ActiveIncident(BaseModel):
    id: int
    date: str
    type: str
    severity: str
    taskName: str
    error: str
    status: str
    actionTaken: Optional[str]
    daysOpen: int

# ────────────────────────────────────────────────────────────────────────────
# Endpoints
# ────────────────────────────────────────────────────────────────────────────

@router.get("/reports/status", response_model=MaintenanceStatus, dependencies=[Depends(verify_token)])
@rate_limiter.limit()
async def get_maintenance_status(token: str = Depends(verify_token)):
    """
    Obtiene el estado actual de mantenimiento desde v_maintenance_status
    """
    try:
        conn = get_db_connection()
        cursor = conn.cursor()

        # Ejecutar query desde la vista
        query = """
        SELECT TOP 1
            [Última Actualización],
            [Inicio Semana],
            [Fin Semana],
            [Estado General],
            [Total Tareas],
            [Exitosas],
            [Fallidas],
            [Advertencias],
            [Mantenimiento Índices],
            [Actualización Estadísticas],
            [Integridad BD],
            [Limpieza Logs],
            [TempDB],
            [TempDB % Usado],
            [Log % Usado],
            [Incidencia Crítica],
            [Tiene Errores],
            [Tiene Advertencias],
            [Duración Total (seg)],
            [Duración Promedio (seg)],
            [Observaciones],
            [Recomendaciones]
        FROM maintenance.v_maintenance_status
        """

        cursor.execute(query)
        row = cursor.fetchone()
        cursor.close()
        conn.close()

        if not row:
            # Retornar estado vacío por defecto
            return MaintenanceStatus(
                lastUpdate=datetime.now().isoformat(),
                weekStart="",
                weekEnd="",
                overallStatus="PENDING",
                totalTasks=0,
                successTasks=0,
                failedTasks=0,
                warningTasks=0,
                indexStatus="PENDING",
                statsStatus="PENDING",
                dbccStatus="PENDING",
                logStatus="PENDING",
                tempdbStatus="PENDING",
                tempdUse=None,
                logUse=None,
                criticalIncident=False,
                hasErrors=False,
                hasWarnings=False,
                totalDuration=0.0,
                avgDuration=0.0,
                observations=None,
                recommendations=None,
            )

        return MaintenanceStatus(
            lastUpdate=row[0].isoformat() if row[0] else datetime.now().isoformat(),
            weekStart=row[1].isoformat() if row[1] else "",
            weekEnd=row[2].isoformat() if row[2] else "",
            overallStatus=row[3] or "PENDING",
            totalTasks=row[4] or 0,
            successTasks=row[5] or 0,
            failedTasks=row[6] or 0,
            warningTasks=row[7] or 0,
            indexStatus=row[8] or "PENDING",
            statsStatus=row[9] or "PENDING",
            dbccStatus=row[10] or "PENDING",
            logStatus=row[11] or "PENDING",
            tempdbStatus=row[12] or "PENDING",
            tempdUse=float(row[13]) if row[13] else None,
            logUse=float(row[14]) if row[14] else None,
            criticalIncident=bool(row[15]) if row[15] is not None else False,
            hasErrors=bool(row[16]) if row[16] is not None else False,
            hasWarnings=bool(row[17]) if row[17] is not None else False,
            totalDuration=float(row[18]) if row[18] else 0.0,
            avgDuration=float(row[19]) if row[19] else 0.0,
            observations=row[20],
            recommendations=row[21],
        )

    except Exception as e:
        logger.error(f"Error fetching maintenance status: {e}")
        raise HTTPException(status_code=500, detail="Error fetching maintenance status")

@router.get("/reports/weekly", response_model=list[WeeklyReport], dependencies=[Depends(verify_token)])
@rate_limiter.limit()
async def get_weekly_reports(token: str = Depends(verify_token)):
    """
    Obtiene el histórico semanal desde v_maintenance_weekly_reports
    Últimos 7 días
    """
    try:
        conn = get_db_connection()
        cursor = conn.cursor()

        query = """
        SELECT
            [Fecha Informe],
            [Semana Inicio],
            [Semana Fin],
            [Estado],
            [Total Tareas],
            [✅ Exitosas],
            [❌ Fallidas],
            [⚠️ Advertencias],
            [% Éxito],
            [Duración (seg)],
            [Crítica],
            [Observaciones]
        FROM maintenance.v_maintenance_weekly_reports
        ORDER BY [Fecha Informe] DESC
        """

        cursor.execute(query)
        rows = cursor.fetchall()
        cursor.close()
        conn.close()

        reports = []
        for row in rows:
            reports.append(WeeklyReport(
                date=row[0].isoformat() if row[0] else datetime.now().isoformat(),
                weekStart=row[1].isoformat() if row[1] else "",
                weekEnd=row[2].isoformat() if row[2] else "",
                status=row[3] or "PENDING",
                totalTasks=row[4] or 0,
                successTasks=row[5] or 0,
                failedTasks=row[6] or 0,
                warningTasks=row[7] or 0,
                successPct=str(row[8]) if row[8] else "0%",
                duration=float(row[9]) if row[9] else 0.0,
                hasCritical=bool(row[10]) if row[10] is not None else False,
                observations=row[11],
            ))

        return reports

    except Exception as e:
        logger.error(f"Error fetching weekly reports: {e}")
        raise HTTPException(status_code=500, detail="Error fetching weekly reports")

@router.get("/reports/incidents", response_model=list[ActiveIncident], dependencies=[Depends(verify_token)])
@rate_limiter.limit()
async def get_active_incidents(token: str = Depends(verify_token)):
    """
    Obtiene incidencias críticas abiertas desde v_maintenance_incidents_active
    """
    try:
        conn = get_db_connection()
        cursor = conn.cursor()

        query = """
        SELECT
            [ID],
            [Fecha],
            [Tipo Incidencia],
            [Severidad],
            [Tarea],
            [Error],
            [Estado],
            [Acción Tomada],
            [Días Abierta]
        FROM maintenance.v_maintenance_incidents_active
        ORDER BY [Fecha] DESC
        """

        cursor.execute(query)
        rows = cursor.fetchall()
        cursor.close()
        conn.close()

        incidents = []
        for row in rows:
            incidents.append(ActiveIncident(
                id=row[0],
                date=row[1].isoformat() if row[1] else datetime.now().isoformat(),
                type=row[2] or "",
                severity=row[3] or "LOW",
                taskName=row[4] or "",
                error=row[5] or "",
                status=row[6] or "OPEN",
                actionTaken=row[7],
                daysOpen=row[8] or 0,
            ))

        return incidents

    except Exception as e:
        logger.error(f"Error fetching incidents: {e}")
        raise HTTPException(status_code=500, detail="Error fetching incidents")

# ────────────────────────────────────────────────────────────────────────────
# Health check para confirmar que los endpoints responden
# ────────────────────────────────────────────────────────────────────────────

@router.get("/reports/health", dependencies=[Depends(verify_token)])
@rate_limiter.limit()
async def health_check(token: str = Depends(verify_token)):
    """
    Verifica que la infraestructura de reportes está disponible
    """
    try:
        conn = get_db_connection()
        cursor = conn.cursor()

        # Verificar que las vistas existen
        cursor.execute("""
            SELECT COUNT(*)
            FROM INFORMATION_SCHEMA.VIEWS
            WHERE TABLE_SCHEMA = 'maintenance'
            AND TABLE_NAME IN ('v_maintenance_status', 'v_maintenance_weekly_reports', 'v_maintenance_incidents_active')
        """)

        _row = cursor.fetchone()
        views_count = int(_row[0]) if _row and _row[0] is not None else 0
        cursor.close()
        conn.close()

        return {
            "status": "ok" if views_count == 3 else "warning",
            "message": f"Reportes disponibles ({views_count}/3)",
            "timestamp": datetime.now().isoformat(),
        }

    except Exception as e:
        logger.error(f"Health check failed: {e}")
        return {
            "status": "error",
            "message": str(e),
            "timestamp": datetime.now().isoformat(),
        }
