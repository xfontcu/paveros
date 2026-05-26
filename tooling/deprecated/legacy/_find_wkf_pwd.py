
import winreg, os, glob, re, subprocess, tempfile

SEP = chr(92)

# 1. Registro Windows
print("=== REGISTRO ===")
def read_key(hive, path, depth=0):
    if depth > 4: return
    try:
        key = winreg.OpenKey(hive, path)
        i = 0
        while True:
            try:
                name, value, vtype = winreg.EnumValue(key, i)
                if isinstance(value, str) and 3 < len(value) < 200:
                    vl = value.lower()
                    if any(k in vl for k in ["pass","secret","encrypt","zip","wkf","cache.xml"]):
                        print(f"  {path} -> {name}={value}")
                i += 1
            except OSError:
                break
        j = 0
        while True:
            try:
                sub = winreg.EnumKey(key, j)
                read_key(hive, path + SEP + sub, depth+1)
                j += 1
            except OSError:
                break
    except OSError:
        pass

for hive, path in [
    (winreg.HKEY_LOCAL_MACHINE, "SOFTWARE" + SEP + "Vero Software"),
    (winreg.HKEY_LOCAL_MACHINE, "SOFTWARE" + SEP + "Hexagon"),
    (winreg.HKEY_CURRENT_USER, "SOFTWARE" + SEP + "Vero Software"),
    (winreg.HKEY_CURRENT_USER, "SOFTWARE" + SEP + "Hexagon"),
    (winreg.HKEY_LOCAL_MACHINE, "SOFTWARE" + SEP + "WOW6432Node" + SEP + "Vero Software"),
]:
    read_key(hive, path)
print("Registro OK")

# 2. Buscar en DLLs de VISI relacionadas con archivos
print()
print("=== BINARIOS VISI - strings sospechosas ===")
visi_bin64 = "C:" + SEP + "hexagon" + SEP + "VISI2025.2" + SEP + "Bin64"

# DLLs con nombres relacionados a archivos/IO
io_dlls = [f for f in glob.glob(visi_bin64 + SEP + "*.dll")
           if any(x in os.path.basename(f).lower()
                  for x in ["file","io","doc","wkf","cad","vsc","visi","zip","arch"])]
io_dlls += glob.glob(visi_bin64 + SEP + "Visi*.dll")
io_dlls += glob.glob(visi_bin64 + SEP + "Vsc*.dll")
io_dlls = list(set(io_dlls))

print(f"DLLs IO a analizar: {[os.path.basename(f) for f in io_dlls]}")

for f in io_dlls:
    try:
        size = os.path.getsize(f)
        if size > 20*1024*1024: continue
        with open(f, "rb") as fh:
            data = fh.read()
        # Strings alfanuméricas de 6-20 chars que no parezcan código compilado
        candidates = re.findall(rb"[A-Za-z0-9!@#_\-]{6,20}", data)
        unique = list(set(candidates))
        # Filtrar nombres de funciones C++ (contienen @@ o Q o E seguido de A)
        filtered = [s.decode("ascii") for s in unique
                    if b"@@" not in s and b"QEAA" not in s and b"PEAA" not in s
                    and not s.startswith(b"__")
                    and s.lower() not in [b"initialize", b"microsoft", b"windows", b"system32"]]
        # Solo strings que parezcan contraseñas (mezcla de mayus/minus o números)
        pwd_like = [s for s in filtered
                    if (any(c.isupper() for c in s) and any(c.islower() for c in s))
                    or (any(c.isdigit() for c in s) and any(c.isalpha() for c in s))]
        if pwd_like:
            print(f"  {os.path.basename(f)}: {pwd_like[:10]}")
    except Exception as e:
        pass
