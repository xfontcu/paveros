---
type: knowledge_base
category: recambios
subcategory: decisiones_pendientes
quality_score: 5
human_validated: false
date: 2026-05-16
purpose: "Lista de preguntas que el Director debe responder antes de redactar ADR PaverOS-Recambios"
related: [[README]], [[01_modelo_conceptual]], [[04_grietas_y_mejoras_paveros]]
---

# Decisiones pendientes Director — PaverOS Recambios

Preguntas abiertas que necesitan respuesta del Director antes de redactar ADR formal.

## Bloque A — Taxonomía y estados

### A.1 — Distinción operativa Recambio / Consumible / Herramienta / Utillaje ✅ RESUELTO 2026-05-16

**Director respondió: SÍ** — 4 categorías formales en BD PaverOS.

Ver [[../decision_rationales/2026-05-16_taxonomia_4_categorias]].

### A.2 — Cobertura 8 estados MC-17 vs realidad ✅ RESUELTO 2026-05-16

**Director respondió: SÍ** — los 8 estados cubren toda la realidad. PaverOS hereda MC-17 sin modificaciones.

Ver [[../decision_rationales/2026-05-16_estados_ciclo_vida_recambio]].

### A.3 — Regla de desecho
- ¿Cuándo se decide "este punzón se desecha"?
  - ¿N afilados máximo? (¿N=3? ¿5? ¿10?)
  - ¿Medición concreta (current_length < minimum_safe)?
  - ¿Decisión humana subjetiva?
  - ¿Combinación?
- ¿Quién tiene autoridad de scrap?
  - ¿Mantenedor solo? ¿+ Calidad? ¿+ Ingeniería?

## Bloque B — Smart-Coding

### B.1 — Reconciliación Smart-Code BD ↔ MDCT contractual
- Smart-Code BD: `[A-Z][0-9]{3}` (ej: P101)
- MDCT contractual: `POSICIÓN-TROQUEL-REVISIÓN-LOTE` (ej: 3120-2251-01-A025)
- ¿Crear tabla `master.code_translations` o un campo computed que genere ambos?
- ¿Quién es responsable de mantener la traducción consistente?

### B.2 — Sub-lotes para afilados parciales (Rol 26)
- Si un componente tiene 3 afilados parciales, ¿es el mismo "ítem" o son 3 estados?
- Smart-Code se mantiene pero `grinding_offset_mm` cambia → ¿es suficiente o necesitamos sub-lote?

## Bloque C — Origen y proveedor

### C.1 — manufacturer_id obligatorio (Rol 29)
- ¿Todo recambio debe tener `manufacturer_id` desde día 1 (obligatorio NOT NULL)?
- ¿O permitir NULL transitorio mientras se completa?
- ¿`master.suppliers` cubre tanto internos (Páver/Relem/Fontime fabrica) como externos (Dayton, Fibro, Misumi) o necesitamos dos tablas?

### C.2 — Certificados IATF obligatorios
- ¿Todo recambio externo requiere certificado adjunto? (sí según IATF)
- ¿Interno también? (lógicamente sí, autocontrol Páver)
- ¿Tipo certificado mínimo: material? dureza HRC? tratamiento térmico?

## Bloque D — Quality Hold

### D.1 — Default Quality_Hold (Rol 24)
- ¿Estado `quality_hold` por defecto al recibir/fabricar?
- ¿Quién libera? (Rol 24 IATF o Rol 8 Calidad o ambos)
- ¿TR_PreventUnsafeInstallation bloquea install si `quality_hold` activo?

### D.2 — Excepciones
- ¿Casos donde se acepta usar sin Quality_Hold previo? (ej: tornillería estándar M8 calidad 8.8)
- ¿Definir whitelist por categoría?

## Bloque E — Intercambiabilidad

### E.1 — Mantener tabla cross-troquel + workflow aprobación
- `engineering.component_interchangeable` creada mig179
- ¿La usamos en PaverOS heredándola o re-diseñamos?
- ¿Permitir IA proponer candidatos por similaridad dimensional (Qdrant embeddings)?

### E.2 — Cross-empresa
- ¿Una empresa (Páver) puede usar componente de troquel de otra empresa (Relem) del mismo Grupo?
- ¿Esto requiere RLS especial? (probablemente sí — Ingeniería es compartida pero stock no)

## Bloque F — Min-Max dinámico

### F.1 — Integración Motor 13 estampación dinámica
- ¿Vincular `spare_part_minimum_stock` con forecast golpes próximos 30 días?
- ¿Forecast viene de Comercial (OF previstas) o de planning Producción?
- ¿Qué peso tiene la estacionalidad histórica vs el forecast actual?

### F.2 — Quién decide Min-Max
- Hoy: ¿Mantenimiento? ¿Logística? ¿Compras?
- ¿IA propone + 1 humano firma o requiere consensus de varios roles?

## Bloque G — Hardware Edge planta (CRÍTICO)

### G.1 — Sprint 0 hardware
- ¿Cuándo arranca el sprint hardware Edge?
- Componentes necesarios:
  - QR readers (¿modelo? Honeywell, Datalogic, Zebra?)
  - Bluetooth en tabletas
  - Edge gateway con caché local stock crítico
  - Sincronización eventual con BD central
- ¿Presupuesto disponible?
- ¿Quién implementa? (¿IT interno? ¿integrador externo?)

### G.2 — Sin Edge, PaverOS recambios NO puede arrancar
> Rol 15: *"Si matricero rellena 10 campos, no lo hará. El sistema morirá por falta de datos reales."*

¿Confirmas que Sprint 0 Edge hardware es prerequisito ANTES de cualquier desarrollo backend nuevo?

## Bloque H — Motores predictivos

### H.1 — Calibración MC-42 con datos reales
- ¿Cuándo se desplegará telemetría IoT (vibración, temperatura, lubricación)?
- ¿Quién es responsable de la calibración modelo?

### H.2 — Política auto-aprobación
- ¿Hay casos donde el HITL es overkill?
  - Ej: stock crítico (level < 1) + bajo coste (< 50€) → auto-orden?
  - Ej: consumible estándar (tornillo M8) → auto-orden?

### H.3 — Roles HITL reorder
- Hoy: Roles 9 + 25 + 27 validan draft PO
- ¿Es el orden correcto? ¿Falta Rol 21 (Finanzas)?
- ¿Quórum: los 3 obligatorios o 2 de 3?

## Bloque I — Cross-empresa

### I.1 — RLS asimétrico
- Stock recambios: propio por empresa (Páver/Relem/Fontime)
- Catálogo Smart-Code: compartido (Ingeniería)
- ¿Cómo modelar? (ver [[../ingenieria/00_modelo_organizativo]] modelos A/B/C/D)

### I.2 — Préstamos entre empresas
- ¿Páver presta a Relem un punzón crítico cuando rotura?
- ¿Cómo se registra (estado `lent` + FK empresa destino)?
- ¿Devolución obligatoria o transferencia stock?
- ¿Coste interno entre empresas?

## Bloque J — Documentos legacy

### J.1 — Estado de las 11 críticas Concilio Feb 2026
Verificar cuáles de las 11 críticas de [[04_grietas_y_mejoras_paveros]] siguen abiertas tras V228-V248:
- ¿`grinding_offset` se añadió?
- ¿Quality_Hold por defecto se implementó?
- ¿manufacturer_id obligatorio se forzó?
- ¿Edge caching se desplegó?
- ¿Min-Max dinámico se integró con Motor 13?

### J.2 — BIBLIA_MANTENIMIENTO_TROQUELES_V26 (PENDIENTE LEER)
Documento crítico no leído aún por Opus. ¿Director quiere que se lea ahora o esperar próxima sesión?

### J.3 — Spec_Recambios_Troqueles.txt v1.5 (PENDIENTE LEER)
Schema final v1.5 con `locations`, `scrap_reasons`, `authorized_inspectors`, triggers. ¿Leer ahora o esperar?

## Priorización Director

Para no abrumar al Director, le proponemos responder por **bloques temáticos**:

| Sesión | Bloques |
|---|---|
| Esta (#1) | A (taxonomía + estados) + D (Quality Hold) |
| Próxima (#2) | B (Smart-Coding) + C (origen proveedor) |
| Siguiente (#3) | E (intercambiabilidad) + F (Min-Max dinámico) |
| Siguiente (#4) | G (hardware Edge) + H (motores predictivos) |
| Siguiente (#5) | I (cross-empresa) + J (docs legacy) |

O **al ritmo que prefiera** — esta lista es referencia, no agenda rígida.

Ver también [[../../sessions/2026-05-16_opus_session.md]] (sesión origen), [[04_grietas_y_mejoras_paveros]] (qué corregir).
