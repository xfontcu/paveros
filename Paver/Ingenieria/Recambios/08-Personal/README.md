# 08-Personal — Recambios / Ingenieria / Paver

## Principio

Los datos de personal (nombre, email, nivel acceso, formacion) viven en BD.
Este directorio contiene la politica de competencias y referencias a tablas BD.

## Competencias requeridas por rol

### Responsable Recambios

| Competencia                                    | Nivel requerido | Evaluacion      |
|------------------------------------------------|-----------------|-----------------|
| Conocimiento catalogo Meusburger/Hasco/Fibro   | Avanzado        | Anual           |
| IATF 16949 clausulas 8.3-8.4                   | Intermedio      | Bienal          |
| Manual MDCT v6.4                               | Avanzado        | Anual           |
| PaverBD frontend recambios                     | Avanzado        | Inicial + cambios|
| Gestion PPAP recambios                         | Intermedio      | Bienal           |

### Tecnico Recambios

| Competencia                                    | Nivel requerido | Evaluacion      |
|------------------------------------------------|-----------------|-----------------|
| Identificacion componentes troquel             | Intermedio      | Anual           |
| Lectura planos (acotacion ISO)                 | Basico          | Inicial         |
| PaverBD frontend almacen (Zero-Typing)         | Avanzado        | Inicial + cambios|
| Uso QR/RFID scanner                            | Avanzado        | Inicial         |

## Queries personal

```sql
-- Personal activo con acceso a modulo Recambios
SELECT s.id AS staff_id, s.full_name, s.email,
    r.name AS rol, s.rfid_code, s.qr_code
FROM box00_adn.staff s
JOIN box00_adn.staff_roles sr ON sr.staff_id = s.id AND sr.is_active = 1
JOIN box00_adn.roles r ON r.id = sr.role_id
WHERE r.module_access LIKE '%recambios%'
AND s.is_active = 1
ORDER BY r.level DESC;
```

## Formacion obligatoria

| Formacion                         | Frecuencia | Registro en BD                       |
|-----------------------------------|------------|--------------------------------------|
| Onboarding PaverBD Recambios       | Alta nueva | `staff.training_records`             |
| Actualizacion MDCT (cambio version)| Por version| `staff.training_records`             |
| Seguridad almacen y EPI            | Anual      | Worker 16 EPI (V590)                 |
| GDPR datos personales              | Bienal     | `staff.gdpr_training_records`        |

## Referencias GDPR

El area Recambios procesa datos de proveedores (nombre contacto, email).
Ver politica GDPR en 05-Calidad-Compliance / GDPR-Data-Processing.md.
Datos personales de operarios: consulta restringida segun RLS company_id + staff_id.

## Referencias

- `box00_adn.staff`, `box00_adn.roles`, `box00_adn.staff_roles`
- `staff.training_records`
- feedback_ia_ubicua_aprendiendo.md (GDPR + formacion IA)
