#!/usr/bin/env python3
"""
PaverBD 100% Audit Script
Connects to SQL Server PAVER-TEC-6, database PaverBD (Windows Auth)
and runs a comprehensive audit across DB, backend, and frontend.
"""
import sys
import os
import re
import subprocess
import glob

sys.stdout.reconfigure(encoding='utf-8', errors='replace')

import pyodbc

CONN_STR = (
    "DRIVER={ODBC Driver 17 for SQL Server};"
    "SERVER=PAVER-TEC-6;"
    "DATABASE=PaverBD;"
    "Trusted_Connection=yes;"
)

FRONTEND_PAGES_DIR = r"F:\PaverBD\production\frontend\src\pages"
APP_TSX = r"F:\PaverBD\production\frontend\src\App.tsx"
BACKEND_ROUTES_DIR = r"F:\PaverBD\production\backend\app\api\routes"
FRONTEND_DIR = r"F:\PaverBD\production\frontend"

MASTER_DATA_KEYWORDS = [
    'type', 'types', 'category', 'categories', 'status', 'statuses',
    'config', 'configuration', 'setting', 'settings', 'role', 'roles',
    'level', 'levels', 'mode', 'modes', 'kind', 'class', 'group',
    'catalog', 'template', 'templates', 'standard', 'standards',
    'unit', 'units', 'currency', 'currencies', 'country', 'countries',
    'manufacturer', 'manufacturers', 'department', 'departments',
    'badge', 'badges', 'rule', 'rules', 'channel', 'channels',
    'pillar', 'pillars', 'obsession', 'obsessions',
]

def connect():
    return pyodbc.connect(CONN_STR, timeout=30)

def section(title):
    print(f"\n{'='*80}")
    print(f"  {title}")
    print(f"{'='*80}")

def subsection(title):
    print(f"\n--- {title} ---")

# ============================================================
# 1. EMPTY TABLES + 2. TABLES WITH DATA
# ============================================================
def audit_tables(conn):
    section("1-2. TABLE ROW COUNTS")
    cur = conn.cursor()
    cur.execute("""
        SELECT s.name AS schema_name, t.name AS table_name,
               SUM(p.rows) AS row_count
        FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        JOIN sys.partitions p ON t.object_id = p.object_id AND p.index_id IN (0,1)
        WHERE t.is_ms_shipped = 0
        GROUP BY s.name, t.name
        ORDER BY s.name, t.name
    """)
    rows = cur.fetchall()
    total = len(rows)

    empty = [(r.schema_name, r.table_name, r.row_count) for r in rows if r.row_count == 0]
    with_data = [(r.schema_name, r.table_name, r.row_count) for r in rows if r.row_count > 0]

    subsection(f"EMPTY TABLES: {len(empty)} of {total}")
    if empty:
        by_schema = {}
        for s, t, c in empty:
            by_schema.setdefault(s, []).append(t)
        for schema in sorted(by_schema):
            print(f"\n  Schema [{schema}] ({len(by_schema[schema])} empty):")
            for tbl in sorted(by_schema[schema]):
                # Guess purpose from name
                purpose = guess_purpose(tbl)
                print(f"    [EMPTY] {schema}.{tbl}  -- {purpose}")

    subsection(f"TABLES WITH DATA: {len(with_data)} of {total}")
    if with_data:
        by_schema = {}
        for s, t, c in with_data:
            by_schema.setdefault(s, []).append((t, c))
        for schema in sorted(by_schema):
            tables = by_schema[schema]
            total_rows_schema = sum(c for _, c in tables)
            print(f"\n  Schema [{schema}] ({len(tables)} tables, {total_rows_schema:,} total rows):")
            for tbl, cnt in sorted(tables, key=lambda x: -x[1]):
                print(f"    [OK] {schema}.{tbl}: {cnt:,} rows")

    return total, len(with_data), len(empty)


def guess_purpose(table_name):
    tl = table_name.lower()
    if 'log' in tl: return "Logging/audit trail"
    if 'history' in tl or 'hist' in tl: return "Historical records"
    if 'event' in tl: return "Event tracking"
    if 'config' in tl or 'setting' in tl: return "Configuration/settings"
    if 'type' in tl or 'category' in tl or 'categor' in tl: return "Master data / classification"
    if 'status' in tl: return "Status definitions"
    if 'template' in tl: return "Templates"
    if 'role' in tl or 'permission' in tl: return "Security/authorization"
    if 'user' in tl or 'staff' in tl or 'operator' in tl: return "User/personnel"
    if 'order' in tl: return "Order management"
    if 'product' in tl: return "Product catalog"
    if 'customer' in tl: return "Customer data"
    if 'machine' in tl: return "Machine registry"
    if 'die' in tl or 'troquel' in tl: return "Die/tooling"
    if 'phase' in tl: return "Phase/process step"
    if 'material' in tl: return "Material management"
    if 'quality' in tl or 'ncr' in tl or 'inspection' in tl: return "Quality control"
    if 'document' in tl or 'doc' in tl: return "Document management"
    if 'invoice' in tl or 'payment' in tl: return "Financial"
    if 'shipment' in tl or 'delivery' in tl: return "Logistics"
    if 'metric' in tl or 'kpi' in tl or 'oee' in tl: return "Metrics/KPIs"
    if 'alert' in tl or 'notification' in tl: return "Alerts/notifications"
    if 'session' in tl or 'token' in tl: return "Session/auth tokens"
    if 'backup' in tl: return "Backup management"
    if 'audit' in tl: return "Audit trail"
    if 'incident' in tl or 'accident' in tl: return "Incident management"
    if 'risk' in tl: return "Risk management"
    if 'training' in tl or 'formation' in tl: return "Training/formation"
    if 'supplier' in tl or 'vendor' in tl: return "Supplier management"
    if 'badge' in tl: return "Badge/recognition"
    if 'seed' in tl: return "Seed/reference data"
    if 'index' in tl: return "Object index/registry"
    if 'box' in tl or 'nexus' in tl: return "Nexus organizational unit"
    if 'telemetry' in tl or 'channel' in tl: return "Telemetry/data channels"
    if 'schedule' in tl or 'calendar' in tl: return "Scheduling"
    if 'cost' in tl or 'price' in tl: return "Costing/pricing"
    if 'spec' in tl: return "Specifications"
    if 'assign' in tl: return "Assignment/allocation"
    if 'check' in tl: return "Checklist/verification"
    if 'plan' in tl: return "Planning"
    if 'action' in tl: return "Action items"
    if 'meeting' in tl: return "Meeting management"
    if 'knowledge' in tl: return "Knowledge base"
    if 'strip' in tl or 'band' in tl: return "Strip/band design"
    if 'quotation' in tl or 'quote' in tl: return "Quotations"
    if 'project' in tl: return "Project management"
    if 'component' in tl: return "Component tracking"
    if 'work' in tl: return "Work management"
    if 'stock' in tl or 'inventory' in tl: return "Inventory"
    if 'simulation' in tl: return "Simulation engine"
    if 'pgo' in tl or 'kaizen' in tl: return "PGO/continuous improvement"
    if 'esg' in tl or 'sustain' in tl or 'emission' in tl: return "ESG/sustainability"
    if 'compliance' in tl or 'gdpr' in tl or 'rgpd' in tl: return "Compliance"
    if 'bcp' in tl or 'bia' in tl: return "Business continuity"
    if 'capability' in tl or 'msa' in tl or 'ppap' in tl: return "IATF quality"
    if 'spc' in tl: return "Statistical process control"
    if 'fmea' in tl or 'amfe' in tl: return "FMEA analysis"
    if 'thread' in tl: return "Digital thread"
    if 'cnc' in tl or 'program' in tl: return "CNC programs"
    if 'workcenter' in tl: return "Work center"
    return "General purpose"


# ============================================================
# 3. FRONTEND PAGES WITHOUT ROUTES
# ============================================================
def audit_frontend_routes():
    section("3. FRONTEND PAGES WITHOUT ROUTES")

    # Get all .tsx files in pages dir
    page_files = set()
    for f in os.listdir(FRONTEND_PAGES_DIR):
        if f.endswith('.tsx'):
            page_files.add(f.replace('.tsx', ''))

    # Read App.tsx and find all imported pages
    with open(APP_TSX, 'r', encoding='utf-8') as fh:
        app_content = fh.read()

    # Find all lazy imports: import('./pages/XXX')
    registered = set()
    for m in re.finditer(r"import\('./pages/(\w+)'\)", app_content):
        registered.add(m.group(1))

    unregistered = sorted(page_files - registered)
    total_pages = len(page_files)
    registered_count = len(page_files - set(unregistered))

    if unregistered:
        print(f"\n  [WARN] {len(unregistered)} page(s) NOT registered in App.tsx routes:\n")
        for p in unregistered:
            print(f"    [GAP] {p}.tsx")
    else:
        print(f"\n  [OK] All {total_pages} pages are registered in App.tsx")

    print(f"\n  Total pages: {total_pages}")
    print(f"  Registered:  {registered_count}")
    print(f"  Missing:     {len(unregistered)}")

    return total_pages, registered_count


# ============================================================
# 4. BACKEND ENDPOINT COVERAGE
# ============================================================
def audit_backend_endpoints():
    section("4. BACKEND ENDPOINT COVERAGE")
    route_pattern = re.compile(r'@router\.(get|post|put|delete|patch)\b', re.IGNORECASE)
    total_endpoints = 0
    file_counts = []

    for f in sorted(os.listdir(BACKEND_ROUTES_DIR)):
        if not f.endswith('.py') or f.startswith('__'):
            continue
        filepath = os.path.join(BACKEND_ROUTES_DIR, f)
        with open(filepath, 'r', encoding='utf-8', errors='replace') as fh:
            content = fh.read()
        counts = {'get': 0, 'post': 0, 'put': 0, 'delete': 0, 'patch': 0}
        for m in route_pattern.finditer(content):
            method = m.group(1).lower()
            counts[method] = counts.get(method, 0) + 1
        file_total = sum(counts.values())
        total_endpoints += file_total
        if file_total > 0:
            parts = []
            for method in ['get', 'post', 'put', 'delete', 'patch']:
                if counts[method] > 0:
                    parts.append(f"{method.upper()}:{counts[method]}")
            file_counts.append((f, file_total, ' '.join(parts)))

    print(f"\n  Total backend endpoints: {total_endpoints}\n")
    for fname, cnt, detail in sorted(file_counts, key=lambda x: -x[1]):
        print(f"    {fname:40s} {cnt:4d}  ({detail})")

    return total_endpoints


# ============================================================
# 5. VIEWS THAT ERROR
# ============================================================
def audit_views(conn):
    section("5. VIEW HEALTH CHECK")
    cur = conn.cursor()
    cur.execute("""
        SELECT s.name AS schema_name, v.name AS view_name
        FROM sys.views v
        JOIN sys.schemas s ON v.schema_id = s.schema_id
        ORDER BY s.name, v.name
    """)
    views = cur.fetchall()
    total_views = len(views)
    errors = []
    ok_count = 0

    for v in views:
        fqn = f"[{v.schema_name}].[{v.view_name}]"
        try:
            cur.execute(f"SELECT TOP 1 1 FROM {fqn}")
            cur.fetchall()
            ok_count += 1
        except Exception as e:
            errors.append((v.schema_name, v.view_name, str(e).strip().split('\n')[0]))

    if errors:
        print(f"\n  [WARN] {len(errors)} view(s) with errors:\n")
        for s, v, err in errors:
            print(f"    [GAP] {s}.{v}")
            print(f"           Error: {err[:120]}")
    else:
        print(f"\n  [OK] All {total_views} views are healthy")

    print(f"\n  Total views: {total_views}")
    print(f"  Working:     {ok_count}")
    print(f"  Errors:      {len(errors)}")

    return total_views, ok_count


# ============================================================
# 6. DISABLED TRIGGERS
# ============================================================
def audit_triggers(conn):
    section("6. DISABLED TRIGGERS")
    cur = conn.cursor()
    cur.execute("""
        SELECT
            OBJECT_SCHEMA_NAME(t.parent_id) AS schema_name,
            OBJECT_NAME(t.parent_id) AS table_name,
            t.name AS trigger_name
        FROM sys.triggers t
        WHERE t.is_disabled = 1 AND t.parent_id > 0
        ORDER BY schema_name, table_name
    """)
    disabled = cur.fetchall()

    cur.execute("SELECT COUNT(*) FROM sys.triggers WHERE parent_id > 0")
    total_triggers = cur.fetchone()[0]

    if disabled:
        print(f"\n  [WARN] {len(disabled)} disabled trigger(s):\n")
        for r in disabled:
            print(f"    [GAP] {r.schema_name}.{r.table_name} -> {r.trigger_name}")
    else:
        print(f"\n  [OK] All {total_triggers} triggers are enabled")

    print(f"\n  Total triggers: {total_triggers}")
    print(f"  Disabled:       {len(disabled)}")
    return total_triggers, len(disabled)


# ============================================================
# 7. UNTRUSTED CONSTRAINTS
# ============================================================
def audit_constraints(conn):
    section("7. UNTRUSTED CONSTRAINTS")
    cur = conn.cursor()

    # Foreign keys
    cur.execute("""
        SELECT OBJECT_SCHEMA_NAME(parent_object_id) AS s, name
        FROM sys.foreign_keys WHERE is_not_trusted = 1
    """)
    untrusted_fk = cur.fetchall()

    cur.execute("SELECT COUNT(*) FROM sys.foreign_keys")
    total_fk = cur.fetchone()[0]

    # Check constraints
    cur.execute("""
        SELECT OBJECT_SCHEMA_NAME(parent_object_id) AS s, name
        FROM sys.check_constraints WHERE is_not_trusted = 1
    """)
    untrusted_ck = cur.fetchall()

    cur.execute("SELECT COUNT(*) FROM sys.check_constraints")
    total_ck = cur.fetchone()[0]

    total_constraints = total_fk + total_ck
    total_untrusted = len(untrusted_fk) + len(untrusted_ck)
    total_trusted = total_constraints - total_untrusted

    if untrusted_fk:
        print(f"\n  [WARN] {len(untrusted_fk)} untrusted FOREIGN KEY(s):")
        for r in untrusted_fk:
            print(f"    [GAP] [{r.s}].{r.name}")

    if untrusted_ck:
        print(f"\n  [WARN] {len(untrusted_ck)} untrusted CHECK constraint(s):")
        for r in untrusted_ck:
            print(f"    [GAP] [{r.s}].{r.name}")

    if not untrusted_fk and not untrusted_ck:
        print(f"\n  [OK] All {total_constraints} constraints are trusted")

    print(f"\n  Foreign keys:  {total_fk} total, {len(untrusted_fk)} untrusted")
    print(f"  Check constr.: {total_ck} total, {len(untrusted_ck)} untrusted")
    print(f"  Combined:      {total_constraints} total, {total_trusted} trusted")

    return total_constraints, total_trusted


# ============================================================
# 8. INDEXES WITH 0 USAGE
# ============================================================
def audit_indexes(conn):
    section("8. DEAD INDEXES (0 seeks, 0 scans, 0 lookups)")
    cur = conn.cursor()
    cur.execute("""
        SELECT
            OBJECT_SCHEMA_NAME(i.object_id) AS schema_name,
            OBJECT_NAME(i.object_id) AS table_name,
            i.name AS index_name,
            i.type_desc
        FROM sys.indexes i
        LEFT JOIN sys.dm_db_index_usage_stats u
            ON i.object_id = u.object_id AND i.index_id = u.index_id
            AND u.database_id = DB_ID()
        JOIN sys.tables t ON i.object_id = t.object_id
        WHERE t.is_ms_shipped = 0
          AND i.name IS NOT NULL
          AND i.type > 0
          AND i.is_primary_key = 0
          AND i.is_unique_constraint = 0
          AND (u.object_id IS NULL OR (u.user_seeks = 0 AND u.user_scans = 0 AND u.user_lookups = 0))
        ORDER BY schema_name, table_name, index_name
    """)
    dead = cur.fetchall()

    cur.execute("""
        SELECT COUNT(*)
        FROM sys.indexes i
        JOIN sys.tables t ON i.object_id = t.object_id
        WHERE t.is_ms_shipped = 0 AND i.name IS NOT NULL AND i.type > 0
    """)
    total_idx = cur.fetchone()[0]

    if dead:
        print(f"\n  [WARN] {len(dead)} index(es) with zero usage (since last restart):\n")
        shown = 0
        for r in dead:
            if shown < 50:
                print(f"    [WARN] {r.schema_name}.{r.table_name}.{r.index_name} ({r.type_desc})")
                shown += 1
        if len(dead) > 50:
            print(f"    ... and {len(dead) - 50} more")
    else:
        print(f"\n  [OK] All {total_idx} indexes have usage stats")

    print(f"\n  Total non-PK/UQ indexes: {total_idx}")
    print(f"  Zero-usage:              {len(dead)}")
    print(f"  NOTE: Stats reset on server restart. Low usage may be normal.")

    return total_idx, len(dead)


# ============================================================
# 9. MISSING SEED DATA OPPORTUNITIES
# ============================================================
def audit_seed_opportunities(conn):
    section("9. MISSING SEED DATA OPPORTUNITIES")
    cur = conn.cursor()
    cur.execute("""
        SELECT s.name AS schema_name, t.name AS table_name,
               SUM(p.rows) AS row_count
        FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        JOIN sys.partitions p ON t.object_id = p.object_id AND p.index_id IN (0,1)
        WHERE t.is_ms_shipped = 0
        GROUP BY s.name, t.name
        HAVING SUM(p.rows) = 0
        ORDER BY s.name, t.name
    """)
    empty_tables = cur.fetchall()

    flagged = []
    for r in empty_tables:
        tl = r.table_name.lower()
        for kw in MASTER_DATA_KEYWORDS:
            if kw in tl:
                flagged.append((r.schema_name, r.table_name, kw))
                break

    if flagged:
        print(f"\n  [WARN] {len(flagged)} empty table(s) look like master/seed data:\n")
        for s, t, kw in flagged:
            print(f"    [GAP] {s}.{t}  (keyword: '{kw}')")
    else:
        print(f"\n  [OK] No obvious seed data gaps detected")

    print(f"\n  Empty tables checked: {len(empty_tables)}")
    print(f"  Seed candidates:     {len(flagged)}")
    return len(flagged)


# ============================================================
# 10. TYPESCRIPT ERRORS
# ============================================================
def audit_typescript():
    section("10. TYPESCRIPT COMPILATION CHECK")
    try:
        result = subprocess.run(
            ['npx', 'tsc', '--noEmit'],
            cwd=FRONTEND_DIR,
            capture_output=True,
            text=True,
            timeout=120,
            shell=True
        )
        output = result.stdout + result.stderr
        # Count error lines: file(line,col): error TSxxxx
        error_lines = [l for l in output.split('\n') if ': error TS' in l]
        error_count = len(error_lines)

        if error_count == 0:
            print(f"\n  [OK] TypeScript compilation: 0 errors")
        else:
            print(f"\n  [WARN] TypeScript compilation: {error_count} error(s)\n")
            for line in error_lines[:20]:
                print(f"    {line.strip()}")
            if error_count > 20:
                print(f"    ... and {error_count - 20} more errors")

        return error_count
    except subprocess.TimeoutExpired:
        print(f"\n  [WARN] TypeScript check timed out after 120s")
        return -1
    except Exception as e:
        print(f"\n  [WARN] Could not run tsc: {e}")
        return -1


# ============================================================
# MAIN
# ============================================================
def main():
    print("=" * 80)
    print("  PaverBD 100% AUDIT")
    print(f"  Server: PAVER-TEC-6 | Database: PaverBD | Auth: Windows")
    print("=" * 80)

    conn = connect()
    print("\n  [OK] Connected to SQL Server")

    # 1-2: Tables
    total_tables, tables_with_data, tables_empty = audit_tables(conn)

    # 3: Frontend
    total_pages, registered_pages = audit_frontend_routes()

    # 4: Backend
    total_endpoints = audit_backend_endpoints()

    # 5: Views
    total_views, working_views = audit_views(conn)

    # 6: Triggers
    total_triggers, disabled_triggers = audit_triggers(conn)

    # 7: Constraints
    total_constraints, trusted_constraints = audit_constraints(conn)

    # 8: Indexes
    total_indexes, dead_indexes = audit_indexes(conn)

    # 9: Seed opportunities
    seed_gaps = audit_seed_opportunities(conn)

    # 10: TypeScript
    ts_errors = audit_typescript()

    conn.close()

    # ============================================================
    # FINAL SCORECARD
    # ============================================================
    section("FINAL SCORECARD")

    completeness = (tables_with_data / total_tables * 100) if total_tables > 0 else 0
    view_health = (working_views / total_views * 100) if total_views > 0 else 0
    constraint_health = (trusted_constraints / total_constraints * 100) if total_constraints > 0 else 0
    frontend_coverage = (registered_pages / total_pages * 100) if total_pages > 0 else 0
    overall = (completeness + view_health + constraint_health + frontend_coverage) / 4

    print(f"""
  Completeness Score   (tables with data / total):    {tables_with_data}/{total_tables}  = {completeness:.1f}%
  View Health          (working views / total):       {working_views}/{total_views}  = {view_health:.1f}%
  Constraint Health    (trusted / total):             {trusted_constraints}/{total_constraints}  = {constraint_health:.1f}%
  Frontend Coverage    (registered / total pages):    {registered_pages}/{total_pages}  = {frontend_coverage:.1f}%

  {'='*50}
  OVERALL SCORE:  {overall:.1f}%
  {'='*50}

  Additional metrics:
    Backend endpoints:   {total_endpoints}
    Total triggers:      {total_triggers} ({disabled_triggers} disabled)
    Dead indexes:        {dead_indexes} of {total_indexes}
    Seed data gaps:      {seed_gaps}
    TypeScript errors:   {ts_errors if ts_errors >= 0 else 'TIMEOUT'}
""")

    # Return code
    if overall >= 90:
        print("  Verdict: EXCELLENT - Production ready")
    elif overall >= 75:
        print("  Verdict: GOOD - Minor gaps to address")
    elif overall >= 50:
        print("  Verdict: FAIR - Significant gaps remain")
    else:
        print("  Verdict: NEEDS WORK - Major gaps detected")


if __name__ == '__main__':
    main()
