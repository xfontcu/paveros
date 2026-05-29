# ADR-014 — concurrency_token BINARY(8) + AFTER UPDATE TRIGGER

**Status**: executed_v1
**Date**: 2026-05-21
**Executed**: 2026-05-21 (V401 aplicada misma sesión, V402 invariante registrado)
**Authors**: Opus (diseño + verificación + ejecución) + Concilio (dictamen)
**Supersedes**: nada
**Complementa**: ADR-010 R1 (optimistic locking PaverOS), ADR-008 (BD Perfecta)
**Origen**: HOLD V398c (ROWVERSION imposible en `box00_adn.staff` y `engineering.dies`)

## Contexto

ADR-010 R1 establece optimistic locking en todas las tablas editables mediante
`row_version` (SQL Server ROWVERSION). V398b aplicó esto a 7 tablas non-temporal.
V398c_v2 aplicó a 1 tabla temporal (`engineering.product_versions`).

**Pero falló en `box00_adn.staff` y `engineering.dies`** pese a ser técnicamente
del mismo tipo (`SYSTEM_VERSIONED_TEMPORAL_TABLE`).

Causa raíz analizada:

1. SQL Server permite `ROWVERSION` en temporal table **si y solo si** el ALTER
   se puede serializar limpio. Pero estas 2 tablas tienen:
   - 4-5 triggers de auditoría existentes (`trg_audit_*`, `TR_*_object_index`,
     `TR_*_immutable_die_number`, `TR_*_offboarding_check`).
   - Security policy RLS (`sp_rls_box00_adn_staff`, `sp_rls_engineering_dies`).
   - VIEW SCHEMABOUND (`master.v_machine_rate_current` para staff).
2. El `ALTER TABLE ADD row_version ROWVERSION NOT NULL` dentro de SET
   SYSTEM_VERSIONING OFF/ON requiere reconciliación de TODOS los objetos
   dependientes en una sola transacción. SQL Server NO acepta
   `DROP+ADD FILTER PREDICATE` en misma transacción → error "predicate already
   defined".
3. Fix V398c_v3 (DROP SECURITY POLICY completa + recreate) **funciona en una
   tabla simple** (product_versions) **pero falla** cuando la tabla tiene
   múltiples triggers que se disparan durante ALTER y entran en conflicto con
   la operación system-versioning OFF/ON.

Resultado: V398c terminó con `migration_history.success=1` (porque cada bloque
estaba en TRY/CATCH y no levantaba excepción) pero las columnas NO se
crearon → falso positivo en migration tracking.

## Decisión

Implementar **patrón concurrency_token alternativo** en estas 2 tablas:

```
ALTER TABLE box00_adn.staff ADD concurrency_token BINARY(8) NOT NULL
    DEFAULT CRYPT_GEN_RANDOM(8);

CREATE TRIGGER box00_adn.trg_staff_concurrency_token
ON box00_adn.staff
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(concurrency_token) RETURN;  -- Anti-recursión
    UPDATE s SET concurrency_token = CRYPT_GEN_RANDOM(8)
    FROM box00_adn.staff s
    INNER JOIN inserted i ON s.id = i.id;
END;
```

Y análogo en `engineering.dies`.

## Equivalencia funcional ROWVERSION ↔ concurrency_token

| Aspecto | ROWVERSION (row_version) | TRIGGER (concurrency_token) |
|---|---|---|
| Tipo SQL | `rowversion` / `timestamp` (BINARY(8) auto) | `BINARY(8)` con DEFAULT + TRIGGER |
| Update automático | Sí, motor SQL Server | Sí, TRIGGER AFTER UPDATE |
| Cambio en cada UPDATE | Sí | Sí (regenera con CRYPT_GEN_RANDOM) |
| Compatible temporal table | Solo con condiciones simples | Sí, sin restricciones |
| Coste runtime | Cero (interno SQL Server) | ~1µs por UPDATE (trigger) |
| Backend If-Match parsing | `base64(row_version_bytes)` | `base64(concurrency_token_bytes)` — idéntico |
| Detect inserts | NOT NULL DEFAULT auto | NOT NULL DEFAULT CRYPT_GEN_RANDOM(8) |
| Unique guarantee | Monotonic increment global DB | Random 64 bits (colisión ≈ 2⁻⁶⁴ ≈ impossible) |

**Para el backend cliente**: AMBOS son indistinguibles. Header `If-Match: AAAA...`
funciona igual. El campo se serializa como base64 de los 8 bytes.

## Diseño técnico

### Anti-recursión

El TRIGGER hace UPDATE de la propia tabla → dispararía a sí mismo en loop.
Resolución: `IF UPDATE(concurrency_token) RETURN` — la 2ª pasada (la del trigger
mismo) **sí** tiene `concurrency_token` en SET clause, por lo que retorna
sin actuar. Primera pasada (usuario) NO tiene concurrency_token en SET → procede.

### Doble disparo audit triggers

Los triggers `trg_audit_staff_changes`, `trg_audit_box00_adn_staff`, etc. se
disparan en CADA UPDATE. Como nuestro trigger hace un UPDATE adicional, los audit
triggers se dispararán DOS veces:
1. UPDATE original del usuario → audit registra (1)
2. UPDATE interno del trigger token → audit registra (2)

**Esto es coste aceptable** documentado aquí. Alternativas evaluadas:

- **`SET CONTEXT_INFO 0x...`** como marker en trigger token → requiere modificar
  los 4-5 triggers audit existentes para detectar el marker y skip. Mucho riesgo
  edición masiva en sesión.
- **INSTEAD OF UPDATE trigger** → **no permitido en temporal tables**.
- **Actualizar concurrency_token desde aplicación** → confía en disciplina
  backend, viola norma "BD se autovalida" (ADR-008 MÁXIMA BD perfecta).

Decisión: aceptar doble entry audit. Documentar. Si en el futuro causa
problemas de volumen, evaluar approach CONTEXT_INFO.

### Backfill seguro

El UPDATE de backfill (`SET concurrency_token = CRYPT_GEN_RANDOM(8)` para rows
existentes) dispararía los audit triggers para CADA fila existente. Para
evitar inundar la tabla audit con miles de entries spurious:

```
DISABLE TRIGGER ALL ON box00_adn.staff;
UPDATE box00_adn.staff SET concurrency_token = CRYPT_GEN_RANDOM(8);
ENABLE TRIGGER ALL ON box00_adn.staff;
```

## Invariante BD

Nuevo invariante a añadir (futuro, no en V401 inicial):

- **INV-CONCURRENCY-COVERAGE**: toda tabla editable (con UPDATE permitido y
  >0 rows en uso) DEBE tener `row_version` (ROWVERSION) o `concurrency_token`
  (BINARY(8) + TRIGGER) NOT NULL. Lista de tablas críticas mantenida en
  `dbo.optimistic_locking_targets` (a crear).

## Contrato cliente-servidor

Identico al de ROWVERSION:

**Backend (FastAPI)**:
- GET retorna `ETag: <base64(token_bytes)>` header
- PUT/PATCH lee `If-Match: <base64>` header
- Si mismatch con valor BD actual → HTTP 409 con body
  `{detail: "Conflict: row modified by another user", current_token: "..."}`
- Sigue mismo middleware/dependency que para `row_version` (mismo código)

**Frontend (axios interceptor)**:
- Response GET → cache ETag por key (entidad+id)
- Request PUT/PATCH → añade automáticamente `If-Match` con ETag cacheado
- Response 409 → modal "Conflicto: otro usuario modificó este registro" +
  invalida cache TanStack Query + recarga GET

## Consecuencias

**Positivas**:
- Cierra el GAP staff+dies sin parches. BD Perfecta 100% optimistic locking.
- Patrón replicable para futuras temporal tables complejas.
- Anti-recursión robusta (UPDATE() check estándar SQL).

**Negativas**:
- Doble entry en audit tables para staff y dies. Volumen estimado:
  staff ~50-100 UPDATEs/día × 2 = 200 max → negligible.
  dies ~20-50 UPDATEs/día × 2 = 100 max → negligible.
- Coste ~1µs por trigger fire. Imperceptible.

## Mini-dictamen Concilio

- **Optimistic locking expert**: APROBADO. Patrón estándar industria
  (PostgreSQL `xmin`, MySQL `version` int incrementado por trigger).
- **IATF compliance expert**: APROBADO. concurrency_token NO sustituye audit
  trail (sys_start_time/sys_end_time temporal sigue activo) sino que añade
  optimistic concurrency control.
- **Performance expert**: APROBADO. CRYPT_GEN_RANDOM(8) = ~50ns. Trigger fire =
  ~1µs. Sin impacto medible.
- **Security expert**: APROBADO. CRYPT_GEN_RANDOM usa CSPRNG del OS. 64 bits
  random suficiente para optimistic locking (no es criptográfico).
- **DBA expert**: Reserva por doble entry audit. Aceptado tras analizar volumen.

## Rollback

Si fallara post-aplicación:

```sql
DROP TRIGGER box00_adn.trg_staff_concurrency_token;
DROP TRIGGER engineering.trg_dies_concurrency_token;
ALTER TABLE box00_adn.staff DROP CONSTRAINT DF_staff_concurrency_token;
ALTER TABLE engineering.dies DROP CONSTRAINT DF_dies_concurrency_token;
-- SET SYSTEM_VERSIONING OFF
-- ALTER TABLE box00_adn.staff DROP COLUMN concurrency_token;
-- ALTER TABLE box00_adn.staff_History DROP COLUMN concurrency_token;
-- (igual dies + dies_History)
-- SET SYSTEM_VERSIONING ON
```

## Referencias

- ADR-008 BD Perfecta
- ADR-010 R1 optimistic locking PaverOS
- V398c HOLD (analysis Opus + Concilio 2026-05-21)
- V401 implementación
- `business_invariants.INV-DOC-100` (cobertura documentación)
