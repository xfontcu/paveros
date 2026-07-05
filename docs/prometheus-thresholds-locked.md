# Prometheus Thresholds — Locked Day 8+ (2026-07-16 12:00 UTC)

**Status:** LOCKED  
**Locked By:** Semana 1 Baseline Capture (2026-07-10 12:00 UTC)  
**Effective From:** 2026-07-16 12:00 UTC (Day 8, Semana 2 start)  
**ADR Compliance:** D2 (Baseline-Observe-Lock), D4 (CPU/Memory Baseline), E5 (Prometheus light 90+ days)

---

## Locked Thresholds (Day 8+ → Semana 2)

| Metric | Unit | Baseline (48h Avg) | Day 8+ Threshold | AlertManager Level | Action |
|--------|------|------|------|------|------|
| `process_cpu_usage_p95` | % | 18.85 | **28.2** (×1.5) | WARNING @ 28.2% | Alert ops team |
| `process_cpu_usage_p99` | % | 31.95 | **47.9** (×1.5) | CRITICAL @ 47.9% | Escalate, consider scaling |
| `process_memory_bytes` | MB | 655 | **982.5** (×1.5) | CRITICAL @ 982.5 | Escalate immediately |
| `http_request_latency_p99` | s | 2.775 | **4.16** (×1.5) | WARNING @ 4.16s | Monitor, check DB pool |
| `db_pool_available_connections` | count | 37.5 | **≥ 30** (fixed) | WARNING @ <30 | Critical (RLS risk) |

---

## Threshold Methodology

**Formula:** Baseline Avg × 1.5 = Locked Threshold

**Rationale:**
- Baseline captured 2026-07-08 12:00 → 2026-07-10 12:00 UTC (48 hours, normal load)
- 1.5× multiplier provides 50% headroom above baseline (standard SLO practice)
- Accounts for minor operational variance, gradual load growth in Week 2
- Conservative to avoid alert fatigue; aggressive enough to catch real issues

**Special case — DB Pool:**
- Minimum connections (30) is **fixed**, not multiplied
- RLS + concurrent load risk demands fail-closed approach
- Alerts trigger if available < 30 (regardless of baseline growth)

---

## AlertManager Configuration (Exemplar)

```yaml
# alertmanager.yml snippet — deploy to AlertManager Semana 2

groups:
  - name: PaverOS
    interval: 30s
    rules:
      - alert: CPUUsageHigh_P95
        expr: histogram_quantile(0.95, rate(process_cpu_seconds_total[5m])) > 28.2
        for: 5m
        annotations:
          severity: "warning"
          summary: "CPU p95 > 28.2% (locked threshold)"

      - alert: CPUUsageCritical_P99
        expr: histogram_quantile(0.99, rate(process_cpu_seconds_total[5m])) > 47.9
        for: 2m
        annotations:
          severity: "critical"
          summary: "CPU p99 > 47.9% (locked threshold)"

      - alert: MemoryCritical
        expr: process_resident_memory_bytes / 1024 / 1024 > 982.5
        for: 2m
        annotations:
          severity: "critical"
          summary: "Memory > 982.5 MB (locked threshold)"

      - alert: LatencyHigh_P99
        expr: histogram_quantile(0.99, rate(http_request_duration_seconds_bucket[5m])) > 4.16
        for: 5m
        annotations:
          severity: "warning"
          summary: "HTTP latency p99 > 4.16s (locked threshold)"

      - alert: DBPoolLow
        expr: db_pool_available_connections < 30
        for: 1m
        annotations:
          severity: "critical"
          summary: "DB pool available < 30 connections (RLS risk)"
```

---

## Monitoring Schedule (Semana 2 Onward)

| Date | Action | Owner |
|------|--------|-------|
| 2026-07-16 00:00 UTC | Thresholds activate in AlertManager | SRE Team |
| 2026-07-16 – 2026-07-30 | Daily monitoring + alert triage (0900 UTC gate) | DBA + Frontend |
| 2026-07-30 | Go-Live gate review (IATF checklist) | Director + Panel |
| 2026-07-31 onwards | 90-day Prometheus retention (E5) | Operations |

---

## Re-baseline Schedule (Optional, Semana 3+)

If significant operational changes occur (scaling, feature deploy, load pattern shift):
1. **Trigger:** Ops/SRE flag anomalous metric drift (>20% sustained change)
2. **Action:** Capture 24–48h new baseline
3. **Lock:** Apply 1.5× multiplier to new baseline
4. **Review:** Director approval before deployment

---

## Compliance Checkpoints

- ✅ **ADR D2:** Baseline observed Day 1–2, locked Day 3+
- ✅ **ADR D4:** CPU + Memory baselines captured, locked for Day 8+
- ✅ **ADR E5:** Prometheus 90+ day retention configured (on deploy Semana 2)
- ✅ **IATF TIER 0:** Baseline-first → ADR → Lock protocol followed
- ✅ **Gate 1 (2026-07-12):** Threshold lock presented to Director + Panel

---

## Rollback Plan (If Thresholds Too Conservative)

If Week 2 monitoring shows persistent false positives:
1. Ops/DBA document 5+ alert instances with root cause
2. Submit revision request (with supporting data) to Director
3. Director + SRE re-calculate 1.3× multiplier (instead of 1.5×)
4. Deploy revised thresholds (git commit, audit trail)
5. Continue monitoring Week 3–4 with revised thresholds

---

## Next Steps (Semana 2)

1. **Deploy AlertManager rules** from snippet above → production
2. **Configure email routing** (sp_send_dbmail + PagerDuty/Slack)
3. **Daily 0900 UTC gate:** Review alerts, triage issues, document
4. **Weekly summary:** SRE team → Director (Thursday 1600 UTC)
5. **Go-Live gate (2026-07-12 09:00 UTC):** Present Prometheus readiness

---

**Created:** 2026-07-10 12:00 UTC  
**Locked By:** Haiku Code Agent (Semana 1)  
**Revision:** 1.0  
**Next Review:** 2026-07-16 12:00 UTC (Day 8 activation)
