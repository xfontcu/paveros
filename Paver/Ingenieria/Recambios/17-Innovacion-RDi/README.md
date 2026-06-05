# 17-Innovacion-RDi — Recambios / Ingenieria / Paver

## Proposito

Identificar y madurar mejoras tecnologicas en la gestion y fabricacion de
recambios de utillajes. Vinculado al ciclo de aprendizaje del enjambre IA.

## Pipeline de innovacion

```
Idea (operario / IA / proveedor)
    |
    v
Registro en BD (innovation.ideas)
    |
    v
Evaluacion IA (viabilidad + ROI estimado)
    |
    v
Decision HITL (Director o Jefe Ingenieria)
    |
    v
Proyecto piloto (si aprobado)
    |
    v
Evaluacion resultados -> Incorporar a know-how (priority_rank actualizado)
```

## Ideas activas 2026

| Idea                                     | Estado      | ROI estimado        |
|------------------------------------------|-------------|---------------------|
| Coatings DLC para aluminio (vs TiAlN)    | EN PILOTO   | +20% vida util      |
| Manufactura aditiva punzones PAV-F (SLM) | EVALUACION  | -40% lead time      |
| Vision artificial inspeccion dimensional | PLANIFICADO | -60% tiempo inspeccion|
| Gemelo digital troquel (sim desgaste)    | CONCEPTO    | +30% precision predic.|
| Recuperacion piezas EDM (reparacion)     | EVALUACION  | -25% coste recambio |

## Know-how generado por RDi

Toda mejora validada se incorpora a `master.paver_know_how` con:
- `priority_rank = 1` si supera know-how previo
- `validated_date`, `validated_by_staff_id`
- `pilot_results_ref` (link a informe piloto)

## Aprendizaje federado IA

Los resultados de pilotos alimentan el corpus de paverbd-experts via
`federated-uploads/` (ver _IA-Local-Ingenieria/federated-uploads/README.md).

## Referencias

- `innovation.ideas`, `master.paver_know_how`
- project_paveros_paver_know_how_material_coating.md
- _IA-Local-Ingenieria/federated-uploads/README.md
