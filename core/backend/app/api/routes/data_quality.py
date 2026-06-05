"""Rutas API para Data Quality Dashboard — PaverBD Migration 119

Expone metricas de calidad de datos de la base de datos:
- Tablas vacias, FKs huerfanas, duplicados, alertas de desgaste
- Puntuacion global 0-100

Endpoints:
  - GET /data-quality/report   -> Informe completo de calidad de datos
  - GET /data-quality/score    -> Puntuacion global (0-100)
  - GET /data-quality/summary  -> Resumen agrupado por check_type
"""
import logging
from fastapi import APIRouter, Depends, HTTPException
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/data-quality/report")
@catch_api_errors
async def data_quality_report(
    severity: str = None,
    check_type: str = None,
    user=Depends(require_security_level(3)),
    db: Database = Depends(get_db),
):
    """Full data quality report from v_data_quality_report view."""
    try:
        sql = "SELECT check_type, severity, entity, message, value, checked_at FROM dbo.v_data_quality_report"
        conditions = []
        params = []

        if severity:
            conditions.append("severity = ?")
            params.append(severity)
        if check_type:
            conditions.append("check_type = ?")
            params.append(check_type)

        if conditions:
            sql += " WHERE " + " AND ".join(conditions)

        sql += " ORDER BY CASE severity WHEN 'critical' THEN 1 WHEN 'warning' THEN 2 ELSE 3 END, check_type, entity"

        rows = db.execute_query(sql, params) if params else db.execute_query(sql)
        return {"items": rows, "total": len(rows)}
    except (KeyError, TypeError, AttributeError) as e:
        logger.debug("Data quality report: data structure error: %s", str(e))
        raise HTTPException(status_code=400, detail="Error en los datos del reporte")
    except Exception as e:
        logger.exception("Error en data quality report")
        raise HTTPException(status_code=500, detail="Error interno del servidor")


@router.get("/data-quality/score")
@catch_api_errors
async def data_quality_score(
    user=Depends(require_security_level(3)),
    db: Database = Depends(get_db),
):
    """Overall data quality score (0-100) and severity counts."""
    try:
        rows = db.execute_query("SELECT * FROM dbo.v_data_quality_score")
        if rows:
            row = rows[0]
            return {
                "score": row.get("score", 0),
                "critical_count": row.get("critical_count", 0),
                "warning_count": row.get("warning_count", 0),
                "info_count": row.get("info_count", 0),
                "total_checks": row.get("total_checks", 0),
                "computed_at": str(row.get("computed_at", "")),
            }
        return {"score": 100, "critical_count": 0, "warning_count": 0, "info_count": 0, "total_checks": 0, "computed_at": None}
    except (KeyError, TypeError, IndexError, AttributeError) as e:
        logger.debug("Data quality score: data structure error: %s", str(e))
        return {"score": 100, "critical_count": 0, "warning_count": 0, "info_count": 0, "total_checks": 0, "computed_at": None}
    except Exception as e:
        logger.exception("Error en data quality score")
        raise HTTPException(status_code=500, detail="Error interno del servidor")


@router.get("/data-quality/summary")
@catch_api_errors
async def data_quality_summary(
    user=Depends(require_security_level(3)),
    db: Database = Depends(get_db),
):
    """Summary grouped by check_type with counts per severity."""
    try:
        rows = db.execute_query("""
            SELECT
                check_type,
                COUNT(*) AS total,
                SUM(CASE WHEN severity = 'critical' THEN 1 ELSE 0 END) AS critical,
                SUM(CASE WHEN severity = 'warning' THEN 1 ELSE 0 END) AS warning,
                SUM(CASE WHEN severity = 'info' THEN 1 ELSE 0 END) AS info,
                SUM(value) AS total_value
            FROM dbo.v_data_quality_report
            WHERE check_type <> 'row_count'
            GROUP BY check_type
            ORDER BY
                SUM(CASE WHEN severity = 'critical' THEN 1 ELSE 0 END) DESC,
                SUM(CASE WHEN severity = 'warning' THEN 1 ELSE 0 END) DESC
        """)
        return {"items": rows}
    except (TypeError, KeyError, AttributeError) as e:
        logger.debug("Data quality summary: data structure error: %s", str(e))
        return {"items": []}
    except Exception as e:
        logger.exception("Error en data quality summary")
        raise HTTPException(status_code=500, detail="Error interno del servidor")
