---
name: feedback-nocheck-fk-trust-post
description: ALTER TABLE … WITH NOCHECK ADD CONSTRAINT FK_x crea la FK pero la deja `is_not_trusted=1`. SQL Server NO la usa para optimizaciones de query plan. SIEMPRE planificar un ALTER TABLE … WITH CHECK CHECK CONSTRAINT FK_x posterior para trustearla. Invariantes INV-FK-TRUST + INV-031 fallan si quedan no-trusted.
metadata:
  node_type: memory
  type: feedback
  originSessionId: c2e3285f-0d19-4554-bbb6-a54103926d26
---

**Regla**: cuando uses `WITH NOCHECK ADD CONSTRAINT FK_*` (común para evitar validar rows existentes que podrían ser huérfanos/seeds), la FK queda con `is_not_trusted=1`. SQL Server la ignora para query plans y los invariantes `INV-FK-TRUST` + `INV-031` (que checkean `is_not_trusted=1 OR is_disabled=1`) fallan.

**Why**: lección V542+V544 sesión 2026-05-28:

- V542 añadió 14 FK en ai.* con `WITH NOCHECK ADD CONSTRAINT` (justificación: rows seed pueden tener UUIDs huérfanos).
- Re-validación invariantes: regresión 150→147 PASS por INV-FK-TRUST=14 + INV-031=14.
- V544 ejecutó `ALTER TABLE … WITH CHECK CHECK CONSTRAINT FK_*` por cada una → todas pasaron a `is_not_trusted=0` (porque no había huérfanos reales).
- Si HUBIERA huérfanos reales, el `WITH CHECK CHECK CONSTRAINT` habría fallado → señal de que hay que limpiar data ANTES de trustear.

**How to apply**:

1. **Patrón Solo Aditivo + Trustar en 2 pasos** (siempre que se añade FK a tabla existente):

```sql
-- PASO 1: ADD FK NOCHECK (no falla por huérfanos)
ALTER TABLE [esquema].[tabla]
  WITH NOCHECK ADD CONSTRAINT [FK_tabla_columna]
  FOREIGN KEY ([columna]) REFERENCES [esquema_ref].[tabla_ref]([id]);

-- PASO 2: Intentar trustear (mismo script o V siguiente)
BEGIN TRY
    ALTER TABLE [esquema].[tabla] WITH CHECK CHECK CONSTRAINT [FK_tabla_columna];
    PRINT 'FK trusted OK';
END TRY
BEGIN CATCH
    PRINT 'Huérfanos detectados — limpiar data o aceptar deuda';
    -- NO truste → INV-FK-TRUST fallará pero la FK existe
END CATCH;
```

2. **Si el trust falla** (huérfanos reales): la FK queda no-trusted intencionalmente. Documentar en `archive/<fecha>_deuda_director/` la decisión + plan de limpieza.

3. **Verificar antes del ADD**: query rápida para saber si hay huérfanos:
```sql
SELECT COUNT(*) AS orphans
FROM [esquema].[tabla] t
LEFT JOIN [esquema_ref].[tabla_ref] r ON r.id = t.columna
WHERE t.columna IS NOT NULL AND r.id IS NULL;
```
Si `orphans=0` → puedes usar `WITH CHECK ADD CONSTRAINT` directo (no necesita 2 pasos).

4. **Invariantes que detectan FK no-trusted**:
   - `INV-FK-TRUST`: `SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1 OR is_disabled=1`
   - `INV-031`: misma query (alias histórico)

**Origen exacto**: V542 (commit `5060d75`) + V544 (mismo commit) sesión 2026-05-28 perfección 100%.

Conecta con: [[CONSTITUCION-PAVEROS-OPERATIVA]] (Solo Aditivo §5.2), [[session_2026_05_28_marathon_bd_99pct]].
