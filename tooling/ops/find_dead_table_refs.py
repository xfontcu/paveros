"""
Forense rápido 2026-05-27: detecta backend queries SQL que apuntan a tablas
que NO existen en la BD viva. Reporta fqname.col(s) sospechosas.

Uso: python find_dead_table_refs.py
"""

from pathlib import Path
import re
import sys

BACKEND_DIR = Path(r"F:/PaverOS/backend/app")
TABLES_FILE = Path(r"F:/PaverOS/logs/all_tables.txt")

if not TABLES_FILE.is_file():
    print(f"FATAL: missing {TABLES_FILE}", file=sys.stderr)
    sys.exit(1)

live_tables: set[str] = set()
for line in TABLES_FILE.read_text(encoding="utf-8", errors="replace").splitlines():
    name = line.strip().lower()
    if name and "." in name and not name.startswith("("):
        live_tables.add(name)

print(f"[INFO] {len(live_tables)} tablas vivas cargadas")

# Esquemas que NO son tablas (vistas/SPs/funcs)
EXCLUDE_SCHEMAS = {"sys", "information_schema", "guest", "dbo.sp_", "fn_"}

RE_FQ = re.compile(
    r"(?:FROM|JOIN|INTO|UPDATE)\s+"
    r"([a-z_][a-z_0-9]*\.[a-z_][a-z_0-9]*)"
    r"(?=\s+(?:WHERE|SET|VALUES|ON|GROUP|ORDER|LEFT|INNER|OUTER|RIGHT|CROSS|HAVING|UNION|HINT|WITH|AS|(?:\w+\s+)?(?:WHERE|SET|VALUES|ON))|\s*\(|\s+\w+(?:\s+ON|\s+WHERE|\s+SET))",
    re.IGNORECASE,
)
# Excluir Python imports / dunders / decorators
EXCLUDE_PY_PREFIXES = {"app.", "fastapi.", "pydantic.", "sqlalchemy.", "typing.", "asyncio.",
                       "os.", "sys.", "json.", "datetime.", "logging.", "pathlib.", "uuid.",
                       "settings.", "config.", "logger.", "self.", "cls.", "db.", "request.",
                       "response.", "current_user.", "background_tasks.", "uvicorn.", "httpx.",
                       "pkg_resources.", "platform.", "tempfile.", "shutil.", "subprocess.",
                       "secrets.", "hashlib.", "warnings.", "test.", "tests.", "main_", "fixture."}

hits: dict[str, list[tuple[Path, int, str]]] = {}
for py_file in BACKEND_DIR.rglob("*.py"):
    try:
        text = py_file.read_text(encoding="utf-8", errors="replace")
    except Exception:
        continue
    for lineno, line in enumerate(text.splitlines(), start=1):
        for m in RE_FQ.finditer(line):
            fq = m.group(1).lower()
            if "." not in fq:
                continue
            schema = fq.split(".", 1)[0]
            if schema in EXCLUDE_SCHEMAS:
                continue
            # Ignorar Python imports
            if any(fq.startswith(p) for p in EXCLUDE_PY_PREFIXES):
                continue
            if fq not in live_tables:
                hits.setdefault(fq, []).append((py_file, lineno, line.strip()[:120]))

# Imprimir solo si hay referencias múltiples (filtrado ruido)
print(f"\n[REPORT] {len(hits)} fqnames referenciados pero no en sys.tables\n")

# Excluir vistas (sys.views): leemos también
import subprocess
views_proc = subprocess.run(
    ["sqlcmd", "-S", "localhost", "-E", "-d", "PaverBD", "-b", "-W", "-h-1",
     "-Q", "SET NOCOUNT ON; SELECT SCHEMA_NAME(schema_id)+'.'+name FROM sys.views UNION ALL SELECT SCHEMA_NAME(schema_id)+'.'+name FROM sys.procedures UNION ALL SELECT SCHEMA_NAME(schema_id)+'.'+name FROM sys.objects WHERE type IN ('IF','FN','TF') UNION ALL SELECT SCHEMA_NAME(schema_id)+'.'+name FROM sys.synonyms;"],
    capture_output=True, text=True, encoding="utf-8", errors="replace",
)
views_funcs = {l.strip().lower() for l in views_proc.stdout.splitlines() if "." in l}
print(f"[INFO] {len(views_funcs)} vistas/SPs/funcs adicionales")

dead = {k: v for k, v in hits.items() if k not in views_funcs}
print(f"\n[CRITICAL] {len(dead)} referencias 100% muertas (ni tabla ni vista ni SP):\n")

for fq in sorted(dead):
    files = dead[fq]
    print(f"\n  [X] {fq}  ({len(files)} refs)")
    for f, ln, snippet in files[:3]:
        print(f"     {f.relative_to(BACKEND_DIR)}:{ln}   {snippet}")
    if len(files) > 3:
        print(f"     ... +{len(files)-3} mas")
