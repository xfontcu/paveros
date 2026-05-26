# Change Management — PaverBD

## Branches Git

- `main` — producción. Solo merges de `develop` tras aprobación.
- `develop` — integración. PRs desde feature branches.
- `feature/<descripcion>` — trabajo en curso. PR a develop.
- `hotfix/<descripcion>` — fix urgente directo a main + back-merge a develop.

## PR Checklist

Cualquier PR debe cumplir:

- [ ] Tests pytest pasan (`pytest tests/ -q`)
- [ ] TypeScript build verde (`tsc && vite build`)
- [ ] Vitest pasa (`npm test -- --run`)
- [ ] Sin warnings de lint (`eslint .`)
- [ ] Cobertura no baja >2%
- [ ] CHANGELOG.md actualizado si feature visible al usuario
- [ ] Migración DDL incluida en `database/migrations/Vxxx_<descripcion>.sql` si toca schema
- [ ] Tests E2E críticos verdes (Playwright) si cambio toca UI
- [ ] Aprobación de al menos 1 reviewer
- [ ] Sin secretos commiteados (gitleaks pre-commit hook)

## Despliegue a producción

Pre-flight:
1. Tests CI verdes en main.
2. Backup pre-deploy ejecutado (FULL).
3. Migración DDL probada en STAGING.
4. Plan de rollback documentado.

Deploy:
```powershell
# Ventana de mantenimiento (si necesaria): 22:00–22:15
git fetch && git checkout main && git pull
# Aplicar migraciones SQL
sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i database/migrations/Vxxx.sql
# Restart backend
.\restart_uvicorn.ps1
# Smoke tests
pytest tests/test_smoke.py -q
# Frontend
cd frontend && npm run build && copy dist\* nginx_html\
```

Post-deploy:
1. Verificar `/healthz/workers` = healthy 6/6
2. Verificar dashboards Grafana sin alertas activas
3. Smoke test manual: login + cargar dashboard
4. Comunicar fin de despliegue a equipos

## Rollback

Si despliegue falla:
1. `git checkout main && git revert <commit>` o `git reset --hard <prev_tag>`
2. Restore SQL si migración aplicó cambios destructivos:
   ```sql
   RESTORE DATABASE PaverBD FROM DISK = '<pre_deploy_backup>.bak' WITH REPLACE;
   ```
3. Restart servicios.
4. Post-mortem documentado en `docs/postmortems/YYYY-MM-DD.md`.

## Hotfix de emergencia

1. Crear `hotfix/<descripcion>` desde `main`.
2. Fix mínimo y enfocado.
3. PR fast-track con 1 aprobación (en vez de 2).
4. Merge a `main` + back-merge a `develop`.
5. Despliegue + post-mortem.
