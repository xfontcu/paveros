"""
RRHH Job Roles Management Endpoints (2 endpoints)
Endpoints para:
- List job roles with salary ranges
- Create new job role
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from typing import Optional, List
from uuid import uuid4

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/rrhh/puestos", tags=["RRHH - Job Roles"])


# ══════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ══════════════════════════════════════════════════════════════════════════

class PuestoCreate(BaseModel):
    """Create job role"""
    nombre: str = Field(..., min_length=1, max_length=100)
    descripcion: Optional[str] = None
    departamento_id: str
    nivel: str = Field(..., regex="^(junior|senior|manager|director)$")
    salario_minimo: float = Field(..., gt=0)
    salario_maximo: float = Field(..., gt=0)
    salario_promedio: float = Field(..., gt=0)
    requisitos: Optional[str] = None
    competencias: Optional[str] = None  # JSON array


class PuestoResponse(BaseModel):
    """Job role response"""
    id: str
    nombre: str
    descripcion: Optional[str]
    departamento_id: str
    nivel: str
    salario_minimo: float
    salario_maximo: float
    salario_promedio: float
    requisitos: Optional[str]
    competencias: Optional[str]
    activo: bool
    created_at: str
    updated_at: Optional[str]


# ══════════════════════════════════════════════════════════════════════════
# 26. GET /rrhh/puestos - List all job roles with salary ranges
# ══════════════════════════════════════════════════════════════════════════

@router.get("", response_model=dict)
@catch_api_errors
def list_puestos(
    departamento_id: Optional[str] = Query(None),
    nivel: Optional[str] = Query(None),
    activo: Optional[bool] = Query(None),
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    current_user: dict = Depends(require_security_level(2)),
    db: Database = Depends(get_db)
):
    """
    List job roles with salary ranges.
    Filters: departamento_id, nivel (junior/senior/manager/director), activo
    """
    try:
        company_id = current_user.get("company_id")

        where_parts = ["p.company_id = ?"]
        params = [company_id]

        if departamento_id:
            where_parts.append("p.departamento_id = ?")
            params.append(departamento_id)

        if nivel:
            where_parts.append("p.nivel = ?")
            params.append(nivel)

        if activo is not None:
            where_parts.append("p.activo = ?")
            params.append(1 if activo else 0)

        where_sql = " AND ".join(where_parts)

        # Count
        total = db.execute_scalar(
            f"SELECT COUNT(*) FROM rrhh.puestos p WHERE {where_sql}",
            params
        ) or 0

        # Get records
        query = f"""
        SELECT id, nombre, descripcion, departamento_id, nivel,
               salario_minimo, salario_maximo, salario_promedio,
               requisitos, competencias, activo, created_at, updated_at
        FROM rrhh.puestos
        WHERE {where_sql}
        ORDER BY nombre
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
        """

        query_params = params + [skip, limit]
        rows = db.execute_query(query, query_params)

        result = []
        for row in rows:
            result.append(PuestoResponse(
                id=row["id"],
                nombre=row["nombre"],
                descripcion=row["descripcion"],
                departamento_id=row["departamento_id"],
                nivel=row["nivel"],
                salario_minimo=row["salario_minimo"],
                salario_maximo=row["salario_maximo"],
                salario_promedio=row["salario_promedio"],
                requisitos=row["requisitos"],
                competencias=row["competencias"],
                activo=bool(row["activo"]),
                created_at=row["created_at"].isoformat() if row["created_at"] else "",
                updated_at=row["updated_at"].isoformat() if row["updated_at"] else None
            ))

        return {
            "puestos": result,
            "total": total,
            "skip": skip,
            "limit": limit
        }

    except Exception as e:
        logger.error(f"Error listing puestos: {e}")
        raise HTTPException(status_code=500, detail="Error retrieving job roles")


# ══════════════════════════════════════════════════════════════════════════
# 27. POST /rrhh/puestos - Create new job role
# ══════════════════════════════════════════════════════════════════════════

@router.post("", status_code=201, response_model=PuestoResponse)
@catch_api_errors
def create_puesto(
    data: PuestoCreate,
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db)
):
    """
    Create new job role.
    Requiere security_level 4+ (RRHH manager).
    """
    try:
        company_id = current_user.get("company_id")

        # Validate salary range
        if data.salario_minimo > data.salario_maximo:
            raise HTTPException(status_code=400, detail="Salario mínimo no puede ser mayor que máximo")

        if data.salario_promedio < data.salario_minimo or data.salario_promedio > data.salario_maximo:
            raise HTTPException(status_code=400, detail="Salario promedio debe estar entre mínimo y máximo")

        puesto_id = str(uuid4())

        query = """
        INSERT INTO rrhh.puestos (
            id, company_id, nombre, descripcion, departamento_id,
            nivel, salario_minimo, salario_maximo, salario_promedio,
            requisitos, competencias, activo, created_by, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, GETDATE())
        """

        db.execute_update(
            query,
            (
                puesto_id, company_id, data.nombre, data.descripcion,
                data.departamento_id, data.nivel,
                data.salario_minimo, data.salario_maximo, data.salario_promedio,
                data.requisitos, data.competencias, 1,
                current_user.get("staff_id")
            )
        )

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "CREATE", "puesto", puesto_id,
             f"Created job role: {data.nombre}")
        )

        return PuestoResponse(
            id=puesto_id,
            nombre=data.nombre,
            descripcion=data.descripcion,
            departamento_id=data.departamento_id,
            nivel=data.nivel,
            salario_minimo=data.salario_minimo,
            salario_maximo=data.salario_maximo,
            salario_promedio=data.salario_promedio,
            requisitos=data.requisitos,
            competencias=data.competencias,
            activo=True,
            created_at=str(datetime.now()),
            updated_at=None
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.exception("rrhh_puestos: error creating puesto")
        raise HTTPException(status_code=500, detail="Internal error")


from datetime import datetime
from app.api.error_handler_fixed import catch_api_errors
