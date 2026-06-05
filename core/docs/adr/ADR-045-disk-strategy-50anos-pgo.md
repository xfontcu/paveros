# ADR-045 — Disk Strategy 50 años PGO (post-error 823 incident)

**Estado**: Proposed
**Fecha**: 2026-06-03
**Decisor final**: Director Xavier Fontcuberta
**Concilio que firma**: SecOps + DBA Senior + Reliability Engineer + Infrastructure + IATF Auditor (5/47)

---

## Contexto

2026-06-03 14:00 — PaverBD producción sufrió **error 823 irrecuperable** en `mssqlsystemresource.mdf` causado por desconexiones intermitentes del disco F:\ que es un **USB externo Intenso 1TB**.

Eventos disco observados:
- 5 desconexiones F:\ entre 13:46 y 14:02 (Event ID 51 disk + 140 NTFS "device inexistente")
- Volume Number F:\ cambió 48→50→52→54→56→58 (6 remounts en 16 min)
- StartStopCycleCount disco: 15919 (alto)
- PowerOnHours: 3224h (~134 días)

Consecuencias:
- SQL Server queue running pero crash en cada query (error 823 mssqlsystemresource I/O)
- Backend PaverOS-Backend down 1h+
- DBCC CHECKDB impedido
- INV verify imposible
- Solo `pre_V707_TDE_rotation` backup (11:10) garantizado íntegro

**PGO 50 años está en RIESGO crítico** con esta arquitectura disk.

---

## Problema

PaverBD producción en disco USB externo viola:
- IATF 16949 §6.1.2.3 Risk-based thinking (single point of failure no mitigado)
- ISO 27001 A.11.2.4 Equipment maintenance (disco USB no industrial-grade)
- SOC 2 CC9.1 Risk mitigation
- PGO 50 años constitutional (memoria `feedback_paveros_arquitectura_enjambre_objetivo`)

---

## Decisión

**Migrar PaverBD a almacenamiento INTERNO redundante** dentro de 30 días.

### Opción A (RECOMENDADA Concilio 5/0): NVMe interno + RAID 1 mirror
- 2x NVMe M.2 SSD enterprise-grade 1-2TB
- RAID 1 hardware o Storage Spaces Windows
- Read/Write performance 5-10 GB/s
- MTBF >2M horas
- Warranty 5-10 años
- Coste estimado: 250-450 €

### Opción B: SATA interno + RAID 1 + USB externo backup nightly
- 2x SSD SATA 2.5" 1TB consumer
- RAID 1 Storage Spaces
- USB externo SOLO para backup offsite
- Coste: 150-250 €

### Opción C: SAN/NAS dedicado iSCSI
- Para crecer enjambre Hub-Cajas
- Coste: 800-1500 € (NAS Synology DS923+ + 4 HDDs WD Red Pro)
- Tiempo migración: 1-2 semanas
- Ventaja: Hub centraliza storage para todo enjambre

---

## Plan migración (Opción A propuesta)

### Fase 1 — Adquisición (1-3 días Director)
1. Comprar 2x NVMe M.2 SSD enterprise (Samsung 990 PRO o similar)
2. Adaptadores PCIe si placa no tiene 2 slots M.2

### Fase 2 — Preparación (1 día)
1. Instalar discos físicamente (Hub PAVER-TEC-6)
2. Crear Storage Spaces RAID 1 mirror Letra **`G:`** (no F:)
3. Format NTFS 4K cluster, label "PaverOS-Prod"
4. Test integridad 24h (badblocks o equivalente)

### Fase 3 — Migración (4h ventana mantenimiento)
1. Stop services PaverOS-Backend + Nginx + Frontend
2. Stop MSSQLSERVER
3. Robocopy /MIR `F:\PaverOS` → `G:\PaverOS` (verify hash)
4. Robocopy /MIR `F:\SqlServer` → `G:\SqlServer`
5. Update SQL Server data path (registry o configuration manager)
6. Update NSSM PaverOS-Backend `AppDirectory` → `G:\...`
7. Update Nginx config paths
8. Update junctions (`F:` mount point como backup, `G:` primary)
9. Update CLAUDE.md, .env, scripts
10. Start services orden inverso
11. Verify INV verify_all_invariants.py == 100%
12. Smoke test full E2E (login Director, dashboard, recambios)

### Fase 4 — Cutover (1 día)
- F:\ pasa a ser **backup-only mount** (USB externo)
- Worker nuevo `f_drive_backup_worker` hace robocopy /MIR G:\ → F:\ cada 6h
- INV-DISK-PRIMARY-NVME (verifica que PaverBD en G:, no F:)

### Fase 5 — Validación (1 semana)
- Monitor disk health Storage Reliability Counter daily
- Verify 0 disconnects 7 días consecutivos
- DR drill desde NVMe restore (RTO/RPO target <30min)

---

## Mitigación inmediata (mientras Fase A completa)

Mientras Director gestiona compra hardware:

1. **Cable USB 3.0 nuevo** (cambio inmediato)
2. **Puerto USB 3.0 trasero directo** (sin hub)
3. **Disable USB selective suspend**:
   ```
   powercfg -setdcvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0
   powercfg -setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0
   powercfg -SETACTIVE SCHEME_CURRENT
   ```
4. **BACKUP frequency a cada 25min** (Scheduled Task workaround)
5. **INV-DR-USB-PROD-WARN** nueva: alerta si BD en F:\ y system_mode=NORMAL

---

## Riesgos

| Riesgo | Mitigación |
|---|---|
| Mientras migración, F:\ falle de nuevo | Backup cada 25min + redundante en .secrets/ |
| RAID 1 falla 1 disco | Hot-swap immediate + alarma Director |
| NVMe wear (TBW) | Enterprise-grade 1.4 PBW/TB + reserve 30% espacio |
| Cost overrun | Opción B fallback más económica |

---

## Métricas exit

- ✅ 0 disconnects 30 días consecutivos disco productivo
- ✅ DBCC CHECKDB 0 errors weekly
- ✅ INV-DISK-PRIMARY-NVME pass
- ✅ RTO <30min validado en DR drill
- ✅ Backup nightly + offsite weekly OK

---

## Decisión final

**[Pendiente Director]** — comprar hardware Opción A 250-450 €

---

**Memorias relacionadas**:
- `feedback_paveros_arquitectura_enjambre_objetivo` — Hub-Cajas 50 años
- `feedback_arquitectura_serve_produccion_nginx_nssm` — ADR-039
- `feedback_nunca_borrar_mover_a_obsoleto` — preservar evidencia
- `feedback_maxima_bd_perfecta` — perfección > velocidad
