# PaverOS — Archive

Material muerto preservado por trazabilidad. Es **solo lectura** desde el punto de vista del proyecto vivo: nada en el código activo de PaverOS depende de `archive/`. Su valor es histórico, legal o auditor.

## Qué entra aquí

- Snapshots del proyecto anterior `F:/PaverBD/` antes del big bang PaverBD→PaverOS (ver ADR-002).
- Material de fases pasadas con valor de contexto: documentos `FASE_*`, auditorías cerradas, firmas históricas.
- Extractos de bases de datos descatalogadas (`PaverBD_legacy`, `PaverBD_Monitoring`) con su política de tratamiento — ver ADR-003.
- ADRs supersedidos (no se borran, se conservan con la nueva versión que los reemplaza referenciada).

## Qué NO entra aquí

- Material activo que aún se modifica → ubicación viva (`docs/`, `database/`, etc.)
- Evidencia operativa append-only → `evidence/`
- Backups productivos → volumen externo / NAS, no el repo

## Organización

```
archive/
├── README.md (este archivo)
├── index.md (índice navegable: qué hay aquí, por qué y cuándo se archivó)
├── paverbd-pre-paveros/      # snapshot pre-big-bang
│   ├── README.md (qué representa este snapshot)
│   ├── docs/                 # docs antiguas
│   ├── migrations/           # V001-V380 originales (referencia histórica)
│   └── ...
├── databases/                # BDs descatalogadas
│   ├── paverbd_legacy_2026-05-13/    # extracto anonimizado + scripts CREATE
│   └── paverbd_monitoring_2026-05-13/
└── fases/                    # FASE_1, FASE_2... agrupadas
    └── ...
```

## Principios

1. **Solo lectura**. Nada en `archive/` se modifica salvo añadir nuevo material.
2. **Índice obligatorio**. `index.md` lista qué hay, por qué, cuándo y referencias cruzadas.
3. **No depender de archive desde código vivo**. Si necesitas algo de aquí frecuentemente, no debería estar archivado: muévelo a la carpeta viva correspondiente.
4. **Política de retención**: hasta 50 años para datos legales/forenses; consultar `evidence/retention-policy.md`.
