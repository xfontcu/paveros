
import os, re, subprocess, tempfile, shutil

wkf_path = r'C:\Users\xfontcuberta\Downloads\M-1991 PunxoGarra.WKF'
with open(wkf_path, 'rb') as f:
    content = f.read()
offset = content.rfind(b'PK\x03\x04')
zip_data = content[offset:]

tmp_zip = tempfile.NamedTemporaryFile(suffix='.zip', delete=False, dir=r'C:\Users\xfontcuberta\AppData\Local\Temp')
tmp_zip.write(zip_data)
tmp_zip.close()

exe_7za = r'C:\hexagon\VISI2025.2\Bin64\7za.exe'
tmp_out = tempfile.mkdtemp()

# Extraer strings de VisiDBLoader.dll
dll_path = r'C:\hexagon\VISI2025.2\Bin64\VisiDBLoader.dll'
with open(dll_path, 'rb') as f:
    data = f.read()

blacklist = {b'true', b'false', b'null', b'none', b'void', b'this', b'with', b'from', b'that'}
candidates_raw = set(re.findall(rb'[A-Za-z0-9]{4,20}', data))
filtered = []
for s in candidates_raw:
    if b'@@' in s: continue
    if s.startswith(b'QE') or s.startswith(b'PE'): continue
    if s.lower() in blacklist: continue
    if len(set(s)) < 3: continue  # No AAAA...
    filtered.append(s.decode('ascii'))

filtered.sort(key=len)
print(f'Probando {len(filtered)} strings de VisiDBLoader.dll...')

found = False
for i, pwd in enumerate(filtered):
    if i % 200 == 0:
        print(f'  Progreso: {i}/{len(filtered)}...')
    r = subprocess.run(
        [exe_7za, 'e', tmp_zip.name, f'-o{tmp_out}', '-y', f'-p{pwd}'],
        capture_output=True, text=True, timeout=5
    )
    if r.returncode == 0:
        extracted = os.listdir(tmp_out)
        print(f'CONTRASENA ENCONTRADA: [{pwd}] -> {extracted}')
        found = True
        break

if not found:
    print('No encontrada en VisiDBLoader.dll')

shutil.rmtree(tmp_out, ignore_errors=True)
os.unlink(tmp_zip.name)
