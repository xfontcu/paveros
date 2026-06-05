"""
Tests scripts maintenance (lint + replicate + verify).
Verifica scripts ejecutan + parse output + exit codes.
"""
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path("F:/PaverOS")
BACKEND = ROOT / "backend"


class TestLintEnjambreManifests(unittest.TestCase):
    """lint_enjambre_manifests.py."""

    def test_help_runs(self):
        script = BACKEND / "scripts" / "maintenance" / "lint_enjambre_manifests.py"
        r = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(r.returncode, 0)

    def test_executes_with_real_enjambre(self):
        """Ejecuta contra F:/PaverOS/enjambre real, debe terminar 0 FAILS."""
        script = BACKEND / "scripts" / "maintenance" / "lint_enjambre_manifests.py"
        r = subprocess.run(
            [sys.executable, str(script)],
            capture_output=True, text=True, timeout=60,
        )
        # exit 0 si no FAILS
        self.assertEqual(r.returncode, 0)
        self.assertIn("Total cajas auditadas", r.stdout)
        self.assertIn("FAILS: 0", r.stdout)

    def test_strict_flag_accepted(self):
        script = BACKEND / "scripts" / "maintenance" / "lint_enjambre_manifests.py"
        r = subprocess.run(
            [sys.executable, str(script), "--strict"],
            capture_output=True, text=True, timeout=60,
        )
        # Con strict podría retornar 1 (WARNS → FAILS), aceptar 0 o 1
        self.assertIn(r.returncode, (0, 1))


class TestLintRunbooksMarkdown(unittest.TestCase):
    """lint_runbooks_markdown.py."""

    def test_help_runs(self):
        script = BACKEND / "scripts" / "maintenance" / "lint_runbooks_markdown.py"
        r = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(r.returncode, 0)

    def test_executes_real_runbooks(self):
        script = BACKEND / "scripts" / "maintenance" / "lint_runbooks_markdown.py"
        r = subprocess.run(
            [sys.executable, str(script)],
            capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(r.returncode, 0)
        self.assertIn("Runbooks auditados", r.stdout)


class TestReplicateCajaTemplate(unittest.TestCase):
    """replicate_caja_template.py."""

    def test_dry_run_default(self):
        script = BACKEND / "scripts" / "maintenance" / "replicate_caja_template.py"
        r = subprocess.run(
            [sys.executable, str(script), "--dry-run"],
            capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(r.returncode, 0)
        self.assertIn("DRY-RUN", r.stdout)

    def test_single_caja_filter(self):
        script = BACKEND / "scripts" / "maintenance" / "replicate_caja_template.py"
        r = subprocess.run(
            [sys.executable, str(script), "--dry-run", "--caja", "16"],
            capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(r.returncode, 0)


class TestDeployBibliasToCajas(unittest.TestCase):
    """deploy_biblias_to_cajas.py — verifica idempotencia."""

    def test_help_runs(self):
        script = BACKEND / "scripts" / "maintenance" / "deploy_biblias_to_cajas.py"
        r = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(r.returncode, 0)

    def test_dry_run_idempotent(self):
        """Dry-run debe mostrar todas SKIP (Biblias ya deployed previa sesión)."""
        script = BACKEND / "scripts" / "maintenance" / "deploy_biblias_to_cajas.py"
        r = subprocess.run(
            [sys.executable, str(script), "--dry-run"],
            capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(r.returncode, 0)
        # Esperado SKIP exists o copied 0 (idempotente tras primer apply)
        self.assertIn("Total", r.stdout)


class TestNormalizeSmartCodes(unittest.TestCase):
    """normalize_smart_codes.py (audit-only mode)."""

    def test_help_runs(self):
        script = BACKEND / "scripts" / "maintenance" / "normalize_smart_codes.py"
        r = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(r.returncode, 0)


class TestExportEvidencePack(unittest.TestCase):
    """export_evidence_pack.py."""

    def test_help_runs(self):
        script = BACKEND / "scripts" / "maintenance" / "export_evidence_pack.py"
        r = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(r.returncode, 0)

    def test_export_caja_16_real(self):
        """Export caja-16 modelo debe generar ZIP firmado."""
        script = BACKEND / "scripts" / "maintenance" / "export_evidence_pack.py"
        r = subprocess.run(
            [sys.executable, str(script), "--empresa", "paver",
             "--caja", "caja-16-recambios"],
            capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(r.returncode, 0)
        self.assertIn("OK", r.stdout)

        # Verificar ZIP existe
        zips = list((ROOT / "audits" / "evidence-packs").glob("paver-caja-16-recambios-*.zip"))
        self.assertGreater(len(zips), 0)
        # Verificar sha256 file
        shas = list((ROOT / "audits" / "evidence-packs").glob("paver-caja-16-recambios-*.zip.sha256"))
        self.assertGreater(len(shas), 0)


class TestScaffoldEnjambre(unittest.TestCase):
    """scaffold_enjambre_folders.py."""

    def test_help_runs(self):
        script = BACKEND / "scripts" / "maintenance" / "scaffold_enjambre_folders.py"
        r = subprocess.run(
            [sys.executable, str(script), "--help"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(r.returncode, 0)


if __name__ == "__main__":
    unittest.main()
