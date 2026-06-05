# 00-Organigrama — Recambios / Ingenieria / Paver

## Proposito

Estructura jerarquica y roles del equipo de Recambios. Los datos de persona
(nombre, staff_id) viven en BD `box00_adn.staff`. Este documento describe roles.

## Estructura de roles

```
Jefe Ingenieria Paver
    |
    +-- Responsable Recambios (1 persona)
            |
            +-- Tecnico Recambios (1-3 personas)
            +-- Auxiliar Almacen Recambios (1 persona)
```

## Roles y responsabilidades

### Responsable Recambios

- Gestiona el catalogo de recambios (PAV-N/F/S)
- Aprueba altas y bajas de referencias
- Revisa propuestas IA y aprueba/rechaza (HITL)
- Firma PPAP de recambios criticos
- Reporta KPIs al Jefe Ingenieria

### Tecnico Recambios

- Opera el frontend de recambios (Zero-Typing)
- Gestiona entradas y salidas fisicas de almacen
- Registra consumos por OT en BD
- Verifica stock fisico vs stock BD (ciclo mensual)

### Auxiliar Almacen Recambios

- Recepcion fisica de pedidos
- Ubicacion en almacen fisico (ver 11-Almacen-Fisico)
- Etiquetado QR de piezas

## Nota constitucional

Ingenieria es un departamento COMPARTIDO entre Paver, Relem y Fontime.
Los recambios de troquel gestionados aqui pueden pertenecer a troqueles
de cualquiera de las 3 empresas del Grupo. RLS en BD garantiza visibilidad
correcta por company_id.

## Referencia BD

```sql
SELECT s.id, s.full_name, s.email, r.name AS rol, b.name AS box
FROM box00_adn.staff s
JOIN box00_adn.staff_roles sr ON sr.staff_id = s.id
JOIN box00_adn.roles r ON r.id = sr.role_id
JOIN box00_adn.boxes b ON b.id = s.primary_box_id
WHERE b.code = 'ING-RECAMBIOS' AND s.is_active = 1;
```
