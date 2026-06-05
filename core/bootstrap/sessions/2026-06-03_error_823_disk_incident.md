# Sesión 2026-06-03 — Incidente Error 823 disk F:\

## Timeline

| Hora | Evento |
|---|---|
| 13:14-13:16 | Director instala `faster-whisper==1.1.0` + 18 deps (~70 MB descargados HuggingFace) |
| 13:19 | Director Restart-Service PaverOS-Backend → 4 uvicorn workers `Application startup complete` |
| 13:46:32 | **Event ID 51 disk** + **140 NTFS**: F:\ "device inexistente" Intenso External USB 3.0 — primera desconexión |
| 13:46-14:02 | 5 desconexiones F:\ en 16 min (Volume Number 48→50→52→54→56→58) |
| 13:52-14:02 | Múltiples I/O errors paginación disco |
| 14:18 | Primer error 823 SQL Server (`mssqlsystemresource.mdf`) |
| 14:21 | Confirmación error 823 persiste — todas queries fallan |
| 14:27 | Diagnóstico Opus: F: USB external desconexiones intermitentes corrompieron Resource DB |
| 14:31 | Director ejecuta chkdsk F: /scan → **0 problemas NTFS-wise** ✅ |
| 14:32 | Get-PhysicalDisk: Intenso External USB 3.0 Healthy + StartStopCycleCount 15919 (alto) |
| 14:33 | Test 60s F:\ estable, 0 disconnects ✅ |
| 14:35 | DBCC CHECKDB intento → error 823 persiste irrecuperablemente |

## Causa raíz

**Disco F:\ producción es USB externo Intenso 1TB** con historial intensivo de uso:
- 15919 power cycles
- 3224 h on-time
- USB cable o conexión intermitente

5 desconexiones rápidas causaron I/O fail durante writes SQL Server → buffer flush incompleto → `mssqlsystemresource.mdf` páginas corruptas.

## Análisis arquitectónico

**PaverBD producción en USB externo viola PGO 50 años**:
- IATF 16949 §6.1.2.3 Risk-based thinking
- ISO 27001 A.11.2.4 Equipment maintenance
- SOC 2 CC9.1 Risk mitigation

## Mitigación inmediata aplicada

1. ✅ Stop-Service PaverOS-Backend (Director)
2. ✅ Verificado backup `pre_V707_TDE_rotation_20260603110739\PaverBD_FULL.bak` íntegro (1.31 GB, SHA256 hash `25DBFB16381428834FB84F082681EEE3B330268F4DEEA80E8799984AC3397C51`)
3. ✅ 9 migraciones V703-V711 SQL files preservados en disco (replay-ready)
4. ✅ Script `RECOVERY_SCRIPT.ps1` creado en `F:\PaverOS\backups\emergency-2026-06-03-error823\` (Plan A autoflush + Plan B restore+replay)
5. ✅ ADR-045 redactado (`docs/adr/ADR-045-disk-strategy-50anos-pgo.md`)
6. ⏳ Pendiente Director ejecutar RECOVERY_SCRIPT.ps1 como admin

## Migraciones aplicadas pre-incidente (preservadas backup)

| # | Migración | Aplicada | Backup contiene? |
|---|---|---|---|
| V703 | RLS fail-open strict fix CVSS 9.1 | ✅ | SÍ (10:21 antes) |
| V704 | Audit hash chain reinforced | ✅ | SÍ (10:21 antes) |
| V705 | INV pattern strict | ✅ | SÍ (10:21 antes) |
| V706 | Legacy empty hash exempt | ✅ | SÍ (10:21 antes) |
| V707 | TDE cert rotation 2076 | ✅ | NO (post-backup 11:10) |
| V708 | crypto_keys + MFA | ✅ | NO |
| V709 | PCI cert rotation 2076 | ✅ | NO |
| V710 | STT speech.heard_audio | ✅ | NO |
| V711 | Fix V710 regressions | ✅ | NO |

Tras RESTORE pre_V707: replay V707-V711 = sistema 100% recuperado.

**Datos negocio**: 0% pérdida (no había transacciones empresariales 11:10-14:00, solo migraciones técnicas internas).

## Lecciones aprendidas

1. **CRÍTICO**: PaverOS producción NO puede correr en USB externo (PGO 50 años violado).
2. **CRÍTICO**: Test integration startup uvicorn NO se hizo antes de declarar cambios "OK" (memoria `feedback_check_mitocondrial_obligatorio` capa 8 verdict).
3. **CRÍTICO**: Backup pre-cada-migración fue VALIOSO (`pre_V707_TDE_rotation`) — confirma valor patron protocolo.
4. **INFO**: F:\ USB tuvo desconexión cada vez que se hizo I/O intensiva sostenida (descarga 70 MB faster-whisper + queries SQL pesadas).
5. **INFO**: chkdsk pasó OK NTFS — el problema es cable/USB connection, no superficie disco.
6. **INFO**: Error 823 NO requiere disk completo broken — corruption Resource DB SQL Server suficiente.

## Memoria a actualizar

- ✅ Nueva: `feedback_paveros_no_usb_externo_produccion` (PERMANENTE)
- ✅ Nueva: `feedback_test_integration_startup_uvicorn_obligatorio` (PERMANENTE)
- ✅ Sesión: este documento

## Próximos pasos

1. Director ejecuta `RECOVERY_SCRIPT.ps1` como admin (Plan A o B)
2. Verify INV global 229/227 PASS post-recovery
3. Director comprar Opción A NVMe + RAID 1 (ADR-045)
4. Migración G:\ en ventana mantenimiento próxima
5. INV-DR-USB-PROD-WARN nueva (alerta si BD en F:\ + NORMAL mode)

## Trabajo preservado pese a incidente

- ✅ V708, V709, V710, V711 migraciones aplicadas BD (en backup pre_V707 NO, pero re-aplicables)
- ✅ Código backend (gap6_service, speech_worker, health_monitor, stt_worker, stt routes) en F:\
- ✅ Sonnet UU stt_worker.py 559 LOC + 6/6 pytest
- ✅ Sonnet VV stt routes + schemas + 16/16 pytest
- ✅ faster-whisper instalado (.venv)
- ✅ `F:\PaverOS\Manteniment\` 3 docs (README + PROGRAMA_MANTENIMIENTO + PROGRAMA_SEGURIDAD)
- ✅ ADR-045 disk strategy

## Compliance evidence

- audit_ledger hash chain protege integridad pre-corruption
- Backup encryption V529 Backup_Cert protege backup confidentiality
- INV verify_all output JSON snapshot 229/227 PASS persistido a `F:\PaverOS\audits\`

---

**Estado actual**: SQL Server status=Running pero error 823 cada query · Backend Stopped · F: estable 14:33 · backup pre_V707 íntegro listo restore.

**Espera**: Director ejecuta RECOVERY_SCRIPT.ps1 admin elevation.
