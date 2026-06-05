# IA-Local — Subcaja Recambios / Ingenieria / Paver

## Rol

Nodo IA critico para la gestion de recambios de utillajes. Combina
paverbd-spare-parts (dominio recambios) con paverbd-experts (know-how material
y coating). Es el nodo mas activo de Ingenieria: todas las operaciones de
creacion, consulta y recomendacion de recambios pasan por aqui.

## Modelos activos

| Modelo               | Proposito                                              | RAM aprox |
|----------------------|--------------------------------------------------------|-----------|
| paverbd-spare-parts  | Gestion recambios: stock, demanda, reposicion, BOM     | 4 GB      |
| paverbd-experts      | Know-how material+coating, validacion MDCT             | 4 GB      |
| nomic-embed-text     | Busqueda semantica, deduplicacion, similitud           | 0.5 GB    |

Total RAM estimado: ~8.5 GB (TIER 1 subcaja, nodo critico)

## Funciones principales

- Recomendacion material + coating para recambio dado stamped_material_id
- Zero-Typing: todas las altas son por seleccion de catalogo (nunca texto libre)
- Prediccion demanda futura via Hadley-Whitin (V569, demand_forecasts)
- Alerta stock minimo: ai.proposals cuando stock < stock_min
- Deduplicacion automatica catalogo (nomic-embed-text pipeline)
- Apoyo wizard ComponentNew: sugerir PAV-N/F/S segun contexto

## Mesh peers

- Upstream: `_IA-Local-Ingenieria`
- Lateral: IAs de las otras subcajas Ingenieria
- Lateral critico: `_IA-Local-Calidad` (PPAP recambios, MSA)
- Lateral critico: `_IA-Local-Produccion` (demanda real desde produccion)

## Heartbeat

15 segundos (mas frecuente que otras subcajas por criticidad operativa).

## Directorio

```
09-IA-Local/
  README.md
  modelos/manifest.json
  prompts/
    zero-typing-recambios.md
    material-coating-recommend.md
  mesh-peers.yaml
```
