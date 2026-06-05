# Runbook — Stock crítico componente wear_class A

**Severidad**: P1 — riesgo parada producción
**ISO 22301 §8.4**: BCP componentes críticos
**Última revisión**: 2026-05-30 por Experto 19 Recambios + 11 ISO 22301

## Trigger

Worker `bcp_health_monitor` (Worker 18) detecta:
- `current_stock < safety_stock` AND `wear_class IN ('A','B')`
- Crea action_item P0 con component_id + supplier_id + lead_time

## Acción inmediata Caja-16 (primeros 30min)

1. Confirmar criticidad (NO automation false positive):
   - Verificar consumo último mes (¿se está consumiendo realmente?)
   - Verificar predicción `paverbd-wear-prediction` (¿inminente fallo?)

2. Si criticidad confirmada:
   - Generar reorder draft URGENTE via caja-05 Compras
   - Marcar `priority = urgent` + `override_normal_lead_time = true`

3. Cross-validate stock con caja-19 GMAO-Utillaje:
   - ¿Hay componente equivalente en stock que pueda reutilizarse?
   - ¿Hay componente en proceso (in_rework) próximo a estar listo?

## Escalada caja-05 Compras

4. caja-05 recibe reorder draft → consulta supplier_kraljic_matrix (V595)
5. Si supplier BOTTLENECK → contactar Director (>5k€ override)
6. Si supplier STRATEGIC → negociar acelerar (relación long-term)
7. Si supplier alternative disponible → considerar splitting orden

## Acciones BCP (si lead time > 14 días)

8. Caja-08 GMAO debe priorizar mantenimiento preventivo del troquel
   para extender vida útil del componente actual
9. Caja-10 Producción evalúa si planificación puede aplazarse
10. Director ROL47 decide si:
    - Aceptar riesgo parada producción
    - Activar supplier alternativo (cualificación rápida via caja-26 auditor)
    - Modificar diseño componente via caja-15 Ingeniería (sustitución)

## Sin Hub (degraded)

Si Hub down + stock crítico → caja-16 emite alerta directa via mesh peer-to-peer:
- Push `recambios.reorder-urgent.>` a caja-05
- caja-05 procesa local sin esperar Hub aprobación
- Audit ledger LOCAL (sync cuando Hub up)

## Post-resolución

- Análisis: ¿por qué stock cayó por debajo de safety?
  - ¿`safety_stock` mal calibrado?
  - ¿Consumo anómalo no anticipado?
  - ¿Lead time supplier degradado?
- Ajustar parameters: `safety_stock` recalculation cada 6 meses (Lean Manufacturing)
- Actualizar `wear_class` si el componente se está consumiendo más rápido
- Lección aprendida → `compliance/incidents/<date>-stock-critico.md`

## Compliance

- IATF 16949 §6.1.2.3 análisis riesgos cadena suministro
- ISO 22301 §8.4 plan continuidad operativa
- VDA 2 PPAP trazabilidad sustitución urgente
