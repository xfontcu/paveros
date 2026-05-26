"""Codificar las 6 piezas de M-1234 con formato 4 segmentos sin lote.
Formato: Posicion-DescripcionCamel-Revision-NumeroTroquel
Ej. 1200-PostizoMatriz-//-1234

Sugiere posicion MDCT 4.3.1 segun:
  - Dimensiones (volumen) -> placa vs postizo vs punzon
  - Tratamiento HRc 60/62 -> componente templado (postizo/punzon/sufridera)
  - Sin Tratamiento -> placa estructural ST-52
"""
import sys, io, re
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
sys.path.insert(0, r"F:\PaverOS\backend\scripts")
import visi_full_extract as ext


def to_camel(text: str) -> str:
    if not text:
        return ""
    words = re.split(r"[^A-Za-zÁÉÍÓÚáéíóúÑñ0-9]+", text.strip())
    return "".join(w[:1].upper() + w[1:] for w in words if w)


def suggest_position_mdct(body_idx: int, vol_mm3: float, dims: str, treat: str, mat: str) -> tuple[str, str]:
    """Devuelve (codigo_mdct, sub_categoria_sugerida).
    Heuristica simple basada en MDCT 4.3.1.
    """
    # Sin tratamiento => placa estructural ST-52
    if not treat and (mat or "").upper() in ("ST-52", "ST52", "S355"):
        # Por defecto Inferior (1001..). El body_idx ayuda a desambiguar
        if body_idx <= 2:
            return f"100{body_idx}", "Placa Inferior"
        if body_idx <= 4:
            return f"200{body_idx-2}", "Placa Intermedia"
        return f"300{body_idx-4}", "Placa Superior"

    # Tratamiento HRc 60/62 + 1.2379 = pieza templada de corte/conformado
    # Heuristica por volumen: pequeno→corte, grande→matriz
    vol_cm3 = (vol_mm3 or 0) / 1000.0

    # Punzones suelen ser alargados (Y o Z grande respecto X)
    parts = re.findall(r"[\d.]+", dims or "")
    nums = [float(p) for p in parts[:3]] if parts else [0, 0, 0]
    while len(nums) < 3:
        nums.append(0)
    is_punch_like = max(nums) > 1.6 * min(nums) if min(nums) > 0 else False
    is_thin = min(nums) < 5 if min(nums) > 0 else False

    if vol_cm3 < 30 and is_punch_like:
        return f"320{body_idx}", "Punzon Superior"
    if vol_cm3 < 30:
        return f"110{body_idx}", "Postizo Corte Inferior"
    if is_thin:
        return f"320{body_idx}", "Punzon Superior"
    if vol_cm3 < 100:
        return f"120{body_idx}", "Postizo Doblado Inferior"
    return f"110{body_idx}", "Postizo Corte Inferior (revisar)"


def build_smart_code(pos: str, desc: str, rev: str, util_n: str) -> str:
    """4 segmentos: Pos-DescCamel-Rev-Troq (sin lote)."""
    pos = (pos or "").strip() or "????"
    desc_camel = to_camel(desc) or "_"
    rev_norm = (rev or "").strip()
    if not rev_norm or rev_norm in ("0", "00", "ORIGINAL"):
        rev_norm = "//"
    troq = (util_n or "").strip().replace("M-", "").replace("m-", "") or "????"
    return f"{pos}-{desc_camel}-{rev_norm}-{troq}"


visi, asm = ext.open_or_reuse(r"F:\Troquel\M-1234.WKF")
_, bodies = visi.GetVisibleEntities()

print("CODIFICACION MDCT 4.3.35 — formato 4 segmentos sin lote")
print("Pos-DescCamel-Rev-Troq  (el lote se asigna en la fabricacion en spare_parts)")
print()
print(f"{'#':>2}  {'Smart-Code SUGERIDO':<48}  {'Sub-cat MDCT sugerida':<28}  {'Descripcion VISI':<22}")
print("-" * 110)

for i in range(1, len(bodies) + 1):
    try:
        b = bodies.Item(i)
        if b is None:
            continue
        comp = ext.extract_component(b, asm, i)
        rf = comp.get("_raw_fields") or {}
        pos_visi = (rf.get("Posición") or "").strip()
        desc_raw = (rf.get("Descripción") or "").strip()
        rev = (rf.get("Revisión") or "").strip()
        util_n = (rf.get("Util Nº") or "").strip()
        mat = (rf.get("Material") or "").strip()
        treat = (rf.get("Tratamiento") or "").strip()
        med_netas = (rf.get("Medidas Netas") or "").strip()
        vol = comp.get("volume") or 0

        # Si Posicion vacio, sugerimos una segun MDCT 4.3.1
        if not pos_visi:
            pos_sug, subcat_sug = suggest_position_mdct(i, vol, med_netas, treat, mat)
            pos_display = f"[SUG:{pos_sug}]"
        else:
            pos_display = pos_visi
            subcat_sug = ""

        # MDCT 4.3.35: usar SIEMPRE la Descripcion literal de VISI (sin sustituir).
        # Si esta vacia → '_' (placeholder mínimo)
        desc_for_code = desc_raw

        sc = build_smart_code(pos_sug if not pos_visi else pos_visi, desc_for_code, rev, util_n)
        desc_show = (desc_raw or "(vacío)")[:21]
        print(f"{i:>2}  {sc:<48}  {subcat_sug:<28}  {desc_show:<22}")
        print(f"     dims={med_netas:<14} mat={mat:<8} treat={treat:<14} vol={vol:>10.0f}mm3")
        print()
    except Exception as e:
        print(f"{i:>2} ERROR: {e}")

print()
print("LEYENDA:")
print("  [SUG:XXXX]  = posicion MDCT sugerida automaticamente (heuristica)")
print("  //          = revision pieza original (sin revisar)")
print("  1234        = numero troquel (sin prefijo M-)")
print()
print("PARA APROBAR EL CODIGO REAL:")
print("  En VISI Assembly Manager, rellena el campo 'Posicion' de cada body")
print("  con el codigo MDCT que decidas (puedes usar las sugerencias o uno propio).")
print("  Tambien recomendado corregir 'Descripcion' a un nombre real (no random).")
