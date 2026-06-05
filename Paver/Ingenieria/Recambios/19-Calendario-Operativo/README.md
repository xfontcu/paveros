# 19-Calendario-Operativo — Recambios / Ingenieria / Paver

## Actividades periodicas

| Actividad                              | Frecuencia       | Dia/Hora preferente   | Responsable             |
|----------------------------------------|------------------|-----------------------|-------------------------|
| Revision alertas stock IA              | Diaria           | 08:00                 | Tecnico Recambios       |
| Actualizacion forecasting Hadley-W     | Diaria (auto)    | 02:00 (worker)        | Sistema automatico      |
| Inventario ciclico clase A             | Mensual          | Ultimo viernes mes    | Tecnico Recambios       |
| Inventario ciclico clase B             | Trimestral       | Primer lunes trimestre| Tecnico Recambios       |
| Inventario general (total)             | Anual            | Enero                 | Resp. Recambios + Aux.  |
| Revision certificaciones proveedores   | Mensual          | Primer lunes          | Responsable Recambios   |
| Revision KPIs y reunion coordinacion   | Mensual          | Ultimo lunes          | Resp. Recambios + Jefe  |
| Revision BCP stock critico             | Mensual          | Primer viernes        | Resp. Recambios + Dir.  |
| Actualizacion know-how (nueva evidencia)| Trimestral      | A peticion            | Resp. Recambios + IA    |
| Auditoria interna IATF Recambios       | Anual            | Q3 (julio-sept)       | Calidad + Resp. Rec.    |

## Eventos de cierre de ejercicio

| Actividad                              | Mes    |
|----------------------------------------|--------|
| Valoracion stock a 31/12               | Enero  |
| Informe sostenibilidad anual (PCF/REACH/3TG/CBAM) | Febrero |
| Revision targets KPIs siguiente anio   | Enero  |
| Presupuesto recambios siguiente anio   | Octubre|

## Calendario BD

```sql
-- Proximas actividades recambios (30 dias)
SELECT ca.activity_name, ca.scheduled_date, ca.responsible_staff_id,
    ca.status, ca.notes
FROM operational.calendar_activities ca
WHERE ca.department_box_code = 'ING-RECAMBIOS'
AND ca.scheduled_date BETWEEN GETDATE() AND DATEADD(day, 30, GETDATE())
ORDER BY ca.scheduled_date;
```

## Alertas automaticas calendario

La IA genera recordatorios 2 dias antes de cada actividad periodica y los
registra en `ai.proposals` (tipo: CALENDAR_REMINDER) para notificar
al responsable via frontend.
