"""
C7 — Triple-Check fail-closed gate (cableado IATF 8.6.4 + desviacion 8.7).

Punto unico de enforcement "antes de mecanizar": ningun arranque de produccion
procede sin un triple-check verde (mantenimiento de troquel + materia prima +
recambios en stock), salvo override DOCUMENTADO por un supervisor L5+.

BD = fuente de verdad (Biblia 2): reusa los procs canonicos, no replica la regla:
  production.sp_triple_check_blocking   evalua + escribe log y notary C8 (inmutable)
  production.sp_triple_check_override   registra la desviacion L5 (notary inmutable)

Fail-closed: cualquier error evaluando -> se considera NO superado -> bloquea.
"""
import json
import logging
from typing import Optional

from fastapi import HTTPException

from app.database import Database

logger = logging.getLogger(__name__)

L5_SUPERVISOR = 5


def _parse_reasons(raw: Optional[str]) -> list:
    if not raw:
        return []
    try:
        items = json.loads(raw)
        return items if isinstance(items, list) else []
    except Exception:
        return []


def run_triple_check(db: Database, entity_type: str, entity_id, company_id, checked_by) -> dict:
    """Ejecuta production.sp_triple_check_blocking (OUTPUT params).

    FAIL-CLOSED: cualquier excepcion -> passed=False (bloquea el arranque).
    El proc escribe siempre triple_check_log + notary C8 (auditoria de cada intento).
    """
    try:
        with db.connection() as conn:
            cur = conn.cursor()
            try:
                cur.execute(
                    """
                    SET NOCOUNT ON;
                    DECLARE @passed BIT, @score FLOAT, @reasons NVARCHAR(MAX), @evat DATETIME2;
                    EXEC production.sp_triple_check_blocking
                        @entity_type=?, @entity_id=?, @company_id=?, @checked_by=?,
                        @passed=@passed OUTPUT, @score=@score OUTPUT,
                        @reasons=@reasons OUTPUT, @evaluated_at=@evat OUTPUT;
                    SELECT @passed, @score, @reasons, @evat;
                    """,
                    [entity_type, str(entity_id), company_id, checked_by],
                )
                row = cur.fetchone()
            finally:
                cur.close()
            # commit lo hace el context manager al salir -> persiste log + notary
        if not row:
            return {"passed": False, "score": None, "reasons": [
                {"check_name": "gate_error", "passed": False,
                 "detail": "sp_triple_check_blocking no devolvio resultado"}]}
        return {
            "passed": bool(row[0]) if row[0] is not None else False,
            "score": float(row[1]) if row[1] is not None else None,
            "reasons": _parse_reasons(row[2]),
            "evaluated_at": row[3],
        }
    except Exception as exc:
        logger.error("C7 triple-check FALLO evaluando (fail-closed -> bloquea) %s/%s: %s",
                     entity_type, entity_id, exc)
        return {"passed": False, "score": None, "reasons": [
            {"check_name": "gate_error", "passed": False,
             "detail": f"error evaluando triple-check: {exc}"}], "error": str(exc)}


def record_override(db: Database, entity_type: str, entity_id, company_id, authorized_by,
                    reason: str, original_reasons=None, machine_id=None) -> Optional[str]:
    """Registra la desviacion L5 (production.sp_triple_check_override). Devuelve notary_id.

    Propaga la excepcion si el SP la rechaza (p.ej. autorizador no L5) para que el
    caller bloquee el arranque (fail-closed).
    """
    with db.connection() as conn:
        cur = conn.cursor()
        try:
            cur.execute(
                """
                SET NOCOUNT ON;
                DECLARE @nid UNIQUEIDENTIFIER;
                EXEC production.sp_triple_check_override
                    @entity_type=?, @entity_id=?, @machine_id=?, @company_id=?,
                    @authorized_by=?, @reason=?, @original_reasons=?, @notary_id=@nid OUTPUT;
                SELECT @nid;
                """,
                [entity_type, str(entity_id), machine_id, company_id, authorized_by, reason,
                 json.dumps(original_reasons, ensure_ascii=False) if original_reasons is not None else None],
            )
            row = cur.fetchone()
        finally:
            cur.close()
        # commit lo hace el context manager -> persiste log + notary del override
    return str(row[0]) if row and row[0] else None


def enforce_triple_check(db: Database, user: dict, entity_type: str, entity_id, *,
                         machine_id=None, override_reason: Optional[str] = None) -> dict:
    """GATE fail-closed para los puntos de arranque de produccion.

    Retorna:
      - {ok:True, passed:True, triple_check:{...}}                  si pasa
      - {ok:True, override:True, passed:False, notary_id, reasons}  si L5 autoriza desviacion
    Lanza HTTPException 409 (bloquea) si falla y no hay override L5 valido.
    """
    if entity_id is None:
        raise HTTPException(status_code=422,
                            detail="Triple-check C7 requiere una entidad (troquel/orden) para verificar")

    company_id = user.get("company_id")
    checked_by = user.get("staff_id")
    result = run_triple_check(db, entity_type, entity_id, company_id, checked_by)

    if result.get("passed"):
        return {"ok": True, "passed": True, "triple_check": result}

    # Si el triple-check NO se pudo evaluar (fallo de plataforma: BD caida, proc
    # ausente, deadlock) bloquear SIN honrar override: una desviacion L5 es una
    # concesion sobre un check ROJO conocido, no un arranque a ciegas con el gate caido.
    if result.get("error"):
        raise HTTPException(status_code=503, detail={
            "error": "triple_check_unavailable",
            "message": "El triple-check C7 no se pudo evaluar (fallo de sistema); arranque bloqueado (fail-closed)",
            "passed": False, "reasons": result.get("reasons", []),
        })

    reasons = result.get("reasons", [])

    # Camino override: solo supervisor L5+ con motivo documentado
    if override_reason and str(override_reason).strip():
        if int(user.get("security_level", 0) or 0) < L5_SUPERVISOR:
            raise HTTPException(status_code=403, detail={
                "error": "triple_check_failed",
                "message": "El override de C7 requiere un supervisor L5+",
                "passed": False, "reasons": reasons,
            })
        try:
            notary_id = record_override(
                db, entity_type, entity_id, company_id, checked_by,
                override_reason, original_reasons=reasons, machine_id=machine_id)
        except Exception as exc:
            logger.error("C7 override FALLO registrando desviacion (bloquea) %s/%s: %s",
                         entity_type, entity_id, exc)
            raise HTTPException(status_code=409, detail={
                "error": "override_failed",
                "message": f"No se pudo registrar la desviacion C7: {exc}",
                "passed": False, "reasons": reasons,
            })
        logger.warning("C7 OVERRIDE L5: %s/%s autorizado por staff=%s notary=%s motivo=%r",
                       entity_type, entity_id, checked_by, notary_id, override_reason)
        return {"ok": True, "override": True, "passed": False,
                "notary_id": notary_id, "reasons": reasons}

    # Fail-closed: bloquea el arranque
    raise HTTPException(status_code=409, detail={
        "error": "triple_check_failed",
        "message": "Arranque bloqueado por triple-check C7 (IATF 8.6.4)",
        "passed": False, "score": result.get("score"), "reasons": reasons,
        "hint": "Un supervisor L5+ puede autorizar el arranque con override_reason.",
    })
