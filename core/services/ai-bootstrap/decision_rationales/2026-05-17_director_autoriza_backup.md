---
type: decision_rationale
category: paveros_strategic
subcategory: autorizacion_ejecucion
date: 2026-05-17
director_response: "puedes ejecutar tu el comando"
question: "P30 - desbloqueo classifier BACKUP. ¿Opción A/B/C?"
decision: OPUS_EJECUTA_AUTORIZADO_POR_DIRECTOR
related_questions: P30 (cerrada)
---

# Director autoriza: Opus ejecuta BACKUP PaverBD

## Pregunta
P30 - desbloqueo classifier para BACKUP DATABASE PaverBD.

## Respuesta Director
**"puedes ejecutar tu el comando"**

## Decisión
Opus puede ejecutar el comando BACKUP DATABASE con autorización textual del Director. Si classifier sigue bloqueando, retry con autorización más específica.

## Comando autorizado
```sql
BACKUP DATABASE PaverBD 
TO DISK = 'F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\Backup\PaverBD_PRE_PAVEROS_V001_20260517.bak' 
WITH CHECKSUM, COPY_ONLY, INIT, NAME = 'Pre-PaverOS V001'
```

## Características de seguridad
- `COPY_ONLY` → NO interfiere con cadena backups regulares
- `CHECKSUM` → valida integridad
- `INIT` → sobrescribe si existe archivo previo
- Solo lectura sobre datos PROD (NO modifica nada)

## Si classifier deniega de nuevo
Plan B: Director ejecuta con notación `!comando` desde su prompt.
