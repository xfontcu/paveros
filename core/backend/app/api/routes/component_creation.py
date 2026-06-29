"""
Endpoint integrado para creación de componentes con autocodificación MDCT v6.4,
lotes de manufactura y gestión de flujos (afilado vs reemplazo directo).

Auditoría: RLS enforcement, security levels, SQL parametrizado.
"""
from fastapi import APIRouter, HTTPException, Depends, Query
from typing import Optional
from uuid import UUID, uuid4
from datetime import datetime
import logging

from app.database import Database, get_db
from app.schemas.component_creation import (
    ComponentCreationRequest,
    ComponentCreationResponse,
    ComponentUpdateRequest,
)
from app.api.dependencies import get_current_user, require_permission
from app.services.smart_coding import generate_smart_code_base, generate_instance_code
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1/engineering", tags=["component-creation"])


# ============================================================================
# POST /dies/{die_id}/components — Creación integrada con autocodificación
# ============================================================================

@router.post("/dies/{die_id}/components", response_model=ComponentCreationResponse, status_code=201)
@catch_api_errors
async def create_component_integrated(
    die_id: UUID,
    request: ComponentCreationRequest,
    current_user: dict = Depends(require_permission("gmao.write")),
    db: Database = Depends(get_db),
):
    """
    Crea un componente en un troquel con:
    - Autocodificación MDCT v6.4 (position_code asignado automáticamente)
    - Instancias iniciales con barcode auto-generado
    - Lote de manufactura desde orden de trabajo (opcional)
    - Flujo diferenciado: GRINDING_CAPABLE vs DIRECT_REPLACEMENT

    Flow:
    1. get_next_position para position_code libre
    2. INSERT die_components con MDCT metadata
    3. INSERT component_instances × N (with manufacturing_batch)
    4. Log auditoría + smart_codes

    RLS: company_id implícito en die (validar pertenencia)
    Security: gmao.write requerido
    """
    try:
        company_id = current_user.get("company_id")
        user_id = current_user.get("staff_id")
        staff_id = current_user.get("staff_id")

        # ─── PASO 1: Validar troquel pertenece a empresa ───────────────────
        die_rows = db.execute_query(
            "SELECT id, die_number, company_id FROM engineering.dies WHERE id = ? AND is_active = 1",
            [str(die_id)],
        )
        if not die_rows or die_rows[0]["company_id"] != company_id:
            raise HTTPException(status_code=404, detail="Troquel no encontrado o sin permisos")

        die = die_rows[0]
        logger.info(
            f"[COMPONENT_CREATE] user={staff_id} die={die['die_number']} "
            f"layer={request.mdct_layer} category={request.mdct_sub_category}"
        )

        # ─── PASO 2: Obtener siguiente position_code (autocodificación MDCT) ──
        rng_rows = db.execute_query(
            """SELECT range_min, range_max, manual_section, material_canon, hardness_canon
               FROM engineering.mdct_position_ranges
               WHERE is_active = 1 AND layer = ? AND sub_category = ?""",
            [request.mdct_layer, request.mdct_sub_category],
        )
        if not rng_rows:
            raise HTTPException(
                status_code=404,
                detail=f"Rango MDCT no encontrado: {request.mdct_layer}/{request.mdct_sub_category}"
            )

        rng = rng_rows[0]
        rmin, rmax = int(rng["range_min"]), int(rng["range_max"])

        # Encontrar siguiente posición libre
        all_pos_rows = db.execute_query(
            """SELECT position_code FROM engineering.die_components
               WHERE die_id = ? AND is_active = 1""",
            [str(die_id)],
        )
        used = sorted({
            int(r["position_code"]) for r in all_pos_rows
            if r["position_code"].isdigit() and rmin <= int(r["position_code"]) <= rmax
        })

        next_pos = None
        for n in range(rmin, rmax + 1):
            if n not in used:
                next_pos = n
                break

        if next_pos is None:
            raise HTTPException(
                status_code=409,
                detail=f"Rango MDCT saturado: {rmin}-{rmax} (todos ocupados)"
            )

        position_code = str(next_pos)
        revision_code = "00"  # Revisión inicial
        smart_code_base = generate_smart_code_base(position_code, revision_code, die["die_number"])

        logger.info(f"[COMPONENT_CREATE] Auto-assigned position={position_code} smart_base={smart_code_base}")

        # ─── PASO 3: Crear die_component (especificación técnica) ──────────────
        component_id = db.execute_scalar(
            """INSERT INTO engineering.die_components
               (die_id, position_code, revision_code, component_category, material_name,
                unit_cost_eur, min_stock_level, nominal_length_mm, minimum_safe_length_mm,
                max_regrind_cycles, supplier_ref, notes, flow_type, created_by, modified_by, company_id)
               OUTPUT CAST(SCOPE_IDENTITY() AS UNIQUEIDENTIFIER)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
            [
                str(die_id),
                position_code,
                revision_code,
                request.mdct_sub_category,  # component_category = sub_category MDCT
                request.material_name,
                request.unit_cost_eur,
                request.min_stock_level,
                request.nominal_length_mm,
                request.minimum_safe_length_mm,
                request.max_regrind_cycles,
                request.supplier_ref,
                request.notes,
                request.flow_type,
                staff_id,
                staff_id,
                str(company_id),
            ],
        )

        if not component_id:
            raise HTTPException(status_code=500, detail="Error creando componente")

        logger.info(f"[COMPONENT_CREATE] Created die_component {component_id}")

        # ─── PASO 4: Crear instancias iniciales ────────────────────────────────
        barcode_ids = []
        batch = request.manufacturing_batch or f"AUTO-{uuid4().hex[:8].upper()}"

        for i in range(request.initial_instance_count):
            smart_instance = generate_instance_code(smart_code_base, batch)
            barcode_id = f"BC-{uuid4().hex[:12].upper()}"

            instance_id = db.execute_scalar(
                """INSERT INTO engineering.component_instances
                   (component_def_id, barcode_id, manufacturing_batch, smart_code_instance,
                    status, location_id, created_by, company_id)
                   OUTPUT CAST(SCOPE_IDENTITY() AS UNIQUEIDENTIFIER)
                   VALUES (?, ?, ?, ?, 'in_stock', NULL, ?, ?)""",
                [
                    str(component_id),
                    barcode_id,
                    batch,
                    smart_instance,
                    staff_id,
                    str(company_id),
                ],
            )

            if not instance_id:
                raise HTTPException(status_code=500, detail=f"Error creando instancia {i+1}")

            barcode_ids.append(barcode_id)
            logger.debug(f"[COMPONENT_CREATE] Created instance {i+1}/{request.initial_instance_count}")

        # ─── PASO 5: Registrar vínculo con orden de manufactura (opcional) ─────
        if request.manufacturing_wo_id:
            try:
                db.execute_non_query(
                    """INSERT INTO engineering.component_manufacturing_links
                       (component_id, work_order_id, manufacturing_batch, created_by, company_id)
                       VALUES (?, ?, ?, ?, ?)""",
                    [str(component_id), str(request.manufacturing_wo_id), batch, staff_id, str(company_id)],
                )
                logger.info(f"[COMPONENT_CREATE] Linked to WO {request.manufacturing_wo_id}")
            except Exception as e:
                logger.warning(f"[COMPONENT_CREATE] Could not link WO: {e}")
                # No fallar si no existe la tabla de links; es opcional

        # ─── RESPUESTA ──────────────────────────────────────────────────────────
        return ComponentCreationResponse(
            die_component_id=str(component_id),
            position_code=position_code,
            revision_code=revision_code,
            smart_code=smart_code_base,
            instances_created=request.initial_instance_count,
            barcode_ids=barcode_ids,
            manufacturing_batch=batch,
            status="created",
            message=f"Componente {position_code} creado con {request.initial_instance_count} instancia(s)",
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"[COMPONENT_CREATE] Error: {str(e)}", exc_info=True)
        raise HTTPException(status_code=500, detail=f"Error creando componente: {str(e)}")


# ============================================================================
# PUT /dies/{die_id}/components/{component_id} — Actualización de propiedades
# ============================================================================

@router.put("/dies/{die_id}/components/{component_id}", response_model=dict)
@catch_api_errors
async def update_component_properties(
    die_id: UUID,
    component_id: UUID,
    request: ComponentUpdateRequest,
    current_user: dict = Depends(require_permission("gmao.write")),
    db: Database = Depends(get_db),
):
    """Actualiza propiedades de un componente existente (material, costo, etc)"""
    try:
        company_id = current_user.get("company_id")
        staff_id = current_user.get("staff_id")

        # Validar pertenencia
        comp_rows = db.execute_query(
            """SELECT id, position_code FROM engineering.die_components
               WHERE id = ? AND die_id = ? AND company_id = ? AND is_active = 1""",
            [str(component_id), str(die_id), str(company_id)],
        )
        if not comp_rows:
            raise HTTPException(status_code=404, detail="Componente no encontrado")

        comp = comp_rows[0]

        # Construir UPDATE dinámico
        updates = []
        params = []
        for field, value in request.model_dump(exclude_unset=True).items():
            if value is not None:
                updates.append(f"{field} = ?")
                params.append(value)

        if not updates:
            return {"message": "Sin cambios", "position_code": comp["position_code"]}

        updates.append("modified_at = SYSDATETIME()")
        updates.append("modified_by = ?")
        params.append(staff_id)
        params.append(str(component_id))

        sql = f"UPDATE engineering.die_components SET {', '.join(updates)} WHERE id = ?"
        db.execute_non_query(sql, params)

        logger.info(f"[COMPONENT_UPDATE] {comp['position_code']} updated by {staff_id}")

        return {
            "message": "Componente actualizado",
            "position_code": comp["position_code"],
            "fields_updated": len([f for f in request.model_dump(exclude_unset=True).values() if f is not None])
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"[COMPONENT_UPDATE] Error: {str(e)}")
        raise HTTPException(status_code=500, detail="Error actualizando componente")
