---
name: feedback-no-global-tran-iteraciones-xact-abort
description: NUNCA usar BEGIN TRAN global con SET XACT_ABORT ON cuando hay iteraciones masivas (cursor / WHILE) que pueden fallar individualmente. El primer error con XACT_ABORT ON deja la TRAN en estado uncommittable y TODAS las iteraciones siguientes fallan en cascada con "La transacción actual no se puede confirmar ni admite operaciones que escriban en el archivo de registro". Patrón correcto - TRY/CATCH por iteración con BEGIN TRAN / COMMIT / ROLLBACK propio en cada vuelta.
metadata:
  node_type: memory
  type: feedback
  originSessionId: c2e3285f-0d19-4554-bbb6-a54103926d26
---

**Regla**: cuando un script SQL itera (CURSOR o WHILE) y cada iteración puede fallar de forma independiente sin que ello implique abortar todo el trabajo, **NO usar `BEGIN TRAN` global + `SET XACT_ABORT ON`**. El primer error doomea la transacción y las siguientes iteraciones fallan en cascada con error 3930:

> "La transacción actual no se puede confirmar ni admite operaciones que escriban en el archivo de registro. Revierta la transacción."

En su lugar: TRY/CATCH por iteración con TRAN local (`BEGIN TRAN tx_iter; ... COMMIT TRAN tx_iter` en TRY; `IF XACT_STATE() <> 0 ROLLBACK TRAN` en CATCH).

**Why**: lección V545 sesión 2026-05-28:

V545 redactado con patrón clásico:
```sql
BEGIN TRY
    BEGIN TRAN V545_zero_typing_refactor;
    DECLARE c CURSOR ...;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            -- operación X
        END TRY BEGIN CATCH
            PRINT '... SKIP ...';
        END CATCH;
        FETCH NEXT ...;
    END
    COMMIT TRAN;
END TRY BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
END CATCH;
```

Resultado en V545 con 48 iteraciones (43 zero-typing + algunos extras):
- 1ª iteración falla (caso edge no esperado)
- `SET XACT_ABORT ON` está en efecto → TRAN entera entra estado uncommittable
- BEGIN TRY interno NO recupera porque la TRAN externa está doomed
- Las 47 iteraciones siguientes fallan cascada con error 3930
- COMMIT final falla → ROLLBACK total

V545b refactor correcto:
```sql
-- SIN BEGIN TRAN global
DECLARE c CURSOR ...;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        BEGIN TRAN tx_one_col;
        -- operación X
        COMMIT TRAN tx_one_col;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        -- log error y continuar
    END CATCH;
    FETCH NEXT ...;
END
```

Resultado V545b en mismas condiciones:
- 37/48 iteraciones OK (autonomas)
- 11 skipped con error individual (no contamina las demás)

**How to apply**:

1. **Antes de redactar un script SQL con CURSOR/WHILE**, preguntarse: *¿cada iteración es independiente, o todas deben revertirse si una falla?*
   - Si independientes → TRAN por iteración (V545b pattern)
   - Si todas-o-nada → TRAN global, pero entonces NO debería tener TRY/CATCH interno (es contradictorio)

2. **Patrón correcto TRY/CATCH por iteración**:

```sql
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT ...;
OPEN c;
FETCH NEXT FROM c INTO @x;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        BEGIN TRAN tx_iter;
        -- operaciones de UNA iteración
        COMMIT TRAN tx_iter;
        SET @done = @done + 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        INSERT INTO @errors (target, reason) VALUES (CAST(@x AS NVARCHAR(256)), ERROR_MESSAGE());
        SET @skipped = @skipped + 1;
    END CATCH;
    FETCH NEXT FROM c INTO @x;
END
CLOSE c; DEALLOCATE c;
```

3. **NUNCA mezclar**:
   - `SET XACT_ABORT ON` + iteraciones con TRY/CATCH esperando recuperación
   - Cualquier `BEGIN TRAN` exterior + iteraciones individuales que puedan fallar

4. **Excepción**: si UN error debe abortar TODO el script (ej. validación previa que falla → revertir todo), entonces SÍ usar BEGIN TRAN global con XACT_ABORT, PERO sin TRY/CATCH interno que pretenda continuar.

5. **Detección rápida del bug**: si el log muestra:
   ```
   ! SKIP X: La transacción actual no se puede confirmar ...
   ! SKIP Y: La transacción actual no se puede confirmar ...
   ... (N iteraciones idénticas en cascada)
   ```
   Casi seguro es este patrón anti-idiomático.

**Origen exacto**: V545 → V545b sesión 2026-05-28 maratón (commit `228656b`). 

Conecta con: [[session_2026_05_28_marathon_bd_99pct]], [[CONSTITUCION-PAVEROS-OPERATIVA]] (§5.2 Solo Aditivo), [[feedback_nocheck_fk_trust_post]] (mismo patrón TRY/CATCH para FK CHECK).
