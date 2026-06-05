---
type: decision_rationale
category: paveros_strategic
subcategory: kickoff
date: 2026-05-16
director_response: "vamos a empezar a construir toda la bd ahora ya"
question_context: "¿Empezamos PaverOS Recambios con dropdowns sin esperar hardware QR?"
decision: KICKOFF_INMEDIATO_PAVEROS_CAMINO_B
related: [[../../memory/feedback_paveros_vs_paverbd_constitutional]]
---

# Decisión: Kickoff inmediato construcción PaverOS

## Pregunta original (Camino A vs B)
"¿Empezamos a construir PaverOS Recambios YA usando dropdowns/autocomplete, sin esperar a que llegue el hardware QR?"

## Respuesta Director
**"vamos a empezar a construir toda la bd ahora ya"**

## Decisión vinculante

PaverOS arranca **YA** con **Camino B**:
- ✅ Empezamos construcción BD inmediatamente
- ✅ UI con dropdowns/autocomplete (Zero-Typing cumplido sin hardware QR)
- ✅ Hardware QR llegará después, sin bloquear desarrollo
- ✅ Cuando hardware llegue, UI muta de dropdown a QR scan sin cambiar BD

## Implicaciones inmediatas

### Cambio de modo de trabajo
- **Antes**: conversación + bootstrap documentation
- **Ahora**: implementación SQL + bootstrap se llena con artefactos generados

### Patrón OPUS / SONNET / HAIKU activado
Según [[reference-reglas-sistema-paver]]:
- **OPUS (yo)**: análisis arquitectónico + redacción ADR + diseño schema
- **SONNET**: implementación SQL real (migrations, triggers, SPs)
- **HAIKU**: orquestación verificación + tests + checklist Frontend

### Disponibilidad técnica verificada
- `.dev_unlocked` existe en F:/PaverBD → puedo escribir en:
  - `F:/PaverBD/production/database/migrations/`
  - `F:/PaverBD/production/backend/app/config.py`
  - `F:/PaverBD/production/backend/app/services/`
  - `F:/PaverBD/production/backend/app/api/routes/`

### Material disponible para arrancar
**21 decisiones cerradas hoy** sobre dominio Recambios:
1. 8 estados ciclo vida MC-17 (heredar)
2. 4 categorías formales (recambio/consumible/herramienta/utillaje)
3. Cada categoría su ciclo
4. Utillaje vinculado vida pieza + retirada auto
5. Consumibles directos lote fabricante + indirectos lote compra
6. Herramientas 3 estados (comprado/afilado/desechado)
7. Stock agregado + preparado individual
8. Consumibles 4 estados
9. Auto-scrap si current_length < minimum_safe
10. Quality_Hold default todo recambio nuevo
11. Quality_Hold también consumibles directos + herramientas calibre + utillajes
12. Regrind bloquea sin medición
13. manufacturer_id NOT NULL desde día 1
14. Certificado calidad obligatorio externos
15. Tabla reconciliación Smart-Code ↔ MDCT
16. Min-Max manual responsable mantenimiento troqueles
17. Préstamo cross-empresa permitido
18. Fecha límite devolución obligatoria
19. IA sugiere intercambiabilidad + Ingeniería aprueba
20. Zero-Typing constitucional (norma global)
21. Bloqueo + escalado automático si dato faltante

→ **MATERIAL SUFICIENTE para redactar ADR-PaverOS-Recambios-001**

## Próximos pasos (orden propuesto)

1. **Aclarar alcance**: ¿solo Fase 1 Recambios o todos los dominios en paralelo? (próxima pregunta SÍ/NO)
2. **Redactar ADR-PaverOS-Recambios-001** con las 21 decisiones formalizadas
3. **Director firma textualmente** el ADR (norma [[feedback-firma-textual]])
4. **Sonnet implementa migración** (script SQL completo) tras firma
5. **Haiku valida** SSMS + Frontend tras implementación
6. Iteración

## Restricciones recordatorio

- [[feedback-paveros-vs-paverbd-constitutional]]: PaverOS = NUEVA BD, NO parchea PaverBD
- [[feedback-perfection-paveros]]: perfección > velocidad
- [[feedback-explorar-corpus-existente]]: barrido antes de proponer (ya hecho hoy)
- [[normas-oro-paveros]]: automatización máxima + HITL siempre
- [[feedback-zero-typing-constitutional]]: dropdowns/QR, nunca texto libre
- [[reference-reglas-sistema-paver]]: 8 SSMS + 4 Frontend checks antes de "completado"

## Bootstrap continúa

Aunque ahora se construya SQL, el bootstrap `F:/PaverBD/production/ai/bootstrap/` sigue creciendo con:
- Cada ADR formal escrito
- Cada decisión Director adicional
- Cada lección al implementar
- Cada few-shot ejemplar

Cuando paverbd-experts pueda correr → tendrá corpus rico de PaverOS desde su nacimiento.

Ver también [[../knowledge_base/recambios/]] (todo el corpus Recambios), [[../../memory/MEMORY.md]] (índice memorias).
