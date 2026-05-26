"""Exportar Assembly Tree XML para ver estructura BOM real VISI."""
import sys, io, re
from pathlib import Path
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
sys.path.insert(0, r"F:\PaverOS\backend\scripts")
import visi_full_extract as ext

visi, asm = ext.open_or_reuse(r"F:\Troquel\M-2395.wkf")

# Guardar tree XML
out_xml = Path(r"F:\Troquel\M-2395_assembly_tree.xml")
try:
    asm.SaveCurrentAssemblyTreeToXMLFile(str(out_xml))
    print(f"Tree XML guardado: {out_xml} ({out_xml.stat().st_size} bytes)")
except Exception as e:
    print(f"ERROR saveTree: {e}")

# También guardar Database XML
out_db = Path(r"F:\Troquel\M-2395_assembly_db.xml")
try:
    asm.SaveDatabaseToXMLFile(str(out_db))
    print(f"DB XML guardado:  {out_db} ({out_db.stat().st_size} bytes)")
except Exception as e:
    print(f"ERROR saveDB: {e}")

# Probar GetBodiesByFieldValue para varios campos
print("\n=== GetBodiesByFieldValue tests ===")
for fname, fval in [("Posición", ""), ("Conjunto", "MATRIZ PROGRESIVA"), ("Material", "1.2379")]:
    try:
        result = asm.GetBodiesByFieldValue(fname, fval)
        if isinstance(result, tuple):
            print(f"  ({fname!r}, {fval!r}) -> tuple len {len(result)}, items {[type(x).__name__ for x in result]}")
            for idx, item in enumerate(result):
                try:
                    cnt = item.Count
                    print(f"     [{idx}] count = {cnt}")
                except Exception:
                    print(f"     [{idx}] = {item!r}")
        else:
            print(f"  ({fname!r}, {fval!r}) -> {result!r}")
    except Exception as e:
        print(f"  ({fname!r}, {fval!r}) ERR: {str(e)[:100]}")
