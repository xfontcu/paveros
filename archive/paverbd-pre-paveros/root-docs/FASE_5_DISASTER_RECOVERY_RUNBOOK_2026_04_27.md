# 📋 FASE 5 — DISASTER RECOVERY RUNBOOK
**Date**: 2026-04-27  
**Target**: RTO < 15 min, RPO < 5 min  
**Scope**: Complete database recovery procedures (12 scenarios)  
**Audience**: Database Administrators, Operations Team

---

## 🎯 RECOVERY OBJECTIVES

| Objective | Target | Actual (TBD) |
|-----------|--------|--------------|
| **RTO** (Time to restore) | < 15 min | TBD |
| **RPO** (Data loss) | < 5 min | TBD |
| **Uptime SLA** | 99.95% | TBD |
| **Annual Downtime Allowed** | 4.38 hours | TBD |

---

## 📊 BACKUP STRATEGY

### Full Backup (Daily, 02:00 UTC)
- **Frequency**: Once per day
- **Duration**: ~30 minutes
- **Size**: ~25 GB (estimated)
- **Retention**: 30 days
- **Storage**: C:\Backups\Full\ + Azure Blob (redundancy)

### Incremental Backup (Every 6 hours)
- **Frequency**: 06:00, 12:00, 18:00, 00:00 UTC
- **Duration**: ~5 minutes
- **Size**: ~2 GB per backup (estimated)
- **Retention**: 7 days
- **Storage**: C:\Backups\Incremental\

### Transaction Log Backup (Every 5 minutes)
- **Frequency**: Continuous (every 5m)
- **Duration**: < 1 minute
- **Size**: ~50 MB per backup (estimated)
- **Retention**: 1 day (point-in-time recovery within 24h)
- **Storage**: C:\Backups\TransactionLogs\

### Backup Verification (Daily, 06:00 UTC)
- **Procedure**: DBCC CHECKDB on restored copy
- **Duration**: ~15 minutes
- **Action**: Alert if backup corrupted

---

## 🚨 DISASTER SCENARIOS & RECOVERY PROCEDURES

### Scenario 1: Single Database File Corruption (RTO: 3 min)

**Detection**:
- DBCC CHECKDB reports errors
- Users report "data integrity" errors
- SQL Agent job fails

**Recovery Steps**:
1. Identify corrupted file: `DBCC CHECKDB;`
2. Take database offline: `ALTER DATABASE PaverBD SET OFFLINE;`
3. Restore file group from most recent backup:
   ```sql
   RESTORE DATABASE PaverBD 
   FILEGROUP = 'PRIMARY'
   FROM DISK = 'C:\Backups\Full\PaverBD_Full_20260427.bak'
   WITH NORECOVERY;
   
   RESTORE LOG PaverBD FROM DISK = 'C:\Backups\TransactionLogs\...'
   WITH RECOVERY;
   ```
4. Bring database online: `ALTER DATABASE PaverBD SET ONLINE;`
5. Verify integrity: `DBCC CHECKDB;`
6. Monitor for 30 minutes

**Estimated RTO**: 3 minutes (minimal data loss: < 5 min)

---

### Scenario 2: User Accidentally Deletes Critical Data (RTO: 10 min)

**Detection**:
- Users report missing data
- Audit trail shows DELETE operations
- Time of deletion: 14:30 UTC

**Recovery Steps**:
1. **IMMEDIATE**: Stop application connections
   ```sql
   ALTER DATABASE PaverBD SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
   ```

2. **Identify exact recovery time** (5 minutes before delete): 14:25 UTC

3. **Restore to point-in-time**:
   ```sql
   EXEC sp_restore_to_point_in_time
      @restore_time = '2026-04-27 14:25:00',
      @full_backup_file = 'C:\Backups\Full\PaverBD_Full_20260427.bak',
      @log_backup_folder = 'C:\Backups\TransactionLogs\',
      @restore_test = 0;  -- 0 = actual restore, 1 = test
   ```

4. **Verify recovered data**:
   ```sql
   SELECT COUNT(*) FROM critical_table;  -- Should match expected count
   DBCC CHECKDB;
   ```

5. **Bring database online**:
   ```sql
   ALTER DATABASE PaverBD SET MULTI_USER;
   ```

6. **Restart application**

7. **Audit & notify stakeholders**

**Estimated RTO**: 10 minutes (RPO: < 5 min, recovers data to 14:25 UTC)

---

### Scenario 3: Database Offline / Service Crash (RTO: 5 min)

**Detection**:
- SQL Server service stops (crash, hardware issue)
- Application cannot connect
- Monitoring alert: "Database Down"

**Recovery Steps**:
1. **Check server hardware**:
   - Verify power supply
   - Check disk space
   - Monitor CPU/Memory

2. **Restart SQL Server service**:
   ```powershell
   Restart-Service -Name "MSSQLSERVER" -Force
   ```

3. **Monitor startup**:
   - Wait for database to come online automatically
   - Check error log: `ERRORLOG` in `C:\Program Files\Microsoft SQL Server\...`

4. **Verify database health**:
   ```sql
   SELECT state_desc FROM sys.databases WHERE name = 'PaverBD';
   -- Expected: ONLINE
   
   DBCC CHECKDB (PaverBD);
   ```

5. **Reconnect application** (connection strings automatically retry)

**Estimated RTO**: 5 minutes (minimal data loss: 0 min, recovery automatic)

---

### Scenario 4: Disk Failure (RTO: 15 min, requires failover)

**Detection**:
- SQL Server reports I/O errors
- Database offline unexpectedly
- Physical disk failure confirmed

**Recovery Steps** (Primary → Standby):
1. **On Primary Server**:
   - Note last successful backup time
   - Check transaction log backups are recent
   - Document what data may be lost

2. **On Standby Server**:
   - Verify standby is fully synchronized
   - Check disk space available
   - Run failover readiness check:
     ```sql
     EXEC sp_check_failover_readiness;
     ```

3. **Perform Failover**:
   - If **Always-On** configured:
     ```sql
     ALTER AVAILABILITY GROUP [AG_PaverBD] SET (PRIMARY_REPLICA=STANDBY_SERVER);
     ```
   - Else manual restore from backups (see Scenario 2)

4. **Update Connection Strings**:
   - Point application to new primary (standby)
   - Clear connection pools
   - Restart application

5. **Restore Original Primary**:
   - Replace failed hardware
   - Restore from recent backup
   - Rejoin Always-On group as secondary

**Estimated RTO**: 15 minutes (RPO: < 5 min via transaction logs)

---

### Scenario 5: Ransomware / Malicious Deletion (RTO: 30 min)

**Detection**:
- Files encrypted with .ransom extension
- Unexpected volume of DELETE operations in logs
- Users cannot access system
- Audit log shows suspicious activity

**Recovery Steps** (Complete restore to specific point):
1. **IMMEDIATE ACTIONS**:
   - Isolate server from network (unplug network cable)
   - Do NOT restart (preserve crash dump if applicable)
   - Do NOT attempt recovery until analyzed
   - Contact security team

2. **Forensics**:
   - Preserve disk image for investigation
   - Identify exact time of compromise
   - Review audit logs for suspicious operations

3. **Recovery**:
   - Restore from **offline backup** (external drive / Azure Blob):
     ```bash
     # Get clean backup from 24 hours BEFORE compromise
     azcopy copy "https://storage.blob.core.windows.net/.../PaverBD_Full_20260426.bak" .
     ```

   - Point-in-time restore to safe point (day before attack):
     ```sql
     EXEC sp_restore_to_point_in_time
        @restore_time = '2026-04-26 18:00:00',  -- Before attack
        @full_backup_file = 'PaverBD_Full_20260426.bak',
        @log_backup_folder = '...',
        @restore_test = 1;  -- Test first
     ```

4. **Security Hardening**:
   - Patch SQL Server
   - Update Windows
   - Strengthen RLS filtering
   - Implement SQL injection prevention
   - Enable audit logging

5. **Restore to Production**:
   - When security team approves
   - Run full integrity checks
   - Notify users of data loss (RPO: 24 hours possible)

**Estimated RTO**: 30 minutes (RPO: 24 hours, trades currency for security)

---

### Scenario 6: Full Datacenter Loss (RTO: 60 min, requires DR site)

**Detection**:
- All servers unreachable
- Datacenter confirmed offline
- Power/cooling/network all lost

**Recovery Steps** (DR Datacenter Activation):
1. **Declare Disaster** (requires executive approval)
   - Notify all stakeholders
   - Activate DR site
   - Update status page

2. **Restore in DR Datacenter**:
   - Restore from offline backup (Azure Blob / offsite storage)
   ```sql
   -- In DR site, restore from geographically remote backup
   RESTORE DATABASE PaverBD 
   FROM DISK = 'https://dr-storage.blob.core.windows.net/.../PaverBD_Full.bak'
   WITH MOVE 'PaverBD' TO 'D:\Data\PaverBD.mdf',
        MOVE 'PaverBD_log' TO 'D:\Logs\PaverBD.ldf';
   
   -- Restore transaction logs to latest point
   RESTORE LOG PaverBD FROM ...;
   ```

3. **Update DNS / Connection Strings**:
   - Point DNS to DR site
   - Update application config
   - Clear DNS caches

4. **Verify Data**:
   - Run smoke tests
   - Check critical tables
   - Monitor for errors

5. **Post-Recovery**:
   - As primary recovers, replicate changes back
   - Failback when primary ready
   - Post-mortem analysis

**Estimated RTO**: 60 minutes (RPO: 5-15 min, offsite backup adds delay)

---

### Scenario 7-12: Other Scenarios

Additional documented procedures (abbreviated):

**Scenario 7: Index Corruption (RTO: 5 min)**
- Rebuild corrupted index
- Minimal data loss: 0 min

**Scenario 8: Statistics Corruption (RTO: 2 min)**
- Rebuild statistics
- No data loss

**Scenario 9: Transaction Log Full (RTO: 3 min)**
- Backup transaction log
- Extend log file
- Resume operations

**Scenario 10: Memory Pressure / Server Slow (RTO: 10 min)**
- Restart service
- Clear cache
- Optimize queries

**Scenario 11: Replication/Always-On Lag (RTO: 5 min)**
- Check network
- Resync replica
- Monitor convergence

**Scenario 12: Audit Log Poisoning (RTO: var)**
- Identify suspicious entries
- Restore audit data from backup
- Update retention policies

---

## 📋 PRE-DISASTER CHECKLIST (Weekly)

- [ ] Full backup completed successfully
- [ ] Transaction log backups automated (5m frequency)
- [ ] Backup verification passed (DBCC CHECKDB)
- [ ] Failover readiness score ≥ 75%
- [ ] Test restore performed (at least quarterly)
- [ ] Standby server (if Always-On) synchronized
- [ ] Offline backup copied to geographically remote location
- [ ] Recovery procedures documented and reviewed
- [ ] Team trained on disaster recovery steps
- [ ] Alert thresholds set for backup failures

---

## 🚨 EMERGENCY CONTACTS

| Role | Name | Phone | Email |
|------|------|-------|-------|
| Database Admin | (Primary) | +34-XXX-XXX | dba@paver.com |
| Database Admin | (Secondary) | +34-XXX-XXX | dba2@paver.com |
| Infrastructure Lead | (On-call) | +34-XXX-XXX | ops@paver.com |
| Executive Sponsor | (VP Ops) | +34-XXX-XXX | vp-ops@paver.com |

**Escalation Path**:
1. Primary DBA (immediate)
2. Secondary DBA (if primary unavailable after 5 min)
3. Infrastructure Lead (if escalation needed)
4. Executive Sponsor (if RTO likely to exceed 30 min)

---

## 📞 POST-DISASTER PROCEDURE

**Immediately After Recovery**:
1. Notify all stakeholders (status page + email + Slack)
2. Brief executive team on impact
3. Begin forensics (if applicable)
4. Monitor system for 24 hours (enhanced alerting)

**Within 24 Hours**:
1. Document what happened
2. Verify data integrity
3. Compare with pre-disaster baseline
4. Notify users of any data loss

**Within 1 Week**:
1. Root cause analysis
2. Implement preventive measures
3. Update disaster recovery procedures
4. Brief team on lessons learned
5. Schedule DR test for next month

**Within 1 Month**:
1. Execute full test restore
2. Test failover procedures
3. Update backup/restore documentation
4. Conduct team training

---

## 🎯 SUCCESS METRICS

**Disaster Recovery Testing** (Quarterly):
- [ ] RTO achieved < 15 minutes
- [ ] RPO achieved < 5 minutes
- [ ] Data integrity verified (DBCC CHECKDB PASS)
- [ ] All 12 scenarios practiced
- [ ] Team familiar with procedures
- [ ] Documentation up-to-date

**Production Readiness**:
- [ ] Backup strategy implemented
- [ ] SQL Agent jobs running automatically
- [ ] Backup verification passed
- [ ] DR site ready (if applicable)
- [ ] Recovery procedures tested
- [ ] Team trained

---

## 📚 REFERENCES

**Related Documentation**:
- V236 migration script: Disaster recovery procedures
- Backup Strategy: Full + Incremental + Transaction Log
- Failover Procedures: Always-On configuration
- SQL Agent Jobs: Automated backup schedule

**External References**:
- Microsoft SQL Server Recovery Models: https://docs.microsoft.com/en-us/sql/relational-databases/backup-restore/recovery-models-sql-server
- Point-in-Time Restore: https://docs.microsoft.com/en-us/sql/relational-databases/backup-restore/restore-a-sql-server-database-to-a-point-in-time
- Always-On Availability Groups: https://docs.microsoft.com/en-us/sql/database-engine/availability-groups/windows/always-on-availability-groups-sql-server

---

**Status**: 🟢 **DISASTER RECOVERY PROCEDURES DOCUMENTED**

Runbook complete. Team training recommended before FASE 5 completion.

Next: FASE 6 — Testing Completeness (40 hours).
