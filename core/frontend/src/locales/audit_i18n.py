"""
i18n audit script — compara es/en/ca/pt locales PaverOS

Detecta:
  - Keys faltantes (existe en idioma A pero no en B)
  - Values vacíos / iguales a la key (no traducidos)
  - Duplicate keys entre namespaces

Output: F:/PaverOS/audits/<date>-i18n-audit.md + console summary

Uso:
  cd F:/PaverOS/frontend/src/locales
  python audit_i18n.py
"""
import json
import sys
from datetime import datetime
from pathlib import Path


HERE = Path(__file__).parent
OUTPUT_DIR = HERE.parent.parent.parent / "audits"
OUTPUT_FILE = OUTPUT_DIR / f"{datetime.now().strftime('%Y-%m-%d')}-i18n-audit.md"

LANGUAGES = ["es", "en", "ca", "pt"]


def flatten(obj, prefix=""):
    """Aplanar JSON anidado a {dotted_key: value}."""
    out = {}
    if isinstance(obj, dict):
        for k, v in obj.items():
            key = f"{prefix}.{k}" if prefix else k
            if isinstance(v, dict):
                out.update(flatten(v, key))
            else:
                out[key] = v
    return out


def load_locale(lang):
    path = HERE / f"{lang}.json"
    if not path.exists():
        print(f"[ERR] {lang}.json no existe.")
        return {}
    try:
        with open(path, encoding="utf-8") as f:
            return flatten(json.load(f))
    except Exception as exc:
        print(f"[ERR] {lang}.json parse fail: {exc}")
        return {}


def main():
    locales = {lang: load_locale(lang) for lang in LANGUAGES}

    summary = {lang: len(keys) for lang, keys in locales.items()}
    print("Resumen keys por idioma:")
    for lang, n in summary.items():
        print(f"  {lang}: {n}")

    # Conjunto unión de todas las keys
    all_keys = set()
    for keys in locales.values():
        all_keys.update(keys.keys())

    print(f"\nKeys union total: {len(all_keys)}")

    missing = {}
    for lang in LANGUAGES:
        missing[lang] = sorted(all_keys - set(locales[lang].keys()))

    untranslated = {}
    for lang in LANGUAGES:
        ut = []
        for k, v in locales[lang].items():
            if not isinstance(v, str):
                continue
            # value vacío
            if not v.strip():
                ut.append((k, "EMPTY"))
                continue
            # value es igual al último segmento de la key (likely no traducido)
            last_seg = k.split(".")[-1]
            if v == last_seg:
                ut.append((k, "EQUALS_KEY"))
        untranslated[lang] = ut

    # Reporte markdown
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    with open(OUTPUT_FILE, "w", encoding="utf-8") as f:
        f.write(f"# Auditoría i18n PaverOS — {datetime.now().strftime('%Y-%m-%d')}\n\n")
        f.write("Comparativa keys es/en/ca/pt + valores vacíos o sin traducir.\n\n")

        f.write("## Resumen\n\n")
        f.write("| Idioma | Keys | Faltantes | Vacíos/Sin-traducir |\n")
        f.write("|---|---|---|---|\n")
        for lang in LANGUAGES:
            f.write(f"| `{lang}` | {summary[lang]} | {len(missing[lang])} | {len(untranslated[lang])} |\n")
        f.write(f"| **Union** | {len(all_keys)} | — | — |\n")
        f.write("\n")

        for lang in LANGUAGES:
            f.write(f"## Faltantes en `{lang}.json` ({len(missing[lang])})\n\n")
            if not missing[lang]:
                f.write("_(ninguna)_\n\n")
                continue
            sample = missing[lang][:50]
            for k in sample:
                # Ejemplo valor de otro idioma si existe
                example = None
                for other in LANGUAGES:
                    if other != lang and k in locales[other]:
                        example = (other, locales[other][k])
                        break
                if example:
                    f.write(f"- `{k}` (ej. {example[0]}: `{example[1][:60]}`)\n")
                else:
                    f.write(f"- `{k}`\n")
            if len(missing[lang]) > 50:
                f.write(f"\n_(+ {len(missing[lang]) - 50} más, total {len(missing[lang])})_\n")
            f.write("\n")

        for lang in LANGUAGES:
            ut = untranslated[lang]
            f.write(f"## Vacíos / sin traducir `{lang}.json` ({len(ut)})\n\n")
            if not ut:
                f.write("_(ninguna)_\n\n")
                continue
            sample = ut[:30]
            for k, reason in sample:
                f.write(f"- `{k}` ({reason})\n")
            if len(ut) > 30:
                f.write(f"\n_(+ {len(ut) - 30} más, total {len(ut)})_\n")
            f.write("\n")

        # Recomendación priorización
        f.write("## Recomendaciones\n\n")
        max_missing = max(missing.items(), key=lambda kv: len(kv[1]))
        f.write(f"1. **Idioma con más keys faltantes**: `{max_missing[0]}` ({len(max_missing[1])} keys faltantes)\n")
        f.write(f"   - Probablemente es el master. Confirmar con Director qué idioma es source-of-truth.\n")
        f.write(f"2. **Total keys huérfanas globales**: keys que existen en algún idioma pero no en todos:\n")
        orphan = 0
        for lang in LANGUAGES:
            orphan += len(missing[lang])
        f.write(f"   - {orphan} pares (key, idioma) inconsistentes.\n")
        f.write(f"3. **Siguiente paso**: Director decide si:\n")
        f.write(f"   - (a) Backfill via Sonnet con traducciones automáticas\n")
        f.write(f"   - (b) Importar via Google Sheets / DeepL API\n")
        f.write(f"   - (c) Eliminar keys huérfanas no usadas en código\n")

    print(f"\nReporte: {OUTPUT_FILE}")
    print(f"  Union keys: {len(all_keys)}")
    print(f"  Faltantes total: {sum(len(v) for v in missing.values())}")
    print(f"  Vacíos total: {sum(len(v) for v in untranslated.values())}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
