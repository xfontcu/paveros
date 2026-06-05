# 10-Mejora-Continua — Recambios / Ingenieria / Paver

## Metodologias activas

| Metodologia | Uso en Recambios                                    | Referencia                    |
|-------------|-----------------------------------------------------|-------------------------------|
| Kaizen      | Mejoras continuas proceso alta/consumo/reposicion   | Kaizen-Log.md                 |
| 8D          | Analisis causas raiz no conformidades recambios     | 8D-Template.md                |
| PDCA        | Ciclos mejora KPIs Fill Rate y precision inventario | PDCA-Ciclos.md                |

## Log Kaizen activo

| ID      | Descripcion mejora                                     | Estado      | Impacto estimado    |
|---------|--------------------------------------------------------|-------------|---------------------|
| KZ-R001 | Reducir tiempo alta recambio de 15 a 5 min via IA      | EN CURSO    | -67% tiempo operario|
| KZ-R002 | Deduplicacion automatica mensual catalogo              | PLANIFICADO | -5% referencias dup |
| KZ-R003 | QR en todos los armarios almacen (ubicacion digital)   | PENDIENTE   | +10% fill rate      |
| KZ-R004 | Ajuste automatico stock_min trimestral via Hadley-W    | ACTIVO (V569)| -15% stock obsoleto|

## Plantilla 8D para No Conformidad Recambio

```
D1. Equipo: [staff_ids]
D2. Problema: [descripcion + datos cuantitativos]
D3. Contencion: [accion inmediata, fecha, responsable]
D4. Causa raiz: [5-Why o Ishikawa]
D5. Acciones correctoras: [lista con fechas]
D6. Implementacion: [evidencia en BD / fisico]
D7. Prevencion recurrencia: [cambio proceso/documento/constraint BD]
D8. Cierre: [verificacion eficacia, fecha, firma Responsable]
```

Registro en BD: `quality.eight_d_reports`

## PDCA — Ciclo Fill Rate

- Plan: objetivo 95% fill rate
- Do: ajuste stock_min con Hadley-Whitin, reducir lead time proveedor
- Check: query diaria `03-KPIs/README.md`
- Act: si <95% 2 semanas consecutivas: abrir 8D automaticamente (ai.proposals)

## Lecciones aprendidas

Cada no conformidad con impacto > 2 horas parada debe generar leccion aprendida
en `quality.lessons_learned` (campo: area = 'recambios').

## Referencias

- `quality.eight_d_reports`, `quality.lessons_learned`
- `quality.kaizen_log`
- feedback_cero_parches.md — solucion raiz siempre
