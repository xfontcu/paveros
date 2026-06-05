# 02-normas/ - Normas constitucionales seguridad

## Conjunto canonico de seguridad (raiz)

Las 7 normas de `F:\PaverOS\GrupoPaver\Normas\04-Seguridad-Compliance\`
(SSoT) estan replicadas en raiz de esta carpeta porque son las normas
DIRECTAMENTE clasificadas como seguridad por el Director:

| Archivo raiz | Origen canonico | Resumen |
|---|---|---|
| secrets_solo_director.md | Normas/04-Seguridad-Compliance/ | ACL Director-only `.secrets/` |
| claude_code_sin_admin_separation_of_duties.md | Normas/04-Seguridad-Compliance/ | Separation of duties Claude/Director |
| principio_staff_caja_cupula.md | Normas/04-Seguridad-Compliance/ | Cadena staff->caja->cupula obligatoria |
| zero_typing_constitutional.md | Normas/04-Seguridad-Compliance/ | Empleados NUNCA tipean codigo |
| is_demo_data_filter_real_users.md | Normas/04-Seguridad-Compliance/ | Usuarios reales no ven datos demo |
| adr005_fase3_funcional_test.md | Normas/04-Seguridad-Compliance/ | RLS+middleware+UI verificado E2E |
| claude_es_ia_local_interim.md | Normas/04-Seguridad-Compliance/ | Claude = IA local interim hasta Ollama mesh |

## Normas adicionales replicadas (2026-06-03)

Las siguientes normas viven canonicamente en otras carpetas de
`Normas/` pero impactan seguridad transversalmente. Estructura espejo
`from-<carpeta-origen>/` preserva el path origen reconstruible.

### from-00-Forma-de-Trabajar/

- `cero_parches.md` - Cero parches. Solucion de raiz.
- `check_mitocondrial_obligatorio.md` - 8 capas obligatorias pre/post cambio (incluye RLS, audit, concurrencia, datos).
- `leer_memoria_antes_cada_operacion.md` - Repaso MEMORIA antes de cada accion no trivial.
- `verificar_todo_nunca_inventar.md` - Verificar contra fuente autoritativa, nunca inventar.

### from-01-Filesystem-y-Datos/

- `nunca_borrar_mover_a_obsoleto.md` - Cero perdida historica. Audit forense.
- `dry_constitucional_no_duplicar.md` - Single source of truth FS + BD.
- `ownership-informacion-propietario-unico.md` - Cada dept dueno SU info; resto consulta.
- `powershell_ascii_puro_o_bom_utf8.md` - ASCII puro o BOM UTF-8 (evita corrupcion).

### from-02-Sistema-PaverOS/

- `alinear_con_enjambre_arquitectura.md` - Cada propuesta alineada con enjambre.
- `enjambre_mesh_aprendizaje_bidireccional_seguridad.md` - Mesh + threat intel + quarantine auto.
- `ia_secundaria_todas_cajas_tier_completo.md` - TIER 0+1 en TODAS las cajas. Resiliencia 100% offline.
- `system_mode_normal_definitivo.md` - NORMAL = operativo. IMPLEMENTACION = sandbox.
- `arquitectura_serve_produccion_nginx_nssm.md` - Nginx HTTPS+HTTP/2 + uvicorn singleton + NSSM.

### from-99-Decretos-Constitucionales/

- `constitucion_lectura_obligatoria.md` - CONSTITUCION_PAVEROS_OPERATIVA = lectura obligatoria cada sesion.

## Politica DRY vs replicacion al corpus seguridad

La SSoT vive en `F:\PaverOS\GrupoPaver\Normas\`. Esta replica al corpus
seguridad es **necesaria** porque el rag_pipeline solo indexa
`F:\PaverOS\GrupoPaver\llm-32b\conocimiento-hub\security\` y
`F:\PaverOS\GrupoPaver\docs\adr\` (variable CORPUS_ADICIONALES del
`rag_pipeline.py`). Sin replica, el modelo paverbd-security:8b no ve
estas normas en el contexto recuperado.

**Alternativa futura (TODO)**: anadir `F:\PaverOS\GrupoPaver\Normas\` a
CORPUS_ADICIONALES del rag_pipeline.py y eliminar replica
(consultar Director Xavier Fontcuberta antes).
