---
type: lessons_learned_index
date: 2026-05-16
session: c847b650-ff5a-412b-b1e4-c1f85a57355b
director_declaration: "queremos empezar de cero con PaverOS, la Bd actual tiene demasiados problemas"
---

# Lecciones Aprendidas — PaverBD como espejo de PaverOS

## Propósito

**PaverBD** (BD actual) será reemplazada por **PaverOS** (BD nueva desde cero). Antes de descartar PaverBD, extraemos lecciones:

- ✅ **Patrones que funcionaron** → PaverOS los hereda
- ❌ **Patrones que fallaron** → PaverOS los evita
- ⚠️ **Patrones ambiguos** → PaverOS decide caso por caso

Este corpus alimenta `paverbd-experts` (o `paveros-experts` si renombramos) para que cuando asista a PaverOS recuerde QUÉ NO HACER.

## Estructura

```
lessons_learned/
├── README.md                          # Este archivo (índice)
├── grietas_analisis_destructivo_feb2026/
│   ├── G1_1_duplicidad_clientes.md    # commercial.customers vs crm.customers
│   ├── G1_2_duplicidad_piezas.md      # engineering.products vs parts
│   ├── G1_3_identidad_debil_dms.md    # digital_assets.uploaded_by sin FK
│   ├── G1_4_drop_table_destructivo.md # 15_DEPLOY_PRODUCT_DMS DROP cascade
│   ├── G1_5_troquel_sin_pieza.md      # engineering.dies.part_uuid NULL
│   ├── G1_6_materia_prima_sin_supplier.md
│   ├── G1_7_schema_master_conflictivo.md
│   ├── G2_1_isla_crm_desconectada.md
│   ├── G2_2_email_sin_unique.md
│   ├── G2_3_sin_historial_cambios_crm.md
│   ├── G2_4_telefono_no_obligatorio.md
│   └── G2_5_pais_no_obligatorio.md
├── patrones_heredables/
│   ├── 7_leyes_proteccion_error_cero.md  # Heredar SIEMPRE
│   ├── procedimiento_cero_cero.md         # Heredar
│   ├── OF_como_eje_gravitacional.md       # Heredar
│   ├── motor_hermes_costing_dinamico.md   # Heredar
│   ├── cortex_bridge_visi_python.md       # Heredar
│   ├── token_de_vida_biometrico.md        # Heredar
│   ├── sondas_renishaw_autocorreccion.md  # Heredar
│   └── lights_out_mecanizado_24x7.md      # Heredar
├── patrones_ambiguos/
│   ├── smart_coding_v64.md                # ¿Heredar [A-Z][0-9]{3} o usar formato MDCT?
│   ├── codificacion_dual_paver_proveedor.md # Cómo reconciliar BD↔MDCT
│   ├── schema_ai_29_tablas.md             # ¿Heredar diseño o re-pensar?
│   └── dna_match_algoritmo.md             # ¿Reusable en PaverOS?
└── antipatrones_evitar/
    ├── 30_tablas_audit_paralelas.md       # Fragmentación audit
    ├── ai_copilot_audit_log_one_way.md    # Datos a Microsoft Azure cloud
    ├── 4_codificaciones_componentes.md    # 4 formatos divergentes
    ├── visi_file_path_sin_storage_uri.md  # Network path duro, no abstracted
    └── biblia_v26_no_implementada.md      # Doctrina sin código que la haga cumplir
```

## Reglas de uso

1. **Cada lección tiene 4 secciones**:
   - **Descripción**: qué se intentó
   - **Resultado**: qué pasó (con datos si los hay)
   - **Lección**: qué aprendemos
   - **Decisión PaverOS**: heredar / descartar / re-diseñar (con razón)

2. **Frontmatter**:
   ```yaml
   type: lesson_learned
   subtype: pattern_heredable | grieta | antipattern | ambiguo
   from: paverbd_v<NN>
   gravity: critical | high | medium | low
   paveros_decision: inherit | discard | redesign | pending
   ```

3. **Trazabilidad**: cada lección referencia archivos PaverBD originales (paths absolutos).

## Estado actual

- [x] Carpeta creada (2026-05-16)
- [ ] G1_1 a G2_5: 12 grietas Análisis Destructivo Feb 2026 — pendiente verificar cuáles siguen abiertas hoy
- [ ] 7 Leyes Protección — pendiente documentar
- [ ] OF eje gravitacional — pendiente documentar
- [ ] Smart-Coding V6.4 — pendiente decisión Director
- [ ] Antipatrones — pendiente identificar más

## Prioridad próxima sesión

1. Verificar BD actual: ¿las 7 grietas siguen abiertas o se resolvieron en V228-V248?
2. Documentar las 7 Leyes Protección como heredables PaverOS
3. Director decide ambigüedades (Smart-Coding V6.4, schema ai existente, dna_match algoritmo)

Ver también [[../README.md]] (bootstrap maestro), [[../../../../memory/feedback_paveros_vs_paverbd_constitutional.md]] (norma constitucional PaverOS≠PaverBD).
