# Paver / Ingenieria / Mecanizados

**Propietario**: Paver/Ingenieria/Mecanizados.

## Que posee (SSoT)

- Procesos mecanizado interno (HMC, EDM hilo + penetracion, rectificado, fresado CNC).
- Programacion CAM (Mastercam, Powermill - segun maquina).
- Estrategias mecanizado por material + componente.
- Control mecanizado (medicion 3 ejes + reporte cm machine).
- Subcontratacion mecanizados especiales (cuando excede capacidad interna).

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `machining_operations` | `engineering` | Catalogo operaciones |
| `machining_routings` | `engineering` | Rutas mecanizado por componente |
| `machining_inspections` | `engineering` | Reporte inspeccion |
| `subcontractors` | `master` | Subcontratistas especializados |

## KPIs

- OEE maquinas mecanizado, % rechazo mecanizado, lead time mecanizado, % subcontratacion.

## Conexiones

- Recambios (componentes que se mecanizan internamente).
- Mantenimiento-Troqueles (cuando troquel requiere mecanizado).
- Calidad (informe medicion 3 ejes).

## IA local

`../IAs-Locales/IA-Mecanizados/` - optimizacion parametros corte + recomendacion estrategia.
