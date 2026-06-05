"""
Tests scripts BD audit (mock pyodbc).
verify_all_invariants + audit_query_performance + normalize_smart_codes.
"""
import importlib.util
import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

SCRIPTS_DIR = Path("F:/PaverOS/backend/scripts")


def _load_module(name: str, path: Path):
    """Carga script Python standalone como módulo."""
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


class TestVerifyAllInvariants(unittest.TestCase):
    """verify_all_invariants.py sections individuales."""

    def setUp(self):
        self.mod = _load_module(
            "verify_all_invariants",
            SCRIPTS_DIR / "invariants" / "verify_all_invariants.py",
        )

    def test_section_fk_trust_with_mock(self):
        cn = MagicMock()
        # Mock 2 queries: counts + sample list
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchone.side_effect = [(0, 2)]  # 0 disabled, 2 untrusted
        cn.cursor.return_value.fetchall.return_value = [
            ("FK_test_1", "schema.table_1"),
            ("FK_test_2", "schema.table_2"),
        ]
        result = self.mod._section_fk_trust(cn)
        self.assertEqual(result["fk_disabled_count"], 0)
        self.assertEqual(result["fk_untrusted_count"], 2)
        self.assertEqual(result["status"], "healthy")  # <5 untrusted

    def test_section_smart_code_mdct_healthy(self):
        cn = MagicMock()
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchone.return_value = (100, 0, 0)  # total, missing, bad
        result = self.mod._section_smart_code_mdct(cn)
        # Fuente: engineering.die_components (no master.spare_parts — BUG-FIX script)
        self.assertEqual(result["total_real_components"], 100)
        self.assertEqual(result["missing_smart_code"], 0)
        self.assertEqual(result["compliance_pct"], 100.0)
        self.assertEqual(result["status"], "healthy")

    def test_section_smart_code_mdct_degraded(self):
        cn = MagicMock()
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchone.return_value = (100, 10, 5)  # 10 missing, 5 bad
        result = self.mod._section_smart_code_mdct(cn)
        self.assertEqual(result["compliance_pct"], 85.0)
        self.assertEqual(result["status"], "degraded")

    def test_section_audit_chain_healthy(self):
        cn = MagicMock()
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchone.return_value = (1000, 0, 0)  # rows, null_hashes, missing_prev
        result = self.mod._section_audit_chain(cn)
        self.assertEqual(result["null_hashes_7d"], 0)
        self.assertEqual(result["status"], "healthy")

    def test_section_audit_chain_degraded(self):
        cn = MagicMock()
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchone.return_value = (1000, 5, 0)
        result = self.mod._section_audit_chain(cn)
        self.assertEqual(result["null_hashes_7d"], 5)
        self.assertEqual(result["status"], "degraded")

    def test_section_is_demo_trigger(self):
        cn = MagicMock()
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchone.return_value = (250,)  # 250 tablas V579
        result = self.mod._section_is_demo_trigger(cn)
        self.assertEqual(result["tables_with_v579_default"], 250)
        self.assertEqual(result["status"], "healthy")  # >=200

    def test_section_is_demo_trigger_degraded(self):
        cn = MagicMock()
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchone.return_value = (150,)
        result = self.mod._section_is_demo_trigger(cn)
        self.assertEqual(result["status"], "degraded")


class TestAuditQueryPerformance(unittest.TestCase):
    """audit_query_performance.py sections."""

    def setUp(self):
        self.mod = _load_module(
            "audit_query_performance",
            SCRIPTS_DIR / "invariants" / "audit_query_performance.py",
        )

    def test_section_slow_queries_healthy(self):
        cn = MagicMock()
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchall.return_value = [
            (100, 50000, 500, 1000, "SELECT * FROM x"),  # avg 500ms
        ]
        result = self.mod._section_slow_queries(cn)
        self.assertEqual(len(result["top_20"]), 1)
        self.assertEqual(result["status"], "healthy")  # <1000ms

    def test_section_missing_indexes_high_impact(self):
        cn = MagicMock()
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchall.return_value = [
            (90.0, 100, "engineering.dies", "[col1]", None, None),
        ]
        result = self.mod._section_missing_indexes(cn)
        self.assertEqual(result["max_impact"], 90.0)
        self.assertEqual(result["status"], "degraded")  # >=80

    def test_section_unused_indexes(self):
        cn = MagicMock()
        cn.cursor.return_value.execute.return_value = None
        cn.cursor.return_value.fetchall.return_value = [
            ("dbo.table_X", "IX_unused_1", "NONCLUSTERED", 500),
        ]
        result = self.mod._section_unused_indexes(cn)
        self.assertEqual(result["count"], 1)
        self.assertEqual(result["status"], "healthy")  # <5


class TestNormalizeSmartCodes(unittest.TestCase):
    """normalize_smart_codes.py validation + suggestion logic."""

    def setUp(self):
        self.mod = _load_module(
            "normalize_smart_codes",
            SCRIPTS_DIR / "maintenance" / "normalize_smart_codes.py",
        )

    def test_validate_valid_format(self):
        result = self.mod._validate_smart_code("A001-M2395-00-L240501")
        self.assertEqual(result, "valid")

    def test_validate_null(self):
        self.assertEqual(self.mod._validate_smart_code(None), "null")
        self.assertEqual(self.mod._validate_smart_code(""), "null")
        self.assertEqual(self.mod._validate_smart_code("  "), "null")

    def test_validate_short(self):
        self.assertEqual(self.mod._validate_smart_code("abc"), "short")

    def test_validate_invalid_format(self):
        self.assertEqual(self.mod._validate_smart_code("NOTAVALIDFORMAT"), "invalid_format")
        self.assertEqual(self.mod._validate_smart_code("random text 12345"), "invalid_format")

    def test_suggest_complete_data(self):
        sp = {
            "position_code": "A001",
            "die_number": "M-2395",
            "revision_code": "0",
            "lot_id": "240501",
        }
        result = self.mod._suggest_smart_code(sp)
        self.assertEqual(result, "A001-M-2395-00-L240501")

    def test_suggest_missing_data_returns_none(self):
        sp = {"position_code": "", "die_number": "M-2395"}
        self.assertIsNone(self.mod._suggest_smart_code(sp))

    def test_suggest_normalizes_revision(self):
        sp = {"position_code": "B005", "die_number": "F-100", "revision_code": "5"}
        result = self.mod._suggest_smart_code(sp)
        self.assertIn("-05", result)  # rev 5 → 05


if __name__ == "__main__":
    unittest.main()
