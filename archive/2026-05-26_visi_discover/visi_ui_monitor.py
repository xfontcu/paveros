"""
Monitor UI Automation sobre VISI 2025.2 - lectura no destructiva.

Conecta a la ventana de VISI con el archivo M-2395.wkf y vuelca:
  - Título de ventana
  - Status bar text
  - Toolbar/Menu items activos
  - Caption del control con foco
  - Cualquier diálogo modal abierto

Modo:
  python visi_ui_monitor.py inspect     -> dump arbol completo (1 shot)
  python visi_ui_monitor.py monitor     -> polling 1s, emite cambios
"""
import sys
import time
import json

import uiautomation as auto


TARGET_TITLE_SUBSTR = "M-2395.wkf"


def find_visi_window(timeout_sec=5):
    """Find VISI window whose title contains target filename."""
    deadline = time.time() + timeout_sec
    while time.time() < deadline:
        # Top-level windows
        root = auto.GetRootControl()
        for w in root.GetChildren():
            try:
                name = w.Name or ""
                if TARGET_TITLE_SUBSTR in name and "VISI" in name:
                    return w
            except Exception:
                pass
        time.sleep(0.3)
    return None


def find_status_bar_text(win):
    """VISI usa PaneControl class='VUIStatusBarArea' que contiene Edit con prompt comando."""
    for child in win.GetChildren():
        try:
            if child.ClassName == "VUIStatusBarArea":
                # Recoger todo texto de hijos
                parts = []
                stack = [child]
                while stack:
                    n = stack.pop()
                    try:
                        ct = n.ControlTypeName
                        if ct == "EditControl":
                            # Leer Value pattern si existe
                            try:
                                vp = n.GetValuePattern()
                                v = vp.Value if vp else ""
                            except Exception:
                                v = ""
                            nm = n.Name or ""
                            if v: parts.append(f"prompt='{v}'")
                            elif nm: parts.append(nm)
                        elif n.Name and n.Name.strip():
                            parts.append(n.Name.strip())
                        for c in n.GetChildren():
                            stack.append(c)
                    except Exception:
                        pass
                return " | ".join(p for p in parts if p) or "<empty>"
        except Exception:
            pass
    return None


def find_doc_title(win):
    """MDI child title (current view name: Dinamico, Top, Front, etc.)."""
    for c in win.GetChildren():
        try:
            if c.ClassName == "MDIClient":
                for mdi in c.GetChildren():
                    if mdi.ControlTypeName == "WindowControl":
                        return mdi.Name
        except Exception:
            pass
    return None


def collect_state(win):
    """Snapshot relevant UI state. Read-only."""
    state = {
        "title": win.Name,
        "process_id": win.ProcessId,
        "status_bar": find_status_bar_text(win),
        "doc_view": find_doc_title(win),
        "focused_control": None,
        "dialog": None,
    }

    # No usar StatusBarControl genérico - VISI usa pane custom
    pass

    # Focus control (puede ser fuera de VISI, lo filtro por process_id)
    try:
        f = auto.GetFocusedControl()
        if f and f.ProcessId == win.ProcessId:
            state["focused_control"] = f"{f.ControlTypeName}:{(f.Name or '')[:60]}"
    except Exception:
        pass

    # Modal dialog (window dentro de VISI)
    for child in win.GetChildren():
        try:
            if child.ControlTypeName == "WindowControl" and child.Name and child.Name != state.get("doc_view"):
                state["dialog"] = child.Name
                break
        except Exception:
            pass

    return state


def dump_tree(win, max_depth=5, indent=0):
    """Print compact tree of UI."""
    try:
        prefix = "  " * indent
        ct = win.ControlTypeName
        nm = (win.Name or "")[:60]
        cls = (win.ClassName or "")[:30]
        print(f"{prefix}[{ct}] '{nm}' class={cls}")
        if indent < max_depth:
            for c in win.GetChildren():
                dump_tree(c, max_depth, indent + 1)
    except Exception as e:
        print(f"{'  '*indent}<ERR: {e}>")


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "inspect"

    win = find_visi_window(timeout_sec=3)
    if win is None:
        print(f"[FAIL] No encontre ventana VISI con titulo '{TARGET_TITLE_SUBSTR}'", file=sys.stderr)
        return 1

    print(f"[OK] Ventana encontrada: '{win.Name}' (PID {win.ProcessId})")

    if mode == "inspect":
        print("\n=== Estado actual ===")
        state = collect_state(win)
        print(json.dumps(state, ensure_ascii=False, indent=2, default=str))
        print("\n=== Arbol UI (max depth 3) ===")
        dump_tree(win, max_depth=3)
        return 0

    if mode == "monitor":
        print("\n[MONITOR] polling 1s — emito cambios. Ctrl+C para parar.")
        prev = None
        while True:
            try:
                cur = collect_state(win)
                # Comparar solo campos clave
                key_fields = ("status_bar", "focused_control", "dialog", "ribbon_selected", "title")
                cur_signature = json.dumps({k: cur.get(k) for k in key_fields}, default=str, sort_keys=True)
                if cur_signature != prev:
                    ts = time.strftime("%H:%M:%S")
                    delta = {k: cur.get(k) for k in key_fields if (prev is None or json.loads(prev or '{}').get(k) != cur.get(k))}
                    print(f"[{ts}] CAMBIO: {json.dumps(delta, ensure_ascii=False, default=str)}", flush=True)
                    prev = cur_signature
                time.sleep(1)
            except KeyboardInterrupt:
                break
            except Exception as e:
                print(f"[ERR poll] {e}", flush=True)
                time.sleep(2)
        return 0

    print(f"Modo desconocido: {mode}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
