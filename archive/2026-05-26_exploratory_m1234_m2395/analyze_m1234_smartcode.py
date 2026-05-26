"""Análisis M-1234 con codificación Posición-Descripción-Revisión-NºTroquel-Lote."""
import sys, io, re
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
sys.path.insert(0, r"F:\PaverOS\backend\scripts")
import visi_full_extract as ext


def to_camel(text: str) -> str:
    """Convierte 'Postizo Matriz' → 'PostizoMatriz'.
    Elimina espacios y caracteres especiales; mantiene mayúsculas iniciales."""
    if not text:
        return ""
    # Separar por no-alfanuméricos
    words = re.split(r"[^A-Za-zÁÉÍÓÚáéíóúÑñ0-9]+", text.strip())
    return "".join(w[:1].upper() + w[1:] for w in words if w)


def build_smart_code(posicion: str, descripcion: str, revision: str,
                     util_n: str, lote: str = "00") -> str:
    """{Posición}-{DescripCamel}-{Revisión|//}-{NºTroquel}-{Lote}.
       - Revisión vacía → //
       - Lote por defecto 00 (primera fabricación)
       - NºTroquel: pelar 'M-' si lo trae"""
    pos = (posicion or "").strip() or "????"
    desc = to_camel(descripcion) or "_"
    rev = (revision or "").strip()
    if not rev or rev in ("0", "00", "ORIGINAL", "ORIG"):
        rev = "//"
    troq = (util_n or "").strip().replace("M-", "").replace("m-", "") or "????"
    return f"{pos}-{desc}-{rev}-{troq}-{lote}"


visi, asm = ext.open_or_reuse(r"F:\Troquel\M-1234.WKF")
_, bodies = visi.GetVisibleEntities()

print("ANALISIS M-1234.WKF con codificacion Posicion-Descripcion-Revision-Troquel-Lote\n")
print(f"{'#':>2} {'Smart-Code construido':<55} {'Pos':<6} {'Desc Recanvis':<20} {'Rev':<4}")
print("-" * 100)

for i in range(1, len(bodies) + 1):
    try:
        b = bodies.Item(i)
        if b is None:
            continue
        comp = ext.extract_component(b, asm, i)
        rf = comp.get("_raw_fields") or {}
        pos = (rf.get("Posición") or "").strip()
        desc_raw = (rf.get("Descripción") or "").strip()
        rev = (rf.get("Revisión") or "").strip()
        util_n = (rf.get("Util Nº") or "").strip()

        smart_code = build_smart_code(pos, desc_raw, rev, util_n)
        pos_disp = pos or "(vacío)"
        desc_disp = (desc_raw or "(vacío)")[:19]
        rev_disp = rev or "//"
        print(f"{i:>2} {smart_code:<55} {pos_disp:<6} {desc_disp:<20} {rev_disp:<4}")
    except Exception as e:
        print(f"{i:>2} ERROR: {e}")

print("\nLEYENDA:")
print("  - Posicion '????' significa que el campo Posicion esta VACIO en VISI")
print("  - Revision '//' significa pieza ORIGINAL (sin revision)")
print("  - Lote '00' significa primera fabricacion del troquel nuevo")
print()
print("PARA QUE M-1234 SE IMPORTE OK:")
print("  En VISI Assembly Manager rellena el campo Posicion de cada body con su codigo MDCT 4.3.1:")
print("  ej. 1100 (Postizo Corte), 1200 (Postizo Doblado), 3200 (Punzon), etc.")
print("  Si la pieza es nueva: deja Revision vacia (= //)")
print("  Si es la primera vez que se fabrica: Lote = 00 (lo pone PaverBD)")
