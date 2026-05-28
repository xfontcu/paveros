# Plan a 100% — decisiones Director (2026-05-28)

**Contexto autoritativo**: Director declaró 2026-05-28: *"el único usuario real que existe en la BD soy yo. El resto son inventados para hacer pruebas en modo implementación."*

Esto cambia la lectura de las 11 violations. Hay 2 grupos:

| Grupo | Invariantes | Estrategia |
|---|---|---|
| **Cierres reales** (V528+V530+V531) | DOC-100, RLS-BLOCK-COV, TRG-XACT, COMP-CRITICAL, COMP-SHARED-OK, INV-034, IAM-USR-ACTIVE | Migraciones aditivas redactadas |
| **Posibles cierres con ADR-005 extendido** | IATF-DOC-COV, CAL-INSTR-MIN | Requiere extender is_demo_data a componentes/instrumentos |
| **Trabajo refactor zero-typing** | NO-FREE-TEXT | Sesión dedicada V532+ (43 columnas xxx_type sin FK) |

---

## Migraciones redactadas listas para apply

### V528 — cierra DOC-100 (42) + RLS-BLOCK-COV (3) + TRG-XACT (1)
`F:/PaverOS/database/migrations/V528_close_3_regressions_doc100_rlsblock_trgxact.sql`

3 fases: añade MS_Description a 41 columnas/tablas + 3 security policies BLOCK + ALTER trigger XACT_ABORT.

### V530 — cierra COMP-CRITICAL (2) + COMP-SHARED-OK (2) + INV-034 (1)
`F:/PaverOS/database/migrations/V530_close_comp_policy_and_backup_test.sql`

3 fases: extended_property `V428_company_null_policy` en 2 tablas + RESTORE VERIFYONLY + INSERT backup_test_log.

### V531 — ADR-005 implementación inicial, cierra IAM-USR-ACTIVE (28)
`F:/PaverOS/database/migrations/V531_adr005_is_demo_data_staff_users.sql`

ADD COLUMN `is_demo_data` BIT DEFAULT 1 en staff + users. UPDATE Xavier `is_demo_data=0`. Reformula verification_query con filtro.

**Comando apply (con dry-run previo)** — pegar en prompt:

```
! sqlcmd -S localhost -d PaverBD -E -i F:\PaverOS\database\migrations\V528_DRYRUN_test.sql
```

Si DRY-RUN OK, aplicar V528 + V530 + V531 secuencialmente.

---

## Decisión Director pendiente: extender is_demo_data al resto BD

### Hipótesis Concilio
Si Director confirma "todo lo no-Xavier es seed implementación", entonces:

| Invariante | Estrategia | Resultado |
|---|---|---|
| INV-IATF-DOC-COV = 904 piezas wear='A' sin drawing | Reformular con `AND is_demo_data=0` en `engineering.die_components` | Si los 904 son seeds → 0 |
| INV-CAL-INSTR-MIN = 4 instrumentos faltantes | Reformular o aceptar (instrumentos físicos son hardware, no se "marcan" como seed igual) | Decisión Director |

### Tablas candidatas para V532+ (extender ADR-005)
- `engineering.die_components` (componentes troquel)
- `engineering.dies` (troqueles)
- `maintenance.calibration_instruments` (instrumentos)
- `commercial.customers` (clientes)
- `commercial.offers` (ofertas)
- `production.manufacturing_orders` (OFs)
- `quality.control_plans` (planes calidad)
- ... ~30-50 tablas operativas en total

Cada tabla con su UPDATE marcando lo real (que será nada o casi nada hasta que Pàver opere real).

### Trabajo restante (irreductible)
- **INV-NO-FREE-TEXT** = 43 columnas xxx_type/yyy_mode sin FK. Refactor zero-typing real (crear tabla maestra + FK por cada columna). No se cierra con flag — requiere arquitectura. Sesión V532+ dedicada.

---

## Pregunta clave Director (SÍ/NO)

**¿Aplicamos V528 + V530 + V531 ahora, y después extendemos is_demo_data a las 30-50 tablas (V532) para cerrar IATF-DOC-COV + CAL-INSTR-MIN?**

- SÍ → llegamos a 10/11 fails cerrados (queda solo NO-FREE-TEXT como deuda zero-typing real).
- NO → queda en 8/11 fails cerrados (las 3 deudas reales: IATF drawings + instrumentos + zero-typing).
