# Corpus seguridad - Hub PaverOS

Federa a las cajas departamentales via Flower/FedProx (ADR-036).
Las cajas leen via mesh + replican localmente en /conocimiento/security-local/.

## Estructura

| Subcarpeta | Contenido | Estado 2026-06-03 |
|---|---|---|
| 01-adrs/ | ADRs vinculantes (leidos canonicamente desde `docs/adr/`, NO duplicar) | README de referencia |
| 02-normas/ | Normas constitucionales seguridad (raiz: 7 04-Seguridad; from-XX: 14 trans-categoria) | 21 normas |
| 02-biblias-firmadas/ | Biblias V27 firmadas (Mantenimiento, Mecanizados, RRHH, Innovaciones Tecnicas) | 4 biblias |
| 03-threat-intel/ | Threat intelligence feeds (CVE relevantes, advisories MS/PostgreSQL/SQL Server) | 1 plantilla |
| 04-iocs/ | Indicators of Compromise (placeholder) | VACIO + README |
| 05-runbooks-incident/ | Procedimientos respuesta incidente (DR, nginx-prod-deploy) | 2 runbooks |
| 06-policies-lopd-gdpr/ | Politicas LOPD/RGPD + IATF + audit dossier | 1 dossier IATF |
| 07-cosign-keys/ | Claves publicas cosign (NUNCA privadas) | VACIO + README |
| 08-audit-rules/ | Reglas auditoria + auditorias forenses BD | 1 forense + README |
| 09-vulnerability-reports/ | Reportes vulnerabilidades historicos | 2 reportes + README |

## Modelo `paverbd-security:8b`

Base: granite3.1-dense:8b (fallback llama-guard3 / mistral:7b) + Modelfile en este corpus.
Tag: `paverbd-security:8b`
Proposito: deteccion anomalias mesh, validacion cosign, analisis IoC, respuesta incidente HITL.
Federacion: bidireccional Hub <-> cajas departamentales (Flower/FedProx ADR-036).

## RAG pipeline

El indexador `F:\PaverOS\GrupoPaver\Paver\Ingenieria\llm\rag_pipeline.py`
incluye CORPUS_ADICIONALES:

```python
CORPUS_ADICIONALES: list[Path] = [
    Path(r"F:\PaverOS\GrupoPaver\llm-32b\conocimiento-hub\security"),
    Path(r"F:\PaverOS\GrupoPaver\docs\adr"),
]
```

Para re-indexar tras anadir docs aqui (Director ejecuta):

```powershell
cd F:\PaverOS\GrupoPaver\Paver\Ingenieria
python llm\rag_pipeline.py --index
```

Verificar estadisticas post-index:

```powershell
python llm\rag_pipeline.py --stats
```

Smoke-test query seguridad:

```powershell
python llm\rag_pipeline.py --query "Cuando se aplica break-the-glass mesh-bound?" --top-k 5
```

## Memorias raiz aplicables

- feedback-secrets-solo-director (PERMANENTE).
- feedback-claude-code-sin-admin-separation-of-duties (PERMANENTE).
- feedback-arquitectura-serve-produccion-nginx-nssm.
- feedback-cero-parches (constitucional).
- feedback-nunca-borrar-mover-a-obsoleto (PERMANENTE).
- feedback-dry-constitucional-no-duplicar (PERMANENTE).
- feedback-leer-memoria-antes-cada-operacion (PERMANENTE).
- feedback-enjambre-mesh-aprendizaje-bidireccional-seguridad (PERMANENTE).
- feedback-ia-secundaria-todas-cajas-tier-completo (PERMANENTE).
- ADR-042 PATRON-4 Break-the-Glass mesh-bound single-use.
- ADR-042 PATRON-6 Director Override L7.
- ADR-043 auth 3 capas cascade.

## Cambios recientes

- **2026-06-03 (Sonnet-CC2)**: ampliacion corpus seguridad:
  - 14 normas trans-categoria replicadas a `02-normas/from-XX/`.
  - 1 audit forense seguridad copiado a `08-audit-rules/`.
  - 2 reportes vulnerabilidad copiados a `09-vulnerability-reports/`.
  - 1 runbook DR + 1 runbook nginx-prod copiados a `05-runbooks-incident/`.
  - 1 dossier IATF auditor externo copiado a `06-policies-lopd-gdpr/`.
  - 4 READMEs nuevos en `04-iocs/`, `07-cosign-keys/`, `08-audit-rules/`, `09-vulnerability-reports/`.
  - Manifest `MANIFEST.md` actualizado.
