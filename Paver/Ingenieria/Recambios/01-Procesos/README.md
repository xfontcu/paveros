# 01-Procesos — Recambios / Ingenieria / Paver

## Procesos documentados

| Ref  | Proceso                                     | Archivo                         |
|------|---------------------------------------------|---------------------------------|
| P01  | SIPOC — Gestion ciclo de vida recambio      | P01-SIPOC-Ciclo-Vida-Recambio.md|
| P02  | Alta nuevo recambio en catalogo             | P02-Alta-Nuevo-Recambio.md      |
| P03  | Consumo recambio por OT mantenimiento       | P03-Consumo-OT.md               |
| P04  | Reposicion y pedido a proveedor             | P04-Reposicion-Pedido.md        |
| P05  | Recepcion y verificacion calidad recambio   | P05-Recepcion-Calidad.md        |
| P06  | Baja / obsolescencia de referencia          | P06-Baja-Obsolescencia.md       |
| P07  | Inventario fisico vs BD (ciclo mensual)     | P07-Inventario-Fisico.md        |
| P08  | Exportacion SAGE recambios                  | P08-SAGE-Export.md              |

## Mapa de proceso macro

```
Necesidad recambio (Mantenimiento / Produccion)
    |
    v
P03-Consumo desde stock? --> SI --> Deducir stock + audit
    |
    NO
    v
P04-Reposicion: punto_pedido alcanzado?
    |
    v
Pedido proveedor --> P05-Recepcion --> Almacen fisico --> BD actualizada
    |
    v (si es referencia nueva)
P02-Alta catalogo --> Zero-Typing + HITL + PAV-N/F/S generado
```
