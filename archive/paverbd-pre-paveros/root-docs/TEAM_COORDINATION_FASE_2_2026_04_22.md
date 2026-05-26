# 🤝 **TEAM COORDINATION — FASE 2: RLS HARDENING (22-23 abril)**

**Status**: Ready for immediate execution  
**Timeline**: 22-23 abril (martes-miércoles), 09:00 UTC  
**Duration**: ~30 minutos ejecución SQL + 2h análisis + validación  
**Bloqueadores Críticos**: 2 resueltos (rejected dies trigger, RLS gaps)

---

## 👥 **ROLES & RESPONSABILIDADES**

### **OPUS** (Arquitecto Seguridad)
**Responsabilidad**: RLS Architecture Review + Security Validation

**HOY (22 abril)**:
- **08:30 UTC**: Pre-execution review de V217-V225 scripts
- **09:00-09:30 UTC**: Live monitoring durante ejecución SQL
- **09:30-11:00 UTC**: Security policy review
  - Verificar 4 RLS policies implementadas correctamente
  - Revisar SESSION_CONTEXT propagation
  - Validar data masking functions
- **11:00-12:00 UTC**: Code review de bloqueadores resueltos
  - Verificar rejected dies trigger logic
  - Validar RLS gap fixes
- **16:00 UTC**: GATE 7 Pre-approval
  - Firmar "OPUS APPROVED" si todo OK
  - Reportar blockers si hay issues

**Entregables**:
- ✅ Security architecture review (1 página)
- ✅ RLS policy validation checklist
- ✅ GATE 7 pre-approval signature

---

### **SONNET** (Implementador Principal)
**Responsabilidad**: Execution + 177 Endpoint Decorators

**HOY (22 abril)**:
- **08:00 UTC**: Final verification de scripts V217-V225
- **09:00 UTC**: EXECUTE MASTER POWERSHELL SCRIPT
  ```powershell
  cd "F:\PaverBD\production"
  .\EXECUTE_FASE_2_RLS_HARDENING_COMPLETA.ps1
  ```
- **09:00-09:30 UTC**: Monitor execution en vivo (watch logs)
- **09:30-11:00 UTC**: Backend implementation prep
  - Documentar 177 endpoints que necesitan @rls_required
  - Crear mapping: endpoint → RLS_table → filter_column
  - Generar decorator template code (Python)

**MAÑANA (23 abril)**:
- **09:00-18:00 UTC**: Implementar 177 @rls_required decorators
  - RRHH: 138 endpoints
  - Engineering: 56 endpoints
  - Commercial: 101 endpoints
  - Quality: 90 endpoints
- **Paralelo**: Test cada decorator en dev environment

**Entregables**:
- ✅ FASE 2 SQL scripts executed (status: PASS)
- ✅ 177 decorators implemented (Python code)
- ✅ Decorator validation tests (pytest)
- ✅ Backend integration complete

---

### **HAIKU** (QA & Testing Lead)
**Responsabilidad**: RLS Isolation Tests + Validation

**HOY (22 abril)**:
- **09:30-11:00 UTC**: RLS Isolation Testing
  - Test 1: User A cannot see User B department data
  - Test 2: Manager can see team data
  - Test 3: Admin can see all data
  - Test 4: Data masking applied correctly
- **11:00-12:00 UTC**: Session context validation
  - Verify SESSION_CONTEXT set correctly on login
  - Validate context propagates to all queries
- **14:00-15:00 UTC**: 54 RLS gap verification
  - Check all 54 gaps marked as CLOSED
  - Verify database policies blocking data leakage
  - Run gap registry validation queries

**MAÑANA (23 abril)**:
- **09:00-17:00 UTC**: End-to-end RLS testing with SONNET
  - Test real API calls with @rls_required decorators
  - Multi-user scenarios (concurrent sessions)
  - Edge cases (role changes, permission transitions)

**Entregables**:
- ✅ RLS isolation test report (3/3 PASS)
- ✅ SESSION_CONTEXT validation (PASS)
- ✅ Gap closure verification (54/54 PASS)
- ✅ E2E RLS testing summary

---

### **PM** (Project Manager & Coordinator)
**Responsabilidad**: Team Sync + Escalation + GATE 7

**HOY (22 abril)**:
- **08:00 UTC**: Send Slack message: "FASE 2 execution starting at 09:00 UTC"
- **09:00 UTC**: Post: "PHASE 2 EXECUTING NOW"
- **09:00-09:30 UTC**: Monitor Slack channel for issues
  - If BLOCKER: Immediate escalation
  - If WARNING: Log, continue monitoring
- **11:00 UTC**: Sync meeting (15 min)
  - OPUS: "Security review status?"
  - SONNET: "Execution status?"
  - HAIKU: "Testing started?"
  - PM: Decision on blocker resolution
- **16:00 UTC**: GATE 7 Pre-Check
  - Collect signatures from OPUS/SONNET/HAIKU
  - If all yes: Proceed to backend work
  - If any no: Escalate, assign resolution

**MAÑANA (23 abril)**:
- **09:00 UTC**: Morning standup (team sync on decorator progress)
- **17:00 UTC**: EOD status: "177 decorators on track for GATE 7 sign-off"
- **18:00 UTC**: Final GATE 7 coordination
  - All 4 signatures collected
  - Bloqueadores verified resolved
  - 47 experts ready for validation briefing

**Entregables**:
- ✅ Team sync notes (2 meetings)
- ✅ GATE 7 sign-off package (4/4 signatures)
- ✅ Escalation log (if blockers)

---

## 🎯 **EXECUTION TIMELINE**

```
HOY (22 abril)
├─ 08:00-08:30: PRE-CHECKS (SONNET, OPUS, HAIKU ready?)
├─ 08:30-09:00: FINAL REVIEW (scripts, execution plan)
├─ 09:00-09:30: EXECUTE FASE 2 SQL (PowerShell master script)
├─ 09:30-11:00: OPUS security review + HAIKU testing starts
├─ 11:00-12:00: SONNET prep backend decorators
├─ 12:00-14:00: BREAK + Backend planning
├─ 14:00-15:00: HAIKU RLS gap verification
├─ 15:00-16:00: Analysis + issue resolution (if needed)
├─ 16:00-16:30: GATE 7 PRE-APPROVAL (OPUS signs if OK)
└─ 16:30-17:00: PM sync + decision

MAÑANA (23 abril)
├─ 09:00-09:30: Team standup
├─ 09:00-18:00: SONNET implements 177 decorators (PARALELO)
├─ 09:00-18:00: HAIKU E2E testing with SONNET
├─ 17:00-18:00: Final validation + GATE 7 signoff
└─ 18:00: GATE 7 COMPLETE (4/4 SIGNATURES)
```

---

## ✅ **GATE 7 CRITERIA (GATE 7 Sign-off)**

**Must achieve ALL 5 criteria**:

1. ✅ **177/177 endpoints decorated**
   - @rls_required decorator on all 177 endpoints
   - RRHH (138), Engineering (56), Commercial (101), Quality (90)
   - Verification: Endpoint registry shows 100% coverage

2. ✅ **54/54 RLS gaps closed**
   - All 54 identified gaps remediated
   - Database policies enforcing RLS at table level
   - Verification: Gap registry shows 100% RESOLVED

3. ✅ **0% data leakage in testing**
   - User A cannot see User B data in any scenario
   - Multi-user tests passing
   - SESSION_CONTEXT properly isolated
   - Verification: RLS isolation test report (PASS)

4. ✅ **2 Critical blockers resolved**
   - Bloqueador #1: Rejected dies trigger implemented + tested
   - Bloqueador #2: RLS gaps fixed + validated
   - Verification: Both triggers/policies active

5. ✅ **4/4 Team Signatures**
   - OPUS: ✓ (Security architecture validated)
   - SONNET: ✓ (Implementation complete)
   - HAIKU: ✓ (Testing complete, 0% leakage)
   - PM: ✓ (Coordination complete, blockers resolved)

---

## 🚨 **BLOQUEADOR RESOLUTION PROTOCOL**

### If Issue Found During Execution:

**Step 1: Identify (HAIKU)**
- What specifically failed?
- Is it CRITICAL (blocks GATE 7) or MINOR (warning)?

**Step 2: Escalate (PM)**
- If CRITICAL: Call Slack #paverbd-deployment (immediate)
- If MINOR: Log, continue execution

**Step 3: Fix (SONNET + OPUS)**
- CRITICAL: Stop other work, resolve immediately
- MINOR: Add to post-FASE 2 backlog

**Step 4: Validate (HAIKU)**
- Re-test the fix
- Verify no new issues introduced

**Step 5: Document (PM)**
- Record issue, resolution, time spent
- Add to FASE 2 final report

---

## 📋 **DOCUMENTATION DELIVERABLES**

After FASE 2 complete:

- ✅ FASE_2_EXECUTION_REPORT_2026_04_23.md (status, metrics, blockers resolved)
- ✅ RLS_VALIDATION_REPORT_177_ENDPOINTS.md (decorator implementation, testing)
- ✅ GATE_7_SIGNOFF_PACKAGE.md (4/4 signatures, criteria met)
- ✅ BLOQUEADOR_RESOLUTION_SUMMARY.md (rejected dies trigger, RLS gaps)
- ✅ Team meeting notes + decision log

---

## 🔗 **CRITICAL SLACK CHANNEL: #paverbd-deployment**

**Messages expected during execution**:

- **09:00** "FASE 2 execution starting now"
- **09:15** "SQL scripts executing... [progress]"
- **09:30** "All SQL scripts completed ✅"
- **11:00** "OPUS security review in progress"
- **12:00** "SONNET starting backend decorators"
- **14:00** "HAIKU RLS gap verification complete"
- **16:00** "GATE 7 pre-approval: [status]"
- **18:00** (next day) "GATE 7 COMPLETE: 4/4 signatures"

**If blocker detected**: "🚨 BLOCKER DETECTED: [description]. Escalation: [action]"

---

## 📞 **ESCALATION CONTACTS**

- **OPUS** (Security issues): opus@paver.com | Slack: @opus
- **SONNET** (Implementation issues): sonnet@paver.com | Slack: @sonnet
- **HAIKU** (Testing issues): haiku@paver.com | Slack: @haiku
- **PM** (Coordination): pm@paver.com | Slack: @pm

---

## ✨ **SUCCESS DEFINITION**

**FASE 2 SUCCESS** = 

> *4/4 team signatures on GATE 7 + 177 decorators implemented + 54 gaps closed + 0% data leakage + 2 blockers resolved + 47 experts approved*

**If achieved by EOD 23 abril 18:00 UTC**: 🏆 Ready for FASES 3-9

---

**Document Generated**: 2026-04-22  
**Execution Status**: READY  
**Next Phase**: Backend @rls_required decorator implementation (SONNET)
