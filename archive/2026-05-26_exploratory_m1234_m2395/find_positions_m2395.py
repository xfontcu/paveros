"""Inspeccion profunda M-2395: buscar TODOS los campos con valor numerico 4-digit."""
import sys, io, json, re
from pathlib import Path
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

raw_path = Path(r"F:\Troquel\M-2395_extract_raw.json")
data = json.loads(raw_path.read_text(encoding="utf-8"))
components = data.get("components", [])
total = len(components)

print(f"Total components: {total}\n")

# 1. Listar TODOS los nombres de campo unicos (keys) detectados en _raw_fields
all_fields = {}
for c in components:
    rf = c.get("_raw_fields") or {}
    for k, v in rf.items():
        if k not in all_fields:
            all_fields[k] = {"count": 0, "non_empty": 0, "sample": []}
        all_fields[k]["count"] += 1
        if v and str(v).strip():
            all_fields[k]["non_empty"] += 1
            if len(all_fields[k]["sample"]) < 5:
                all_fields[k]["sample"].append(str(v).strip()[:30])

print("=== TODOS los campos _raw_fields detectados ===")
print(f"{'Campo':<30} {'rellenados':>11} / {'apariciones':>11}  ejemplos")
print("-" * 110)
for k in sorted(all_fields.keys()):
    info = all_fields[k]
    samples = ", ".join(info["sample"][:3])
    pct = info["non_empty"] * 100 / info["count"] if info["count"] else 0
    print(f"{k!r:<30} {info['non_empty']:>11} / {info['count']:>11}  ({pct:>5.1f}%)  {samples}")

print()

# 2. Buscar bodies con valor numerico 4-digit en CUALQUIER campo
print("=== Bodies con valor numerico (3-4 digitos) en algun campo ===")
candidates_by_field = {}
for c in components:
    rf = c.get("_raw_fields") or {}
    for k, v in rf.items():
        if v is None:
            continue
        v_str = str(v).strip()
        # Codigo numerico 3-4 digitos puro o con prefijo
        if re.match(r"^\d{3,4}$", v_str):
            candidates_by_field.setdefault(k, []).append((c.get("_index"), v_str))

for k, lst in sorted(candidates_by_field.items(), key=lambda x: -len(x[1])):
    print(f"  Campo {k!r}: {len(lst)} bodies con codigo 3-4 digits")
    for idx, val in lst[:5]:
        print(f"     body {idx}: '{val}'")
    if len(lst) > 5:
        print(f"     ... +{len(lst)-5} mas")
    print()

# 3. Buscar valor numerico al inicio de strings (prefix XXXX_)
print("=== Bodies con prefijo numerico (XXXX_ o XXXX-) en cualquier campo ===")
prefix_by_field = {}
for c in components:
    rf = c.get("_raw_fields") or {}
    for k, v in rf.items():
        if v is None:
            continue
        v_str = str(v).strip()
        m = re.match(r"^(\d{3,4})[_\- ]", v_str)
        if m:
            prefix_by_field.setdefault(k, set()).add(m.group(1))

for k, codes in sorted(prefix_by_field.items(), key=lambda x: -len(x[1])):
    sample = sorted(list(codes))[:10]
    print(f"  Campo {k!r}: {len(codes)} codigos unicos. Sample: {sample}")
