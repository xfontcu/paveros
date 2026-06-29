"""V684 IATF Recambios R14 — Run-at-Rate Cards.

2 endpoints:
  - POST   /api/v1/run-at-rate-cards                       → crear DRAFT → RUNNING
  - POST   /api/v1/run-at-rate-cards/{rar_id}/approve      → cerrar PASSED|FAILED

Tabla: quality.run_at_rate_cards (V684).
RLS 4-dim heredada V670.
Concilio firma: 4 expertos (Rol 1 BD + 19 QA + 29 Supply Chain + 35 Calidad).

Workflow:
  DRAFT  → RUNNING  → PASSED | FAILED | ABORTED
   (POST)  (auto)     (POST /approve)

Cálculos server-side (POST /approve):
  - total = good_parts + scrap_parts
  - yield_pct = good_parts / total * 100
  - ftr_pct = (good_parts - rework_parts) / total * 100
  - status = PASSED si yield_pct >= target_yield_pct AND cpk >= target_cpk
             AND ftr_pct >= target_ftr_pct
             si no → FAILED + rejected_reason
"""
import logging
from decimal import Decimal, ROUND_HALF_UP
from typing import List, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Request

from app.api._triple_check_gate import enforce_triple_check
from app.api.dependencies import (
    SecurityLevel,
    require_security_level,
)
from app.api.error_handler import handle_api_error
from app.database import Database, get_db
from app.middleware.rate_limit import limiter
from app.schemas.run_at_rate_cards import (
    RunAtRateCardApprove,
    RunAtRateCardCreate,
    RunAtRateCardResponse,
)

logger = logging.getLogger(__name__)
router = APIRouter()


_BASE_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS rar_id,
           rar_code,
           CAST(spare_part_id AS VARCHAR(36)) AS spare_part_id,
           CAST(die_id AS VARCHAR(36)) AS die_id,
           CAST(machine_id AS VARCHAR(36)) AS machine_id,
           status, cavities,
           CAST(cycle_time_seconds AS FLOAT) AS cycle_time_seconds,
           parts_per_run,
           CAST(target_yield_pct AS FLOAT) AS target_yield_pct,
           CAST(target_cpk AS FLOAT) AS target_cpk,
           CAST(target_ftr_pct AS FLOAT) AS target_ftr_pct,
           CAST(yield_pct AS FLOAT) AS yield_pct,
           CAST(cpk AS FLOAT) AS cpk,
           CAST(ftr_pct AS FLOAT) AS ftr_pct,
           good_parts, scrap_parts, rework_parts,
           CONVERT(VARCHAR(33), run_started_at, 126) AS run_started_at,
           CONVERT(VARCHAR(33), run_ended_at, 126) AS run_ended_at,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           rejected_reason,
           CAST(ppap_submission_id AS VARCHAR(36)) AS ppap_submission_id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM quality.run_at_rate_cards
"""


def _fetch_or_404(db: Database, rar_id: UUID) -> dict:
    rows = db.execute_query(_BASE_SELECT + " WHERE id = ?", [str(rar_id)])
    if not rows:
        raise HTTPException(status_code=404, detail="RaR card no encontrado")
    return rows[0]


def _two_dec(v: Decimal) -> Decimal:
    return v.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/run-at-rate-cards
# ══════════════════════════════════════════════════════════════════════════

@router.post("", status_code=201, response_model=RunAtRateCardResponse)
@limiter.limit("30/minute")
@handle_api_error
async def create_rar_card(
    request: Request,
    payload: RunAtRateCardCreate,
    db: Database = Depends(get_db),
    override_reason: Optional[str] = Query(None, max_length=500,
        description="Motivo de la desviacion L5 si el triple-check C7 falla (IATF 8.7)"),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Crea Run-at-Rate Card. Estado inicial RUNNING (run_started_at = NOW)."""
    company_id = current_user.get("company_id")
    staff_id = current_user.get("staff_id")

    # Verificar unicidad rar_code dentro de la company (RLS aplica)
    existing = db.execute_query(
        "SELECT TOP 1 id FROM quality.run_at_rate_cards WHERE rar_code = ?",
        [payload.rar_code],
    )
    if existing:
        raise HTTPException(
            status_code=409,
            detail={
                "code": "V684_RAR_CODE_DUPLICATE",
                "message": f"rar_code '{payload.rar_code}' ya existe",
            },
        )

    # ── C7 GATE fail-closed (IATF 8.6.4) — la RaR arranca en RUNNING (mecanizado a
    # cadencia). Triple-check del troquel antes de arrancar; override L5 documentado. ──
    if payload.die_id is not None:
        enforce_triple_check(
            db, current_user, entity_type="die", entity_id=payload.die_id,
            machine_id=str(payload.machine_id) if payload.machine_id else None,
            override_reason=override_reason,
        )

    insert_sql = """
        INSERT INTO quality.run_at_rate_cards
            (rar_code, spare_part_id, die_id, machine_id, status,
             cavities, cycle_time_seconds, parts_per_run,
             target_yield_pct, target_cpk, target_ftr_pct,
             ppap_submission_id, run_started_at, company_id, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS rar_id
        VALUES (?, ?, ?, ?, 'RUNNING',
                ?, ?, ?,
                ?, ?, ?,
                ?, SYSUTCDATETIME(), ?, ?)
    """
    rows = db.execute_query(
        insert_sql,
        [
            payload.rar_code,
            str(payload.spare_part_id),
            str(payload.die_id) if payload.die_id else None,
            str(payload.machine_id) if payload.machine_id else None,
            payload.cavities,
            float(payload.cycle_time_seconds),
            payload.parts_per_run,
            float(payload.target_yield_pct),
            float(payload.target_cpk),
            float(payload.target_ftr_pct),
            str(payload.ppap_submission_id) if payload.ppap_submission_id else None,
            company_id,
            staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar RaR")

    rar_id = rows[0]["rar_id"]
    full = _fetch_or_404(db, UUID(rar_id))
    return RunAtRateCardResponse(**full)


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/run-at-rate-cards/{rar_id}/approve
# ══════════════════════════════════════════════════════════════════════════

@router.post("/{rar_id}/approve", response_model=RunAtRateCardResponse)
@limiter.limit("20/minute")
@handle_api_error
async def approve_rar_card(
    request: Request,
    rar_id: UUID,
    payload: RunAtRateCardApprove,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Cierra RaR card. Calcula yield_pct, ftr_pct; decide PASSED|FAILED.

    PASSED: yield_pct >= target_yield_pct AND cpk >= target_cpk AND ftr_pct >= target_ftr_pct.
    FAILED: cualquier criterio incumplido → rejected_reason con detalle granular.
    """
    current = db.execute_query(
        "SELECT TOP 1 status, target_yield_pct, target_cpk, target_ftr_pct "
        "FROM quality.run_at_rate_cards WHERE id = ?",
        [str(rar_id)],
    )
    if not current:
        raise HTTPException(status_code=404, detail="RaR card no encontrado")
    row = current[0]
    if row["status"] not in ("RUNNING",):
        raise HTTPException(
            status_code=409,
            detail={
                "code": "V684_RAR_NOT_RUNNING",
                "message": f"Solo se puede aprobar desde RUNNING, estado actual={row['status']}",
                "current_status": row["status"],
            },
        )

    total = payload.good_parts + payload.scrap_parts
    if total <= 0:
        # Defensivo: model_validator ya lo previene
        raise HTTPException(status_code=422, detail="Total parts (good+scrap) debe ser >0")

    yield_pct = _two_dec((Decimal(payload.good_parts) / Decimal(total)) * Decimal(100))
    ftr_pct = _two_dec(
        (Decimal(payload.good_parts - payload.rework_parts) / Decimal(total)) * Decimal(100)
    )

    target_yield = Decimal(str(row["target_yield_pct"]))
    target_cpk = Decimal(str(row["target_cpk"]))
    target_ftr = Decimal(str(row["target_ftr_pct"]))

    failures = []
    if yield_pct < target_yield:
        failures.append(f"yield_pct={yield_pct} < target={target_yield}")
    if payload.cpk < target_cpk:
        failures.append(f"cpk={payload.cpk} < target={target_cpk}")
    if ftr_pct < target_ftr:
        failures.append(f"ftr_pct={ftr_pct} < target={target_ftr}")

    if failures:
        new_status = "FAILED"
        rejected_reason = "; ".join(failures)
    else:
        new_status = "PASSED"
        rejected_reason = None

    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """
        UPDATE quality.run_at_rate_cards
        SET status = ?,
            good_parts = ?,
            scrap_parts = ?,
            rework_parts = ?,
            yield_pct = ?,
            cpk = ?,
            ftr_pct = ?,
            run_ended_at = SYSUTCDATETIME(),
            approved_by = ?,
            approved_at = SYSUTCDATETIME(),
            rejected_reason = ?,
            notes = COALESCE(?, notes),
            modified_at = SYSUTCDATETIME(),
            modified_by = ?
        WHERE id = ?
        """,
        [
            new_status,
            payload.good_parts,
            payload.scrap_parts,
            payload.rework_parts,
            float(yield_pct),
            float(payload.cpk),
            float(ftr_pct),
            staff_id,
            rejected_reason,
            payload.notes,
            staff_id,
            str(rar_id),
        ],
    )

    full = _fetch_or_404(db, rar_id)
    return RunAtRateCardResponse(**full)
