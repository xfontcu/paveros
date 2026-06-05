# Contratos del Enjambre — ARCHIVO (vista física)

> ⚠️ **Esto es una vista física ARCHIVADA, NO una fuente de verdad viva.**
> La **BD `PaverBD` es el único Source of Truth (SoT)**. Estos ficheros son los artefactos rescatados del árbol `enjambre/` (que vivía en git HEAD y fue archivado por **ADR-044**, ratificando **ADR-043**). No poblar, no editar como SoT, no tratar como estructura runtime.

## Qué contiene

Rescatado desde git (hashes preservados) el 2026-06-05:

- **88 `MANIFEST.yaml`** — contratos por-caja (numero, slug, empresa, tier, compliance, hardware H3, canales NATS, firma director). 88 hashes distintos = contratos reales, no plantilla.
- **`paver/caja-16-recambios/`** — el único piloto realmente poblado: 5 invariantes SQL (`INV-CAJA-16-AUDIT-CHAIN`, `LOT-TRACEABILITY`, `REORDER-CADENCE`, `SMART-CODE`, `WEAR-A-STOCK`), `config/` (`rls_filters.sql`, `feature_flags.yaml`, `db_replica.conf`, `runtime.env.template`), `canales-mesh/` (`peers_authorized.json`, `quarantine_rules.yaml`, `federated_learning_role.yaml`), `datos-locales/gdpr_retention_policy.yaml`, `experts/concilio-firmas.yaml`, runbooks.
- **`*/experts/`** — copias de las biblias de dominio (V26 + Caja08_GMAO) que cada caja referenciaba.
- La **Constitución** vive aparte en [`../constitucion/CONSTITUCION_PAVER.md`](../constitucion/CONSTITUCION_PAVER.md).

## Qué NO contiene (archivado, no rescatado)

1004 `.gitkeep` + 112 README-plantilla = el andamiaje vacío del árbol objetivo H3 (89% del total). Recuperable del historial: `git show pre-enjambre-rescate-2026-06-05:enjambre/...`.

## El enjambre como concepto

El **mesh/enjambre como sistema** (Hub-Cajas, propagación, federated learning) sigue siendo objetivo vivo, pero su estado real vive en la **BD** (`nexus.boxes`, `dome_core.*`) — hoy 38 cajas demo / 0 reales. Ver ADR-025/036/043/044.
