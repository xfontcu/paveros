"""
VISI E2E pipeline (extract + adapt + POST) — single command.

Orquesta los 3 pasos para importar un troquel desde un .wkf sin intervención
manual:

  1. EXTRACT  — corre visi_full_extract.extract_components() (Python COM
                headless contra VISI 2025.2).
  2. ADAPT    — corre visi_to_paverbd_adapter.adapt_extractor_payload() para
                producir el FullImportRequest.
  3. POST     — autentica contra /api/v1/auth/login (o /dev-login) y envía
                JSON puro a /api/v1/visi/full-import.

Reemplaza paver_visi_bridge_v3.py (path `/api/visi/...` incorrecto + multipart
no soportado por el endpoint actual).

Uso:

    # Con credenciales explícitas:
    python visi_full_pipeline.py F:\\Troquel\\M-2395.wkf \\
        --email xfontcuberta@paver.es --password "***" \\
        --api http://localhost:8012

    # Con dev-login (solo desde localhost, SYSTEM_MODE=development/implementacion):
    python visi_full_pipeline.py F:\\Troquel\\M-2395.wkf --dev-login \\
        --api http://localhost:8012

    # Dry-run (genera ambos JSONs sin enviar):
    python visi_full_pipeline.py F:\\Troquel\\M-2395.wkf --dry-run --keep-json

    # Limitar bodies para test rápido:
    python visi_full_pipeline.py F:\\Troquel\\M-2395.wkf --limit 50 --dry-run
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import time
from datetime import datetime
from pathlib import Path
from typing import Any

# Hacer importables los módulos hermanos.
_THIS_DIR = Path(__file__).resolve().parent
if str(_THIS_DIR) not in sys.path:
    sys.path.insert(0, str(_THIS_DIR))

from visi_to_paverbd_adapter import adapt_extractor_payload  # noqa: E402


def run_extract(
    wkf_path: str,
    limit: int,
    keep_visi: bool,
    capture_images: bool = False,
    image_dir: str = r"F:\PaverOS\GrupoPaver\storage\visi\components",
    die_for_path: str | None = None,
) -> dict[str, Any]:
    """Llama al extractor reusando su API (importando el módulo)."""
    # Importamos diferido porque cargar win32com es lento.
    import visi_full_extract as extractor

    print(f"[1/3] EXTRACT — abriendo {wkf_path} en VISI headless...", file=sys.stderr, flush=True)
    visi, asm = extractor.open_or_reuse(wkf_path)

    # Setup captura imágenes si se solicita.
    image_out_dir: Path | None = None
    visible_prev = None
    if capture_images:
        die_subdir = (die_for_path or Path(wkf_path).stem).strip()
        image_out_dir = Path(image_dir) / die_subdir
        image_out_dir.mkdir(parents=True, exist_ok=True)
        try:
            visible_prev = int(visi.Visible)
            visi.Visible = 1
            print(
                f"        --capture-images → Visible=1, fotos en {image_out_dir}",
                file=sys.stderr, flush=True,
            )
        except Exception as e:
            print(f"        [WARN] no se pudo activar Visible=1: {e}", file=sys.stderr)

    keys, bodies = visi.GetVisibleEntities()
    total = len(bodies)
    take = total if limit == 0 else min(total, limit)
    print(f"        bodies disponibles: {total} — procesando: {take}", file=sys.stderr, flush=True)

    components: list[dict[str, Any]] = []
    die_number_detected = ""
    images_captured = 0
    start = time.time()
    for i in range(1, take + 1):
        try:
            b = bodies.Item(i)
        except Exception:
            continue
        if b is None:
            continue
        comp = extractor.extract_component(b, asm, i, visi=visi, image_out_dir=image_out_dir)
        if comp.get("descripcion") or comp.get("util_n") or comp.get("part_number"):
            components.append(comp)
            if not die_number_detected and comp.get("util_n"):
                die_number_detected = comp["util_n"]
            if comp.get("image_path"):
                images_captured += 1
        if i % 100 == 0:
            elapsed = time.time() - start
            print(f"        ... {i}/{take} ({elapsed:.1f}s)", file=sys.stderr, flush=True)

    elapsed = time.time() - start
    extra = f", fotos {images_captured}" if capture_images else ""
    print(
        f"        extraídos {len(components)}/{take} bodies con metadata{extra} ({elapsed:.1f}s)",
        file=sys.stderr, flush=True,
    )

    # Restaurar Visible si lo cambiamos.
    if capture_images and visible_prev is not None:
        try:
            visi.Visible = visible_prev
        except Exception:
            pass

    if not keep_visi:
        try:
            visi.Exit()
        except Exception:
            pass

    return {
        "wkf_file": os.path.abspath(wkf_path),
        "die_number": die_number_detected or "?",
        "bodies_total": total,
        "components_count": len(components),
        "images_captured": images_captured,
        "exported_at": datetime.utcnow().isoformat() + "Z",
        "components": components,
    }


def authenticate(api_url: str, email: str, password: str, dev_login: bool) -> str:
    """Devuelve el JWT access_token. Lanza RuntimeError si falla."""
    try:
        import requests
    except ImportError:
        raise RuntimeError("Falta dependencia 'requests'. pip install requests")

    if dev_login:
        url = f"{api_url}/api/v1/auth/dev-login"
        resp = requests.post(url, timeout=10)
    else:
        if not email or not password:
            raise RuntimeError("--email y --password requeridos (o usa --dev-login)")
        url = f"{api_url}/api/v1/auth/login"
        resp = requests.post(
            url,
            json={"email": email, "password": password},
            timeout=10,
        )
    if resp.status_code != 200:
        raise RuntimeError(f"Auth fallido HTTP {resp.status_code}: {resp.text[:300]}")
    data = resp.json()
    token = data.get("access_token") or ""
    if not token:
        raise RuntimeError(f"Auth sin access_token en respuesta: {data}")
    return token


def post_full_import(api_url: str, token: str, payload: dict[str, Any]) -> dict[str, Any]:
    """POST /api/v1/visi/full-import con JSON puro."""
    import requests
    url = f"{api_url}/api/v1/visi/full-import"
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/json",
    }
    resp = requests.post(url, headers=headers, json=payload, timeout=180)
    if resp.status_code not in (200, 201):
        raise RuntimeError(f"full-import fallido HTTP {resp.status_code}: {resp.text[:500]}")
    return resp.json()


def main() -> int:
    p = argparse.ArgumentParser(description="VISI E2E pipeline — extract + adapt + POST")
    p.add_argument("wkf_file", help="Ruta absoluta .wkf")
    p.add_argument("--api", default="http://localhost:8012", help="Base URL backend")
    p.add_argument("--email", help="Email login")
    p.add_argument("--password", help="Password login")
    p.add_argument("--dev-login", action="store_true", help="Usar /auth/dev-login (solo localhost)")
    p.add_argument("--limit", type=int, default=0, help="Limitar a N bodies (debug)")
    p.add_argument("--die", help="Override die_number (Util Nº)")
    p.add_argument("--dry-run", action="store_true", help="No envía a backend, solo genera JSONs")
    p.add_argument("--keep-json", action="store_true", help="Guarda JSONs intermedios al lado del .wkf")
    p.add_argument("--keep-visi", action="store_true", help="No cerrar VISI tras extraer")
    p.add_argument(
        "--capture-images",
        action="store_true",
        help="Capturar PNG por body via VISI.SaveImageFileFromActiveWindow. "
             "Requiere Visible=1 temporal. Más lento; idempotente (reusa PNG existente).",
    )
    p.add_argument(
        "--image-dir",
        default=r"F:\PaverOS\GrupoPaver\storage\visi\components",
        help="Directorio base para PNGs (subdir por die_number).",
    )
    args = p.parse_args()

    wkf_path = os.path.abspath(args.wkf_file)
    if not os.path.isfile(wkf_path):
        print(f"[FAIL] no existe: {wkf_path}", file=sys.stderr)
        return 1

    # --- 1. Extract ---
    raw = run_extract(
        wkf_path,
        limit=args.limit,
        keep_visi=args.keep_visi,
        capture_images=args.capture_images,
        image_dir=args.image_dir,
        die_for_path=args.die,
    )

    # --- 2. Adapt ---
    print(f"[2/3] ADAPT — transformando a FullImportRequest...", file=sys.stderr, flush=True)
    try:
        payload, stats = adapt_extractor_payload(raw, die_number_override=args.die)
    except ValueError as e:
        print(f"[FAIL] adapt: {e}", file=sys.stderr)
        return 2
    skipped_reasons = stats.get('skipped_by_reason', {})
    skipped_total = sum(skipped_reasons.values()) if isinstance(skipped_reasons, dict) else 0
    print(
        f"        importables: {stats['importable']}/{stats['total_raw']} — "
        f"skipped: {skipped_total} ({skipped_reasons})",
        file=sys.stderr, flush=True,
    )

    if args.keep_json or args.dry_run:
        stem = Path(wkf_path).stem
        raw_path = Path(wkf_path).with_name(f"{stem}_extract_raw.json")
        adapted_path = Path(wkf_path).with_name(f"{stem}_payload.json")
        raw_path.write_text(json.dumps(raw, indent=2, ensure_ascii=False), encoding="utf-8")
        adapted_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")
        print(f"        guardados: {raw_path.name} + {adapted_path.name}", file=sys.stderr)

    if stats["importable"] == 0:
        print("[WARN] 0 componentes importables (ningún body con 'Posición'). Nada que enviar.", file=sys.stderr)
        return 3

    if args.dry_run:
        print("[DRY-RUN] no se envía. Fin.", file=sys.stderr)
        return 0

    # --- 3. Auth + POST ---
    print(f"[3/3] POST — autenticando en {args.api}...", file=sys.stderr, flush=True)
    try:
        token = authenticate(args.api, args.email or "", args.password or "", args.dev_login)
    except RuntimeError as e:
        print(f"[FAIL] auth: {e}", file=sys.stderr)
        return 4

    print(f"        enviando full-import ({len(payload['components'])} componentes)...", file=sys.stderr, flush=True)
    t0 = time.time()
    try:
        result = post_full_import(args.api, token, payload)
    except RuntimeError as e:
        print(f"[FAIL] post: {e}", file=sys.stderr)
        return 5
    elapsed = time.time() - t0

    print("=" * 60, file=sys.stderr)
    print("✅ FULL-IMPORT OK", file=sys.stderr)
    print(f"   Troquel: {payload['die_number']}", file=sys.stderr)
    print(f"   Importados: {result.get('imported', '?')}", file=sys.stderr)
    print(f"   Imágenes: {result.get('images_registered', '?')}", file=sys.stderr)
    print(f"   Perímetros: {result.get('perimeters_stored', '?')}", file=sys.stderr)
    print(f"   Skipped (backend): {result.get('skipped', '?')}", file=sys.stderr)
    print(f"   Tiempo POST: {elapsed:.1f}s", file=sys.stderr)
    print("=" * 60, file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
