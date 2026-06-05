---
type: knowledge_base
category: ingenieria
subcategory: cara_1_oficina_tecnica
quality_score: 5
human_validated: true
date: 2026-05-16
session: c847b650-ff5a-412b-b1e4-c1f85a57355b
director_quote: "ingenieria tiene todas esas funciones"
functions_count: 26
mdct_explicit: 11
paver_generic: 15
related: [[README]], [[04_codificacion_MDCT]], [[05_workflow_diseno_troquel]], [[07_ia_local_aplicada]]
---

# Cara 1 — Oficina Técnica de Ingeniería

26 funciones de escritorio + CAD. Núcleo intelectual del Departamento.

## Funciones EXPLÍCITAS del MDCT (F1-F11)

Asignadas literalmente al "Departamento de Ingeniería de Páver" en el manual MDCT v6.3.

### F1 — Suministrar info para cotización (RFQ)
- **Sección MDCT**: 3.1, línea 111
- **Cita literal**: "el Departamento de Ingeniería suministrará toda la información disponible para realizar una cotización precisa"
- **Cuándo**: cliente OEM envía RFQ → Ingeniería complementa con info técnica + entrega a proveedor
- **Output**: dossier técnico para que proveedor pueda cotizar
- **IA aplicable**: extracción RFQ + autocompletar campos desde catálogo histórico
- **BD destino**: `commercial.quotations` (status: draft_rfq_enriched)

### F2 — Revisar y aprobar Layout
- **Sección MDCT**: 4.1, línea 126
- **Cita literal**: "deberá ser revisado y aprobado por el Departamento de Ingeniería de Páver"
- **Cuándo**: proveedor entrega Layout (diseño banda metálica) → Ingeniería valida
- **Criterios** (13 puntos MDCT): consumo material, sentido fibra, rigidez banda, centraje, distribución punzonado, garantía cotas, separación pieza/retal, caída retales, seguridad, características prensa, altura alimentación, colores RAL
- **Output**: aprobación firmada o devolución con cambios
- **IA aplicable**: checklist automatizado sobre Step + detección incumplimientos visuales (llama3.2-vision)
- **BD destino**: `engineering.die_revisions` con `change_type='layout_approval'`

### F3 — Aprobar críticas finales del Layout
- **Sección MDCT**: 4.1, línea 127
- **Cuándo**: tras revisión Layout, puntos críticos requieren aprobación adicional Ingeniería
- **Diferencia con F2**: F2 es aprobación inicial; F3 es aprobación de RESOLUCIONES de los puntos críticos

### F4 — Definir distancia entre cartelas (base cartelada)
- **Sección MDCT**: 4.3.3, línea 245
- **Cita literal**: "la distancia entre cartelas será definida por el Departamento de Ingeniería de Páver después de revisar el diseño y las especificaciones de la prensa"
- **Cuándo**: tras recibir specs prensa cliente
- **Cálculo**: depende de altura alimentación + tamaño troquel
- **IA aplicable**: cálculo geométrico paramétrico (no LLM) + sugerencia
- **BD destino**: `engineering.die_components` (componente "base cartelada")

### F5 — Determinar punzones con recubrimiento superficial
- **Sección MDCT**: 4.3.9, línea 293
- **Cita literal**: "El Departamento de Ingeniería de Páver determinará que punzones son los indicados para dicho recubrimiento"
- **Recubrimientos**: TiN (Nitruro Titanio), CrN (Nitruro Cromo), otros
- **Criterio**: durabilidad esperada × geometría × material chapa
- **IA aplicable**: RAG sobre histórico — "¿qué recubrimiento se usó en pieza similar con buen resultado?"
- **BD destino**: `engineering.die_components.surface_treatment` (NOT NULL para punzones)

### F6 — Autorizar bridas limitadoras en placa intermedia
- **Sección MDCT**: 4.3.19, línea 343
- **Cita literal**: "se tendrá que consultar al Departamento de Ingeniería de Páver"
- **Cuándo**: caso excepcional — el default es tornillos limitadores
- **IA aplicable**: detección automática en revisión planos cuando proveedor propone bridas

### F7 — Autorizar mata-fibras en dobleces
- **Sección MDCT**: 4.3.24, línea 365
- **Cita literal**: "el departamento de ingeniería de Páver lo autorice"
- **Cuándo**: dobleces de tolerancia ajustada (caso excepcional)
- **Función**: evitar efecto retorno chapa tras estampación

### F8 — Definir forma y contenido marcadores
- **Sección MDCT**: 4.3.29, línea 396
- **Cita literal**: "La forma y el contenido del marcador será definido por el Departamento de Ingeniería de Páver"
- **Marcadores**: referencia pieza + calendario (fecha fabricación)
- **IA aplicable**: generación borrador contenido + validación formato cliente

### F9 — Consensuar lista de recambios ⭐ NÚCLEO FASE 1
- **Sección MDCT**: 4.3.36, línea 420
- **Cita literal**: "Esta lista será consensuada con el Departamento de Ingeniería"
- **Cuándo**: tras recibir lista proveedor de piezas susceptibles desgaste
- **Output**: lista final firmada por ambas partes
- **IA aplicable**: propuesta IA basada en histórico averías similares + criticidad MDCT + tiempo reposición + coste
- **BD destino**: tabla nueva `engineering.spare_parts_consensus` (NO EXISTE, gap crítico)
- **IMPORTANCIA**: TODO EL DESPLIEGUE FASE 1 GIRA EN TORNO A ESTA FUNCIÓN

### F10 — Consensuar salida de retales y pieza
- **Sección MDCT**: 4.3.39, línea 440
- **Cita literal**: "serán consensuadas con el Departamento de Ingeniería de Páver"
- **Cuándo**: diseño sistema evacuación retales + extracción pieza acabada
- **Criterios**: gravedad + antirretorno + salida 100% pieza antes siguiente golpe

### F11 — Suministrar plano de pastillas de embridaje
- **Sección MDCT**: doc final, línea 487
- **Cita literal**: "Las pastillas de embridaje son un elemento stándard de Páver. El departamento de Ingeniería suministrará un plano de dichas pastillas"
- **Output**: plano CAD pastillas embridaje (estándar Páver, reutilizable)

## Funciones GENÉRICAS "Páver" (FA-FO) — Ingeniería las absorbe

Funciones que MDCT asigna a "Páver" genérico, confirmadas por Director como pertenecientes a Ingeniería.

### FA — Definir cantidad y distribución de placas matrices
- **Sección MDCT**: 4.3.7, línea 277
- **Cuándo**: revisión proyecto troquel
- **IA aplicable**: regla MDCT + simulación carga + sugerencia

### FB — Definir cantidad y posición de tornillos
- **Sección MDCT**: 4.3.28, línea 385
- **Cita**: "Páver se reserva el derecho de definir la cantidad de tornillos y la posición durante la revisión del proyecto"

### FC — Suministrar plano de topes alineación troquel-prensa
- **Sección MDCT**: 4.2.7, línea 195
- **Output**: plano CAD topes alineación (estándar Páver)

### FD — Suministrar plano de soporte detector de paso
- **Sección MDCT**: 4.2.7, línea 197
- **Output**: plano CAD soporte detector

### FE — Suministrar plano de engrasador de banda
- **Sección MDCT**: 4.2.7, línea 198
- **Output**: plano CAD engrasador

### FF — Suministrar specs cinta transporte
- **Sección MDCT**: 4.2.7, línea 202
- **Output**: especificaciones cinta para extracción pieza en prensa

### FG — Suministrar placa identificativa troquel
- **Sección MDCT**: 4.2.7, línea 204
- **Output**: placa remachada con: Referencia cliente, Referencia Páver, Denominación pieza, Ancho+paso banda, Espesor chapa, Cliente
- **BD destino**: `engineering.dies` debe tener todos estos campos NOT NULL

### FH — Autorización materiales no estándar
- **Sección MDCT**: 4.3.7, línea 273
- **Cita**: "Ocasionalmente se podrá utilizar otro material con la autorización por escrito del departamento"
- **Default**: acero 1.2379 templado revenido 60:62HRc
- **IA aplicable**: RAG sobre histórico aprobaciones similares + dictamen riesgo

### FI — Suministrar bobina/tira material para preserie proveedor
- **Sección MDCT**: 2.2, línea 104
- **Cita**: "Suministrar material al proveedor (en bobina o en tiras), para que pueda realizar pruebas del troquel"
- **Quién en Páver real**: ¿Compras? ¿Logística? Director confirmó que Ingeniería lo hace
- **Workflow**: Ingeniería coordina compra material + envío a proveedor

### FJ — Presenciar Buy Off en instalaciones del proveedor
- **Sección MDCT**: 2.2, línea 105
- **Cuándo**: cuando proveedor declara troquel listo
- **Output**: aprobación o devolución con acciones correctivas

### FK — Realizar preserie 2000 piezas en Páver con medios definitivos
- **Sección MDCT**: 2.2, línea 106
- **Quién en Páver real**: ¿Producción? Director confirmó que Ingeniería coordina/supervisa
- **Output**: piezas para estudios capacidad

### FL — Verificar troquel a la recepción
- **Sección MDCT**: 4.2.5, línea 185
- **Cita**: "A la recepción del troquel en Páver, se desmontará y se verificará"
- **Output**: si discrepancia → penalizar pago final
- **IA aplicable**: CV sobre fotos recepción vs BOM (gap detectado)

### FM — Estudios capacidad + dimensionales 5 piezas
- **Sección MDCT**: 5.1, línea 453
- **Cita**: "Estudios dimensionales y de capacidad de pieza"
- **Cálculo**: Cpk (índice capacidad proceso)
- **IA aplicable**: cálculo estadístico + reporte (qwen2.5-coder)

### FN — Mantener Check List MDCT
- **Sección MDCT**: línea 482, citado pero no localizado
- **PENDIENTE**: el "Check List" del manual debe existir como artefacto pero NO se ha encontrado
- **Acción**: buscar en F:/PaverBD/ o pedir al Director

### FO — Comunicar modificaciones cliente OEM
- **Sección MDCT**: 2.2, línea 99
- **Cita**: "Comunicar y distribuir posibles modificaciones acordadas con nuestro cliente"
- **Workflow**: Ingeniería recibe cambios OEM → distribuye a proveedor + departamentos internos

## Síntesis de la Cara 1

**Total funciones**: 26 (11 explícitas + 15 genéricas)
**Naturaleza**: escritorio + CAD + decisión técnica + coordinación
**Habilidades clave**: estampación, materiales, prensas, CAD 3D Step, ISO-2768, normalizados
**Software típico**: VISI (CAD), Step viewers, Excel cálculos, BD PaverOS
**Headcount estimado**: PENDIENTE pregunta al Director (probablemente 3-5 ingenieros senior para 3 empresas)

## Casos de uso IA en Cara 1

Ver [[07_ia_local_aplicada]] para mapa completo IA→tarea Cara 1.

Quick Wins principales:
- F9 lista recambios (NÚCLEO FASE 1)
- F2 aprobar Layout (checklist automatizado)
- F5 recubrimientos punzones (RAG histórico)
- FL verificar recepción (CV)
- FM estudios capacidad (cálculo automatizado)

## Gaps BD para Cara 1

Ver [[08_gaps_bd_ingenieria]].

Principal gap: tabla `engineering.spare_parts_consensus` NO existe → F9 (núcleo fase 1) no puede ejecutarse sin desarrollo.
