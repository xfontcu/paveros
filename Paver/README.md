# Paver

Empresa matriz del Grupo. **Propietaria de Ingenieria** (compartida con Relem y Fontime).

| Campo | Valor |
|---|---|
| Razon social | Paver SA |
| `company_id` BD | 20 |
| Sector | Matrices y troqueles progresivos para estampacion auto |
| Normas | IATF 16949 + VDA 6.3 + PPAP + REACH + 3TG + CBAM |
| Cajas enjambre | 29 cajas (00-28) + caja-grupo |

## Departamentos

| Carpeta | Subdepartamentos | Rol |
|---|---|---|
| `Administracion/` | Comercial, Compras, Mantenimiento-Industrial, Administracion-Interna | Direccion + funciones soporte Paver |
| `Calidad/` | (sin sub) | IATF 16949 + VDA 6.3 + PPAP Paver |
| `Ingenieria/` | Gestion-Proyectos, Mantenimiento-Troqueles, Mecanizados, Recambios, IAs-Locales | **Compartida 3 empresas**. Paver es propietaria |
| `Produccion/` | Fabricacion, Desengrase, Expediciones | Estampacion + desengrase + expedicion Paver |

## Que posee Paver (propietario exclusivo)

Ver `../../_propietarios.md` - Paver es propietaria de:

- Toda la Ingenieria (5 subdepartamentos).
- Comercial, Compras, Mantenimiento-Industrial, Admin-Interna de Paver.
- Calidad IATF Paver (Relem y Fontime tienen su ISO 9001 propio).
- Toda su Produccion (3 subdepartamentos).

## Datos vivos

- `SELECT * FROM box00_adn.companies WHERE id = 20`
- `SELECT * FROM box00_adn.departments WHERE company_id = 20`
- `SELECT * FROM box00_adn.staff WHERE company_id = 20`
