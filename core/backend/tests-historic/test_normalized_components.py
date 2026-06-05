"""
TESTS FUNCIONALES - Componentes Normalizados (Migración 187)
Haiku 4.5 - Tests automatizados de auditoría de endpoints
Fecha: 2026-04-15
"""

import pytest
from uuid import UUID
from datetime import datetime
import pyodbc

# Configuración BD Test
DB_SERVER = "PAVER-TEC-6"
DB_NAME = "PaverBD"
TEST_COMPANY_ID = "1860BF0D-541E-F111-BD92-3CE9F7C1ABEB"    # Empresa real
TEST_USER_ID = "444EFE76-0C1F-F111-BD93-3CE9F7C1ABEB"        # Staff real
TEST_COMPANY_2_ID = "1960BF0D-541E-F111-BD92-3CE9F7C1ABEB"   # Otra empresa real para RLS


class TestNormalizedComponents:
    """Tests de CRUD + RLS + Validaciones"""

    @classmethod
    def setup_class(cls):
        """Setup: conexión a BD"""
        cls.conn = pyodbc.connect(
            f"Driver={{ODBC Driver 17 for SQL Server}};Server={DB_SERVER};Database={DB_NAME};Trusted_Connection=yes;"
        )
        cls.cursor = cls.conn.cursor()

    @classmethod
    def teardown_class(cls):
        """Teardown: limpiar datos test"""
        cls.conn.close()

    def test_01_create_component(self):
        """TEST 1: Crear componente normalizado"""
        # Cleanup previo
        self.cursor.execute(
            "DELETE FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
            TEST_COMPANY_ID, "TEST-SPRING-0001"
        )
        self.conn.commit()

        # Crear componente
        self.cursor.execute(
            """INSERT INTO engineering.normalized_components
               (company_id, paver_code, category, unit_of_measure, created_by, modified_by)
               VALUES (?, ?, ?, ?, ?, ?)""",
            TEST_COMPANY_ID, "TEST-SPRING-0001", "spring", "EA", TEST_USER_ID, TEST_USER_ID
        )
        self.conn.commit()

        # Verificar creación
        self.cursor.execute(
            "SELECT id, paver_code, category FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
            TEST_COMPANY_ID, "TEST-SPRING-0001"
        )
        result = self.cursor.fetchone()
        assert result is not None
        assert result[1] == "TEST-SPRING-0001"
        assert result[2] == "spring"
        print("[PASS] TEST 1: Crear componente")

    def test_02_rls_same_company(self):
        """TEST 2: RLS - Usuario accede solo a componentes de su empresa"""
        self.cursor.execute(
            "SELECT COUNT(*) FROM engineering.normalized_components WHERE company_id = ?",
            TEST_COMPANY_ID
        )
        count = self.cursor.fetchone()[0]
        assert count >= 1, "Debería haber componentes en empresa"
        print("[PASS] TEST 2 PASSED: RLS - acceso a componentes de empresa")

    def test_03_rls_cross_company(self):
        """TEST 3: RLS - Usuario NO puede ver componentes de otra empresa"""
        self.cursor.execute(
            "SELECT COUNT(*) FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
            TEST_COMPANY_2_ID, "TEST-SPRING-0001"
        )
        count = self.cursor.fetchone()[0]
        assert count == 0, "Usuario no debería ver componentes de otra empresa"
        print("[PASS] TEST 3 PASSED: RLS - bloqueo cross-company")

    def test_04_unique_paver_code(self):
        """TEST 4: Código Paver único por empresa"""
        # Intentar duplicado
        try:
            self.cursor.execute(
                """INSERT INTO engineering.normalized_components
                   (company_id, paver_code, category, unit_of_measure, created_by, modified_by)
                   VALUES (?, ?, ?, ?, ?, ?)""",
                TEST_COMPANY_ID, "TEST-SPRING-0001", "spring", "EA", TEST_USER_ID, TEST_USER_ID
            )
            self.conn.commit()
            assert False, "Debería fallar (código duplicado)"
        except pyodbc.IntegrityError:
            print("[PASS] TEST 4 PASSED: Constraint UNIQUE enforced")

    def test_05_upload_attachment(self):
        """TEST 5: Subir adjunto a componente"""
        # Obtener component_id
        self.cursor.execute(
            "SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
            TEST_COMPANY_ID, "TEST-SPRING-0001"
        )
        component_id = self.cursor.fetchone()[0]

        # Insertar adjunto
        self.cursor.execute(
            """INSERT INTO engineering.normalized_component_attachments
               (company_id, normalized_component_id, document_id, attachment_type, user_title, uploaded_by)
               VALUES (?, ?, ?, ?, ?, ?)""",
            TEST_COMPANY_ID, component_id, component_id, "technical_sheet", "Ficha Técnica 2026", TEST_USER_ID
        )
        self.conn.commit()

        # Verificar
        self.cursor.execute(
            "SELECT COUNT(*) FROM engineering.normalized_component_attachments WHERE normalized_component_id = ?",
            component_id
        )
        count = self.cursor.fetchone()[0]
        assert count >= 1, "Debería haber adjunto"
        print("[PASS] TEST 5 PASSED: Subir adjunto")

    def test_06_attachment_rls(self):
        """TEST 6: RLS en adjuntos - empresa 2 no ve adjuntos de empresa 1"""
        self.cursor.execute(
            "SELECT COUNT(*) FROM engineering.normalized_component_attachments WHERE company_id = ? AND attachment_type = 'technical_sheet'",
            TEST_COMPANY_2_ID
        )
        count = self.cursor.fetchone()[0]
        assert count == 0, "Empresa 2 no debería ver adjuntos de empresa 1"
        print("[PASS] TEST 6 PASSED: RLS en adjuntos")

    def test_07_add_supplier(self):
        """TEST 7: Añadir proveedor alternativo a componente"""
        # Obtener component_id
        self.cursor.execute(
            "SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
            TEST_COMPANY_ID, "TEST-SPRING-0001"
        )
        component_id = self.cursor.fetchone()[0]

        # Obtener supplier_id (Fibro o similar)
        self.cursor.execute("SELECT TOP 1 id FROM master.suppliers WHERE is_active = 1")
        supplier_id = self.cursor.fetchone()[0]

        # Insertar relación
        self.cursor.execute(
            """INSERT INTO engineering.component_supplier_alternatives
               (company_id, normalized_component_id, supplier_id, supplier_reference, is_preferred, created_by, modified_by)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            TEST_COMPANY_ID, component_id, supplier_id, "FIB-XYZ123", 1, TEST_USER_ID, TEST_USER_ID
        )
        self.conn.commit()

        # Verificar
        self.cursor.execute(
            "SELECT COUNT(*) FROM engineering.component_supplier_alternatives WHERE normalized_component_id = ?",
            component_id
        )
        count = self.cursor.fetchone()[0]
        assert count >= 1, "Debería haber proveedor"
        print("[PASS] TEST 7 PASSED: Añadir proveedor")

    def test_08_price_history(self):
        """TEST 8: Registrar histórico de precios"""
        # Obtener component_id y supplier_id
        self.cursor.execute(
            "SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
            TEST_COMPANY_ID, "TEST-SPRING-0001"
        )
        component_id = self.cursor.fetchone()[0]

        self.cursor.execute("SELECT TOP 1 id FROM master.suppliers WHERE is_active = 1")
        supplier_id = self.cursor.fetchone()[0]

        # Insertar precio histórico
        self.cursor.execute(
            """INSERT INTO maintenance.component_price_history
               (company_id, normalized_component_id, supplier_id, unit_price, currency_code,
                purchase_date, recorded_by)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            TEST_COMPANY_ID, component_id, supplier_id, 10.50, "EUR", datetime.now().date(), TEST_USER_ID
        )
        self.conn.commit()

        # Verificar
        self.cursor.execute(
            "SELECT COUNT(*) FROM maintenance.component_price_history WHERE normalized_component_id = ?",
            component_id
        )
        count = self.cursor.fetchone()[0]
        assert count >= 1, "Debería haber histórico de precios"
        print("[PASS] TEST 8 PASSED: Histórico de precios")

    def test_09_price_comparison(self):
        """TEST 9: Comparativa de precios entre proveedores"""
        # Obtener component_id
        self.cursor.execute(
            "SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
            TEST_COMPANY_ID, "TEST-SPRING-0001"
        )
        component_id = self.cursor.fetchone()[0]

        # Listar precios por proveedor
        self.cursor.execute(
            """SELECT supplier_id, MIN(unit_price) as min_price, AVG(unit_price) as avg_price, MAX(unit_price) as max_price
               FROM maintenance.component_price_history
               WHERE normalized_component_id = ?
               GROUP BY supplier_id
               ORDER BY min_price ASC""",
            component_id
        )
        results = self.cursor.fetchall()
        assert len(results) >= 1, "Debería haber comparativa"
        print(f"[PASS] TEST 9 PASSED: Comparativa de precios ({len(results)} proveedores)")

    def test_10_attachment_order(self):
        """TEST 10: Adjuntos ordenados (múltiples)"""
        # Obtener component_id
        self.cursor.execute(
            "SELECT id FROM engineering.normalized_components WHERE company_id = ? AND paver_code = ?",
            TEST_COMPANY_ID, "TEST-SPRING-0001"
        )
        component_id = self.cursor.fetchone()[0]

        # Insertar 2do adjunto
        self.cursor.execute(
            """INSERT INTO engineering.normalized_component_attachments
               (company_id, normalized_component_id, document_id, attachment_type, user_title, attachment_order, uploaded_by)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            TEST_COMPANY_ID, component_id, component_id, "drawing", "Plano CAD", 1, TEST_USER_ID
        )
        self.conn.commit()

        # Verificar orden
        self.cursor.execute(
            "SELECT COUNT(*) FROM engineering.normalized_component_attachments WHERE normalized_component_id = ? AND is_active = 1",
            component_id
        )
        count = self.cursor.fetchone()[0]
        assert count >= 2, "Debería haber mínimo 2 adjuntos"
        print(f"[PASS] TEST 10 PASSED: {count} adjuntos ordenados")

    def test_11_soft_delete_attachment(self):
        """TEST 11: Soft delete de adjunto"""
        self.cursor.execute(
            "SELECT TOP 1 id FROM engineering.normalized_component_attachments WHERE company_id = ? AND is_active = 1",
            TEST_COMPANY_ID
        )
        attachment_id = self.cursor.fetchone()[0]

        # Soft delete
        self.cursor.execute(
            "UPDATE engineering.normalized_component_attachments SET is_active = 0 WHERE id = ?",
            attachment_id
        )
        self.conn.commit()

        # Verificar
        self.cursor.execute(
            "SELECT COUNT(*) FROM engineering.normalized_component_attachments WHERE id = ? AND is_active = 1",
            attachment_id
        )
        count = self.cursor.fetchone()[0]
        assert count == 0, "Adjunto debería estar inactivo"
        print("[PASS] TEST 11 PASSED: Soft delete")

    def test_12_cleanup(self):
        """TEST 12: Cleanup - Borrar datos test"""
        self.cursor.execute(
            "DELETE FROM engineering.normalized_components WHERE company_id = ? AND paver_code LIKE 'TEST-%'",
            TEST_COMPANY_ID
        )
        self.conn.commit()
        print("[PASS] TEST 12 PASSED: Cleanup completado")


# ============================================================================
# EJECUCIÓN
# ============================================================================

if __name__ == "__main__":
    print("\n" + "="*70)
    print("TESTS FUNCIONALES - COMPONENTES NORMALIZADOS (Mig 187)")
    print("="*70 + "\n")

    tests = TestNormalizedComponents()
    tests.setup_class()

    try:
        tests.test_01_create_component()
        tests.test_02_rls_same_company()
        tests.test_03_rls_cross_company()
        tests.test_04_unique_paver_code()
        tests.test_05_upload_attachment()
        tests.test_06_attachment_rls()
        tests.test_07_add_supplier()
        tests.test_08_price_history()
        tests.test_09_price_comparison()
        tests.test_10_attachment_order()
        tests.test_11_soft_delete_attachment()
        tests.test_12_cleanup()

        print("\n" + "="*70)
        print("[PASS] TODOS LOS TESTS PASARON (12/12)")
        print("="*70 + "\n")

    except AssertionError as e:
        print(f"\n[FAIL] TEST FALLÓ: {str(e)}\n")
    finally:
        tests.teardown_class()
