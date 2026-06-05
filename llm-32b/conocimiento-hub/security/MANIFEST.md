# MANIFEST - Corpus paverbd-security:8b

**Generado**: 2026-06-03
**Autor**: Sonnet-CC2 bajo Director Xavier Fontcuberta
**Total archivos corpus (excl. READMEs)**: 31 documentos de contenido
**Tamano total corpus**: ~335 KB (sin DB vectorial)

## 0. Inventario completo

### Modelfile + READMEs (estructura)
- `Modelfile.paverbd-security` (3.7 KB) - SYSTEM prompt + parametros base granite3.1-dense:8b
- `README.md` (4.1 KB) - indice principal corpus
- `MANIFEST.md` (este archivo)
- `01-adrs/README.md` - politica DRY: ADRs viven en docs/adr/
- `02-normas/README.md` - indice normas raiz + from-XX/
- `04-iocs/README.md` - placeholder + politica IoC
- `07-cosign-keys/README.md` - placeholder + politica claves publicas
- `08-audit-rules/README.md` - politica + INV vigilancia
- `09-vulnerability-reports/README.md` - politica retention vulns

### 01-adrs/ (7 archivos legacy - DRY violation, ver README de la carpeta)
- ADR-005-doble-marca-seed-demo.md
- ADR-008-bd-perfecta-estrategia-calidad-integral.md
- ADR-013-portabilidad-paveros-todo-en-paveros.md
- ADR-029-matriz-replica-cross-caja.md
- ADR-030-hub-sync-service.md
- ADR-036-mesh-federated-learning-bidirectional.md
- ADR-037-bd-perfecta-consolidacion-2026-05-31.md

NOTA: estos archivos son copias antiguas. El rag_pipeline tambien lee
`docs/adr/` directamente. Movimiento a `obsoleto/` propuesto para
proxima sesion (consultar Director).

### 02-biblias-firmadas/ (4 biblias V27)
- BIBLIA_MANTENIMIENTO_TROQUELES_V27.md
- BIBLIA_MECANIZADOS_V27.md
- BIBLIA_RRHH_GESTION_TALENTO_V27.md
- BIBLIA_V27_INNOVACIONES_TECNICAS_BD_2026_05_12.md

### 02-normas/ raiz (7 normas 04-Seguridad-Compliance)
- secrets_solo_director.md
- claude_code_sin_admin_separation_of_duties.md
- principio_staff_caja_cupula.md
- zero_typing_constitutional.md
- is_demo_data_filter_real_users.md
- adr005_fase3_funcional_test.md
- claude_es_ia_local_interim.md

### 02-normas/from-XX/ (14 normas trans-categoria - ANADIDAS 2026-06-03)

from-00-Forma-de-Trabajar/ (4 archivos):
- cero_parches.md (3.0 KB)
- check_mitocondrial_obligatorio.md (3.7 KB)
- leer_memoria_antes_cada_operacion.md (3.5 KB)
- verificar_todo_nunca_inventar.md

from-01-Filesystem-y-Datos/ (4 archivos):
- nunca_borrar_mover_a_obsoleto.md (4.3 KB)
- dry_constitucional_no_duplicar.md (4.3 KB)
- ownership-informacion-propietario-unico.md (3.7 KB)
- powershell_ascii_puro_o_bom_utf8.md (3.3 KB)

from-02-Sistema-PaverOS/ (5 archivos):
- alinear_con_enjambre_arquitectura.md (2.8 KB)
- enjambre_mesh_aprendizaje_bidireccional_seguridad.md (5.7 KB)
- ia_secundaria_todas_cajas_tier_completo.md (7.5 KB)
- system_mode_normal_definitivo.md (3.4 KB)
- arquitectura_serve_produccion_nginx_nssm.md

from-99-Decretos-Constitucionales/ (1 archivo):
- constitucion_lectura_obligatoria.md (2.7 KB)

### 03-threat-intel/ (1 archivo)
- cve-templates-relevantes.md - plantilla STIX 2.1 + MISP

### 05-runbooks-incident/ (2 runbooks - ANADIDOS 2026-06-03)
- 2026-06-03-disaster-recovery-brief.md (5.8 KB) - DR brief + RTO/RPO
- nginx-prod-deploy.md (12.6 KB) - runbook deploy nginx HTTPS+HTTP/2

### 06-policies-lopd-gdpr/ (1 dossier - ANADIDO 2026-06-03)
- 2026-06-03-dossier-auditor-externo-iatf-recambios.md (12.2 KB) - dossier completo IATF 16949 + AIAG PPAP modulo Recambios

### 08-audit-rules/ (1 audit - ANADIDO 2026-06-03)
- 2026-05-24_forense_4_seguridad.md (28.6 KB) - forense 34 vectores + 6 grietas BD

### 09-vulnerability-reports/ (2 reportes - ANADIDOS 2026-06-03)
- 2026-04-20-VULNERABILITY_ASSESSMENT_CRITICAL_6_FINDINGS.md (17.4 KB) - 6 vulns CRITICAS frontend
- 2026-05-29-analisis-informe-externo-seguridad.md (9.0 KB) - analisis SQLi f-strings veredicto honesto

## 1. Resumen anadido 2026-06-03

| Categoria | Archivos | Tamano |
|---|---|---|
| 02-normas/from-XX/ | 14 | ~52 KB |
| 04-iocs/README | 1 | ~1 KB |
| 05-runbooks-incident/ | 2 | ~18 KB |
| 06-policies-lopd-gdpr/ | 1 | ~12 KB |
| 07-cosign-keys/README | 1 | ~1 KB |
| 08-audit-rules/ | 1 + README | ~30 KB |
| 09-vulnerability-reports/ | 2 + README | ~28 KB |
| **TOTAL** | **24** | **~146 KB** |

## 2. Comando re-index

Ejecutar tras incorporar nuevos documentos al corpus (Director ejecuta):

```powershell
cd F:\PaverOS\GrupoPaver\Paver\Ingenieria
python llm\rag_pipeline.py --index
```

Salida esperada:

```
=== RAG INDEX START ===
Indexando raiz: F:\PaverOS\GrupoPaver\llm-32b\conocimiento-hub\security
  indexado <archivos nuevos> -> N chunks
Indexando raiz: F:\PaverOS\GrupoPaver\docs\adr
=== RAG INDEX DONE ===
```

Verificacion estadisticas:

```powershell
python llm\rag_pipeline.py --stats
```

Smoke-test query post-index:

```powershell
python llm\rag_pipeline.py --query "Como aplicar break-the-glass mesh-bound?"
python llm\rag_pipeline.py --query "Que normas exigen separation of duties Claude vs Director?"
python llm\rag_pipeline.py --query "Cual es el procedimiento DR drill?"
```

## 3. Riesgos identificados (entrega 2026-06-03)

1. **DRY violacion en 01-adrs/**: 7 ADRs copiados aqui ya viven en
   `docs/adr/` que esta en CORPUS_ADICIONALES. Genera chunks
   duplicados en vector store, ruido en retrieval. Mover a obsoleto
   en proxima sesion (consultar Director).

2. **Normas SSoT vs replica**: las 14 normas anadidas a
   `02-normas/from-XX/` duplican contenido respecto a
   `F:\PaverOS\GrupoPaver\Normas\`. Alternativa preferida: anadir
   `Normas/` a CORPUS_ADICIONALES en rag_pipeline.py linea 44-47 y
   eliminar replica. Requiere aprobacion Director.

3. **04-iocs/ y 07-cosign-keys/ vacios**: estructura preparada pero
   sin contenido operativo. Hasta que el mesh detecte IoCs reales /
   se firmen claves cosign, no hay material para RAG aqui. Acceso a
   `.secrets/cosign/` requiere Director (separation of duties).

4. **Documentos sensibles excluidos**: NO se han copiado al corpus:
   - `F:/PaverOS/.secrets/*` (ACL Director-only).
   - Claves privadas cosign (`.priv`, `.pem PRIVATE`).
   - Hashes admin_credentials reales.
   - Backups BD (.bak, .mdf, .ldf).
   El forense_4_seguridad cita LOCATIONS de estos datos pero no su
   contenido - safe to include.

5. **Re-index timing**: ejecutar `--index` puede tardar varios minutos
   por consultar Ollama embedding (nomic-embed-text) para cada chunk
   nuevo (~24 archivos * ~3-5 chunks). Estimacion: 60-180s.
   No bloqueante - el indice es idempotente (mod_time + UNIQUE).

6. **Modelo paverbd-security:8b**: el SYSTEM prompt en Modelfile
   referencia ADRs (031, 033, 036, 042, 043) que ahora estan
   indirectamente accesibles via RAG. NO requiere reentreno del
   modelo - el RAG inyecta contexto en cada query.

## 4. Referencias

- `F:\PaverOS\GrupoPaver\Paver\Ingenieria\llm\rag_pipeline.py` - pipeline.
- `F:\PaverOS\GrupoPaver\docs\adr\ADR-036*.md` - federacion Flower/FedProx.
- `F:\PaverOS\GrupoPaver\docs\adr\ADR-042*.md` - 6 patrones mesh degraded.
- `F:\PaverOS\GrupoPaver\docs\adr\ADR-043-implementacion-auth-3-capas.md` - auth cascade.
- `F:\PaverOS\GrupoPaver\Normas\` - SSoT normas constitucionales.
