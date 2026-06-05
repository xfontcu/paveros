# Paver / Administracion

Caja departamental Paver - Direccion + funciones soporte.

| Subcaja | Rol |
|---|---|
| `Comercial/` | Ofertas, leads, dna_match, INCOTERMS Paver |
| `Compras/` | Proveedores Kraljic, MOQ, REACH/3TG/CBAM |
| `Mantenimiento-Industrial/` | Prensas, edificios, instalaciones Paver |
| `Administracion-Interna/` | FIN, RRH, LEG, ITS |

Paver es **propietaria exclusiva** de toda esta informacion (no se comparte con Relem/Fontime).

## Datos vivos

- `SELECT * FROM box00_adn.departments WHERE company_id = 20 AND code IN ('COM','CPR','DEPT-MNT','FIN','RRH','LEG','ITS')`

## Norma

DRY: cada subcaja tiene SU contenido. No replicar entre subcajas.
