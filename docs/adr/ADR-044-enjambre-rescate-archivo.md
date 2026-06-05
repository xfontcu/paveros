# ADR-044 — Rescate documental del enjambre y archivado del andamiaje

**Estado:** Accepted — Director Xavier Fontcuberta (2026-06-05)
**Relacionado:** ADR-043 (reorganización GrupoPaver, "una sola fuente de verdad")
**Decisión del Concilio:** 5/5 expertos → Opción C (rescate parcial). Voto unánime.

## Contexto

El árbol `enjambre/<empresa>/caja-NN/` existía en git HEAD (1256 archivos) pero estaba **borrado del working tree sin commitear** (parte de 3789 deletes pendientes en `master`) → divergencia HEAD ≠ disco. Hechos verificados (git + disco + SSMS, no relato):

- De los 1256 archivos, **1004 son `.gitkeep`** y **112 son README-plantilla** = **89% andamiaje vacío** que el propio `enjambre/README` declaraba "Poblado: pendiente expertos dominios".
- Solo **140 archivos** llevan contenido real, de los cuales **121 son únicos** (no existen en otra ruta): la Constitución, los **88 `MANIFEST.yaml`** (88 hashes distintos = contratos por-caja reales), las biblias `experts/` y el único piloto poblado, **caja-16 Recambios** (invariantes SQL, `rls_filters.sql`, config mesh, GDPR retention, firmas concilio).
- La **Constitución** (`CONSTITUCION_PAVER.md`, blob `e5456c28`) está en la lista de borrado en sus dos copias (`enjambre/` y `archive/`) → no estaba a salvo.
- **ADR-043** (ratificado 2026-06-02) dice literal: *«La dualidad anterior `enjambre/<empresa>/caja-NN/` se ELIMINA: el árbol nuevo es la única fuente de verdad»* y conserva el enjambre como **concepto** (mesh runtime + nodos departamentales reales), no como carpeta.
- Doctrina: carpetas = "vista física", **BD `PaverBD` = Source of Truth**; norma `dry_constitucional_no_duplicar`.

## Decisión

**Opción C — Rescate parcial.** Se descarta A (restaurar) por resucitar 1256 archivos mayormente vacíos y recrear el árbol dual prohibido por ADR-043. Se descarta B (borrar a ciegas) por empujar 121 artefactos únicos a un limbo solo-git.

1. **Rescatar desde git** (no desde disco, preservando hashes/procedencia) los 140 artefactos no-andamiaje a ruta canónica estable:
   - Constitución → `docs/constitucion/CONSTITUCION_PAVER.md`.
   - Los 88 manifests + caja-16 + biblias experts → `docs/enjambre-contracts/<ruta relativa>`.
2. **Archivar** los 1116 ficheros de andamiaje (borrado confirmado; recuperables del historial vía el tag/branch de punto de retorno).
3. **Declarar** en `docs/enjambre-contracts/INDEX.md` que es una **vista física ARCHIVADA**, no una fuente viva (BD = SoT) — para no recrear la duplicación un nivel más abajo.

## Reversibilidad y dual-check

- **Punto de retorno:** `git tag pre-enjambre-rescate-2026-06-05` + `git branch backup/enjambre-HEAD` (ambos en `ac79fc3`). Revertir: `git reset --hard pre-enjambre-rescate-2026-06-05`.
- **Gate de aceptación (verificado):** disco = 1 Constitución (hash `e5456c28…`) + 88 `MANIFEST.yaml` + caja-16 (5 invariantes); `enjambre/` ya no existe en disco; 0 `.gitkeep` rescatados; SSMS = `nexus.boxes` intacto (38 demo / 0 reales) — el rescate es **documental, no toca la BD**.

## Consecuencias

- ✅ SSoT documental preservado en ruta estable; un solo árbol en `master`; sin duplicación; sin autoengaño ("88 cajas" deja de fingirse).
- ⚠️ **Pendiente (no en este ADR):** 5 scripts backend (`constitucion.py`, `enjambre.py`, `metrics_prometheus.py`, `system_health_executive.py`, `mesh_peer_discovery.py`) referencian aún la ruta vieja `F:/PaverOS/enjambre/` (ya rota / no-op). Su actualización pertenece a la oleada de mesh y requiere autorización explícita (política "NO alterar Backend"). El enjambre como **concepto** (mesh runtime) sigue vivo en la BD (`nexus`/`dome_core`) y se retomará en su oleada.
