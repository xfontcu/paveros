"""
Test End-to-End — Pipeline completo PaverBD
============================================
Verifica: Login → BD directa → OEE → Lifecycle → Producción → Telemetría

Ejecutar: python test_e2e_pipeline.py
"""

import pyodbc
import sys
import json
import os
from datetime import datetime

# Force UTF-8 output on Windows
os.environ["PYTHONIOENCODING"] = "utf-8"
sys.stdout.reconfigure(encoding='utf-8', errors='replace')

# Colores para consola
GREEN = "\033[92m"
RED = "\033[91m"
YELLOW = "\033[93m"
CYAN = "\033[96m"
RESET = "\033[0m"
BOLD = "\033[1m"

results = []

def test(name, passed, detail=""):
    status = f"{GREEN}✅ PASS{RESET}" if passed else f"{RED}❌ FAIL{RESET}"
    results.append((name, passed, detail))
    print(f"  {status} {name}" + (f" — {detail}" if detail else ""))

def section(title):
    print(f"\n{CYAN}{BOLD}{'='*60}")
    print(f" {title}")
    print(f"{'='*60}{RESET}")

# ============================================================
# CONEXIÓN BD
# ============================================================
section("CONEXIÓN A BASE DE DATOS")

try:
    conn = pyodbc.connect(
        "DRIVER={ODBC Driver 17 for SQL Server};"
        "SERVER=PAVER-TEC-6;"
        "DATABASE=PaverBD;"
        "Trusted_Connection=yes;"
    )
    cursor = conn.cursor()
    test("Conexión a PaverBD", True)
except Exception as e:
    test("Conexión a PaverBD", False, str(e))
    print(f"\n{RED}No se puede continuar sin conexión a BD.{RESET}")
    sys.exit(1)

# ============================================================
# TEST 1: CENSO BD
# ============================================================
section("TEST 1: CENSO BASE DE DATOS")

cursor.execute("SELECT COUNT(*) FROM sys.tables WHERE type = 'U'")
table_count = cursor.fetchone()[0]
test("Tablas ≥ 300", table_count >= 300, f"{table_count} tablas")

cursor.execute("SELECT COUNT(*) FROM sys.views")
view_count = cursor.fetchone()[0]
test("Vistas ≥ 70", view_count >= 70, f"{view_count} vistas")

cursor.execute("SELECT COUNT(*) FROM sys.triggers WHERE is_disabled = 0")
trigger_count = cursor.fetchone()[0]
test("Triggers activos ≥ 40", trigger_count >= 40, f"{trigger_count} triggers")

cursor.execute("SELECT COUNT(DISTINCT SCHEMA_NAME(schema_id)) FROM sys.tables")
schema_count = cursor.fetchone()[0]
test("Schemas ≥ 20", schema_count >= 20, f"{schema_count} schemas")

cursor.execute("""
    SELECT COUNT(*) FROM sys.tables t
    INNER JOIN sys.dm_db_partition_stats ps ON t.object_id = ps.object_id AND ps.index_id IN (0,1)
    WHERE t.type = 'U' AND ps.row_count > 0
""")
tables_with_data = cursor.fetchone()[0]
test("Tablas con datos ≥ 100", tables_with_data >= 100, f"{tables_with_data} tablas con datos")

# ============================================================
# TEST 2: USUARIOS Y AUTH
# ============================================================
section("TEST 2: USUARIOS Y AUTENTICACIÓN")

cursor.execute("SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 1")
staff_count = cursor.fetchone()[0]
test("Staff activo ≥ 15", staff_count >= 15, f"{staff_count} empleados")

cursor.execute("SELECT COUNT(*) FROM dome_iam.users WHERE is_active = 1")
user_count = cursor.fetchone()[0]
test("Usuarios activos ≥ 15", user_count >= 15, f"{user_count} usuarios")

cursor.execute("""
    SELECT COUNT(*) FROM dome_iam.users u
    INNER JOIN box00_adn.staff s ON s.id = u.staff_id
    WHERE u.is_active = 1 AND s.is_active = 1
""")
linked_users = cursor.fetchone()[0]
test("Usuarios con staff vinculado", linked_users >= 15, f"{linked_users} vinculados")

cursor.execute("SELECT COUNT(DISTINCT r.security_level) FROM dome_iam.roles r WHERE r.is_active = 1")
levels = cursor.fetchone()[0]
test("Niveles seguridad distintos >= 3", levels >= 3, f"{levels} niveles en roles")

# ============================================================
# TEST 3: MASTER DATA
# ============================================================
section("TEST 3: DATOS MAESTROS")

cursor.execute("SELECT COUNT(*) FROM engineering.customers WHERE is_active = 1")
cust_count = cursor.fetchone()[0]
test("Clientes ≥ 8", cust_count >= 8, f"{cust_count} clientes")

cursor.execute("SELECT COUNT(*) FROM engineering.products WHERE is_active = 1")
prod_count = cursor.fetchone()[0]
test("Productos ≥ 6", prod_count >= 6, f"{prod_count} productos")

cursor.execute("SELECT COUNT(*) FROM engineering.dies WHERE is_active = 1")
die_count = cursor.fetchone()[0]
test("Troqueles ≥ 2", die_count >= 2, f"{die_count} troqueles")

cursor.execute("SELECT COUNT(*) FROM master.machines WHERE is_active = 1")
machine_count = cursor.fetchone()[0]
test("Máquinas ≥ 90", machine_count >= 90, f"{machine_count} máquinas")

cursor.execute("SELECT COUNT(*) FROM production.workcenters WHERE is_active = 1")
wc_count = cursor.fetchone()[0]
test("Workcenters ≥ 10", wc_count >= 10, f"{wc_count} workcenters")

cursor.execute("SELECT COUNT(*) FROM master.materials WHERE is_active = 1")
mat_count = cursor.fetchone()[0]
test("Materiales ≥ 10", mat_count >= 10, f"{mat_count} materiales")

# ============================================================
# TEST 4: OEE HISTÓRICO (Migración 051)
# ============================================================
section("TEST 4: DATOS OEE HISTÓRICOS (6 MESES)")

cursor.execute("SELECT COUNT(*) FROM telemetry.oee_shifts WHERE shift_date >= '2025-10-01'")
oee_shifts = cursor.fetchone()[0]
test("OEE shifts ≥ 4000", oee_shifts >= 4000, f"{oee_shifts} shifts")

cursor.execute("SELECT COUNT(*) FROM telemetry.daily_summaries WHERE summary_date >= '2025-10-01'")
daily_sum = cursor.fetchone()[0]
test("Daily summaries ≥ 1500", daily_sum >= 1500, f"{daily_sum} resúmenes")

cursor.execute("SELECT COUNT(*) FROM maintenance.machine_oee_snapshots WHERE snapshot_date >= '2025-10-01'")
oee_snaps = cursor.fetchone()[0]
test("OEE snapshots ≥ 4000", oee_snaps >= 4000, f"{oee_snaps} snapshots")

# Tendencia Kaizen
cursor.execute("""
    SELECT AVG(oee_pct) FROM telemetry.oee_shifts
    WHERE shift_date BETWEEN '2025-10-01' AND '2025-10-31'
""")
oee_oct = cursor.fetchone()[0]

cursor.execute("""
    SELECT AVG(oee_pct) FROM telemetry.oee_shifts
    WHERE shift_date BETWEEN '2026-03-01' AND '2026-03-20'
""")
oee_mar = cursor.fetchone()[0]

if oee_oct and oee_mar:
    kaizen_delta = float(oee_mar) - float(oee_oct)
    test("Tendencia Kaizen positiva", kaizen_delta > 0,
         f"Oct {float(oee_oct):.1f}% → Mar {float(oee_mar):.1f}% (Δ +{kaizen_delta:.1f}%)")
else:
    test("Tendencia Kaizen", False, "No hay datos suficientes")

# Golpes totales
cursor.execute("SELECT SUM(total_strokes) FROM telemetry.oee_shifts WHERE shift_date >= '2025-10-01'")
total_strokes = cursor.fetchone()[0]
test("Golpes totales ≥ 100M", total_strokes and total_strokes >= 100_000_000,
     f"{total_strokes:,} golpes" if total_strokes else "NULL")

# Calidad media alta
cursor.execute("SELECT AVG(quality_pct) FROM telemetry.oee_shifts WHERE shift_date >= '2025-10-01'")
avg_quality = cursor.fetchone()[0]
test("Calidad media ≥ 97%", avg_quality and float(avg_quality) >= 97,
     f"{float(avg_quality):.2f}%" if avg_quality else "NULL")

# Parada navideña (0 shifts del 23 dic al 6 ene)
cursor.execute("""
    SELECT COUNT(*) FROM telemetry.oee_shifts
    WHERE shift_date BETWEEN '2025-12-23' AND '2026-01-06'
""")
xmas_shifts = cursor.fetchone()[0]
test("Parada navideña (0 shifts)", xmas_shifts == 0, f"{xmas_shifts} shifts en Navidad")

# ============================================================
# TEST 5: PRODUCCIÓN
# ============================================================
section("TEST 5: ÓRDENES DE PRODUCCIÓN")

cursor.execute("SELECT COUNT(*) FROM production.production_orders WHERE po_number LIKE 'OP-%'")
po_count = cursor.fetchone()[0]
test("Órdenes producción ≥ 40", po_count >= 40, f"{po_count} órdenes")

cursor.execute("""
    SELECT COUNT(*) FROM production.production_orders
    WHERE status = 'completada' AND po_number LIKE 'OP-%'
""")
po_completed = cursor.fetchone()[0]
test("Órdenes completadas ≥ 35", po_completed >= 35, f"{po_completed} completadas")

cursor.execute("""
    SELECT COUNT(*) FROM production.production_orders
    WHERE status = 'en_produccion' AND po_number LIKE 'OP-%'
""")
po_active = cursor.fetchone()[0]
test("Órdenes en producción ≥ 2", po_active >= 2, f"{po_active} en producción")

cursor.execute("SELECT COUNT(*) FROM production.production_runs")
run_count = cursor.fetchone()[0]
test("Production runs ≥ 100", run_count >= 100, f"{run_count} runs")

cursor.execute("SELECT SUM(quantity_produced) FROM production.production_orders WHERE po_number LIKE 'OP-%'")
total_produced = cursor.fetchone()[0]
test("Piezas producidas ≥ 1M", total_produced and total_produced >= 1_000_000,
     f"{total_produced:,} piezas" if total_produced else "NULL")

# ============================================================
# TEST 6: LIFECYCLE (PROYECTOS)
# ============================================================
section("TEST 6: LIFECYCLE — PROYECTOS")

try:
    cursor.execute("SELECT COUNT(*) FROM commercial.projects WHERE is_active = 1")
    proj_count = cursor.fetchone()[0]
    test("Proyectos ≥ 2", proj_count >= 2, f"{proj_count} proyectos")
except:
    test("Proyectos", False, "Tabla commercial.projects no accesible")

try:
    cursor.execute("SELECT COUNT(*) FROM commercial.quotations WHERE is_active = 1")
    quot_count = cursor.fetchone()[0]
    test("Ofertas ≥ 1", quot_count >= 1, f"{quot_count} ofertas")
except:
    test("Ofertas", False, "Tabla no accesible")

try:
    cursor.execute("SELECT COUNT(*) FROM commercial.orders WHERE is_active = 1")
    ord_count = cursor.fetchone()[0]
    test("Pedidos ≥ 1", ord_count >= 1, f"{ord_count} pedidos")
except:
    test("Pedidos", False, "Tabla no accesible")

try:
    cursor.execute("SELECT COUNT(*) FROM commercial.project_milestones")
    ms_count = cursor.fetchone()[0]
    test("Milestones >= 10", ms_count >= 10, f"{ms_count} milestones")
except Exception as e:
    test("Milestones", False, f"Error: {str(e)[:80]}")

# ============================================================
# TEST 7: NEXUS
# ============================================================
section("TEST 7: NEXUS — OBJECT INDEX")

cursor.execute("SELECT COUNT(*) FROM nexus.object_index WHERE is_active = 1")
obj_count = cursor.fetchone()[0]
test("Objetos Nexus ≥ 100", obj_count >= 100, f"{obj_count} objetos")

cursor.execute("SELECT COUNT(*) FROM nexus.object_index WHERE box_id IS NULL AND is_active = 1")
orphans = cursor.fetchone()[0]
test("Nexus orphans = 0", orphans == 0, f"{orphans} huérfanos")

cursor.execute("SELECT COUNT(*) FROM nexus.boxes WHERE is_active = 1")
box_count = cursor.fetchone()[0]
test("Nexus boxes ≥ 15", box_count >= 15, f"{box_count} cajas")

# ============================================================
# TEST 8: TELEMETRY CONFIG
# ============================================================
section("TEST 8: TELEMETRÍA — CONFIGURACIÓN")

cursor.execute("SELECT COUNT(*) FROM telemetry.press_configurations WHERE is_active = 1")
press_configs = cursor.fetchone()[0]
test("Press configs ≥ 12", press_configs >= 12, f"{press_configs} configuraciones")

# Verificar que todas las prensas con config tienen datos OEE
cursor.execute("""
    SELECT COUNT(DISTINCT pc.machine_id)
    FROM telemetry.press_configurations pc
    INNER JOIN telemetry.oee_shifts os ON os.machine_id = pc.machine_id
    WHERE pc.is_active = 1
""")
presses_with_oee = cursor.fetchone()[0]
test("Prensas con datos OEE", presses_with_oee >= 10,
     f"{presses_with_oee}/{press_configs} prensas con OEE")

# ============================================================
# TEST 9: VISTAS CRÍTICAS
# ============================================================
section("TEST 9: VISTAS CRÍTICAS")

critical_views = [
    ("master.v_machine_status", "Vista estado máquinas"),
    ("maintenance.v_phase_cost_summary", "Vista costes fases"),
    ("maintenance.v_quality_flags_active", "Vista quality flags activos"),
    ("rrhh.v_operator_fatigue_realtime", "Vista IFC fatiga"),
]

for view_name, desc in critical_views:
    try:
        cursor.execute(f"SELECT TOP 1 1 FROM {view_name}")
        test(desc, True, view_name)
    except Exception as e:
        test(desc, False, f"{view_name}: {str(e)[:80]}")

# Vista OEE dashboard
try:
    cursor.execute("SELECT TOP 1 1 FROM telemetry.v_oee_dashboard")
    test("Vista OEE dashboard", True, "telemetry.v_oee_dashboard")
except:
    test("Vista OEE dashboard", False, "No existe o error")

# ============================================================
# TEST 10: INTEGRIDAD REFERENCIAL
# ============================================================
section("TEST 10: INTEGRIDAD REFERENCIAL")

cursor.execute("""
    SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1
""")
untrusted_fks = cursor.fetchone()[0]
test("FKs untrusted = 0", untrusted_fks == 0, f"{untrusted_fks} untrusted")

cursor.execute("SELECT COUNT(*) FROM sys.check_constraints WHERE is_disabled = 0")
check_count = cursor.fetchone()[0]
test("CHECK constraints ≥ 400", check_count >= 400, f"{check_count} CHECKs activos")

cursor.execute("SELECT COUNT(*) FROM sys.foreign_keys")
fk_count = cursor.fetchone()[0]
test("Foreign keys ≥ 200", fk_count >= 200, f"{fk_count} FKs")

# ============================================================
# TEST 11: PGO
# ============================================================
section("TEST 11: PGO — PRINCIPIO GENEROSIDAD OPERATIVA")

try:
    cursor.execute("SELECT COUNT(*) FROM master.pgo_pillars")
    pillar_count = cursor.fetchone()[0]
    test("3 Pilares Sagrados", pillar_count == 3, f"{pillar_count} pilares")
except Exception as e:
    test("3 Pilares Sagrados", False, f"Error: {str(e)[:80]}")

try:
    cursor.execute("SELECT COUNT(*) FROM master.pgo_expert_obsessions WHERE is_active = 1")
    obs_count = cursor.fetchone()[0]
    test("45 Obsesiones", obs_count == 45, f"{obs_count} obsesiones")
except Exception as e:
    test("45 Obsesiones", False, f"Error: {str(e)[:80]}")

# ============================================================
# TEST 12: SEGURIDAD Y BLINDAJE
# ============================================================
section("TEST 12: SEGURIDAD Y BLINDAJE")

# TDE
cursor.execute("""
    SELECT is_encrypted FROM sys.databases WHERE name = 'PaverBD'
""")
is_encrypted = cursor.fetchone()[0]
test("TDE AES-256 activo", is_encrypted == 1, "Base de datos encriptada" if is_encrypted else "NO encriptada")

# Temporal tables
cursor.execute("""
    SELECT COUNT(*) FROM sys.tables WHERE temporal_type = 2
""")
temporal_count = cursor.fetchone()[0]
test("Temporal tables ≥ 4", temporal_count >= 4, f"{temporal_count} tablas temporales")

# ============================================================
# TEST 13: CONSISTENCIA DATOS OEE
# ============================================================
section("TEST 13: CONSISTENCIA DATOS OEE")

# OEE nunca > 100%
cursor.execute("""
    SELECT COUNT(*) FROM telemetry.oee_shifts
    WHERE oee_pct > 100 OR availability_pct > 100 OR quality_pct > 100
""")
oee_over100 = cursor.fetchone()[0]
test("OEE/Avail/Quality ≤ 100%", oee_over100 == 0, f"{oee_over100} registros > 100%")

# Performance puede ser > 100 (por diseño, máx 200)
cursor.execute("""
    SELECT COUNT(*) FROM telemetry.oee_shifts
    WHERE performance_pct > 200
""")
perf_over200 = cursor.fetchone()[0]
test("Performance ≤ 200%", perf_over200 == 0, f"{perf_over200} registros > 200%")

# Turnos válidos (1,2,3)
cursor.execute("""
    SELECT COUNT(*) FROM telemetry.oee_shifts
    WHERE shift_number NOT IN (1, 2, 3)
""")
invalid_shifts = cursor.fetchone()[0]
test("Turnos válidos (1/2/3)", invalid_shifts == 0, f"{invalid_shifts} inválidos")

# Domingos sin datos
cursor.execute("""
    SELECT COUNT(*) FROM telemetry.oee_shifts
    WHERE DATEPART(WEEKDAY, shift_date) = 1
      AND shift_date >= '2025-10-01'
""")
sunday_shifts = cursor.fetchone()[0]
test("Domingos sin producción", sunday_shifts == 0, f"{sunday_shifts} shifts en domingo")

# Daily summaries coherentes con shifts
cursor.execute("""
    SELECT TOP 5
        ds.summary_date,
        ds.machine_id,
        ds.total_strokes AS ds_strokes,
        (SELECT SUM(os.total_strokes) FROM telemetry.oee_shifts os
         WHERE os.machine_id = ds.machine_id AND os.shift_date = ds.summary_date) AS os_strokes
    FROM telemetry.daily_summaries ds
    WHERE ds.summary_date >= '2025-10-01'
    ORDER BY NEWID()
""")
coherence_ok = True
for row in cursor.fetchall():
    if row[2] != row[3]:
        coherence_ok = False
        break
test("Daily summaries coherentes con shifts", coherence_ok, "Golpes coinciden")

# ============================================================
# RESUMEN FINAL
# ============================================================
section("RESUMEN FINAL")

total = len(results)
passed = sum(1 for _, p, _ in results if p)
failed = sum(1 for _, p, _ in results if not p)

print(f"\n  Total tests: {BOLD}{total}{RESET}")
print(f"  {GREEN}Passed: {passed}{RESET}")
if failed > 0:
    print(f"  {RED}Failed: {failed}{RESET}")
    print(f"\n  {RED}Tests fallidos:{RESET}")
    for name, p, detail in results:
        if not p:
            print(f"    ❌ {name}: {detail}")
else:
    print(f"  {RED}Failed: 0{RESET}")

pct = passed / total * 100 if total > 0 else 0
print(f"\n  {BOLD}Score: {pct:.1f}%{RESET}")

if pct == 100:
    print(f"\n  {GREEN}{BOLD}🏆 TODOS LOS TESTS PASADOS — PIPELINE END-TO-END OK{RESET}")
elif pct >= 90:
    print(f"\n  {YELLOW}{BOLD}⚠️  CASI PERFECTO — Revisar tests fallidos{RESET}")
else:
    print(f"\n  {RED}{BOLD}🔴 ATENCIÓN — Múltiples tests fallidos{RESET}")

conn.close()
print(f"\n  Timestamp: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
print()
