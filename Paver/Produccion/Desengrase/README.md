# Paver / Produccion / Desengrase

**Propietario**: Paver/Produccion/Desengrase.

## Que posee (SSoT)

- Plan desengrase (bano, temperatura, pH, conductividad).
- Control quimico bano (titulacion).
- Plan reposicion + cambio de bano.
- Gestion residuos (legal + ISO 14001).

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `degrease_baths` | `production` | Banos activos |
| `degrease_chemistry_log` | `production` | Control titulacion |
| `waste_management` | `production` | Residuos quimicos |

## KPIs

- % piezas con grado limpieza A, vida bano (dias entre cambios), volumen residuo quimico.

## Conexiones

- Fabricacion (entrada pre-estampacion + salida post-estampacion).
- Calidad (control limpieza).
- Compras (insumos quimicos).
- Sostenibilidad (huella ambiental).

## IA local

`../../Ingenieria/IAs-Locales/IA-Desengrase/` - prediccion vida bano + alerta cambio.
