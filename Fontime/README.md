# Fontime

Empresa del Grupo enfocada a fabricacion complementaria.

| Campo | Valor |
|---|---|
| Razon social | Fontime SL |
| `company_id` BD | 40 |
| Sector | Fabricacion complementaria (operaciones secundarias) |
| Normas | ISO 9001 (sin IATF en este momento) + REACH |
| Cajas enjambre | 29 cajas (00-28) en `enjambre/fontime/` |

## Departamentos

| Carpeta | Rol |
|---|---|
| `Administracion/` | Funciones soporte Fontime (Comercial, Compras, FIN/RRH/LEG) |
| `Calidad/` | ISO 9001 Fontime |
| `Produccion/` | Fabricacion Fontime |

Fontime NO tiene Ingenieria propia.

## Que posee Fontime (su informacion)

Cada departamento Fontime es dueno de SU info: comercial Fontime, compras Fontime, NCRs Fontime, OEE Fontime, lotes Fontime, OTs Fontime.

## Que **consulta** Fontime fuera (no copia)

Cuando Fontime fabrica un componente disenado por Paver:

- **Plano + STEP**: lo consulta en `engineering.die_component_attachments` (vive en Paver/Ingenieria). NO copia el archivo.
- **Catalogo recambios troquel**: lo consulta en `engineering.*` (vive en Paver/Ingenieria/Recambios).
- **IA local del dominio**: el modelo corre en caja fisica Fontime pero el master vive en Paver/Ingenieria/IAs-Locales (sync mesh ADR-036).

Ver `../../_propietarios.md` para mapa completo y casos de colaboracion inter-empresa.

## Datos vivos en BD

- `SELECT * FROM box00_adn.companies WHERE id = 40`
- `SELECT * FROM box00_adn.departments WHERE company_id = 40`
- `SELECT * FROM box00_adn.staff WHERE company_id = 40`
- `SELECT * FROM production.production_orders WHERE company_id = 40`
- `SELECT * FROM quality.non_conformities WHERE company_id = 40`
