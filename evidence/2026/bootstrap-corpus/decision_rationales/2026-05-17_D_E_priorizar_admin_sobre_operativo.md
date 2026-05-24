---
type: decision_rationale
category: paveros_strategic
subcategory: orden_sprints
date: 2026-05-17
director_response: "acepto la D+E"
question: "¿Aceptas combinación D (priorizar admin > operativo) + E (timeline revisable) como recomendada por 8 de 13 expertos?"
decision: SPRINTS_D_E_ADMIN_PRIMERO_OPERATIVO_CON_HARDWARE
related: [[../../memory/feedback_zero_typing_constitutional]], [[2026-05-17_lanzar_sonnet_extension_dashboard]]
related_questions: P20 + P22 (cerradas con esta decisión)
---

# Decisión: D+E — Priorizar admin > operativo + timeline revisable

## Preguntas que cierra
- **P20** (¿Sprint 0 Hardware Edge antes de backend?)
- **P22** (¿Arrancar con dropdowns sin Hardware QR?)

## Concilio voto
8 de 13 expertos aprobaron D. 3 expertos aprobaron E (combinable).
Énfasis especial:
- **Rol 15 Gestión Cambio**: "NO mostrar kiosk a operarios sin hardware = no acostumbrar mal"
- **Rol 41 Arquitecto IA local**: "IA necesita datos LIMPIOS para entrenar bien"

## Respuesta Director
**"acepto la D+E"**

## Decisión vinculante

### Orden sprints PaverOS Fase 1 Recambios

1. **Sprint 1.1-1.8 BACKEND SQL** (master schemas, instances, calidad, stock, cross-empresa, consumibles/herramientas/utillajes, Zero-Typing, verificación) — desbloquear ya
2. **FRONTEND ADMIN** (dashboards Responsable Mantenimiento + Ingeniería + Calidad + IA proposals + cross-empresa loans) — paralelo a backend
3. **FRONTEND OPERATIVO PLANTA** (kiosk + escaneo + One-Click) — **ESPERA** hardware Edge confirmado

### Timeline
- Sprint backend + admin frontend: ~8 semanas (revisable)
- Hardware Edge compra + instalación: paralelo, gestión IT/Compras (CAPEX 5-15k€ tabletas industriales)
- Sprint operativo planta: cuando ambos confluyan

### Revisión periódica
Cada 8 semanas evaluar progreso real + ajustar prioridades. Punto de control.

## Justificación normas constitucionales

| Norma | Cómo se cumple |
|---|---|
| [[feedback-perfection-first]] | Operativo planta se hace bien UNA vez (no chapuza con dropdowns + refactor con QR) |
| [[feedback-zero-typing-constitutional]] | Admin con dropdowns SÍ cumple; kiosk operario con QR es la versión perfecta — la queremos desde día 1 en planta |
| [[feedback-ia-ubicua-aprendiendo]] | Rol 41: datos sucios al principio = paverbd-experts mal entrenado, sesgo permanente |
| [[normas-oro-paveros]] | "Automatización máxima — humano no puede errar" → kiosk con QR cumple mejor que dropdowns |
| [[feedback-paveros-vs-paverbd-constitutional]] | PaverOS = nueva BD, no parche — sprints ordenados como diseño limpio |

## Implicación operativa inmediata

### Lo que SÍ avanzamos ahora (sin esperar hardware)
- ✅ Backend SQL Sprint 1.1 (V001 listo, esperando firma+ejecución — P24 + P30)
- ✅ Backend SQL Sprints 1.2-1.8 (en cola)
- ✅ Frontend admin dashboard (Sonnet implementando ahora background)
- ✅ Frontend admin pantallas Calidad, Ingeniería, Responsable Mantenimiento (futuro)

### Lo que ESPERA hardware Edge
- ⏸ Frontend kiosk operario planta (`KioskSpareCheck` mejorado para escaneo QR)
- ⏸ Pantallas táctil grandes para tableta planta
- ⏸ Captura biométrica + geolocalización in-situ
- ⏸ Edge cache local + sincronización eventual

### Hardware Edge — acciones IT/Compras (paralelo)
- Investigar tabletas industriales con QR readers + bluetooth (Honeywell CT60, Datalogic Memor 11, Zebra TC22, etc.)
- Presupuesto + RFQ
- Plan despliegue planta (PoE switches si necesario)
- ETA estimada: 3-6 meses

## Decisiones derivadas

- Tareas #43 (Sprint 1.7 Zero-Typing) y kiosk frontend mueven a "sprint con hardware" en lugar de inmediato
- Cuando hardware llegue → Sprint operativo planta con sus propias decisiones (no hoy)

Ver también [[2026-05-17_lanzar_sonnet_extension_dashboard]], [[../../memory/feedback_zero_typing_constitutional]].
