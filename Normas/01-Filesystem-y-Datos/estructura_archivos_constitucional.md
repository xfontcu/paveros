---
name: feedback-estructura-archivos-constitucional
description: "Regla constitucional estructura archivos PaverOS — raíz limpia, scripts categorizados, archive con fecha"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: f5780807-ccce-49d3-b713-196ecc10b206
---

# Regla constitucional — Estructura archivos PaverOS

Director 2026-05-27 — establecida tras Fase 4 cleanup masivo (109 renames + 1 commit atómico `b8f21d4`).

## Regla

1. **Raíz F:/PaverOS/** SOLO: `README.md`, `CLAUDE.md`, `boot.ps1`, configs (`.editorconfig`/`.gitignore`/`.pre-commit-*`)
2. **Scripts producción** → `backend/scripts/{visi,smoke,invariants,maintenance,sql}/`
3. **Scripts ops** (start/stop/restart/kill/backup) → `tooling/ops/`
4. **Scripts deprecated/experimentales** → `tooling/deprecated/legacy/`
5. **Scripts CI/bulk fixes históricos** → `tooling/ci/`
6. **Exploratorios ad-hoc** → `archive/YYYY-MM-DD_topic/`
7. **Audits forenses** → `audits/YYYY-MM-DD_topic/` (guiones, NUNCA underscore en fechas)
8. **Bootstrap sessions** → `bootstrap/sessions/YYYY-MM-DD_topic.md`
9. **Logs runtime** → `logs/` (todos gitignored)
10. **Datos extract VISI** → `storage/visi/extracts/` (gitignored)
11. **Backups locales `.git/`** → `archive/YYYY-MM-DD_topic_backup/` (gitignored por `archive/*_git_backup_pre_*/`)

## Why

- Profesionalidad visible primer vistazo (raíz minimal = proyecto maduro)
- Búsqueda rápida (estructura predecible — script ops siempre en tooling/ops/)
- Separation of concerns (canónico vs deprecated vs ad-hoc)
- Auditoría limpia (archive/ y audits/ siempre con fecha → ordenable y filtrable)
- Git history significativo (mover a archive/dated/ es trazable vs simplemente borrar)

## How to apply

Cada vez que se cree archivo nuevo, verificar destino correcto ANTES de crear:
- ¿Script producción que se ejecuta en pipeline? → `backend/scripts/<categoría>/`
- ¿Script one-off para investigar algo? → `archive/YYYY-MM-DD_<topic>/`
- ¿Script ops Windows? → `tooling/ops/`
- ¿Análisis forense con outputs? → `audits/YYYY-MM-DD_<topic>/`

Si raíz crece más allá de los esenciales → señal de alarma + cleanup.

## Doctrina derivada filter-repo

ANTES de `git filter-repo` o similar destructivo:
- `git stash -u` o commit TODOS los modified (no solo stagged)
- `git status` debe estar vacío
- Backup `.git/` obligatorio en `archive/YYYY-MM-DD_git_backup_pre_*/`
- Backup automáticamente gitignored

Ver [[session-2026-05-27-cleanup-structure-git-hygiene]]
