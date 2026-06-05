# 05-Calidad-Compliance — Recambios / Ingenieria / Paver

## Marco normativo aplicable

| Norma / Standard          | Aplicacion en Recambios                               | Estado        |
|---------------------------|-------------------------------------------------------|---------------|
| IATF 16949:2016           | Gestion proveedores, PPAP, trazabilidad recambios     | Activo        |
| ISO 9001:2015             | Control documentacion, auditoria interna              | Activo        |
| ISO 14001:2015            | Aspectos ambientales recambios (residuos, coating)    | Activo        |
| PPAP V632                 | Aprobacion nuevos recambios criticos                  | Implementado  |
| MSA V635                  | Analisis sistema medicion para inspeccion recambios   | Implementado  |
| DFMEA                     | AMFE de diseno para recambios fabricados (PAV-F)      | Activo        |
| PFMEA V616                | AMFE de proceso fabricacion recambios                 | Implementado  |
| Safe Launch V614          | Lanzamiento controlado nueva referencia               | Implementado  |

## Documentos de calidad

| Documento                            | Archivo                              |
|--------------------------------------|--------------------------------------|
| Politica calidad recambios           | Politica-Calidad-Recambios.md        |
| Criterios PPAP recambios criticos    | PPAP-Criterios-Recambios.md          |
| Plan MSA medicion dimensional        | MSA-Plan-Recambios.md                |
| Checklist Safe Launch nuevo recambio | Safe-Launch-Checklist.md             |

## Criterios is_critical para recambios

Un recambio es CRITICO (is_critical = 1) si cumple cualquiera de:
- Es componente de corte activo en troquel de produccion en serie
- Su rotura para la linea de produccion > 2 horas
- Lead time proveedor > 15 dias laborables
- No tiene proveedor alternativo homologado

Los recambios criticos requieren PPAP aprobado antes de primer uso en produccion.

## Referencia BD

```sql
-- Recambios criticos sin PPAP aprobado (no conformidad)
SELECT sp.paver_code, sp.description_es, sp.is_ppap_approved
FROM recambios.spare_parts sp
WHERE sp.is_critical = 1
AND sp.is_ppap_approved = 0
AND sp.is_active = 1;
```

## Referencias

- V632 PPAP implementation, V635 MSA, V614 Safe Launch, V616 PFMEA
- 05-Calidad-Compliance en caja Calidad (caja hermana)
- IATF 16949:2016 clausula 8.4.3, 8.3.4, 8.5.4
