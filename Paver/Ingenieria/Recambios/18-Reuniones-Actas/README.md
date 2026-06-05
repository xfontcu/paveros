# 18-Reuniones-Actas — Recambios / Ingenieria / Paver

## Reunion periodica Recambios

| Reunion                              | Frecuencia  | Participantes             | Duracion |
|--------------------------------------|-------------|---------------------------|----------|
| Revision KPIs Recambios              | Mensual     | Resp. Recambios + Jefe Ing| 30 min   |
| Revision stock critico BCP           | Mensual     | Resp. Recambios + Director| 15 min   |
| Reunion coordinacion con Mantenimiento| Semanal    | Ambos responsables        | 20 min   |
| Revision proveedores (trimestral)    | Trimestral  | Resp. Recambios + Compras  | 60 min   |

## Plantilla acta de reunion

```
ACTA REUNION RECAMBIOS
Fecha: {{fecha}}
Tipo: {{tipo_reunion}}
Asistentes: {{lista_staff_ids}}
Moderador: {{moderador_staff_id}}

PUNTOS TRATADOS:
1. {{punto_1}}
   Decision: {{decision_1}}
   Responsable: {{staff_id}} | Plazo: {{fecha}}

2. ...

ACCIONES ABIERTAS PREVIAS:
{{lista_acciones_abiertas}}

PROXIMA REUNION: {{fecha_proxima}}
Firma moderador: {{firma_digital_rfid}}
```

Registro en BD: `governance.meeting_minutes` (campo type = 'recambios')

## Generacion asistida por IA

La IA-Local puede generar borrador de acta desde notas estructuradas del moderador.
Prompt: qwen2.5:7b con el template anterior como estructura.
HITL: moderador revisa y firma digitalmente antes de guardar en BD.

## Referencias

- `governance.meeting_minutes`
- `governance.action_items` (seguimiento acciones de reunion)
