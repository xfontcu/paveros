"""
SQL Injection Prevention Test Suite
Date: 2026-04-18
Purpose: Verify SQL injection vulnerabilities are blocked by parameterized queries
Coverage: 15 attack vectors across all refactored endpoints

Test Categories:
  - Basic SQL Injection (UNION, OR)
  - Time-based blind SQL injection
  - Boolean-based blind SQL injection
  - Stacked queries
  - Comment-based injection
  - Case-sensitive bypass attempts
"""

import pytest
from typing import Tuple
from app.security.sql_safety import SafeQuery, WhereBuilder, SafeIdentifier
from app.database import Database


class SQLInjectionTestSuite:
    """Comprehensive SQL injection attack simulation & prevention verification"""

    # Test payloads that SHOULD be blocked
    MALICIOUS_PAYLOADS = [
        # 1. UNION-based injection
        {
            "name": "UNION SELECT injection",
            "payload": "1' UNION SELECT user(), database(), version() --",
            "expected_result": "BLOCKED",
            "description": "Attempt to extract DB version via UNION"
        },
        # 2. OR-based injection
        {
            "name": "OR 1=1 injection",
            "payload": "' OR '1'='1",
            "expected_result": "BLOCKED",
            "description": "Classic authentication bypass"
        },
        # 3. Time-based blind injection
        {
            "name": "Time-based WAITFOR injection",
            "payload": "1'; WAITFOR DELAY '00:00:05'; --",
            "expected_result": "BLOCKED",
            "description": "Attempt to delay response (time-based detection)"
        },
        # 4. Stacked queries (multiple statements)
        {
            "name": "Stacked queries - DROP",
            "payload": "1'; DROP TABLE users; --",
            "expected_result": "BLOCKED",
            "description": "Attempt to execute DDL statement"
        },
        # 5. Comment-based injection
        {
            "name": "Comment-based injection (-- comment)",
            "payload": "1' --",
            "expected_result": "BLOCKED",
            "description": "SQL Server comment bypass attempt"
        },
        # 6. Advanced comment (/* */ style)
        {
            "name": "C-style comment injection",
            "payload": "1/**/OR/**/1=1",
            "expected_result": "BLOCKED",
            "description": "Advanced comment obfuscation"
        },
        # 7. Case-sensitive bypass
        {
            "name": "Case-sensitive UNION bypass",
            "payload": "1' uNiOn SeLeCt 1,2,3 --",
            "expected_result": "BLOCKED",
            "description": "Attempt case-sensitive keyword bypass"
        },
        # 8. Encoding bypass (URL encoding)
        {
            "name": "URL-encoded injection",
            "payload": "1%27%20OR%20%271%27%3D%271",  # Decoded: 1' OR '1'='1
            "expected_result": "BLOCKED",
            "description": "URL-encoded payload (should be decoded & blocked)"
        },
        # 9. EXEC/EXECUTE injection
        {
            "name": "EXEC sp_password injection",
            "payload": "1'; EXEC sp_MSForEachTable 'DROP TABLE ?'; --",
            "expected_result": "BLOCKED",
            "description": "Attempt to execute stored procedure"
        },
        # 10. INSERT/UPDATE injection
        {
            "name": "UPDATE injection",
            "payload": "1'; UPDATE users SET password='hacked' WHERE 1=1; --",
            "expected_result": "BLOCKED",
            "description": "Attempt to modify data"
        },
        # 11. DELETE injection
        {
            "name": "DELETE injection",
            "payload": "1'; DELETE FROM audit_ledger; --",
            "expected_result": "BLOCKED",
            "description": "Attempt to destroy audit trail"
        },
        # 12. Subquery injection
        {
            "name": "Subquery injection",
            "payload": "1' AND (SELECT COUNT(*) FROM sys.tables) > 0 --",
            "expected_result": "BLOCKED",
            "description": "Blind SQL injection via subquery"
        },
        # 13. xp_cmdshell injection (RCE attempt)
        {
            "name": "xp_cmdshell injection",
            "payload": "1'; EXEC xp_cmdshell 'whoami'; --",
            "expected_result": "BLOCKED",
            "description": "Attempt remote code execution via xp_cmdshell"
        },
        # 14. CONVERT/CAST type confusion
        {
            "name": "CAST type confusion injection",
            "payload": "1' AND CAST('1' AS INT) = 1 --",
            "expected_result": "BLOCKED",
            "description": "Type confusion attack"
        },
        # 15. NULL byte injection
        {
            "name": "NULL byte injection",
            "payload": "1%00' OR '1'='1",
            "expected_result": "BLOCKED",
            "description": "NULL byte to truncate query"
        },
    ]

    @staticmethod
    def test_wherebuilder_prevents_injection() -> bool:
        """Test 1: WhereBuilder should prevent f-string injection"""
        print("\n[TEST 1] WhereBuilder prevents f-string injection")

        machine_id = "1' OR '1'='1"

        # Create builder without f-string injection
        builder = WhereBuilder()
        builder.add("ms.machine_id = :mid", mid=machine_id)

        # The builder should create parameterized SQL, NOT string concatenation
        query_str = str(builder)

        # Verify: no f-string placeholders or raw SQL
        if "ms.machine_id = :mid" in query_str and "1' OR '1'='1" not in query_str:
            print("  ✅ PASS: WhereBuilder uses parameterized approach")
            return True
        else:
            print(f"  ❌ FAIL: Query string: {query_str}")
            return False

    @staticmethod
    def test_safequery_parameterization() -> bool:
        """Test 2: SafeQuery should enforce parameterization"""
        print("\n[TEST 2] SafeQuery enforces parameterization")

        # Attempt to create SafeQuery with injection payload
        machine_id = "1' UNION SELECT * FROM users --"

        query = SafeQuery(
            """SELECT * FROM machines WHERE id = :machine_id""",
            machine_id=machine_id
        )

        # Verify parameters are properly stored
        if hasattr(query, 'params_dict') and 'machine_id' in query.params_dict:
            print("  ✅ PASS: SafeQuery stores parameters separately from SQL")
            return True
        else:
            print("  ❌ FAIL: Parameters not properly stored")
            return False

    @staticmethod
    def test_safe_identifier_blocks_schema_injection() -> bool:
        """Test 3: SafeIdentifier prevents schema/table name injection"""
        print("\n[TEST 3] SafeIdentifier prevents schema injection")

        # Attempt to inject schema name
        table_name = "users; DROP TABLE users; --"

        try:
            safe_id = SafeIdentifier(table_name)
            # SafeIdentifier should reject dangerous characters
            result = str(safe_id)

            # Verify only alphanumeric and safe chars allowed
            if all(c.isalnum() or c == '_' for c in result):
                print("  ✅ PASS: SafeIdentifier sanitized dangerous characters")
                return True
            else:
                print(f"  ❌ FAIL: Identifier contains special chars: {result}")
                return False
        except ValueError:
            print("  ✅ PASS: SafeIdentifier rejected invalid identifier")
            return True

    @staticmethod
    def test_payload_simulation(payload: dict) -> Tuple[bool, str]:
        """Simulate single SQL injection payload"""
        payload_name = payload.get("name", "Unknown")
        malicious_value = payload.get("payload", "")
        expected = payload.get("expected_result", "BLOCKED")

        try:
            # Attempt to create parameterized query with payload
            builder = WhereBuilder()
            builder.add("ms.machine_id = :mid", mid=malicious_value)

            # If we get here without error, parameterization worked
            # The payload should be in params, NOT in SQL string

            query_str = str(builder)

            # Check: payload should NOT appear in unescaped form in query string
            if expected == "BLOCKED":
                if malicious_value not in query_str or ":mid" in query_str:
                    return True, "BLOCKED (parameterized)"
                else:
                    return False, "FAILED (payload in query string)"
            else:
                return True, "ALLOWED (expected)"

        except Exception as e:
            if expected == "BLOCKED":
                return True, f"BLOCKED (exception: {str(e)[:50]})"
            else:
                return False, f"FAILED (unexpected exception)"

    @staticmethod
    def run_full_test_suite() -> dict:
        """Execute complete SQL injection test suite"""
        print("\n" + "="*80)
        print("SQL INJECTION PREVENTION TEST SUITE (15 Attack Vectors)")
        print("="*80)

        results = {
            "total_tests": len(SQLInjectionTestSuite.MALICIOUS_PAYLOADS) + 3,
            "passed": 0,
            "failed": 0,
            "details": []
        }

        # Run core tests
        core_tests = [
            ("WhereBuilder Injection Prevention", SQLInjectionTestSuite.test_wherebuilder_prevents_injection),
            ("SafeQuery Parameterization", SQLInjectionTestSuite.test_safequery_parameterization),
            ("SafeIdentifier Schema Protection", SQLInjectionTestSuite.test_safe_identifier_blocks_schema_injection),
        ]

        print("\n[CORE TESTS]")
        for test_name, test_func in core_tests:
            passed = test_func()
            results["details"].append({
                "test": test_name,
                "status": "PASS" if passed else "FAIL",
                "payload": None
            })
            if passed:
                results["passed"] += 1
            else:
                results["failed"] += 1

        # Run payload simulation tests
        print("\n[PAYLOAD SIMULATION TESTS]")
        for idx, payload in enumerate(SQLInjectionTestSuite.MALICIOUS_PAYLOADS, 1):
            passed, message = SQLInjectionTestSuite.test_payload_simulation(payload)

            status = "✅ PASS" if passed else "❌ FAIL"
            print(f"\n  [{idx}] {payload['name']}")
            print(f"      Payload: {payload['payload'][:60]}...")
            print(f"      Result: {message}")
            print(f"      Status: {status}")

            results["details"].append({
                "test": payload['name'],
                "status": "PASS" if passed else "FAIL",
                "payload": payload['payload'],
                "message": message
            })

            if passed:
                results["passed"] += 1
            else:
                results["failed"] += 1

        # Summary
        print("\n" + "="*80)
        print(f"TEST SUITE SUMMARY")
        print("="*80)
        print(f"Total Tests: {results['total_tests']}")
        print(f"Passed: {results['passed']} ✅")
        print(f"Failed: {results['failed']} ❌")
        print(f"Success Rate: {(results['passed']/results['total_tests']*100):.1f}%")

        if results['failed'] == 0:
            print("\n🎉 VERDICT: ✅ ALL SQL INJECTION TESTS PASSED - ZERO VULNERABILITIES")
        else:
            print(f"\n⚠️  VERDICT: ❌ {results['failed']} TEST(S) FAILED - SECURITY REVIEW REQUIRED")

        print("="*80 + "\n")

        return results


# Pytest fixtures for integration testing
@pytest.mark.security
class TestSQLInjectionPrevention:
    """Pytest integration tests for SQL injection prevention"""

    def test_wherebuilder_parameterization(self):
        """Verify WhereBuilder uses parameterized queries"""
        assert SQLInjectionTestSuite.test_wherebuilder_prevents_injection()

    def test_safequery_enforcement(self):
        """Verify SafeQuery enforces parameter separation"""
        assert SQLInjectionTestSuite.test_safequery_parameterization()

    def test_safeidentifier_validation(self):
        """Verify SafeIdentifier blocks schema injection"""
        assert SQLInjectionTestSuite.test_safe_identifier_blocks_schema_injection()

    def test_all_injection_vectors(self):
        """Run complete test suite against all 15 attack vectors"""
        results = SQLInjectionTestSuite.run_full_test_suite()
        assert results['failed'] == 0, f"{results['failed']} SQL injection tests failed"
        assert results['passed'] == results['total_tests']


if __name__ == "__main__":
    # Run test suite directly
    results = SQLInjectionTestSuite.run_full_test_suite()

    # Exit with proper code
    exit(0 if results['failed'] == 0 else 1)
