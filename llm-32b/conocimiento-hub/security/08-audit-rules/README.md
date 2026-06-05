# 08-audit-rules/ - Reglas auditoria + auditorias forenses

Esta carpeta consolida:

1. Reglas INV (business_invariants) categoria security.
2. Auditorias forenses ejecutadas sobre la BD (modalidad solo hallazgos).
3. Reportes drift / data-quality relevantes a seguridad.

## Contenido actual (2026-06-03)

| Archivo | Fecha | Resumen |
|---|---|---|
| 2026-05-24_forense_4_seguridad.md | 2026-05-24 | 34 vectores atacados. 6 grietas: 102 SQL_LOGIN sin justificar, dome_sec.admin_credentials NO bcrypt, resilience_tokens "AAAAA", 0 Always Encrypted, 9 tablas PII sin masking, backups historicos no cifrados. |

## Auditorias canonicas en docs/adr/ + audits/

Los siguientes documentos NO se copian aqui (DRY constitucional) pero
estan indexados al RAG porque `docs/adr/` esta en CORPUS_ADICIONALES
del rag_pipeline:

- `audits/2026-05-29-analisis-informe-externo-seguridad.md` (analisis SQLi f-strings)
- `audits/2026-05-29-concilio-46-expertos-enjambre.md`
- `audits/2026-06-03-data-quality-audit-gaps.md`

## Invariantes activas a vigilar (seleccion)

- INV-018 pseudonimizacion staff.id preservado.
- INV-DOC-100 documentos críticos firmados cosign.
- INV-FK-TRUST FKs todos TRUSTED post-NOCHECK.
- INV-MESH-BTG-SINGLE-USE Break-the-Glass nonce_uuid unico.
- INV-MESH-IOC-PROPAGATION IoC propagacion <30s.
- INV-RLS-BLOCK RLS bloquea cross-tenant.
- INV-POOL-NO-ZOMB pool watchdog mata threads >60s.

Detalle completo en `compliance.business_invariants` BD.

## Referencias

- ADR-005 RLS doble marca seed/demo.
- ADR-008 BD perfecta estrategia calidad integral.
- ADR-033 OWASP A1-A10 + DR drill.
- ADR-038 audit-readiness automotive spares.
