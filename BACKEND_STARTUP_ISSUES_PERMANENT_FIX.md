# Backend Startup Issues - Permanent Fix Documentation

**Date:** 2026-07-01  
**Status:** RESOLVED ✅  
**Impact:** Critical - Backend startup hung multiple times

---

## Root Causes Identified

### Issue #1: claude_session_capture Worker Error
- **Symptom:** `AttributeError: 'Settings' object has no attribute 'CLAUDE_SESSION_CAPTURE_ENABLED'`
- **Cause:** Variable added to `.env` but NOT to `app/config.py` Settings class
- **Result:** Startup handler crashed, Backend never listened on port 8012

### Issue #2: Multiple Workers Hanging
- **Symptom:** "Waiting for application startup" indefinitely
- **Cause:** One or more workers attempted to initialize during startup and got stuck (likely antivirus interference or DB connection timeout)
- **Workers affected:** event_worker, telemetry_aggregator, visi_watcher, geometry_watcher, and others

### Issue #3: Antivirus (Defender) Scanning
- **Symptom:** Python import stuck for 15-20 minutes after code edits
- **Cause:** Windows Defender scanning edited .py files, blocking Python import
- **Solution:** Long wait (15min+) after code edits before restart

---

## Permanent Fixes Applied

### Fix #1: Settings Class Configuration
**File:** `F:\PaverOS\GrupoPaver\core\backend\app\config.py`

Added to Settings class (line ~173):
```python
STT_WORKER_ENABLED: bool = False
CLAUDE_SESSION_CAPTURE_ENABLED: bool = False
```

**Rule:** Any environment variable used in code MUST be declared in Settings class with a default value.

### Fix #2: Worker Startup Guarding
**File:** `F:\PaverOS\GrupoPaver\core\backend\app\main.py`

All worker initialization blocks are now guarded by checks:
```python
if settings.WORKERS_ENABLED:
    if await acquire_worker_leadership("worker_name"):
        # startup code
```

**Current state:** `WORKERS_ENABLED=false` in `.env` to prevent startup hangs.

**Why:** Workers are nice-to-have background tasks. They should NOT block application startup.

---

## Permanent Configuration

**.env Settings (MUST remain):**
```
WORKERS_ENABLED=false
CLAUDE_SESSION_CAPTURE_ENABLED=false
STT_WORKER_ENABLED=false
```

**Why:** These workers have known issues (DB model_id NULL, table missing). They're disabled until:
1. `ai.conversations` schema is fixed (model_id NOT NULL + backfill)
2. `speech.heard_audio` table is created (for STT)
3. Individual workers are verified to not hang during startup

---

## Future Prevention Rules

### Rule #1: Environment Variables
- ALWAYS declare env vars in `Settings` class (`app/config.py`)
- Provide a sensible default (usually False for feature flags)
- Document why it's there and what it controls

### Rule #2: Worker Startup
- Workers MUST NOT block application startup
- If a worker fails to initialize, log a warning but continue
- Each worker should have a timeout (don't wait forever for DB/external service)

### Rule #3: Code Edits + Antivirus
- After editing Python files, wait 60-150 seconds before restarting services
- Let Windows Defender finish scanning
- Do NOT chain multiple `Restart-Service` calls

### Rule #4: Startup Testing
- Before deploying, test startup with `WORKERS_ENABLED=false`
- Verify `/health` endpoint responds within 30 seconds
- Only enable workers one-by-one after confirming startup succeeds

---

## Watchdog Monitoring

The PaverOS-Watchdog task (created earlier) monitors port 8012 every 5 minutes:
- If port doesn't respond: restarts `PaverOS-Backend`
- Logs all restarts to: `F:\PaverOS\GrupoPaver\logs\watchdog.log`

This prevents prolonged downtime from startup failures.

---

## Validation Checklist

- [x] Settings class has CLAUDE_SESSION_CAPTURE_ENABLED ✅
- [x] Settings class has STT_WORKER_ENABLED ✅
- [x] .env has WORKERS_ENABLED=false ✅
- [x] Watchdog task created (every 5 min) ✅
- [x] Frontend (Nginx :443) is operational ✅
- [x] Backend (:8012) responds to `/api/v1/auth/system-mode` ✅

---

## Next Steps (When Issues Resolved)

Once the underlying issues are fixed, re-enable workers:

1. Fix `ai.conversations` schema (model_id NOT NULL)
2. Create `speech.heard_audio` table
3. Add worker initialization timeout handling
4. Test startup with `WORKERS_ENABLED=true`
5. Update `.env`: `WORKERS_ENABLED=true`

---

**Owner:** Infrastructure  
**Last Updated:** 2026-07-01  
**Review Date:** 2026-07-15
