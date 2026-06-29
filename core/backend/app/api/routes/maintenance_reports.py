"""
Maintenance Reports API Routes
Endpoints para servir reportes de mantenimiento desde la BD
"""

from fastapi import APIRouter, HTTPException, Depends
from datetime import datetime
from typing import Optional
import logging

from app.database import Database, get_db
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
async def get_maintenance_status(db: Database = Depends(get_db), token: str = Depends(verify_token)):
    """
    Obtiene el estado actual de mantenimiento desde v_maintenance_status
    """
    try:
        rows = db.execute_query("""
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
        """)

        if not rows:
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

        row = rows[0]
        return MaintenanceStatus(
            lastUpdate=row['Última Actualización'].isoformat() if row['Última Actualización'] else datetime.now().isoformat(),
            weekStart=row['Inicio Semana'].isoformat() if row['Inicio Semana'] else "",
            weekEnd=row['Fin Semana'].isoformat() if row['Fin Semana'] else "",
            overallStatus=row['Estado General'] or "PENDING",
            totalTasks=row['Total Tareas'] or 0,
            successTasks=row['Exitosas'] or 0,
            failedTasks=row['Fallidas'] or 0,
            warningTasks=row['Advertencias'] or 0,
            indexStatus=row['Mantenimiento Índices'] or "PENDING",
            statsStatus=row['Actualización Estadísticas'] or "PENDING",
            dbccStatus=row['Integridad BD'] or "PENDING",
            logStatus=row['Limpieza Logs'] or "PENDING",
            tempdbStatus=row['TempDB'] or "PENDING",
            tempdUse=float(row['TempDB % Usado']) if row['TempDB % Usado'] else None,
            logUse=float(row['Log % Usado']) if row['Log % Usado'] else None,
            criticalIncident=bool(row['Incidencia Crítica']) if row['Incidencia Crítica'] is not None else False,
            hasErrors=bool(row['Tiene Errores']) if row['Tiene Errores'] is not None else False,
            hasWarnings=bool(row['Tiene Advertencias']) if row['Tiene Advertencias'] is not None else False,
            totalDuration=float(row['Duración Total (seg)']) if row['Duración Total (seg)'] else 0.0,
            avgDuration=float(row['Duración Promedio (seg)']) if row['Duración Promedio (seg)'] else 0.0,
            observations=row['Observaciones'],
            recommendations=row['Recomendaciones'],
        )

    except Exception as e:
        logger.error(f"Error fetching maintenance status: {e}")
        raise HTTPException(status_code=500, detail="Error fetching maintenance status")

@router.get("/reports/weekly", response_model=list[WeeklyReport], dependencies=[Depends(verify_token)])
@rate_limiter.limit()
async def get_weekly_reports(db: Database = Depends(get_db), token: str = Depends(verify_token)):
    """
    Obtiene el histórico semanal desde v_maintenance_weekly_reports
    Últimos 7 días
    """
    try:
        rows = db.execute_query("""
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
        """)

        reports = []
        for row in rows:
            reports.append(WeeklyReport(
                date=row['Fecha Informe'].isoformat() if row['Fecha Informe'] else datetime.now().isoformat(),
                weekStart=row['Semana Inicio'].isoformat() if row['Semana Inicio'] else "",
                weekEnd=row['Semana Fin'].isoformat() if row['Semana Fin'] else "",
                status=row['Estado'] or "PENDING",
                totalTasks=row['Total Tareas'] or 0,
                successTasks=row['✅ Exitosas'] or 0,
                failedTasks=row['❌ Fallidas'] or 0,
                warningTasks=row['⚠️ Advertencias'] or 0,
                successPct=str(row['% Éxito']) if row['% Éxito'] else "0%",
                duration=float(row['Duración (seg)']) if row['Duración (seg)'] else 0.0,
                hasCritical=bool(row['Crítica']) if row['Crítica'] is not None else False,
                observations=row['Observaciones'],
            ))

        return reports

    except Exception as e:
        logger.error(f"Error fetching weekly reports: {e}")
        raise HTTPException(status_code=500, detail="Error fetching weekly reports")

@router.get("/reports/incidents", response_model=list[ActiveIncident], dependencies=[Depends(verify_token)])
@rate_limiter.limit()
async def get_active_incidents(db: Database = Depends(get_db), token: str = Depends(verify_token)):
    """
    Obtiene incidencias críticas abiertas desde v_maintenance_incidents_active
    """
    try:
        rows = db.execute_query("""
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
        """)

        incidents = []
        for row in rows:
            incidents.append(ActiveIncident(
                id=row['ID'],
                date=row['Fecha'].isoformat() if row['Fecha'] else datetime.now().isoformat(),
                type=row['Tipo Incidencia'] or "",
                severity=row['Severidad'] or "LOW",
                taskName=row['Tarea'] or "",
                error=row['Error'] or "",
                status=row['Estado'] or "OPEN",
                actionTaken=row['Acción Tomada'],
                daysOpen=row['Días Abierta'] or 0,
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
async def health_check(db: Database = Depends(get_db), token: str = Depends(verify_token)):
    """
    Verifica que la infraestructura de reportes está disponible
    """
    try:
        rows = db.execute_query("""
            SELECT COUNT(*) AS views_count
            FROM INFORMATION_SCHEMA.VIEWS
            WHERE TABLE_SCHEMA = 'maintenance'
            AND TABLE_NAME IN ('v_maintenance_status', 'v_maintenance_weekly_reports', 'v_maintenance_incidents_active')
        """)

        views_count = int(rows[0]['views_count']) if rows and rows[0]['views_count'] is not None else 0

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
