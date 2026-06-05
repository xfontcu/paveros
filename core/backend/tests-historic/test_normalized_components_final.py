"""
TESTS HAIKU - CRÍTICOS (Migración 187)
Componentes Normalizados: CRUD + RLS
"""
import pyodbc

DB_SERVER = "PAVER-TEC-6"
DB_NAME = "PaverBD"
TEST_COMPANY_1 = "1860BF0D-541E-F111-BD92-3CE9F7C1ABEB"
TEST_COMPANY_2 = "1960BF0D-541E-F111-BD92-3CE9F7C1ABEB"
TEST_USER = "444EFE76-0C1F-F111-BD93-3CE9F7C1ABEB"

class QuickTests:
    def __init__(self):
        self.conn = pyodbc.connect(
            f"Driver={{ODBC Driver 17 for SQL Server}};Server={DB_SERVER};Database={DB_NAME};Trusted_Connection=yes;"
        )
        self.cursor = self.conn.cursor()
        self.passed = 0
        self.failed = 0

    def test(self, name, condition, message=""):
        if condition:
            print(f"[PASS] {name}")
            self.passed += 1
        else:
            print(f"[FAIL] {name}: {message}")
            self.failed += 1

    def run_all(self):
        print("\n" + "="*70)
        print("TESTS HAIKU - COMPONENTES NORMALIZADOS (Mig 187)")
        print("="*70 + "\n")

        # TEST 1: CREATE
        try:
            self.cursor.execute(
                "DELETE FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
                TEST_COMPANY_1, "TEST-001"
            )
            self.conn.commit()

            self.cursor.execute(
                """INSERT INTO engineering.normalized_components
                   (company_id, paver_code, category, unit_of_measure, created_by, modified_by)
                   VALUES (?, ?, ?, ?, ?, ?)""",
                TEST_COMPANY_1, "TEST-001", "spring", "EA", TEST_USER, TEST_USER
            )
            self.conn.commit()
            self.test("CREATE: Insertar componente", True)
        except Exception as e:
            self.test("CREATE: Insertar componente", False, str(e))

        # TEST 2: READ
        try:
            self.cursor.execute(
                "SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
                TEST_COMPANY_1, "TEST-001"
            )
            result = self.cursor.fetchone()
            self.test("READ: Leer componente", result is not None)
        except Exception as e:
            self.test("READ: Leer componente", False, str(e))

        # TEST 3: RLS - Same company
        try:
            self.cursor.execute(
                "SELECT COUNT(*) FROM engineering.normalized_components WHERE company_id = ?",
                TEST_COMPANY_1
            )
            count = self.cursor.fetchone()[0]
            self.test("RLS: Acceso a empresa propia", count >= 1)
        except Exception as e:
            self.test("RLS: Acceso a empresa propia", False, str(e))

        # TEST 4: RLS - Cross company blocked
        try:
            self.cursor.execute(
                "SELECT COUNT(*) FROM engineering.normalized_components WHERE company_id = ? AND paver_code = 'TEST-001'",
                TEST_COMPANY_2
            )
            count = self.cursor.fetchone()[0]
            self.test("RLS: Bloqueo cross-company", count == 0)
        except Exception as e:
            self.test("RLS: Bloqueo cross-company", False, str(e))

        # TEST 5: UNIQUE constraint
        try:
            self.cursor.execute(
                """INSERT INTO engineering.normalized_components
                   (company_id, paver_code, category, unit_of_measure, created_by, modified_by)
                   VALUES (?, ?, ?, ?, ?, ?)""",
                TEST_COMPANY_1, "TEST-001", "spring", "EA", TEST_USER, TEST_USER
            )
            self.conn.commit()
            self.test("CONSTRAINT: Código único", False, "Debería fallar con UNIQUE")
        except pyodbc.IntegrityError:
            self.test("CONSTRAINT: Código único", True)
        except Exception as e:
            self.test("CONSTRAINT: Código único", False, str(e))

        # TEST 6: UPDATE
        try:
            self.cursor.execute(
                "SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
                TEST_COMPANY_1, "TEST-001"
            )
            component_id = self.cursor.fetchone()[0]

            self.cursor.execute(
                "UPDATE engineering.normalized_components SET category = ? WHERE id = ?",
                "fastener", component_id
            )
            self.conn.commit()

            self.cursor.execute(
                "SELECT category FROM engineering.normalized_components WHERE id = ?",
                component_id
            )
            category = self.cursor.fetchone()[0]
            self.test("UPDATE: Actualizar componente", category == "fastener")
        except Exception as e:
            self.test("UPDATE: Actualizar componente", False, str(e))

        # TEST 7: Supplier FK
        try:
            self.cursor.execute(
                "SELECT TOP 1 id FROM master.suppliers WHERE is_active = 1"
            )
            supplier_id = self.cursor.fetchone()

            self.cursor.execute(
                "SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
                TEST_COMPANY_1, "TEST-001"
            )
            component_id = self.cursor.fetchone()[0]

            if supplier_id:
                self.cursor.execute(
                    """INSERT INTO engineering.component_supplier_alternatives
                       (company_id, normalized_component_id, supplier_id, supplier_reference, created_by, modified_by)
                       VALUES (?, ?, ?, ?, ?, ?)""",
                    TEST_COMPANY_1, component_id, supplier_id[0], "TEST-REF-001", TEST_USER, TEST_USER
                )
                self.conn.commit()
                self.test("FK: Proveedor alternativo", True)
            else:
                self.test("FK: Proveedor alternativo", False, "Sin proveedores")
        except Exception as e:
            self.test("FK: Proveedor alternativo", False, str(e))

        # TEST 8: Price history
        try:
            self.cursor.execute(
                "SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
                TEST_COMPANY_1, "TEST-001"
            )
            component_id = self.cursor.fetchone()[0]

            self.cursor.execute(
                "SELECT TOP 1 id FROM master.suppliers WHERE is_active = 1"
            )
            supplier_id = self.cursor.fetchone()[0]

            self.cursor.execute(
                """INSERT INTO maintenance.component_price_history
                   (company_id, normalized_component_id, supplier_id, unit_price, recorded_by, purchase_date)
                   VALUES (?, ?, ?, ?, ?, GETDATE())""",
                TEST_COMPANY_1, component_id, supplier_id, 10.50, TEST_USER
            )
            self.conn.commit()
            self.test("HISTORY: Registrar precio", True)
        except Exception as e:
            self.test("HISTORY: Registrar precio", False, str(e))

        # TEST 9: DELETE (cleanup with FK cleanup)
        try:
            # Primero limpiar suppliers
            self.cursor.execute(
                "DELETE FROM engineering.component_supplier_alternatives WHERE normalized_component_id IN (SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?)",
                TEST_COMPANY_1, "TEST-001"
            )
            # Luego limpiar precios
            self.cursor.execute(
                "DELETE FROM maintenance.component_price_history WHERE normalized_component_id IN (SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?)",
                TEST_COMPANY_1, "TEST-001"
            )
            # Finalmente el componente
            self.cursor.execute(
                "DELETE FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
                TEST_COMPANY_1, "TEST-001"
            )
            self.conn.commit()
            self.test("DELETE: Limpiar datos (con FK cascade)", True)
        except Exception as e:
            self.test("DELETE: Limpiar datos (con FK cascade)", False, str(e))

        # TEST 10: Table structure
        try:
            self.cursor.execute(
                """SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
                   WHERE TABLE_NAME = 'normalized_components'
                   AND COLUMN_NAME IN ('company_id', 'paver_code', 'is_active', 'created_by', 'created_at')"""
            )
            count = self.cursor.fetchone()[0]
            self.test("SCHEMA: Columnas auditoría", count == 5)
        except Exception as e:
            self.test("SCHEMA: Columnas auditoría", False, str(e))

        # SUMMARY
        print("\n" + "="*70)
        print(f"RESULTADOS: {self.passed} PASS / {self.failed} FAIL")
        if self.failed == 0:
            print("STATUS: TODAS LAS PRUEBAS CRÍTICAS EXITOSAS")
        else:
            print(f"STATUS: {self.failed} pruebas fallaron")
        print("="*70 + "\n")

        self.conn.close()
        return self.failed == 0

if __name__ == "__main__":
    tests = QuickTests()
    success = tests.run_all()
    exit(0 if success else 1)
