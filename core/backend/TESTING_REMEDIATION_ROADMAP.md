# Testing Remediation Roadmap
## Spare Parts & Stock Management Workflows
### PaverOS Backend — Sprint Plan (3-4 weeks)

**Status:** PLAN READY FOR EXECUTION  
**Start Date:** 2026-06-17 (Monday)  
**End Date:** 2026-07-08 (Tuesday)  
**Resource:** 1 QA Engineer (full-time) + 1 Backend Engineer (part-time, 20%)

---

## PHASE 1: FOUNDATION TESTS (Weeks 1-2, Days 1-10)

### Week 1: Unit Tests + Load Infrastructure

#### Day 1-2: Unit Test Implementation (25 tests)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Happy path tests (4) | 4 | QA Eng | test_consume_stock_success, test_receive_stock_success, etc. |
| Validation tests (5) | 6 | QA Eng | test_insufficient_stock_fails_409, test_negative_quantity_rejected, etc. |
| Reservation tests (4) | 5 | QA Eng | test_reserve_then_consume, test_reserve_exceeds_available_409, etc. |
| RLS isolation tests (3) | 4 | QA Eng | test_rls_isolation_user_company_a_cannot_see_company_b, etc. |
| **Subtotal** | **19** | — | **All tests runnable via pytest** |

**Success Criteria:**
- [ ] All 25 tests run: `pytest tests/test_stock.py -v`
- [ ] Coverage ≥90%: `pytest tests/test_stock.py --cov=app.services.stock_service --cov=app.api.routes.stock`
- [ ] No flaky tests (run 2x locally, must pass both times)
- [ ] CI/CD integration: Tests run on every commit to `main/develop`

#### Day 2-3: Integration Test Framework Setup (2 scenarios)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Conftest fixtures for DB | 3 | Backend Eng | Test database connection pooling |
| Full workflow happy path | 6 | QA Eng | PO → Receipt → Inspect → Consume workflow |
| Quality defect workflow | 5 | QA Eng | Receiving → Inspection failure → CAR |
| **Subtotal** | **14** | — | **2 integration tests PASSING** |

**Success Criteria:**
- [ ] Both scenarios PASS when run: `pytest tests/test_stock.py -m integration -v`
- [ ] No flaky tests (run 2x with real DB)
- [ ] Execution time <5 min per scenario

#### Day 4: Load Test Infrastructure
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Install k6 + metrics backend (InfluxDB) | 2 | DevOps | Load test environment ready |
| Create k6 baseline script (normal load) | 4 | QA Eng | test_stock_load_normal.js |
| Grafana dashboard setup | 2 | DevOps | Real-time metrics visualization |
| **Subtotal** | **8** | — | **Load infrastructure ready** |

**Success Criteria:**
- [ ] k6 installed locally: `k6 --version`
- [ ] Script syntax valid: `k6 run load-tests/test_stock_load_normal.js --dry-run`
- [ ] Grafana dashboard displays metrics

#### Day 5: Load Test Execution (Normal Load)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Run normal load (10 users, 30 min) | 0.5 | QA Eng | Load test report |
| Capture p50, p95, p99 latencies | 0.5 | QA Eng | Performance baseline |
| Identify bottlenecks (if any) | 2 | Backend Eng | Database query optimization recommendations |
| **Subtotal** | **3** | — | **Baseline latencies established** |

**Success Criteria:**
- [ ] p99 latency <2s (normal load)
- [ ] Error rate <1%
- [ ] Report saved: `load-tests/results/test_stock_load_normal_2026_06_16.html`

---

### Week 2: Integration Tests + Security Tests

#### Day 6: Complete Integration Test Suite (5 scenarios)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Concurrent movements test (race condition) | 6 | QA Eng | test_concurrent_stock_movements_no_negative_stock |
| RLS isolation test (multi-tenant) | 6 | QA Eng | test_rls_isolation_full_workflow |
| Audit trail completeness test | 5 | QA Eng | test_audit_trail_completeness_all_operations |
| **Subtotal** | **17** | — | **All 5 integration tests READY** |

**Success Criteria:**
- [ ] All 5 integration tests PASS: `pytest tests/test_stock.py -m integration`
- [ ] No failures after re-runs
- [ ] Execution time <10 min total

#### Day 7: Security Tests (3 scenarios)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| SQL injection prevention tests | 5 | Security Eng | Test malicious payloads blocked |
| Rate limiting tests | 4 | QA Eng | Verify 429 responses after limit |
| Authorization tests | 4 | Security Eng | Warehouse staff cannot delete audit_ledger |
| **Subtotal** | **13** | — | **Security tests PASSING** |

**Success Criteria:**
- [ ] All 3 security tests PASS
- [ ] No SQL injection vulnerabilities detected
- [ ] Rate limiting enforced at endpoint layer

#### Day 8: Failover & Concurrency Tests
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Stock movement transaction rollback test | 5 | Backend Eng | Verify ACID compliance |
| Optimistic locking test (concurrency token) | 4 | Backend Eng | Prevent lost updates |
| Pessimistic locking test (SELECT FOR UPDATE) | 4 | Backend Eng | Serialize concurrent access |
| **Subtotal** | **13** | — | **Failover tests READY** |

**Success Criteria:**
- [ ] All failover tests execute without errors
- [ ] No data corruption in concurrent scenarios

#### Day 9: Performance Baselines + UAT Planning
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Capture performance baselines | 3 | QA Eng | Latency targets established |
| Schedule UAT sessions with warehouse/planning teams | 2 | Product Mgr | Calendar invites sent |
| Prepare UAT test scripts | 4 | QA Eng | 3 UAT workflows documented |
| **Subtotal** | **9** | — | **Performance baseline + UAT ready** |

**Success Criteria:**
- [ ] Latency baselines documented (p50, p95, p99)
- [ ] UAT sessions scheduled (Weeks 3-4)
- [ ] Test scripts reviewed by warehouse manager

#### Day 10: Regression Test Suite
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Cost analysis report regression | 3 | QA Eng | Reports still accurate post-migration |
| Work order reporting regression | 3 | QA Eng | Stock costs visible in WO detail |
| Audit trail regression | 2 | QA Eng | Stock movements logged in audit |
| **Subtotal** | **8** | — | **Regression suite PASSING** |

**Success Criteria:**
- [ ] All regression tests PASS
- [ ] No silent breakage in existing features

---

## PHASE 2: VALIDATION & UAT (Weeks 3-4, Days 11-28)

### Week 3: Load Test Escalation + UAT Kickoff

#### Day 11: Peak Load Test (50 users, 500 movements/min, 10 min)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Run peak load test | 0.5 | QA Eng | Peak load report |
| Analyze bottlenecks | 2 | Backend Eng | Database query optimization |
| Document results | 1 | QA Eng | Peak load baseline captured |
| **Subtotal** | **3.5** | — | **Peak load validated** |

**Success Criteria:**
- [ ] p99 latency <5s
- [ ] Error rate <1%
- [ ] No cascading failures

#### Day 12-13: Spike Load Test (100 users, Black Friday scenario)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Run sustained spike test (100 users, 5 min) | 0.5 | QA Eng | Spike test report |
| Verify recovery after load drops | 1 | QA Eng | System recovers within 2 min |
| Document findings | 1 | QA Eng | Spike test baseline |
| **Subtotal** | **2.5** | — | **Spike load validated** |

**Success Criteria:**
- [ ] System survives without crashes
- [ ] No data loss or corruption
- [ ] Recovery time <2 min

#### Day 13-14: UAT Session 1 (Warehouse Staff)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Receiving inspection workflow | 2 | Warehouse Mgr | Scenario 1 tested with real users |
| Feedback collection | 1 | Product Mgr | UAT findings documented |
| Bug triage | 1 | Backend Eng | Critical issues identified |
| **Subtotal** | **4** | — | **UAT Session 1 COMPLETE** |

**Success Criteria:**
- [ ] Warehouse staff can complete workflow <2 min per lot
- [ ] No critical UI/UX issues
- [ ] Feedback documented in JIRA

### Week 4: UAT Completion + Final Validation

#### Day 15-16: UAT Session 2 (Planning Team)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Reserve parts for work order workflow | 2 | Planner | Scenario 2 tested |
| Feedback collection | 1 | Product Mgr | Planning team feedback |
| Incorporate fixes from Session 1 | 2 | Backend Eng | Bug fixes deployed |
| **Subtotal** | **5** | — | **UAT Session 2 COMPLETE** |

#### Day 17-18: UAT Session 3 (Admin/Supervisor)
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Stock count adjustment workflow | 2 | Admin | Scenario 3 tested |
| Audit trail export validation | 1 | Admin | Can export audit for compliance |
| Fix remaining issues | 2 | Backend Eng | Final bug fixes |
| **Subtotal** | **5** | — | **UAT Session 3 COMPLETE** |

#### Day 19: Final Validation Run
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Execute all test suites (unit + integration + load) | 2 | QA Eng | Full test report |
| Verify no regressions from fixes | 1 | Backend Eng | Quality gate pass |
| Prepare production sign-off | 1 | Product Mgr | Go/no-go decision |
| **Subtotal** | **4** | — | **All tests PASS** |

**Success Criteria:**
- [ ] Unit tests: ≥90% coverage
- [ ] Integration tests: 5/5 PASS
- [ ] Load tests: p99 <5s, errors <1%
- [ ] Security tests: All PASS
- [ ] Failover tests: RTO <5 min
- [ ] UAT: 3/3 workflows sign-off

#### Day 20-22: Documentation & Knowledge Transfer
| Task | Est. Hours | Owner | Deliverable |
|------|-----------|-------|-------------|
| Test execution report (final) | 3 | QA Eng | Executive summary + test results |
| SRE runbook for stock management incidents | 4 | SRE Lead | On-call procedures |
| Monitoring dashboard validation | 2 | SRE Lead | All 6 alerts configured + tested |
| Training materials | 4 | Product Mgr | User guides for warehouse/planning/admin |
| **Subtotal** | **13** | — | **Documentation ready for production** |

**Success Criteria:**
- [ ] Test report signed by QA lead
- [ ] SRE runbook reviewed + approved
- [ ] All 6 alerts firing correctly
- [ ] User training videos recorded (or docs reviewed)

---

## PHASE 3: PRODUCTION GATE (Days 23-28)

### Pre-Production Checklist

| Requirement | Target | Status | Verified By |
|-------------|--------|--------|-------------|
| Unit test coverage | ≥90% | [ ] | QA Lead |
| Integration tests | 5/5 PASS | [ ] | QA Lead |
| Load test p99 latency | <5s | [ ] | SRE Lead |
| Load test error rate | <1% | [ ] | SRE Lead |
| Failover RTO | <5 min | [ ] | SRE Lead |
| Security tests | All PASS | [ ] | Security Eng |
| UAT sign-off | 3/3 workflows | [ ] | Product Mgr |
| Monitoring & alerts | 6/6 configured | [ ] | SRE Lead |
| Audit trail immutability | Verified | [ ] | DBA |
| RLS policy enforcement | 100% | [ ] | DBA |

### Go/No-Go Decision
- **Decision Date:** 2026-07-08 (End of sprint)
- **Decision Maker:** CTO + Product Lead
- **Approval Required:** All checklist items marked [✓]
- **Escalation:** Any CRITICAL or MAJOR blockers → remediate + retest

---

## RESOURCE ALLOCATION

### Team Composition
| Role | Name | Allocation | Start | End |
|------|------|-----------|-------|-----|
| QA Engineer | TBD | 100% | 2026-06-17 | 2026-07-08 |
| Backend Engineer | TBD | 20% | 2026-06-17 | 2026-07-08 |
| SRE Lead | Xavier Fontcuberta | 10% | 2026-06-17 | 2026-07-08 |
| Product Manager | TBD | 5% | 2026-06-17 | 2026-07-08 |
| DBA | TBD | 5% | 2026-06-17 | 2026-07-08 |

### Budget Estimate
- **QA Engineer:** 28 days × 8h = 224 hours
- **Backend Engineer:** 28 days × 1.6h = 45 hours
- **SRE Lead:** 28 days × 0.8h = 22 hours
- **Product Manager:** 28 days × 0.4h = 11 hours
- **DBA:** 28 days × 0.4h = 11 hours
- **Total:** ~313 hours (~2 FTE-months)

---

## DEPENDENCIES & BLOCKERS

| Item | Blocker | Mitigation |
|------|---------|-----------|
| Real test DB (clone of production) | Need DB admin access | Schedule backup + restore with DBA |
| k6 installation & setup | May need DevOps support | Use Docker k6 image if needed |
| JWT token generation for tests | Requires auth service knowledge | Copy from conftest.py fixtures |
| Production-like data volume | For performance baselines | Use synthetic data load or production copy |
| UAT scheduling with warehouse team | User availability | Coordinate 2 weeks in advance |

---

## COMMUNICATION PLAN

### Weekly Sync (Every Friday 10:00 AM)
- Sprint progress (% complete)
- Blockers & escalations
- Test results summary
- Next week priorities

### Daily Standup (9:30 AM)
- Yesterday's work
- Today's plan
- Blockers

### Go/No-Go Review (2026-07-08, 2:00 PM)
- Final test results
- UAT feedback
- Production readiness decision

---

## SUCCESS METRICS

| Metric | Target | Week 1 | Week 2 | Week 3 | Week 4 |
|--------|--------|--------|--------|--------|--------|
| Unit test count | 25 | 25 | 25 | 25 | 25 |
| Unit test pass rate | 100% | 80% | 90% | 95% | 100% |
| Integration test count | 5 | 2 | 5 | 5 | 5 |
| Integration test pass rate | 100% | 50% | 80% | 95% | 100% |
| Load test p99 latency | <5s | Baseline | Baseline | <5s | <5s |
| Load test error rate | <1% | Baseline | Baseline | <1% | <1% |
| UAT sessions | 3 complete | — | — | 2 | 3 |
| UAT sign-off | 100% | — | — | 67% | 100% |

---

## RISKS & MITIGATION

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|-----------|
| Load test infrastructure setup delays | 1-2 day slip | MEDIUM | Pre-install k6, InfluxDB on Day 1 |
| DB connection issues for integration tests | 1-2 day slip | MEDIUM | Have DBA standby for DB troubleshooting |
| UAT scheduling conflicts | 2-3 day slip | MEDIUM | Coordinate 2 weeks in advance, schedule backup dates |
| Critical bug found in UAT | Scope creep | MEDIUM | Triage: only CRITICAL bugs in-scope, rest post-launch |
| Performance targets not met | Scope creep | LOW | Have backend engineer ready for optimization |

---

## APPROVAL & SIGN-OFF

- [ ] QA Lead: Approved test plan
- [ ] Backend Lead: Approved resource allocation
- [ ] Product Lead: Approved UAT schedule
- [ ] CTO: Approved go-to-production criteria

**Plan Approved By:** _________________ **Date:** _________

---

## APPENDIX: Test Execution Checklist

### Daily Checklist (QA Engineer)
- [ ] Unit tests pass: `pytest tests/test_stock.py -v`
- [ ] Integration tests pass: `pytest tests/test_stock.py -m integration -v`
- [ ] Coverage ≥90%: `pytest tests/test_stock.py --cov`
- [ ] No new flaky tests
- [ ] All tests committed to git
- [ ] CI/CD pipeline green

### Weekly Checklist (QA Lead)
- [ ] All planned tests completed
- [ ] Test report updated
- [ ] UAT feedback incorporated
- [ ] No critical blockers
- [ ] Team status shared with stakeholders

### Production Gate Checklist (CTO)
- [ ] All test suites PASS
- [ ] Coverage ≥90%
- [ ] Performance baselines met
- [ ] UAT sign-off confirmed
- [ ] Monitoring & alerts tested
- [ ] Production deployment approved

---

**Document Version:** 1.0  
**Last Updated:** 2026-06-16  
**Next Review:** Weekly Friday sync
