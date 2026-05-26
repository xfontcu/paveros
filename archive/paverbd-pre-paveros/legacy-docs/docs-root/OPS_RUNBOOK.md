# PaverBD — Runbook Operacional

Documento de referencia para operadores/oncall. Procedimientos paso-a-paso para
incidentes comunes.

## 0. Contactos críticos
- DBA principal: <pendiente nombre/email/teléfono>
- Backend lead: <pendiente>
- Frontend lead: <pendiente>
- IT helpdesk: <pendiente>
- Proveedor SQL Server: Microsoft (soporte plan Premier)

## 1. Inicio del sistema (cold boot)

```powershell
# 1. SQL Server (servicio Windows)
Get-Service MSSQLSERVER | Start-Service

# 2. Backend FastAPI
cd F:\PaverBD\production\backend
.\venv\Scripts\activate
uvicorn app.main:app --host 0.0.0.0 --port 8002 --workers 4

# 3. Frontend Vite (dev) o nginx (prod)
cd F:\PaverBD\production\frontend
npm run dev    # dev
# npm run build && copy dist\* C:\nginx\html\   # prod

# 4. Observability (opcional)
cd F:\PaverBD\production
docker compose -f docker-compose.observability.yml up -d
```

## 2. Backend caído (HTTP 502 en frontend)

1. `curl http://localhost:8002/health` — ¿responde?
2. Si NO responde:
   - Check log: `tail -100 F:\PaverBD\production\backend\paverbd.log`
   - Reiniciar uvicorn (ver §1).
3. Si responde con `db_ok: false`:
   - `sqlcmd -S PAVER-TEC-6 -E -Q "SELECT 1"` — ¿SQL Server vivo?
   - Si SQL Server caído: `Start-Service MSSQLSERVER`
4. Si responde 200 pero frontend muestra 502:
   - Check reverse proxy (nginx/Traefik) logs
   - Check CORS: backend log debe mostrar origin permitido

## 3. Worker caído (alerta `WorkerDown`)

1. `curl http://localhost:8002/healthz/workers` — ¿qué worker?
2. Posibles workers: `nexus_event_worker`, `telemetry_aggregator`,
   `visi_watcher`, `geometry_watcher`, `reminder_worker`, `health_monitor`
3. Restart de uvicorn relanza todos los workers (ver §1).
4. Si un worker específico crashea repetidamente:
   - Check log con grep `[worker_name]`
   - Si es por error en query: rollback de la migración reciente
   - Si es por path filesystem (visi/geometry): verificar permisos en
     `F:\PaverBD\production\storage\`

## 4. Latencia alta (alerta p95>400ms)

1. `SELECT TOP 20 query_text, total_elapsed_time, execution_count
    FROM sys.dm_exec_query_stats QS
    CROSS APPLY sys.dm_exec_sql_text(QS.sql_handle)
    ORDER BY total_elapsed_time DESC` — ¿qué query?
2. `EXEC sp_who2` — ¿bloqueos?
3. `EXEC sp_updatestats` si estadísticas viejas
4. Check connection pool: `curl http://localhost:8002/health/pool`
   - Si exhausto: aumentar `DB_POOL_MAX_SIZE` en `.env` y restart

## 5. Restore desde backup (data loss)

Ver `production/database/backup/DR_PLAN.md` para procedimiento detallado.

Resumen:
```sql
RESTORE DATABASE PaverBD FROM DISK = 'PaverBD_FULL_<latest>.bak'
WITH NORECOVERY, REPLACE;
RESTORE DATABASE PaverBD FROM DISK = 'PaverBD_DIFF_<latest>.bak' WITH NORECOVERY;
RESTORE LOG ... WITH NORECOVERY;  -- todos los .trn en orden
RESTORE LOG ... WITH RECOVERY, STOPAT = '<timestamp>';
```

## 6. Operario no puede checkin en kiosko

1. Frontend muestra qué error?
   - "Operario no encontrado" → check `box00_adn.staff` y `auth.users`
   - "Máquina no disponible" → check `master.machines` status
   - "Sesión zombie" → ejecutar `production.sp_close_zombie_sessions`
2. Si el kiosko no carga:
   - Tablet: open `chrome://serviceworker-internals` y unregister sw
   - Hard reload (Ctrl+F5)
   - Si persiste, fallback a navegador desktop

## 7. Bloqueo legal/DDL trigger denegado

Algunas operaciones bloqueadas por Escudo de Atenea. Procedimiento autorizado:
```sql
-- Solo DBA principal, con autorización formal:
DISABLE TRIGGER trg_shield_of_athena ON DATABASE;
-- <ejecutar la operación>
ENABLE TRIGGER trg_shield_of_athena ON DATABASE;
-- Log en dome_legal.audit_trail
```

## 8. GDPR — solicitud derecho al olvido

1. Recibir solicitud formal en escrito.
2. Verificar identidad del solicitante (DNI escaneado por DPO).
3. Ejecutar:
   ```sql
   EXEC gdpr.sp_anonymize_subject @subject_email = 'usuario@ejemplo.com',
        @requested_by = '<DPO_uuid>';
   ```
4. Audit ledger queda con HMAC hash; los datos personales son sustituidos por
   pseudónimos determinísticos.
5. Notificar al solicitante en 30 días naturales.

## 9. Despliegue / actualización backend

```powershell
# 1. Backup pre-deploy
cd F:\PaverBD\production\database\backup
sqlcmd -S PAVER-TEC-6 -E -i backup_full.sql

# 2. Pull código + tests
cd F:\PaverBD\production\backend
git pull origin main
pytest tests/ -q

# 3. Aplicar migraciones DDL si las hay
sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i database/migrations/Vxxx.sql

# 4. Restart uvicorn (zero-downtime con 2 instancias detrás de proxy)
# Si single instance: aceptar ~5s downtime
.\restart_uvicorn.ps1
```

## 10. Métricas a vigilar

- **HTTP errors >1%** → algo serio. Check Sentry/logs.
- **p95 latency >500ms** → revisar §4.
- **Workers healthy <6/6** → revisar §3.
- **DB pool exhausto** → aumentar pool.
- **Backup overdue** → check Task Scheduler "PaverBD_FULL_Daily".
- **Disk space <20%** → expandir o limpiar logs/old backups.
