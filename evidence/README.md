# PaverOS — Evidence

Esta carpeta es el **archivo append-only de evidencia operativa, normativa y forense** de PaverOS. Todo lo que aquí entra es inmutable: ningún archivo se modifica tras su creación; se añaden nuevos.

## Qué entra aquí

- **Migration Validation Records (MVR)** de cada migración aplicada (paso 5 ADR-001).
- **Auditorías** internas o externas: IATF 16949, VDA 6.3, ISO 27001, ISO 50001, GDPR.
- **Firmas** del Concilio sobre ADRs o decisiones críticas.
- **Reportes** automáticos del sistema (uptime, performance baseline, drill incidents).
- **Logs forenses** de incidentes (post-mortems, RCA — Root Cause Analysis).
- **Extractos anonimizados** de datos históricos (ver ADR-003 §2.3).

## Qué NO entra aquí

- Logs operativos de runtime → carpeta `logs/` del backend o servicio que los emite
- Documentación viva → `docs/`
- Material muerto sin valor forense → `archive/`

## Organización

```
evidence/
├── README.md (este archivo)
├── retention-policy.md (política de retención por categoría)
├── 2026/
│   ├── 05/
│   │   ├── concilio-45/                # auditorías Concilio 45 expertos
│   │   ├── migrations/V377-MVR.json    # MVR firmado
│   │   ├── audits/                     # auditorías IATF/VDA externas
│   │   └── incidents/                  # post-mortems
│   └── ...
├── 2027/
└── ...
```

## Principios

1. **Append-only**. Una vez que un archivo entra en `evidence/`, no se modifica. Si una auditoría detecta un error, se añade una rectificación con nuevo timestamp; el original se conserva.
2. **Fechado obligatorio**. Cada archivo lleva año-mes en el path (`2026/05/...`) y, si aplica, fecha completa en el nombre.
3. **Verificable contra `notary_validations`**. Cada MVR aquí debe tener su hash inscrito en la cadena SHA-256 append-only de la BD productiva.
4. **Política de retención**. Definida en `retention-policy.md`:
   - MVR: indefinido (50+ años; tan largo como exista el sistema)
   - Auditorías IATF/VDA: 15 años mínimo (requisito industria automotive)
   - Post-mortems incidentes: 7 años
   - Reportes performance rutinarios: 1 año (después → backup frío o purga)

## Lectura para auditores

Para una auditoría IATF/VDA, el auditor debería ver:

1. `2026/05/concilio-45/` — firmas del Concilio sobre las decisiones arquitectónicas.
2. `2026/05/migrations/` — MVRs de las migraciones aplicadas en el periodo auditado, cada uno con hash SHA-256 inscrito en `notary_validations` (consultable via SSMS en BD productiva).
3. `2026/05/audits/` — auditorías internas previas.

Cada MVR es autocontenido: contiene script aplicado + hash + log de validación + firma WebAuthn del DBA + resultado de invariantes.
