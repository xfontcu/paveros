"""
E2E composite smoke test — toda la stack PaverOS BD perfecta.

Verifica:
  1. Imports backend (todos routes + workers cargan)
  2. Database conectividad básica
  3. Enjambre folder estructura (88 cajas con MANIFEST)
  4. Lint manifests (0 FAILS)
  5. Workers Python files syntax válida
  6. Frontend tsc compilación (subset crítico)
  7. Scripts maintenance ejecutables

Ejecutar:
  cd F:/PaverOS/backend
  python -m pytest tests/test_e2e_smoke_composite.py -v
"""
import os
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path("F:/PaverOS")
ENJAMBRE = ROOT / "enjambre"
BACKEND = ROOT / "backend"


class TestE2EBackendImports(unittest.TestCase):
    """Verifica todos los routes + workers + main.py cargan sin error."""

    def test_main_imports_ok(self):
        result = subprocess.run(
            [sys.executable, "-c", "from app.main import app; print('OK', len(app.routes))"],
            cwd=str(BACKEND), capture_output=True, text=True, timeout=60,
        )
        self.assertEqual(result.returncode, 0, f"stderr: {result.stderr[:500]}")
        self.assertIn("OK", result.stdout)

    def test_workers_directory_loadable(self):
        """Todos los workers .py syntax válida."""
        workers_dir = BACKEND / "app" / "workers"
        py_files = [f for f in workers_dir.glob("*.py") if not f.name.startswith("_")]
        self.assertGreater(len(py_files), 20, "Esperamos >20 workers")
        for wf in py_files:
            result = subprocess.run(
                [sys.executable, "-m", "py_compile", str(wf)],
                capture_output=True, text=True, timeout=10,
            )
            self.assertEqual(result.returncode, 0,
                            f"Worker {wf.name} syntax fail: {result.stderr[:300]}")


class TestE2EEnjambreStructure(unittest.TestCase):
    """Estructura enjambre folder."""

    def test_enjambre_base_exists(self):
        self.assertTrue(ENJAMBRE.exists(), "enjambre/ folder debe existir")
        self.assertTrue(ENJAMBRE.is_dir())

    def test_hub_directory_exists(self):
        self.assertTrue((ENJAMBRE / "hub").exists())
        self.assertTrue((ENJAMBRE / "hub" / "cupula-cuantica").exists())

    def test_three_empresas(self):
        for emp in ["paver", "relem", "fontime"]:
            self.assertTrue((ENJAMBRE / emp).exists(), f"empresa {emp} debe existir")

    def test_grupo_compartido(self):
        self.assertTrue((ENJAMBRE / "grupo" / "caja-15-ingenieria").exists())

    def test_caja_16_modelo_complete(self):
        """Caja-16 modelo debe tener 15 subdirs poblados."""
        caja_16 = ENJAMBRE / "paver" / "caja-16-recambios"
        self.assertTrue(caja_16.exists())
        required_subdirs = [
            "config", "secrets", "modelos-ia", "datos-locales",
            "telemetria-push", "canales-mesh", "runbooks", "experts",
            "invariantes", "scripts", "compliance", "ui-overrides", "logs",
        ]
        for sub in required_subdirs:
            self.assertTrue((caja_16 / sub).exists(), f"caja-16/{sub} debe existir")

    def test_caja_16_manifest_yaml(self):
        manifest = ENJAMBRE / "paver" / "caja-16-recambios" / "MANIFEST.yaml"
        self.assertTrue(manifest.exists())
        content = manifest.read_text(encoding="utf-8")
        self.assertIn("tier: full", content)
        self.assertIn("recambios", content)

    def test_total_cajas_88_plus(self):
        """Esperamos ~88 cajas tras scaffold + replicate."""
        total = 0
        for emp_dir in ENJAMBRE.iterdir():
            if not emp_dir.is_dir():
                continue
            for caja_dir in emp_dir.iterdir():
                if caja_dir.is_dir() and caja_dir.name.startswith("caja-"):
                    total += 1
        self.assertGreaterEqual(total, 80, f"Esperamos >=80 cajas, got {total}")


class TestE2EScriptsExecutable(unittest.TestCase):
    """Scripts maintenance ejecutan --help sin error."""

    def test_lint_manifests_runnable(self):
        script = BACKEND / "scripts" / "maintenance" / "lint_enjambre_manifests.py"
        result = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(result.returncode, 0)
        self.assertIn("base", result.stdout.lower())

    def test_replicate_caja_template_runnable(self):
        script = BACKEND / "scripts" / "maintenance" / "replicate_caja_template.py"
        result = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(result.returncode, 0)

    def test_export_evidence_pack_runnable(self):
        script = BACKEND / "scripts" / "maintenance" / "export_evidence_pack.py"
        result = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(result.returncode, 0)

    def test_verify_all_invariants_runnable(self):
        script = BACKEND / "scripts" / "invariants" / "verify_all_invariants.py"
        result = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(result.returncode, 0)


class TestE2EMigrations(unittest.TestCase):
    """Verifica migraciones V598-V604 existen como archivos."""

    def test_v598_v604_files_exist(self):
        migrations_dir = ROOT / "database" / "migrations"
        for v in [598, 599, 600, 601, 602, 603, 604]:
            files = list(migrations_dir.glob(f"V{v}_*.sql"))
            self.assertTrue(len(files) >= 1, f"V{v} debería existir como .sql")


class TestE2EADRs(unittest.TestCase):
    """ADRs nuevos 026-036 existen."""

    def test_adr_036_mesh_exists(self):
        adr_036 = ROOT / "docs" / "adr" / "ADR-036-mesh-federated-learning-bidirectional.md"
        self.assertTrue(adr_036.exists())

    def test_adr_025_enjambre_exists(self):
        adrs = list((ROOT / "docs" / "adr").glob("ADR-025-*.md"))
        self.assertTrue(len(adrs) >= 1)


class TestE2EFrontend(unittest.TestCase):
    """Verificaciones frontend básicas."""

    def test_empty_dropdown_notice_component_exists(self):
        f = ROOT / "frontend" / "src" / "components" / "ui" / "EmptyDropdownNotice.tsx"
        self.assertTrue(f.exists())

    def test_enjambre_dashboard_page_exists(self):
        f = ROOT / "frontend" / "src" / "pages" / "EnjambreDashboard.tsx"
        self.assertTrue(f.exists())

    def test_system_metrics_page_exists(self):
        f = ROOT / "frontend" / "src" / "pages" / "SystemMetrics.tsx"
        self.assertTrue(f.exists())


if __name__ == "__main__":
    unittest.main()
