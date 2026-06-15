# 📜 ESTADO CANÓNICO PAVERBD — 2026-06-11 23:30 UTC (REV 2)

**ESTE ES EL ÚNICO DOCUMENTO DE ESTADO VÁLIDO.** Sustituye al REV 1 de las 21:00 (RBAC y M-2110 cambiaron esa misma noche). Informes que declaren bloqueadores V703-V760/RBAC/M-2110 están en `_obsolete\`.

**Verificación**: SUITE MITOCONDRIAL 36 checks FORMA 1/2/3 — **2 pasadas consecutivas 36/36 PASS, 0 FAIL** (2026-06-11 23:00 y 23:15 UTC) + stack completo (BD, backend, nginx, frontend).

---

## VEREDICTO GLOBAL: 🟢 SISTEMA OPERATIVO Y VERIFICADO

| Capa | Estado | Evidencia |
|------|--------|-----------|
| BD PaverBD_STAGING | 🟢 36/36 PASS | Suite mitocondrial ×2 |
| Backend 8012 | 🟢 healthy, db:true | /health directo y vía nginx |
| Nginx 80/443 | 🟢 sirviendo frontend + proxy /api/v1 | HTTP 200, title=PaverOS |
| Frontend (dist) | 🟢 producción en :443 | (3001 = dev-server Vite, NO aplica en prod) |
| Backups | 🟢 3 válidos hoy con VERIFYONLY | POST-ESTADO (22:07), POST-V762, FINAL-V763 |

## MIGRACIONES APLICADAS HOY (2026-06-11)

V396 (52 cúpulas oficiales) · V694-V758 (batch governance) · **V748+V759+V760** (trazabilidad recambios IATF 8.5.2 portada a STAGING) · **V761** (matriz RBAC 49 roles, 369 perms) · **V762** (RLS biométrico fail-closed + BLOCK predicates) · **V763** (fix sistémico 196 triggers audit con guard @op NULL)

## MÉTRICAS VERIFICADAS (suite 36/36)

- **RBAC**: 369 role_permissions, 46 roles activos (3 test desactivados), 0 roles sin permisos, catálogo 115 permisos (15 nuevos: delete segregado, quality.approve, costing.read…)
- **Segregación IATF**: dome.admin y audit.delete SOLO ROL25+ROL46; ROL24 sin permisos prohibidos; ROL25 Soberano = L6 ✅
- **RLS**: 398 policies; biométrico fail-closed con clave correcta (test 4 escenarios PASS: sin contexto=0, propia=2, ajena=0, db_owner=2); 6 BLOCK predicates biométricos
- **Triggers**: 2.043 activos; 196 parcheados V763 (bug: statement de 0 filas crasheaba por @op NULL — detectado en vivo, corregido y verificado funcionalmente)
- **Enjambre/Pirámide**: 54 cúpulas (3 COMPANY activas: Pàver/Relem/Fontime + 2 test desactivadas), 0 cúpulas dept sin caja (18 cajas nuevas), 0 cajas huérfanas (4 duplicadas de marzo archivadas), token_level_lookup + sp_validate_escalation_path portados a STAGING y testeados (DEPTO→COMPANY ✅, DEPTO→GROUP rechazada ✅)
- **M-2110**: ACTIVO en modo REAL (3 dies activos ahora: M-2395, M-2041, M-2110). 5 componentes alineados con planos PDF (posiciones reales 0001/0002/0003/0013/0020, categorías die/punch, drawing_number = plano). Línea roja respetada: planos=verdad
- **Trazabilidad recambios**: spare_part_lot_traceability creada (espejo PaverBD, FK a raw_material_lots), lot_id/work_order_id en movements + FKs
- **Compliance**: 5 cláusulas IATF en compliance_matrix (niveles HONESTOS parcial/pendiente), security.user_companies=59 (mapeo real), V326 formalizada superseded→V326b
- **Integridad**: 0 huérfanos (role_perms, die_components, boxes), 0 FKs no confiables, 0 audit_ledger sin hash, fragmentación 1.16%
- **dbo.sp_set_session_context**: ya NO es stub — delega a sys (verificado con llamada calificada)

## SEGURIDAD FÍSICA

- Script reset password '1111' movido a `F:\PaverOS\_quarantine\` (⚠️ pendiente Xavier: confirmar rotación de la contraseña del Director)
- Backup corrupto 2KB en `F:\Backups\_cuarentena\`

## BACKUPS VÁLIDOS (todos VERIFYONLY+CHECKSUM PASS)

1. `PaverBD_STAGING-2026-06-11-POST-ESTADO-CANONICO.bak` (0.99 GB) — pre-RBAC
2. `PaverBD_STAGING-2026-06-11-POST-V762-MEJORAS.bak` (0.99 GB) — pre-V763
3. `PaverBD_STAGING-2026-06-11-FINAL-V763-MITOCONDRIAL-PASS.bak` — estado final
4. PRE-V703 (7.8GB), POST-V760 (7.63GB) — históricos

## PENDIENTES (requieren decisión/acción Xavier o tocan backend — fuera de mandato IA)

1. **MEJ-07 user_roles=1**: asignar roles a usuarios reales (¿quién es ROL19/ROL24/ROL25?) — sin esto el RBAC existe pero no opera
2. **MEJ-04**: extender BLOCK predicates a las ~395 tablas restantes (con smoke test, FASE 4)
3. **MEJ-03**: hash-chain v2 que ligue payload + congelar 999 exenciones (ventana planificada, 5.5M filas)
4. **MEJ-05/06/13/14**: fixes backend (consumo atómico, criptografía IV/salt, str(e), MFA mock) — código+reinicio = Director
5. **MEJ-08**: scripts incidencias 6 deptos (adaptar USE + columna; decidir si narrativa demo entra en STAGING)
6. **MEJ-21**: watchdog N2 Task Scheduler (15 min)
7. **MEJ-22**: 210 endpoints HTTP 500 (decisión B2, 16h, FASE 5)
8. **Enjambre identidades**: users=0 en 19 esquemas IAM de PaverBD (sync STAGING→holding, decisión arquitectónica)
9. **MEJ-15**: 674 columnas sin MS_Description (batch documental)
10. Rotación password Director (post-cuarentena script 1111)

## DECISIONES VIGENTES

ADR completo: `ADR_2026_06_11_DECISIONES_PANEL_47_EXPERTOS.md` (unanimidad 47/47: D1-D5 + E1-E5, secuencia E1→E2→baselines→E3→E4)

⚠️ Recordatorios técnicos: `migration_history.version` es VARCHAR (usar ORDER BY applied_at, no MAX) · proxy nginx es `/api/v1/` (no `/api/`) · frontend producción en :443, no :3001
