
"""
Crack ZipCrypto password sin 7za.exe.
Implementa el algoritmo ZipCrypto directamente en Python.
"""
import struct, os, sys

# Tabla CRC32
def make_crc_table():
    table = []
    for i in range(256):
        c = i
        for _ in range(8):
            if c & 1:
                c = 0xedb88320 ^ (c >> 1)
            else:
                c >>= 1
        table.append(c)
    return table

CRC_TABLE = make_crc_table()

def crc32_byte(crc, byte):
    return CRC_TABLE[(crc ^ byte) & 0xff] ^ (crc >> 8)

def init_keys(password):
    k0 = 0x12345678
    k1 = 0x23456789
    k2 = 0x34567890
    for c in password.encode('latin-1', errors='replace'):
        k0 = crc32_byte(k0, c)
        k1 = (k1 + (k0 & 0xff)) & 0xffffffff
        k1 = (k1 * 134775813 + 1) & 0xffffffff
        k2 = crc32_byte(k2, k1 >> 24)
    return k0, k1, k2

def update_keys(k0, k1, k2, c):
    k0 = crc32_byte(k0, c)
    k1 = (k1 + (k0 & 0xff)) & 0xffffffff
    k1 = (k1 * 134775813 + 1) & 0xffffffff
    k2 = crc32_byte(k2, k1 >> 24)
    return k0, k1, k2

def decrypt_byte(k2):
    temp = (k2 | 2) & 0xffff
    return ((temp * (temp ^ 1)) >> 8) & 0xff

def check_password(enc_header_12, password, check_byte):
    """Retorna True si la contraseña es correcta."""
    k0, k1, k2 = init_keys(password)
    for enc_byte in enc_header_12:
        kb = decrypt_byte(k2)
        plain = enc_byte ^ kb
        k0, k1, k2 = update_keys(k0, k1, k2, plain)
    # Byte 11 descifrado debe ser check_byte
    # plain ya es el último byte descifrado
    return plain == check_byte

# Leer el WKF
wkf_path = r'C:\Users\xfontcuberta\Downloads\M-1991 PunxoGarra.WKF'
with open(wkf_path, 'rb') as f:
    content = f.read()
offset = content.rfind(b'PK\x03\x04')
zip_data = content[offset:]

# Leer el Local File Header
fname_len = struct.unpack('<H', zip_data[26:28])[0]
extra_len = struct.unpack('<H', zip_data[28:30])[0]
header_offset = 30 + fname_len + extra_len
enc_header = list(zip_data[header_offset:header_offset+12])
flags = struct.unpack('<H', zip_data[6:8])[0]
mod_time = struct.unpack('<H', zip_data[10:12])[0]

# Con bit 3 (data descriptor), check byte = high byte de mod_time
check_byte = (mod_time >> 8) & 0xff
print(f"Encrypted header: {bytes(enc_header).hex()}")
print(f"Flags: 0x{flags:04x}")
print(f"mod_time: 0x{mod_time:04x}, check_byte: 0x{check_byte:02x}")

def test_passwords(password_list):
    for pwd in password_list:
        if check_password(enc_header, pwd, check_byte):
            return pwd
    return None

# Lista extensa de candidatos
candidates = []

# Variaciones de Hexagon/VISI
for base in ['hexagon', 'Hexagon', 'HEXAGON', 'HxGN', 'hxgn',
             'vero', 'Vero', 'VERO', 'VeroSoftware', 'verosoftware',
             'visi', 'VISI', 'Visi', 'VisiCAD', 'VISICAD',
             'visicad', 'VisCAD', 'CADvisi', 'VisiCad',
             'password', 'Password', 'PASSWORD',
             'secret', 'Secret', 'SECRET',
             'Manufacturing', 'manufacturing', 'MANUFACTURING',
             'HexagonMI', 'hexagonmi', 'HEXAGONMI']:
    candidates.append(base)
    candidates.append(base + '!')
    candidates.append(base + '1')
    candidates.append(base + '123')
    candidates.append(base + '2025')
    candidates.append(base + '@2025')

# Más candidatos específicos de VISI
for v in ['VisiPw', 'visikey', 'VisiKey', 'VISIKEY', 'wkfkey', 'WkfKey', 'WKFKEY',
          'CacheXML', 'cachexml', 'CACHEXML', 'Cache', 'CACHE',
          'PaverBD', 'paverbd', 'PAVERBD',
          'Visi2025', 'VISI2025', 'visi2025',
          'Visi2024', 'visi2024',
          'VeroKey', 'verokey', 'VEROKEY',
          'VisiPass', 'visipass',
          'ProgTool', 'progtool', 'ProgressTool',
          'WorkFile', 'workfile', 'WORKFILE',
          'CADFile', 'cadfile',
          'Hexagon!', 'hexagon!',
          'HxGN2025', 'hxgn2025',
          'V1S12025', 'V1S1CAD',
          'VisiDBP', 'visidbp',
          'DB_wkf', 'db_wkf',
          'Framework', 'framework',
          '12345678', 'abcdefgh',
          'Nadeshiko', 'nadeshiko',
          'tFf92tAH', '9YHvVH', 'Gp9Fpu4', 'E8XDu6A9p',
          'jthFbm', 'hbrd6fVh', 'XD9aTv', 't482A']:
    candidates.append(v)

# Probar todos
print(f"\nProbando {len(candidates)} candidatos...")
result = test_passwords(candidates)
if result:
    print(f"\n*** CONTRASENA ENCONTRADA: [{result}] ***")
else:
    print("No encontrada en lista inicial.")

    # Brute force strings encontradas en todos los DLLs de VISI
    import re, glob
    print("\nExtrayendo strings de TODOS los DLLs de VISI...")
    all_strings = set()
    visi_bin64 = r'C:\hexagon\VISI2025.2\Bin64'
    blacklist_patterns = [b'@@', b'QEA', b'PEA', b'AEA', b'QEB']

    for dll in glob.glob(visi_bin64 + r'\*.dll') + glob.glob(visi_bin64 + r'\*.exe'):
        try:
            with open(dll, 'rb') as f:
                data = f.read()
            strings = re.findall(rb'[A-Za-z0-9!@#_\-]{6,20}', data)
            for s in strings:
                if any(p in s for p in blacklist_patterns): continue
                if len(set(s)) < 3: continue
                all_strings.add(s.decode('ascii'))
        except:
            pass

    print(f"Total strings únicas: {len(all_strings)}")
    print("Probando...")

    found = None
    for i, pwd in enumerate(all_strings):
        if i % 5000 == 0:
            print(f"  {i}/{len(all_strings)}...")
        if check_password(enc_header, pwd, check_byte):
            found = pwd
            break

    if found:
        print(f"\n*** CONTRASENA ENCONTRADA: [{found}] ***")
    else:
        print("\nNo encontrada. La contraseña puede estar obfuscada/codificada en los binarios.")
        print("Prueba: usar x64dbg para poner breakpoint en CreateFile cuando VISI abre el WKF")
