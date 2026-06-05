# Pitfalls redacción scripts T-SQL (especialmente SECURITY POLICY)

**Origen**: análisis mitocondrial V678 Sprint 1.B Auth 3 capas, 2026-06-02.
**Estado**: PERMANENTE.

Antes de redactar un script T-SQL complejo que toque `SECURITY POLICY`, evitar estos 4 antipatrones. Cada uno costó 1 iteración en V678 (5 versiones hasta DRY-RUN limpio).

## 1. ❌ Múltiples SECURITY POLICY enabled sobre la misma tabla

**Error**: `La directiva de seguridad 'X' no se puede habilitar con un predicado en la tabla 'Y'. La directiva 'Z' ya hace referencia a la tabla 'Y'`.

**Causa raíz**: SQL Server permite UNA SOLA `SECURITY POLICY` enabled por tabla. `CREATE SECURITY POLICY` con misma tabla parsea OK pero falla al ejecutar `WITH (STATE = ON)`.

**Fix**: `ALTER SECURITY POLICY <existing> ALTER FILTER PREDICATE ... ON <table>` para sustituir el predicado actual. Atómico, sin ventana sin RLS, rollback simétrico.

## 2. ❌ `EXEC sp_executesql N'...'` con string MULTILÍNEA + `;` interno

**Error**: `Sintaxis incorrecta cerca de ';'` en línea aparentemente inocua (PRINT siguiente).

**Causa raíz**: `sqlcmd` parser confunde el final del string `N'...'` cuando contiene saltos de línea + `;` interno. Cuenta líneas incorrectamente y reporta error en línea equivocada.

**Fix**: cada `EXEC sp_executesql N'...'` en **UNA SOLA LÍNEA**. Strings largos pueden parecer feos pero funcionan deterministicamente.

## 3. ❌ `RETURN;` fuera de stored procedure en batch complejo

**Error**: parser confuso, errores sintaxis aparentes pero no reales.

**Causa raíz**: `RETURN;` fuera de SP termina el batch — combinado con `GO` posterior y bloques `BEGIN TRY/CATCH`, deja parser en estado ambiguo.

**Fix**: usar `IF/ELSE` explícito:

```sql
IF @apply = 0
BEGIN
    -- DRY-RUN
END
ELSE
BEGIN
    -- APPLY MODE
END
```

## 4. ❌ `GO` dentro de `BEGIN TRY ... END TRY BEGIN CATCH`

**Error**: `END TRY` huérfano.

**Causa raíz**: `GO` termina el batch. `BEGIN TRY` queda abierto. El siguiente batch encuentra `END TRY` sin match.

**Fix**: NO usar `GO` dentro de `BEGIN TRY/END CATCH`. Todo en un único batch. Si necesitas separar lógica, usa tabla temporal o `:setvar`.

## Estructura canónica robusta (Vxxx con `@apply` toggle)

```sql
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; ...; SET XACT_ABORT ON;
GO

PRINT '-- Vxxx --';
GO

DECLARE @apply BIT = 0;
DECLARE @c BIGINT;
DECLARE @missing INT = 0;
-- todas las declaraciones al inicio

IF <error_condicion>
BEGIN
    PRINT '[ERROR] ...';
    RAISERROR('CODE', 16, 1);
END
ELSE
BEGIN
    PRINT '[OK] pre-validaciones';

    IF @apply = 0
    BEGIN
        PRINT '[DRY-RUN] ...';
    END
    ELSE
    BEGIN
        BEGIN TRY
            BEGIN TRANSACTION tx;

            EXEC sp_executesql N'ALTER ... ON ...;';    -- UNA LÍNEA
            PRINT '[OK] ...';

            -- INV + migration_history

            COMMIT TRANSACTION tx;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION tx;
            PRINT '[FAIL] Error: ' + ERROR_MESSAGE();
            THROW;
        END CATCH
    END
END
GO  -- final del batch
```

## Validación obligatoria pre-commit

```powershell
sqlcmd -S "(local)" -d PaverBD -E -b -i "Vxxx_yyy.sql"
```

Si sale `Mensaje 102 ... cerca de ';'` → script roto. NO marcar como PROPOSED hasta DRY-RUN limpio.

## Caso documentado 2026-06-02 (V678)

5 versiones hasta validar sintaxis:
- v1: CREATE POLICY paralela → INVÁLIDO (#1)
- v2: ALTER FILTER inline → multilínea bug (#2)
- v3: EXEC sp_executesql multilínea → sigue bug (#2)
- v4: una línea EXEC + IF/RETURN → bug RETURN (#3)
- v5: IF/ELSE + un solo batch + 1 línea EXEC → ✅ DRY-RUN OK

V681-V685 IATF Recambios validaron DRY-RUN al primer intento aplicando esta estructura canónica.

## Referencias

- `01-Filesystem-y-Datos/verificar_esquema_bd_antes_sql.md`
- `00-Forma-de-Trabajar/maxima_bd_perfecta.md`
- `00-Forma-de-Trabajar/cero_parches.md`
- `00-Forma-de-Trabajar/verificar_todo_nunca_inventar.md`
- `audits/2026-06-02-sprint-1b-runbook-rls-4dim-pilot.md`
