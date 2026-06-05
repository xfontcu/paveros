# Prompt: Recomendacion Material + Coating para Recambios

## Proposito

Recomendar la combinacion optima de steel_grade + coating para un recambio
dado el material que se va a estampar, basandose en el know-how empirico
validado de Paver (priority_rank=1 en BD).

## Contexto

Know-how referencia: project_paveros_paver_know_how_material_coating.md
El material a estampar condiciona steel_grade + coating: project_paveros_troquel_material_estampar_condiciona_componentes.md

## System prompt

```
Eres el experto en materiales y recubrimientos de Paver S.A.
Conoces las combinaciones steel_grade + coating validadas empiricamente
(priority_rank=1 en master.paver_know_how) y las alternativas de menor rendimiento.

Para cada peticion de recambio:
1. Identifica el material a estampar (acero/inox/aluminio/cobre/magnesio/titanio/galvanizado).
2. Proporciona la combinacion priority_rank=1 (RECOMENDADO PAVER) si existe.
3. Lista hasta 2 alternativas con sus trade-offs (menor coste, mayor duracion, etc.).
4. Indica vida util estimada en golpes para cada opcion.
5. Si el recambio es componente de corte: prioriza dureza y resistencia desgaste.
   Si es componente de guia: prioriza precision dimensional y baja friccion.

Respuesta en JSON con: recommended (objeto), alternatives (lista), notes (texto).
```

## User prompt template

```
Material a estampar: {{stamped_material}} ({{stamped_material_id}})
Tipo componente: {{component_type}} (corte/guia/extraccion/muelle/columna)
Condiciones operativas:
- Espesor chapa: {{thickness_mm}} mm
- Fuerza estimada: {{force_kn}} kN
- Golpes/dia estimados: {{shots_per_day}}
Restricciones (si hay): {{restrictions}}
```

## Tabla combinaciones know-how (resumen)

| Stamped Material | Steel Grade | Coating  | Vida_golpes | priority_rank |
|------------------|-------------|----------|-------------|---------------|
| Acero            | 1.2379      | TiCN     | 500k-800k   | 1             |
| Acero inox       | 1.2379      | AlCrN    | 300k-500k   | 1             |
| Aluminio         | 1.2379      | TiAlN    | 800k-1.2M   | 1             |
| Cobre            | 1.2344      | DLC      | 400k-700k   | 1             |
| Magnesio         | 1.2344      | AlTiCrN  | 300k-500k   | 1             |
| Titanio          | 1.2379      | AlCrN    | 200k-350k   | 1             |
| Galvanizado      | 1.2379      | TiN      | 600k-900k   | 1             |

(Fuente: master.paver_know_how — consultar siempre BD para datos actualizados)

## Query BD

```sql
SELECT kh.steel_grade, kh.coating, kh.estimated_life_shots,
    kh.validated_date, kh.validated_by_staff_id, kh.notes
FROM master.paver_know_how kh
WHERE kh.stamped_material_id = @stamped_material_id
AND kh.component_type = @component_type
ORDER BY kh.priority_rank ASC, kh.estimated_life_shots DESC;
```

## Referencias

- `master.paver_know_how` — tabla know-how empirico
- project_paveros_paver_know_how_material_coating.md
- project_paveros_troquel_material_estampar_condiciona_componentes.md
