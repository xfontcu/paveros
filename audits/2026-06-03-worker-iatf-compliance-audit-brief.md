# Brief worker `iatf_compliance_audit_worker`

**Origen**: cierre 5 gaps IATF + propuesta T48 (post-V685).
**Estado**: brief técnico, Sonnet implementa post-reset.

## 1. Propósito

Worker Python nightly que valida cumplimiento IATF en runtime y reporta a `dome_audit.audit_log`. Audit-ready 100% requiere que las INV IATF se ejecuten **periódicamente** (no solo en migrations apply).

## 2. Tareas del worker

Por noche (cron 02:00 UTC):

1. Ejecuta las 5 INV IATF recambios + INV pre-existentes IATF:
   - `INV-IATF-R3-LOT-TRACE`
   - `INV-IATF-R9-ENG-SIGNOFF`
   - `INV-IATF-R13-PPAP-RETENTION`
   - `INV-IATF-R14-RUN-AT-RATE`
   - `INV-IATF-R18-8D-SPARE-LINK`
   - Resto INV `category = 'compliance'`
2. Para cada violación detectada:
   - INSERT en `dome_audit.audit_log` con `event_type = 'iatf.compliance.violation'` + detalles
   - INSERT en `knowledge.action_items` (si está vacío) con priority `HIGH` para Director
   - Si severity = `critical` → trigger escalation (`dome_core.director_escalations`)
3. Genera reporte resumido:
   - INSERT en `compliance.audit_reports` (¿existe tabla? verificar — si no, crear V686)
   - Atributos: `report_date`, `total_inv_checked`, `violations`, `coverage_pct`, `risk_score`
4. Si cobertura < 100% durante 7 días consecutivos → notificar Director vía `audit_ledger` con flag `requires_director_attention=1`.

## 3. Estructura archivo

```python
# core/backend/workers/iatf_compliance_audit_worker.py

import logging
from datetime import datetime, timezone, time
from typing import List, Tuple
import pyodbc
from app.db.dedicated_conn import get_worker_connection
from app.workers.base import BaseWorker

logger = logging.getLogger(__name__)

class IatfComplianceAuditWorker(BaseWorker):
    """
    Worker 28 - IATF 16949 compliance nightly audit.
    Ejecuta a las 02:00 UTC.
    """
    NAME = 'iatf_compliance_audit'
    SCHEDULE_HOUR = 2
    SCHEDULE_MINUTE = 0

    IATF_INV_CODES = [
        'INV-IATF-R3-LOT-TRACE',
        'INV-IATF-R9-ENG-SIGNOFF',
        'INV-IATF-R13-PPAP-RETENTION',
        'INV-IATF-R14-RUN-AT-RATE',
        'INV-IATF-R18-8D-SPARE-LINK',
        # + cualquier INV categoria 'compliance' detectado dynamic
    ]

    async def run(self) -> None:
        conn = get_worker_connection()
        try:
            violations = self._check_all_inv(conn)
            if violations:
                self._log_violations(conn, violations)
                self._create_action_items(conn, violations)
                self._maybe_escalate(conn, violations)
            self._generate_audit_report(conn, violations)
            self._check_streak_failure(conn)
        finally:
            conn.close()

    def _check_all_inv(self, conn) -> List[Tuple[str, int, str]]:
        # SELECT code, verification_query, violation_severity
        # FROM dbo.business_invariants
        # WHERE category = 'compliance' AND is_active = 1
        # Para cada INV, ejecutar verification_query, capturar violations
        ...

    def _log_violations(self, conn, violations) -> None:
        # INSERT INTO dome_audit.audit_log (event_type='iatf.compliance.violation', ...)
        ...

    def _create_action_items(self, conn, violations) -> None:
        # INSERT INTO knowledge.action_items (...) WHERE NOT EXISTS open item
        ...

    def _maybe_escalate(self, conn, violations) -> None:
        # IF any violation severity = 'critical' AND streak >= 3 days
        # INSERT INTO dome_core.director_escalations
        ...

    def _generate_audit_report(self, conn, violations) -> None:
        # INSERT INTO compliance.audit_reports (report_date, total_inv_checked,
        # violations_count, coverage_pct, risk_score)
        ...

    def _check_streak_failure(self, conn) -> None:
        # SELECT 7-day rolling coverage. Si < 100% Y 7 días seguidos -> notify Director
        ...
```

## 4. Tabla `compliance.audit_reports` (potencial V686)

Verificar si ya existe. Si no:

```sql
CREATE TABLE compliance.audit_reports (
    report_id           UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_car_id DEFAULT (NEWSEQUENTIALID()),
    report_date         DATE NOT NULL,
    report_type         VARCHAR(40) NOT NULL,   -- 'IATF_DAILY' | 'IATF_WEEKLY' | 'VDA' | ...
    total_inv_checked   INT NOT NULL,
    violations_count    INT NOT NULL,
    coverage_pct        DECIMAL(5,2) NOT NULL,
    risk_score          DECIMAL(5,2) NULL,
    inv_codes_failed    NVARCHAR(MAX) NULL,     -- JSON array
    director_notified   BIT NOT NULL DEFAULT (0),
    company_id          UNIQUEIDENTIFIER NOT NULL,
    is_demo_data        BIT NOT NULL DEFAULT (0),
    created_at          DATETIME2(7) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_compliance_audit_reports PRIMARY KEY CLUSTERED (report_id),
    CONSTRAINT UQ_car_date_type_company UNIQUE (report_date, report_type, company_id)
);
```

## 5. Tests obligatorios

```python
# core/backend/tests/test_worker_iatf_compliance_audit.py
async def test_worker_runs_all_compliance_invariants():
    # Setup: 1 INV violation, run worker
    # Assert: dome_audit.audit_log tiene event 'iatf.compliance.violation'
    ...

async def test_worker_skips_duplicate_action_items():
    # Run worker 2 veces consecutivas
    # Assert: knowledge.action_items NO tiene duplicados
    ...

async def test_worker_escalates_after_3_consecutive_critical():
    # Setup: 3 violations CRITICAL consecutivas
    # Run worker
    # Assert: dome_core.director_escalations tiene fila
    ...
```

## 6. Dependencias

- `pool_connection_dedicated_waitfor.md` — conexión pyodbc dedicada (NO pool)
- `dome_audit.audit_log` existente
- `knowledge.action_items` (V664)
- `dome_core.director_escalations` (V661)
- `dbo.business_invariants` existente

## 7. Estimación

- 4h implementación + 1.5h tests + 0.5h ADR-recambios update = **6h**

## 8. Concilio firmas

5-0: Rol 1 (BD) + Rol 19 (QA) + Rol 35 (Calidad) + Rol 38 (ISO 25010) + Rol 22 (Compliance/IATF).

## 9. Referencias

- `audits/2026-06-03-iatf-recambios-V681-V685-cierre-5-gaps.md`
- `core/backend/workers/event_worker.py` patrón base existente
- `Normas/01-Filesystem-y-Datos/pool_connection_dedicated_waitfor.md`
