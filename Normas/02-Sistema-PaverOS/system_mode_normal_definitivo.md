---
name: feedback-system-mode-normal-definitivo
description: "Director 2026-06-01 PERMANENTE — NORMAL es el modo operativo definitivo aunque haya 0 operarios reales. IMPLEMENTACION = sandbox para pruebas con datos inventados. Aplica a recovery model, RLS, is_demo_data, auditoría."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 2fadb703-9d1e-4c3d-84bd-bafcd22c1841
---

# SYSTEM_MODE — interpretación constitucional (Director 2026-06-01 PERMANENTE)

**Regla**: `NORMAL` es el modo operativo definitivo de PaverOS, **independientemente** de si existen operarios reales en `box00_adn.staff` o filas reales en tablas de dominio. `IMPLEMENTACION` es exclusivamente un sandbox para pruebas y demos con datos inventados.

**Why**: el Director confirmó hoy (2026-06-01) tras informe de estado que detectó `state_mode=NORMAL` activo desde 2026-05-24 con 1 die real / 0 componentes reales / 1 usuario real (el propio Director). Director firma textualmente: "mantengo normal sin operarios, el modo implementación sirve para hacer pruebas de todo tipo con datos inventados".

Esto invalida la lectura previa de `feedback-is-demo-data-filter-real-users` y `paveros-recovery-model-strategy` que asumían "NORMAL implica operarios reales ≥ 1". La condición de paso a NORMAL **no es la presencia de operarios**, es una decisión del Director que activa:
1. Recovery model FULL (verificado activo)
2. Backup hourly log + daily encrypted (verificado activo)
3. RLS filtrado is_demo_data según rol/vista
4. Auditoría inmutable hash-chain
5. INV checks nocturnos
6. Workers compliance reales (EPI/calibración/BCP/hash-chain/PCF)

`IMPLEMENTACION` queda definido como:
1. Sandbox demo/test
2. Recovery model SIMPLE aceptable
3. `is_demo_data=1` permitido masivamente
4. dev-login disponible (rate-limited, kill switch)
5. Datos inventados sin pasar `audit_ledger` inmutable obligatorio

**How to apply**:
- No revertir a IMPLEMENTACION "porque no hay operarios"
- Mantener Recovery Model FULL + hourly log backup en NORMAL aunque la planta esté vacía
- En `dome_iam.users` el Director es el único usuario real; los 58 seeds @paver.es con `is_demo_data=1` son legítimos en NORMAL (Director los ve filtrados según norma `is_demo_data_filter_real_users`)
- En tablas de dominio (engineering.dies, die_components, work_orders): permitir 100% `is_demo_data=1` hoy. Los reales irán entrando.
- Pasar a IMPLEMENTACION sólo para sesiones explícitas de testing con borrado/recarga masiva
- Los workers Python + INV + Concilio + Cúpula corren igual en NORMAL aunque la operativa real esté vacía — el sistema vive solo

**Consecuencia para arquitectura enjambre**: las 88 cajas físicas + Hub pueden estar todas levantadas en NORMAL aunque ninguna tenga operarios reales todavía. La caja "vive" cuando arranca, no cuando entra el primer operario.

**Decisión Director firmada**: 2026-06-01 chat tras informe Sesión 2026-05-31 cierre 100% HEALTHY.

Ver también:
- [[feedback-is-demo-data-filter-real-users]] sigue vigente para FILTROS (Director real ve is_demo_data=0)
- [[paveros-recovery-model-strategy]] queda actualizado: trigger NORMAL ≠ presencia operarios
- [[paveros-arquitectura-enjambre-objetivo]] coherente — el enjambre vive en NORMAL aunque planta vacía
- [[constitucion-paveros-operativa]] §SYSTEM_MODE — actualizar checklist
