# Disaster Recovery Plan — PaverBD

## Objetivos
- **RPO** (Recovery Point Objective): 15 minutos (backup log cada 15 min)
- **RTO** (Recovery Time Objective): 1 hora (restore desde backup most-recent)

## Cadena de backups
1. **FULL** diario 02:00 → `backups/full/PaverBD_FULL_*.bak`
2. **DIFFERENTIAL** cada 6 h → `backups/diff/PaverBD_DIFF_*.bak`
3. **LOG** cada 15 min → `backups/log/PaverBD_LOG_*.trn`
4. **RESTORE DRILL** domingo 03:00 → valida cadena restaurable

## Procedimiento de restore (caso real)
```sql
-- 1. Identificar último FULL
RESTORE DATABASE PaverBD FROM DISK = 'PaverBD_FULL_<latest>.bak'
WITH NORECOVERY, REPLACE;

-- 2. Aplicar último DIFF (si existe entre FULL y desastre)
RESTORE DATABASE PaverBD FROM DISK = 'PaverBD_DIFF_<latest>.bak' WITH NORECOVERY;

-- 3. Aplicar todos los LOG en orden hasta el punto de fallo
RESTORE LOG PaverBD FROM DISK = 'PaverBD_LOG_<n>.trn' WITH NORECOVERY;
-- ...
RESTORE LOG PaverBD FROM DISK = 'PaverBD_LOG_<last_before_failure>.trn'
WITH RECOVERY, STOPAT = '2026-05-10 14:23:00';
```

## Checklist de verificación post-restore
- [ ] `SELECT COUNT(*) FROM box00_adn.companies` = 4
- [ ] `SELECT COUNT(*) FROM dbo.business_invariants` ≥ 30
- [ ] `EXEC dbo.sp_verify_all_invariants` → todos OK
- [ ] Logins funcionan (`auth.users` + `staff.staff`)
- [ ] Backend conecta (`/healthz` 200 OK)
- [ ] Frontend carga (`http://localhost:3001/`)

## Roles y responsabilidades
- **DBA principal**: ejecuta restore, valida invariantes
- **Backend lead**: verifica APIs críticas
- **Frontend lead**: smoke test UI
- **PM/PO**: comunica estado a operarios

## Off-site
- Copia diaria del backup FULL a almacenamiento off-site (NAS interno o cloud privado)
- Verificar último off-site backup ≤ 24 h antes de incidente

## Métricas a reportar tras drill semanal
- Tiempo de restore
- Filas validadas
- Invariantes OK
- Discrepancias detectadas
