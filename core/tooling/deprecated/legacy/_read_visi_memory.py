
"""
Lee la memoria del proceso VISI para encontrar Cache.xml descifrado.
"""
import ctypes, ctypes.wintypes as wt, os, sys, re

PROCESS_VM_READ = 0x0010
PROCESS_QUERY_INFORMATION = 0x0400

kernel32 = ctypes.windll.kernel32

def find_visi_pid():
    """Encuentra el PID de VISI/Vkws.exe."""
    import subprocess
    r = subprocess.run(['tasklist', '/FI', 'IMAGENAME eq Vkws.exe', '/FO', 'CSV'],
                       capture_output=True, encoding='utf-8', errors='replace')
    for line in r.stdout.splitlines()[1:]:
        if 'Vkws.exe' in line:
            parts = line.strip('"').split('","')
            if len(parts) >= 2:
                try:
                    return int(parts[1])
                except:
                    pass
    # Fallback: buscar python.exe en puerto 8012? No...
    # Buscar por nombre de ventana
    r2 = subprocess.run(['tasklist', '/FI', 'WINDOWTITLE eq *VISI*', '/FO', 'CSV'],
                       capture_output=True, encoding='utf-8', errors='replace')
    print("Procesos VISI encontrados:")
    print(r2.stdout[:500])
    return None

def read_process_memory(pid, signature=b'<?xml'):
    """Lee la memoria de un proceso buscando una firma."""
    h = kernel32.OpenProcess(PROCESS_VM_READ | PROCESS_QUERY_INFORMATION, False, pid)
    if not h:
        print(f"Error abriendo proceso {pid}: {kernel32.GetLastError()}")
        return None

    print(f"Proceso abierto: PID {pid}")

    # Iterar por las regiones de memoria
    address = 0
    MBI_SIZE = ctypes.sizeof(ctypes.c_byte) * 48  # MEMORY_BASIC_INFORMATION

    class MEMORY_BASIC_INFORMATION(ctypes.Structure):
        _fields_ = [
            ("BaseAddress", wt.LPVOID),
            ("AllocationBase", wt.LPVOID),
            ("AllocationProtect", wt.DWORD),
            ("RegionSize", ctypes.c_size_t),
            ("State", wt.DWORD),
            ("Protect", wt.DWORD),
            ("Type", wt.DWORD),
        ]

    MEM_COMMIT = 0x1000
    PAGE_READABLE = [0x02, 0x04, 0x20, 0x40]  # PAGE_READONLY, PAGE_READWRITE, PAGE_EXECUTE_READ, PAGE_EXECUTE_READWRITE

    mbi = MEMORY_BASIC_INFORMATION()
    found_regions = []
    total_read = 0

    while address < 0x7FFFFFFFFFFF:  # User space max
        result = kernel32.VirtualQueryEx(h, ctypes.cast(address, wt.LPVOID),
                                          ctypes.byref(mbi), ctypes.sizeof(mbi))
        if not result:
            break

        if (mbi.State == MEM_COMMIT and
            mbi.Protect in [0x02, 0x04, 0x20, 0x40, 0x80]):  # Readable

            region_size = mbi.RegionSize
            if 0 < region_size <= 200 * 1024 * 1024:  # Max 200MB por region
                buf = (ctypes.c_char * region_size)()
                bytes_read = ctypes.c_size_t(0)
                if kernel32.ReadProcessMemory(h, mbi.BaseAddress, buf, region_size,
                                              ctypes.byref(bytes_read)):
                    data = bytes(buf[:bytes_read.value])
                    total_read += len(data)

                    # Buscar la firma
                    idx = data.find(signature)
                    if idx >= 0:
                        # Extraer contexto
                        start = max(0, idx - 10)
                        chunk = data[start:min(len(data), idx + 2000)]
                        found_regions.append((address + start, chunk))
                        print(f"  ENCONTRADO @ 0x{address+idx:016x}")

        address += mbi.RegionSize if mbi.RegionSize > 0 else 0x1000

    kernel32.CloseHandle(h)
    print(f"Total memoria leída: {total_read/1024/1024:.1f} MB")
    return found_regions

# Ejecutar
pid = find_visi_pid()
if not pid:
    print("VISI no encontrado como proceso. Buscando manualmente...")
    import subprocess
    r = subprocess.run(['wmic', 'process', 'where', 'name like "%visi%"', 'get', 'processid,name'],
                      capture_output=True, encoding='utf-8', errors='replace')
    print(r.stdout)
else:
    print(f"VISI PID: {pid}")
    results = read_process_memory(pid, b'<?xml')
    for addr, data in results[:3]:
        print(f"\n=== Región @ 0x{addr:016x} ===")
        print(data[:500].decode('utf-8', errors='replace'))

        # Guardar para análisis
        out_path = fr'C:\Users\xfontcuberta\AppData\Local\Temp\visi_cache_dump_{addr:016x}.xml'
        with open(out_path, 'wb') as f:
            f.write(data)
        print(f"Guardado: {out_path}")
