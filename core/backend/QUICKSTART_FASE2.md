# QUICKSTART: FASE 2 — Integración Schemas + Endpoints

**Anterior**: FASE 1 + 3 completadas (generador + test suite)  
**Ahora**: FASE 2 (OPUS) — Integración production

---

## 📋 LISTA DE TAREAS FASE 2

### Tarea 1: Validar Schemas Autogenerados (15min)
```bash
cd F:\PaverOS\GrupoPaver\core\backend

# Verificar sintaxis
python -m py_compile app/schemas/quality_autogen.py

# Verificar imports
python -c "from app.schemas.quality_autogen import FmeaHeaderCreate; print(FmeaHeaderCreate.__doc__)"

# Ver estructura
head -50 app/schemas/quality_autogen.py
```

### Tarea 2: Copiar Schemas a quality.py (30min)
```bash
# Opción A: Reemplazar completamente
cp app/schemas/quality_autogen.py app/schemas/quality.py

# Opción B: Integrar selectivamente (si hay código customizado)
# Editar quality.py e importar desde quality_autogen.py:
# from app.schemas.quality_autogen import (
#     FmeaHeaderCreate, FmeaHeaderUpdate, FmeaHeaderResponse,
#     ...
# )
```

### Tarea 3: Actualizar Imports en Routes (45min)

**Archivos a actualizar**:
- `app/api/routes/quality_advanced.py`
- `app/api/routes/quality_module.py`
- `app/api/routes/quality_reactive.py`
- Otros con `from app.schemas.quality import ...`

**Antes**:
```python
from app.schemas.quality import NcCreate, NcUpdate
```

**Después**:
```python
from app.schemas.quality import (
    FmeaHeaderCreate, FmeaHeaderUpdate, FmeaHeaderResponse,
    FmeaItemCreate, FmeaItemUpdate, FmeaItemResponse,
    ControlPlanHeaderCreate, ControlPlanHeaderUpdate, ControlPlanHeaderResponse,
    ControlPlanItemCreate, ControlPlanItemUpdate, ControlPlanItemResponse,
    SpcReadingCreate, SpcReadingUpdate, SpcReadingResponse,
    ProblemReport8dCreate, ProblemReport8dUpdate, ProblemReport8dResponse,
)
```

### Tarea 4: Implementar Endpoints CRUD (2h)

**Estructura básica por tabla**:

```python
# app/api/routes/quality_advanced.py

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from app.schemas.quality import *
from app.models.quality import FmeaHeader, FmeaItem  # ORM models
from app.core.security import get_current_user
from app.core.db import get_db
from app.core.rls import apply_company_filter

router = APIRouter(prefix="/api/v1/quality", tags=["quality"])

# ═══════════════════════════════════════════════════════════════════════════
# FMEA HEADERS
# ═══════════════════════════════════════════════════════════════════════════

@router.post("/fmea", response_model=FmeaHeaderResponse, status_code=201)
async def create_fmea_header(
    payload: FmeaHeaderCreate,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear cabecera FMEA."""
    try:
        # Validación Pydantic automática (payload)
        # RLS: inyectar company_id del usuario
        payload.company_id = current_user["company_id"]
        
        # Insert en DB
        db_header = FmeaHeader(
            fmea_code=payload.fmea_code,
            fmea_type=payload.fmea_type,
            title=payload.title,
            # ... otros campos
            company_id=payload.company_id,
            created_by=current_user["staff_id"],
            modified_by=current_user["staff_id"],
        )
        db.add(db_header)
        db.commit()
        db.refresh(db_header)
        
        return FmeaHeaderResponse.from_orm(db_header)
    except Exception as e:
        db.rollback()
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/fmea", response_model=dict)
async def list_fmea_headers(
    page: int = Query(1, ge=1),
    page_size: int = Query(10, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar cabeceras FMEA con paginación y RLS."""
    try:
        # RLS: filtrar por company_id del usuario
        query = db.query(FmeaHeader).filter(
            FmeaHeader.company_id == current_user["company_id"]
        )
        
        total = query.count()
        items = query.offset((page - 1) * page_size).limit(page_size).all()
        
        return {
            "items": [FmeaHeaderResponse.from_orm(item) for item in items],
            "total": total,
            "page": page,
            "page_size": page_size,
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/fmea/{fmea_id}", response_model=FmeaHeaderResponse)
async def get_fmea_header(
    fmea_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener detalle cabecera FMEA."""
    try:
        # RLS: validar company_id
        header = db.query(FmeaHeader).filter(
            FmeaHeader.fmea_id == fmea_id,
            FmeaHeader.company_id == current_user["company_id"],
        ).first()
        
        if not header:
            raise HTTPException(status_code=404, detail="FMEA no encontrado")
        
        return FmeaHeaderResponse.from_orm(header)
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.put("/fmea/{fmea_id}", response_model=FmeaHeaderResponse)
async def update_fmea_header(
    fmea_id: int,
    payload: FmeaHeaderUpdate,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actualizar cabecera FMEA."""
    try:
        header = db.query(FmeaHeader).filter(
            FmeaHeader.fmea_id == fmea_id,
            FmeaHeader.company_id == current_user["company_id"],
        ).first()
        
        if not header:
            raise HTTPException(status_code=404, detail="FMEA no encontrado")
        
        # Update only provided fields
        for field, value in payload.dict(exclude_unset=True).items():
            setattr(header, field, value)
        
        header.modified_by = current_user["staff_id"]
        header.updated_at = datetime.now(timezone.utc)
        
        db.commit()
        db.refresh(header)
        
        return FmeaHeaderResponse.from_orm(header)
    except Exception as e:
        db.rollback()
        raise HTTPException(status_code=500, detail=str(e))


@router.delete("/fmea/{fmea_id}", status_code=204)
async def delete_fmea_header(
    fmea_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Eliminar cabecera FMEA."""
    try:
        header = db.query(FmeaHeader).filter(
            FmeaHeader.fmea_id == fmea_id,
            FmeaHeader.company_id == current_user["company_id"],
        ).first()
        
        if not header:
            raise HTTPException(status_code=404, detail="FMEA no encontrado")
        
        db.delete(header)
        db.commit()
    except Exception as e:
        db.rollback()
        raise HTTPException(status_code=500, detail=str(e))


# ═══════════════════════════════════════════════════════════════════════════
# Repetir para: FmeaItem, ControlPlanHeader, ControlPlanItem, SpcReading, ProblemReport8d
# ═══════════════════════════════════════════════════════════════════════════
```

### Tarea 5: Verificar ORM Models (30min)

**Requerido**: SQLAlchemy ORM models para cada tabla

```python
# app/models/quality.py

from sqlalchemy import Column, Integer, String, DateTime, UUID, ForeignKey, CheckConstraint, Boolean
from sqlalchemy.orm import relationship
from app.database import Base
from datetime import datetime
import uuid

class FmeaHeader(Base):
    __tablename__ = "fmea_headers"
    __table_args__ = (
        CheckConstraint("fmea_type IN ('DESIGN', 'PROCESS', 'SYSTEM')"),
        CheckConstraint("status IN ('DRAFT', 'IN_PROGRESS', 'APPROVED', 'ARCHIVED')"),
        {"schema": "quality"},
    )
    
    fmea_id = Column(Integer, primary_key=True, autoincrement=True)
    fmea_code = Column(String(50), unique=True, nullable=False)
    fmea_type = Column(String(50), nullable=False)
    title = Column(String(255), nullable=False)
    process_name = Column(String(255), nullable=True)
    product_id = Column(UUID(as_uuid=True), nullable=True)
    die_id = Column(UUID(as_uuid=True), nullable=True)
    team_leader_id = Column(UUID(as_uuid=True), nullable=True)
    revision = Column(Integer, default=1, nullable=False)
    status = Column(String(50), default="DRAFT", nullable=False)
    notes = Column(String(2000), nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)
    created_by = Column(String(255), nullable=False)
    modified_by = Column(String(255), nullable=False)
    company_id = Column(Integer, nullable=False, default=10)
    is_demo_data = Column(Boolean, default=0, nullable=False)
    
    # Relationships
    items = relationship("FmeaItem", back_populates="header", cascade="all, delete-orphan")
```

### Tarea 6: Tests Unitarios (30min)

```bash
# Ejecutar suite completa
pytest tests/test_quality_endpoints.py -v

# Ejecutar solo un test
pytest tests/test_quality_endpoints.py::test_post_create_success -v

# Con coverage
pytest tests/test_quality_endpoints.py --cov=app.api.routes --cov-report=html
```

### Tarea 7: Verificación SSMS Before/After (15min)

```sql
-- SSMS: Validar constraints post-tests
SELECT COUNT(*) AS total_fmea FROM quality.fmea_headers;
SELECT COUNT(*) AS total_items FROM quality.fmea_items;
SELECT COUNT(*) AS orphan_items 
FROM quality.fmea_items 
WHERE fmea_id NOT IN (SELECT fmea_id FROM quality.fmea_headers);

-- Validar RPN calculado
SELECT TOP 10 item_id, severity, occurrence, detection, 
       (severity * occurrence * detection) AS rpn 
FROM quality.fmea_items;
```

---

## ⚙️ CHECKLIST FASE 2

- [ ] Validar sintaxis `quality_autogen.py`
- [ ] Copiar schemas a `quality.py`
- [ ] Actualizar imports en routes/
- [ ] Implementar endpoints CRUD (6 tablas)
- [ ] Implementar RLS company filter
- [ ] Crear/revisar ORM models
- [ ] Ejecutar tests
- [ ] Verificar SSMS no regresiones
- [ ] Merge a main (sin --force)

---

## 📊 TIMELINE ESTIMADO

| Tarea | Tiempo | Blocker |
|-------|--------|---------|
| Validar schemas | 15min | No |
| Copiar a quality.py | 30min | No |
| Actualizar imports | 45min | No |
| Implementar endpoints | 2h | No |
| ORM models | 30min | No |
| Tests | 30min | No |
| SSMS verification | 15min | No |
| **Total** | **~5h** | **None** |

---

## 🚀 NEXT: FASE 2 (OPUS)

1. **Código**: Copiar + integrar schemas autogenerados
2. **Endpoints**: Implementar CRUD completos (6 tablas)
3. **Verificación**: SSMS before/after (no regresiones)
4. **Merge**: A rama main con commit formal

**Responsable**: OPUS  
**Blocker**: Ninguno  
**Status**: Listo para comenzar

---

## 📚 REFERENCIAS

- Schemas autogenerados: `app/schemas/quality_autogen.py`
- Test suite: `tests/test_quality_endpoints.py`
- Generador: `tools/pydantic_generator.py`
- Informe completo: `F:\PaverOS\Informes\2026-06-09-pydantic-generator-fase1-fase3-complete.md`

---

**Generado**: 2026-06-09 10:50 UTC  
**Próximo responsable**: OPUS  
**Status**: 🟢 LISTO
