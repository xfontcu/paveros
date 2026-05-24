---
type: knowledge_base_index
category: recambios
quality_score: 5
human_validated: pending
date: 2026-05-16
session: c847b650-ff5a-412b-b1e4-c1f85a57355b
director_quote: "queremos mejorar PAverBD en PaverOS, vamos a continuar hablando de gestion de recambios"
fase_despliegue: 1
related: [[../ingenieria/README]], [[00_inventario_paverbd_actual]], [[01_modelo_conceptual]], [[02_disparadores_y_workflows]], [[03_motores_predictivos]], [[04_grietas_y_mejoras_paveros]], [[05_patrones_heredables]], [[06_decisiones_pendientes]]
---

# Gestión de Recambios — Corpus de conocimiento

**Núcleo Fase 1 del despliegue PaverOS.**

## Por qué este dominio es prioritario

Páver fabrica troqueles. Los troqueles tienen componentes que se desgastan. La **gestión correcta de recambios** determina:

- **Disponibilidad de la producción** (parada por falta de recambio = pérdida directa €)
- **Calidad de pieza estampada** (componente degradado → pieza fuera tolerancia → no conforme)
- **Coste real por golpe** (Motor HERMES depende de coste recambios reales)
- **Cumplimiento IATF 16949** (trazabilidad componentes obligatoria)
- **ROI del troquel** (afilar 3 veces un punzón vs comprar nuevo = decisión económica con datos)

**Disparadores activos hoy** (5):
1. **Mantenedor detecta fallo** (reactivo)
2. **Alarma IoT automática** (vibración, temperatura — bloqueado: telemetría no existe)
3. **Orden de producción** (auto-consume desde OT)
4. **Calendario preventivo** (golpes acumulados prensa — sin estacionalidad)
5. **Modelo predictivo IA** (MC-42 wear no-lineal + MC-43 reorder — esqueleto sin datos)

## Estado verificación (descubrimiento 2026-05-16)

**PaverBD ya tiene MUCHO implementado** (descubrimiento sorprendente):
- 15 tablas BD (`maintenance.*`, `engineering.*`, `quality.*`, `production.*`)
- 17 módulos backend en `app/api/routes/spare_parts/` con ~35 endpoints
- 2 motores predictivos (MC-42 wear, MC-43 reorder)
- 8 estados de ciclo de vida MC-17 immutable + append-only
- Smart-Coding V6.4 operativo
- Migraciones recientes 179, 179b, 179c, 180, 181 cerraron 7 GAPs

**Lo que NO está bien** (grietas reales):
- `grinding_offset` no existe (rectificados sin traza física)
- Min-Max stock estático (sin estacionalidad)
- Kiosk sin hardware Edge (latencia)
- `engineering.die_components.normalized_component_id` mayoritariamente NULL
- `master.normalized_components` con duplicación EN/ES (spring/muelle)
- Telemetría IoT vibración no existe (bloquea disparador #2)

## Documentos hijos de este README

| # | Documento | Contenido |
|---|---|---|
| 00 | [[00_inventario_paverbd_actual]] | Inventario verificado: tablas + backend + frontend + endpoints |
| 01 | [[01_modelo_conceptual]] | Smart-Coding V6.4 + 8 estados MC-17 + cuaderno vida instancia |
| 02 | [[02_disparadores_y_workflows]] | 5 disparadores + workflows end-to-end + estado actual cada uno |
| 03 | [[03_motores_predictivos]] | MC-42 wear no-lineal + MC-43 predictive reorder + Weibull |
| 04 | [[04_grietas_y_mejoras_paveros]] | 11 críticas Concilio 45 + 3 grietas reales + mejoras PaverOS |
| 05 | [[05_patrones_heredables]] | 3 patrones que PaverOS DEBE mantener |
| 06 | [[06_decisiones_pendientes]] | Preguntas abiertas que el Director debe responder |

## Estado validación humana

- [x] Inventario verificado por agente Sonnet (2026-05-16)
- [x] Análisis Destructivo Fase 02 leído por Opus (2026-05-16)
- [ ] Director valida punto por punto los 7 documentos
- [ ] Director responde Pregunta 1 (taxonomía + cobertura 8 estados MC-17)
- [ ] Director responde preguntas 06_decisiones_pendientes
- [ ] Diseño PaverOS para Fase 1 Recambios redactado como ADR formal

## Próximos pasos

1. Director revisa este README + 7 documentos hijos
2. Director responde Pregunta 1 (estados + taxonomía)
3. Director responde preguntas pendientes (al menos las 5 más críticas)
4. Opus redacta ADR PaverOS-Fase1-Recambios con visto bueno Director
5. Roadmap implementación (sprints) con dependencias

## Referencias críticas externas

- **`F:/PaverBD/production/docs/legacy/Documentacio/BIBLIA_MANTENIMIENTO_TROQUELES_V26_EXCELENCIA_ABSORUTA.md`** — fuente de verdad operativa (NO LEÍDA AÚN POR OPUS, pendiente)
- **`F:/PaverBD/production/docs/legacy/Knowledge_Base/01-Documentacio/Analisis_Destructivo/Fase_02_Recambios_Troqueles.txt`** — 11 críticas Concilio 45 (leída)
- **`F:/PaverBD/production/docs/legacy/Knowledge_Base/01-Documentacio/Especificaciones_Tecnicas/Spec_Recambios_Troqueles.txt`** — schema final v1.5 (pendiente lectura)
- **`F:/PaverBD/production/docs/motores/MC-17_ciclo_vida_componente.md`** — patrón heredable
- **`F:/PaverBD/production/docs/motores/MC-42_nonlinear_wear.md`** — motor predictivo
- **`F:/PaverBD/production/docs/motores/MC-43_predictive_reorder.md`** — reorder HITL
- **`F:/PaverBD/production/database/migrations/179*.sql`** + **`180_spare_lifecycle_blindaje.sql`** — últimas migraciones cierran 7 GAPs
