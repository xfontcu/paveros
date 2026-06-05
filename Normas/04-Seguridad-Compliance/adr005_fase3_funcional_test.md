---
name: feedback-adr005-fase3-funcional-test
description: ADR-005 fase 3 verificado funcional end-to-end 2026-05-28. Director real ve solo is_demo_data=0; sandbox admin con see_demo_data=true ve todo. Tests sqlcmd reproducibles.
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c2e3285f-0d19-4554-bbb6-a54103926d26
---

Regla validada: ADR-005 fase 3 (V554d + middleware + fn_rls_company_and_demo) está IMPLEMENTADO Y FUNCIONA end-to-end en BD. La regla constitucional del Director "en modo implementación los datos no son reales, cuando entras con login no se ven los datos inventados solo ves datos reales" se aplica correctamente desde la capa SQL Server RLS.

**Why:** 2026-05-28 verificación E2E vía sqlcmd con SESSION_CONTEXT manual:
- Sin contexto → 78 staff (RLS bypass por user_company_id_guid IS NULL).
- Director real (company_id Páver `1960BF0D-541E-F111-BD92-3CE9F7C1ABEB` + see_demo_data=false) → 1 staff = Xavier Fontcuberta ✅
- Sandbox admin (see_demo_data=true) → 78 staff (Xavier + 77 seeds) ✅
- engineering.dies: Director 0 / admin 54 → confirma que todo el catálogo dies actual es seed
- engineering.die_components: Director 0 / admin 1265 → confirma que todos los componentes actuales son seeds

**How to apply:**
- Para validar ADR-005 fase 3 en cualquier tabla con is_demo_data + company_id:
  ```sql
  SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
  -- Login real (Director Páver):
  EXEC sp_set_session_context @key=N'see_demo_data', @value=N'false';
  EXEC sp_set_session_context @key=N'user_company_id_guid', @value=N'1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
  SELECT COUNT(*) FROM <tabla>;
  -- Sandbox admin:
  EXEC sp_set_session_context @key=N'see_demo_data', @value=N'true';
  SELECT COUNT(*) FROM <tabla>;
  ```
- Si Director ve 0 y eso es esperado (catálogo solo seeds), el filter funciona. Cuando empiecen a crearse filas reales (is_demo_data=0), Director las verá.
- Middleware SessionContextMiddleware._get_session_extras lee user.is_demo_data + system_state.mode → define see_demo_data automáticamente en login real.
