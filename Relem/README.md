# Relem

Empresa del Grupo enfocada a componentes.

| Campo | Valor |
|---|---|
| Razon social | Relem SL |
| `company_id` BD | 30 |
| Sector | Componentes industriales (mecanizado + montaje) |
| Normas | ISO 9001 + IATF si cliente lo exige + REACH |
| Cajas enjambre | 29 cajas (00-28) en `enjambre/relem/` |

## Departamentos

| Carpeta | Rol |
|---|---|
| `Administracion/` | Funciones soporte Relem (Comercial Relem, Compras Relem, FIN/RRH/LEG Relem) |
| `Calidad/` | ISO 9001 Relem (mas IATF puntual segun cliente) |
| `Produccion/` | Fabricacion componentes Relem |

Relem NO tiene Ingenieria propia.

## Que posee Relem (su informacion)

Cada departamento Relem es dueno de SU info: comercial Relem, compras Relem, NCRs Relem, OEE Relem, lotes Relem, OTs Relem.

## Que **consulta** Relem fuera (no copia)

Cuando Relem fabrica un componente disenado por Paver:

- **Plano + STEP**: lo consulta en `engineering.die_component_attachments` (vive en Paver/Ingenieria). NO copia el archivo.
- **Catalogo recambios troquel**: lo consulta en `engineering.*` (vive en Paver/Ingenieria/Recambios).
- **IA local del dominio**: el modelo corre en caja fisica Relem pero el master vive en Paver/Ingenieria/IAs-Locales (sync mesh ADR-036).

Ver `../../_propietarios.md` para mapa completo y casos de colaboracion inter-empresa.

## Datos vivos en BD

- `SELECT * FROM box00_adn.companies WHERE id = 30`
- `SELECT * FROM box00_adn.departments WHERE company_id = 30`
- `SELECT * FROM box00_adn.staff WHERE company_id = 30`
- `SELECT * FROM production.production_orders WHERE company_id = 30`
- `SELECT * FROM quality.non_conformities WHERE company_id = 30`
