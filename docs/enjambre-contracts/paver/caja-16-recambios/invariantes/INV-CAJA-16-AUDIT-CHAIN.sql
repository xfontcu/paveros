-- INV-CAJA-16-AUDIT-CHAIN
-- Worker 19 hash_chain_watchdog verifica continuidad audit_ledger
-- Severity: CRITICAL (compliance SOC2 + ISO 27001 A.12.4)
-- Frecuencia: cada 6h (sync con worker hash_chain_watchdog)

-- Esta invariante delega al worker global, pero local check rápido:
SELECT COUNT(*) AS violations
FROM dbo.audit_ledger
WHERE event_source = 'caja-16-recambios-paver'
  AND created_at >= DATEADD(HOUR, -24, GETDATE())
  AND (current_hash IS NULL OR previous_hash IS NULL);

-- Esperado: 0 (V580 backfill garantiza no-NULL)
-- Si > 0: alerta CRITICAL + investigar trigger BEFORE INSERT
