"""Merge STT keys patch into locales/<lang>.json — idempotent.

Usage:
    cd F:\\PaverOS\\GrupoPaver\\core\\frontend\\src\\locales
    python merge_stt_keys.py [--dry-run]

Reads stt_keys_patch.json and merges the 'stt' namespace into es.json, ca.json,
en.json (creates pt.json if missing). Idempotent: re-running NO duplicates keys.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PATCH = HERE / "stt_keys_patch.json"
LANGS = ("es", "ca", "en", "pt")


def main() -> int:
    dry_run = "--dry-run" in sys.argv
    if not PATCH.is_file():
        print(f"FAIL: {PATCH} not found")
        return 1

    with PATCH.open("r", encoding="utf-8") as f:
        patch = json.load(f)

    for lang in LANGS:
        target_path = HERE / f"{lang}.json"
        if not target_path.is_file():
            print(f"[SKIP] {lang}.json no existe — crea archivo vacio {{}}")
            if not dry_run:
                target_path.write_text("{}", encoding="utf-8")
        # Lee actual
        with target_path.open("r", encoding="utf-8") as f:
            current = json.load(f) if target_path.stat().st_size > 0 else {}

        # Merge stt namespace
        patch_lang = patch.get(lang, {})
        stt_keys = patch_lang.get("stt", {})
        if not stt_keys:
            print(f"[SKIP] patch sin 'stt' para {lang}")
            continue

        # Detect existing
        existed = "stt" in current
        current["stt"] = stt_keys  # overwrite namespace
        action = "OVERWRITE" if existed else "ADD"

        if dry_run:
            print(f"[DRY-RUN] {lang}.json -> {action} namespace stt ({len(stt_keys)} top-level keys)")
        else:
            with target_path.open("w", encoding="utf-8") as f:
                json.dump(current, f, ensure_ascii=False, indent=2)
            print(f"[OK] {lang}.json {action} namespace stt")

    return 0


if __name__ == "__main__":
    sys.exit(main())
