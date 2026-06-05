# 01-adrs/ - ADRs viven en docs/adr/ (DRY constitucional)

Los ADRs vinculantes para seguridad NO se copian aqui. Viven canonicamente en
`F:\PaverOS\GrupoPaver\docs\adr\` y el indexer RAG (`rag_pipeline.py`) los lee
directamente desde ahi como corpus adicional.

ADRs aplicables a seguridad:
- ADR-005 RLS doble marca (engineering + GDPR)
- ADR-025 enjambre Hub-Cajas air-gapped
- ADR-029 matriz replica cross-caja
- ADR-030 Hub Sync Service
- ADR-031 TDE backup + cert distribution (cosign)
- ADR-033 OWASP A1-A10 + DR drill
- ADR-036 mesh federated learning bidireccional
- ADR-042 mesh degraded-mode + offline outbox (6 patrones canonicos)
- ADR-043 reorganizacion GrupoPaver + auth 3 capas

Las copias previas en esta carpeta (2026-06-02 mañana) fueron movidas a
`D:\PaverBD\PaverOS\historico\2026-06-02-pre-grupopaver-reorg\from-F-PaverOS\IAs-Locales-corpus-security-adrs-duplicados\`
por violar DRY constitucional. Detectado por Sonnet B en validacion RAG.

Norma aplicable: [[feedback-dry-constitucional-no-duplicar]] - una sola fuente
de verdad, el resto consulta.
