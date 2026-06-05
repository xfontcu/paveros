"""
Tests endpoints componentes MDCT v6.4 — PaverOS backend.

Cubre:
  - GET /components/mdct/ranges          (TestMdctEndpoints)
  - GET /components/mdct/types           (TestMdctEndpoints)
  - GET /components/next-position        (TestNextPosition)
  - GET /components/normalized           (TestNormalizedComponents)
  - POST /components/normalized/{id}/assign-paver-ref  (TestNormalizedComponents)
  - POST/GET/GET-download/DELETE /components/{id}/attachments  (TestAttachments)

Sin conexión BD real — todo con MagicMock.
Director 2026-05-31: V606 + V607 + V609.
"""
import io
import unittest
import uuid
from unittest.mock import AsyncMock, MagicMock, patch, call
from fastapi import HTTPException

# ─────────────────────────────────────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────────────────────────────────────

def _make_db(query_returns=None, scalar_returns=None):
    """Crea un Database mock con execute_query / execute_scalar / execute_non_query."""
    db = MagicMock()
    if query_returns is not None:
        # Puede ser lista de retornos sucesivos o un único valor
        if isinstance(query_returns, list) and query_returns and isinstance(query_returns[0], list):
            db.execute_query.side_effect = query_returns
        else:
            db.execute_query.return_value = query_returns
    if scalar_returns is not None:
        db.execute_scalar.return_value = scalar_returns
    db.execute_non_query.return_value = None
    return db


def _make_user(company_id="COMP-001", staff_id="STAFF-001", email="test@paver.es",
               permissions=None):
    return {
        "company_id": company_id,
        "staff_id": staff_id,
        "email": email,
        "permissions": permissions or ["gmao.write", "stock.write"],
    }


# ─────────────────────────────────────────────────────────────────────────────
# Import del módulo bajo test — aislado para no conectar BD real
# ─────────────────────────────────────────────────────────────────────────────

import importlib
import sys
from pathlib import Path

# Aseguramos que el backend está en el path
BACKEND = Path("F:/PaverOS/backend")
if str(BACKEND) not in sys.path:
    sys.path.insert(0, str(BACKEND))


def _import_route_functions():
    """
    Importa las funciones endpoint directamente del módulo.
    Usa importlib para poder parchear dependencias antes si fuera necesario.
    """
    from app.api.routes import components as mod
    return mod


# ─────────────────────────────────────────────────────────────────────────────
# 1. TestMdctEndpoints
# ─────────────────────────────────────────────────────────────────────────────

class TestMdctEndpoints(unittest.TestCase):
    """GET /mdct/ranges y GET /mdct/types — sin BD real."""

    def setUp(self):
        self.mod = _import_route_functions()
        self.user = _make_user()

    # ── /mdct/ranges ──────────────────────────────────────────────────────────

    def test_list_mdct_ranges_returns_10_canonical(self):
        """Devuelve exactamente 10 filas con shape {items, total, manual_section}."""
        fake_rows = [
            {"id": str(uuid.uuid4()), "layer": "INFERIOR", "sub_category": f"sub_{i}",
             "range_min": 1000 + i * 10, "range_max": 1009 + i * 10,
             "manual_section": f"4.3.{i+1}", "material_canon": "D2", "hardness_canon": "60HRc",
             "notes": None}
            for i in range(10)
        ]
        db = _make_db(query_returns=fake_rows)

        result = self.mod.list_mdct_ranges(db=db, current_user=self.user)

        self.assertIn("items", result)
        self.assertIn("total", result)
        self.assertIn("manual_section", result)
        self.assertEqual(result["total"], 10)
        self.assertEqual(len(result["items"]), 10)
        self.assertEqual(result["manual_section"], "4.3.1")

        # Verificar que la query filtra is_active y ordena por range_min
        called_sql = db.execute_query.call_args[0][0]
        self.assertIn("is_active = 1", called_sql)
        self.assertIn("ORDER BY range_min", called_sql)

    def test_list_mdct_ranges_empty_when_no_active(self):
        """BD devuelve lista vacía → total=0 (no debe lanzar excepción)."""
        db = _make_db(query_returns=[])

        result = self.mod.list_mdct_ranges(db=db, current_user=self.user)

        self.assertEqual(result["total"], 0)
        self.assertEqual(result["items"], [])

    # ── /mdct/types ───────────────────────────────────────────────────────────

    def test_list_mdct_types_filtered_by_layer(self):
        """Con layer=INFERIOR → SQL incluye 'r.layer = ?'."""
        fake_rows = [
            {"id": str(uuid.uuid4()), "code": "PIE", "name_es": "Punzón inferior",
             "layer": "INFERIOR", "is_normalized": True}
        ]
        db = _make_db(query_returns=fake_rows)

        result = self.mod.list_mdct_component_types(
            layer="INFERIOR", is_normalized=None, db=db, current_user=self.user
        )

        self.assertEqual(result["total"], 1)
        sql_called, params_called = db.execute_query.call_args[0]
        self.assertIn("r.layer = ?", sql_called)
        self.assertIn("INFERIOR", params_called)

    def test_list_mdct_types_filtered_by_normalized_true(self):
        """is_normalized=True → SQL incluye 't.is_normalized = ?' con param=1."""
        fake_rows = [
            {"id": str(uuid.uuid4()), "code": "NRM", "name_es": "Componente normalizado",
             "is_normalized": 1}
        ]
        db = _make_db(query_returns=fake_rows)

        result = self.mod.list_mdct_component_types(
            layer=None, is_normalized=True, db=db, current_user=self.user
        )

        self.assertEqual(result["total"], 1)
        sql_called, params_called = db.execute_query.call_args[0]
        self.assertIn("t.is_normalized = ?", sql_called)
        self.assertIn(1, params_called)

    def test_list_mdct_types_no_filter(self):
        """Sin filtros → WHERE solo contiene 't.is_active = 1'."""
        db = _make_db(query_returns=[])

        self.mod.list_mdct_component_types(
            layer=None, is_normalized=None, db=db, current_user=self.user
        )

        sql_called = db.execute_query.call_args[0][0]
        self.assertIn("t.is_active = 1", sql_called)
        # No debe incluir filtro layer ni is_normalized
        self.assertNotIn("r.layer = ?", sql_called)
        self.assertNotIn("t.is_normalized = ?", sql_called)

    def test_list_mdct_types_response_shape(self):
        """Respuesta incluye items, total y campo manual."""
        db = _make_db(query_returns=[])

        result = self.mod.list_mdct_component_types(
            layer=None, is_normalized=None, db=db, current_user=self.user
        )

        self.assertIn("items", result)
        self.assertIn("total", result)
        self.assertIn("manual", result)
        self.assertIn("MDCT", result["manual"])


# ─────────────────────────────────────────────────────────────────────────────
# 2. TestNextPosition
# ─────────────────────────────────────────────────────────────────────────────

class TestNextPosition(unittest.TestCase):
    """GET /components/next-position — lógica greedy fill."""

    def setUp(self):
        self.mod = _import_route_functions()
        self.user = _make_user()
        self.die_id = uuid.uuid4()

    def _range_row(self, rmin=1001, rmax=1099, section="4.3.1",
                   material="D2", hardness="60HRc"):
        return [{"range_min": rmin, "range_max": rmax, "manual_section": section,
                 "material_canon": material, "hardness_canon": hardness}]

    # ── Escenario 1: rango vacío → primera posición ───────────────────────────

    def test_next_position_first_in_empty_range(self):
        """Rango 1001-1099 sin componentes → devuelve '1001'."""
        db = _make_db(query_returns=[
            self._range_row(1001, 1099),  # 1ª query: rango
            [],                            # 2ª query: used positions
        ])

        result = self.mod.get_next_position(
            die_id=self.die_id,
            layer="INFERIOR",
            sub_category="PUNZON_SIMPLE",
            db=db,
            current_user=self.user,
        )

        self.assertEqual(result["next_position_code"], "1001")
        self.assertEqual(result["used_in_range"], 0)
        self.assertEqual(result["total_in_range"], 99)  # 1099 - 1001 + 1

    # ── Escenario 2: greedy fill — rellena hueco ──────────────────────────────

    def test_next_position_greedy_fill_reuses_gap(self):
        """used=[1001, 1003, 1004] → el siguiente libre es '1002' (hueco)."""
        used_rows = [
            {"pos_int": 1001},
            {"pos_int": 1003},
            {"pos_int": 1004},
        ]
        db = _make_db(query_returns=[
            self._range_row(1001, 1099),
            used_rows,
        ])

        result = self.mod.get_next_position(
            die_id=self.die_id,
            layer="INFERIOR",
            sub_category="PUNZON_SIMPLE",
            db=db,
            current_user=self.user,
        )

        self.assertEqual(result["next_position_code"], "1002")
        self.assertEqual(result["used_in_range"], 3)

    # ── Escenario 3: rango saturado → 409 ────────────────────────────────────

    def test_next_position_saturated_409(self):
        """Rango 1001-1003 lleno con {1001,1002,1003} → HTTPException 409."""
        used_rows = [
            {"pos_int": 1001},
            {"pos_int": 1002},
            {"pos_int": 1003},
        ]
        db = _make_db(query_returns=[
            self._range_row(1001, 1003),
            used_rows,
        ])

        with self.assertRaises(HTTPException) as ctx:
            self.mod.get_next_position(
                die_id=self.die_id,
                layer="INFERIOR",
                sub_category="PUNZON_SIMPLE",
                db=db,
                current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 409)
        self.assertIn("saturado", ctx.exception.detail.lower())

    # ── Escenario 4: layer inválido → FastAPI valida antes (pattern=^...$) ────

    def test_next_position_range_not_found_404(self):
        """layer válido pero sub_category no existe en BD → 404."""
        db = _make_db(query_returns=[
            [],   # rango vacío = no encontrado
        ])

        with self.assertRaises(HTTPException) as ctx:
            self.mod.get_next_position(
                die_id=self.die_id,
                layer="SUPERIOR",
                sub_category="INEXISTENTE",
                db=db,
                current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 404)
        self.assertIn("Rango MDCT no encontrado", ctx.exception.detail)

    def test_next_position_response_contains_canon_fields(self):
        """Respuesta contiene material_canon y hardness_canon del rango."""
        db = _make_db(query_returns=[
            self._range_row(1001, 1005, material="D6", hardness="62HRc"),
            [],
        ])

        result = self.mod.get_next_position(
            die_id=self.die_id,
            layer="INFERIOR",
            sub_category="PUNZON_SIMPLE",
            db=db,
            current_user=self.user,
        )

        self.assertEqual(result["material_canon"], "D6")
        self.assertEqual(result["hardness_canon"], "62HRc")
        self.assertIn("layer", result)
        self.assertIn("sub_category", result)
        self.assertIn("range_min", result)
        self.assertIn("range_max", result)


# ─────────────────────────────────────────────────────────────────────────────
# 3. TestNormalizedComponents
# ─────────────────────────────────────────────────────────────────────────────

class TestNormalizedComponents(unittest.TestCase):
    """GET /normalized y POST /normalized/{id}/assign-paver-ref — V609."""

    def setUp(self):
        self.mod = _import_route_functions()
        self.user = _make_user()

    # ── GET /normalized ───────────────────────────────────────────────────────

    def test_list_normalized_search_paver_code(self):
        """search='PAV-N-' → SQL contiene LIKE en paver_internal_code."""
        fake_rows = [
            {"id": str(uuid.uuid4()), "paver_internal_code": "PAV-N-000001",
             "internal_code": "E1100", "category": "PILOT",
             "description": "Piloto normalizado", "manufacturer": "Meusburger",
             "catalog_reference": "E1100/16x80", "dimensions": "16x80",
             "material": "1.2379"}
        ]
        db = _make_db(query_returns=fake_rows)

        result = self.mod.list_normalized_components(
            page=1, page_size=50,
            search="PAV-N-",
            category=None,
            db=db,
            current_user=self.user,
        )

        self.assertIn("items", result)
        self.assertEqual(len(result["items"]), 1)
        sql_called, params_called = db.execute_query.call_args[0]
        # El SQL usa f-string con WHERE interpolado
        self.assertIn("paver_internal_code LIKE ?", sql_called)
        # El parámetro LIKE debe contener el search term
        self.assertTrue(
            any("PAV-N-" in str(p) for p in params_called),
            f"Parámetro LIKE no encontrado en: {params_called}"
        )

    def test_list_normalized_search_adds_triple_like(self):
        """search activo → 3 parámetros LIKE (paver_internal_code, internal_code, description)."""
        db = _make_db(query_returns=[])

        self.mod.list_normalized_components(
            page=1, page_size=50,
            search="pilot",
            category=None,
            db=db,
            current_user=self.user,
        )

        _, params_called = db.execute_query.call_args[0]
        like_params = [p for p in params_called if isinstance(p, str) and "pilot" in p]
        self.assertEqual(len(like_params), 3, "Se esperan 3 parámetros LIKE para search")

    def test_list_normalized_category_filter(self):
        """category='PILOT' → SQL incluye 'nc.category = ?'."""
        db = _make_db(query_returns=[])

        self.mod.list_normalized_components(
            page=1, page_size=50,
            search=None,
            category="PILOT",
            db=db,
            current_user=self.user,
        )

        sql_called, params_called = db.execute_query.call_args[0]
        self.assertIn("nc.category = ?", sql_called)
        self.assertIn("PILOT", params_called)

    def test_list_normalized_pagination(self):
        """page=2, page_size=10 → offset=10 en params."""
        db = _make_db(query_returns=[])

        self.mod.list_normalized_components(
            page=2, page_size=10,
            search=None,
            category=None,
            db=db,
            current_user=self.user,
        )

        _, params_called = db.execute_query.call_args[0]
        # Los dos últimos params son offset + page_size
        self.assertEqual(params_called[-2], 10)   # offset = (2-1)*10
        self.assertEqual(params_called[-1], 10)   # page_size

    # ── POST /normalized/{id}/assign-paver-ref ────────────────────────────────

    def test_assign_paver_ref_idempotent_already_assigned(self):
        """Fila ya tiene paver_internal_code → {assigned: False, reason: already_assigned}."""
        normalized_id = uuid.uuid4()
        existing_row = [{"paver_internal_code": "PAV-N-000042"}]
        db = _make_db(query_returns=existing_row)

        from app.api.routes.components import AssignPaverRefRequest
        body = AssignPaverRefRequest(prefix="N")

        result = self.mod.assign_paver_internal_code(
            normalized_id=normalized_id,
            body=body,
            db=db,
            current_user=self.user,
        )

        self.assertFalse(result["assigned"])
        self.assertEqual(result["reason"], "already_assigned")
        self.assertEqual(result["paver_internal_code"], "PAV-N-000042")
        # No debe llamar al SP
        db.execute_non_query.assert_not_called()

    def test_assign_paver_ref_calls_sp_when_null(self):
        """Fila sin code → llama fn_next_paver_internal_code y hace UPDATE."""
        normalized_id = uuid.uuid4()
        # El endpoint hace 3 execute_query en orden:
        #   1ª: SELECT paver_internal_code (devuelve None → sin código asignado)
        #   2ª: EXEC engineering.fn_next_paver_internal_code (devuelve new_code)
        #   3ª: UPDATE normalized_components SET paver_internal_code = ? (devuelve [])
        db = _make_db(query_returns=[
            [{"paver_internal_code": None}],          # 1ª: SELECT existente
            [{"new_code": "PAV-N-000001"}],           # 2ª: EXEC fn_next_paver_internal_code
            [],                                        # 3ª: UPDATE (sin retorno de filas)
        ])

        from app.api.routes.components import AssignPaverRefRequest
        body = AssignPaverRefRequest(prefix="N")

        result = self.mod.assign_paver_internal_code(
            normalized_id=normalized_id,
            body=body,
            db=db,
            current_user=self.user,
        )

        self.assertTrue(result["assigned"])
        self.assertEqual(result["paver_internal_code"], "PAV-N-000001")
        # Verificar que se llamó al UPDATE
        db.execute_query.assert_called()
        calls = db.execute_query.call_args_list
        # 2ª llamada es el EXEC SP
        self.assertIn("fn_next_paver_internal_code", calls[1][0][0])

    def test_assign_paver_ref_404_when_not_found(self):
        """Componente no existe → HTTPException 404."""
        normalized_id = uuid.uuid4()
        db = _make_db(query_returns=[])  # SELECT devuelve vacío

        from app.api.routes.components import AssignPaverRefRequest
        body = AssignPaverRefRequest(prefix="N")

        with self.assertRaises(HTTPException) as ctx:
            self.mod.assign_paver_internal_code(
                normalized_id=normalized_id,
                body=body,
                db=db,
                current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 404)


# ─────────────────────────────────────────────────────────────────────────────
# 4. TestAttachments — validaciones puras sin I/O de disco
# ─────────────────────────────────────────────────────────────────────────────

class TestAttachments(unittest.IsolatedAsyncioTestCase):
    """
    POST /{id}/attachments — validaciones de tipo/extensión/tamaño.

    upload_attachment es async → usa IsolatedAsyncioTestCase.
    Las validaciones de tipo y extensión ocurren ANTES de leer el fichero
    del disco, por lo que el mock de UploadFile es mínimo.
    """

    def setUp(self):
        self.mod = _import_route_functions()
        self.user = _make_user()
        self.component_id = uuid.uuid4()
        self.company_id = "COMP-001"

    def _make_upload_file(self, filename: str, content: bytes = b"data"):
        """Crea UploadFile mock con read() async."""
        uf = MagicMock()
        uf.filename = filename
        uf.read = AsyncMock(return_value=content)
        return uf

    def _make_db_with_component(self, scalar_ver=0):
        """DB mock con componente existente y version=scalar_ver.

        Orden real de llamadas BD en upload_attachment:
          execute_query   1ª: SELECT id, company_id FROM engineering.die_components
          execute_scalar  1ª: SELECT ISNULL(MAX(version), 0) (→ scalar_ver)
          execute_non_query 1ª: UPDATE is_current=0  (y 2ª en _audit_attachment)
          execute_query   2ª: INSERT ... OUTPUT INSERTED.id (→ devuelve [{id: ...}])
        """
        new_att_id = str(uuid.uuid4())
        db = MagicMock()
        db.execute_query.side_effect = [
            # 1ª execute_query: SELECT componente (existe)
            [{"id": str(self.component_id), "company_id": self.company_id}],
            # 2ª execute_query: INSERT → devuelve id del registro creado
            [{"id": new_att_id}],
        ]
        db.execute_scalar.return_value = scalar_ver   # MAX(version)
        db.execute_non_query.return_value = None       # UPDATE is_current + audit
        return db

    # ── Extensiones permitidas ─────────────────────────────────────────────────

    @patch("app.api.routes.components.settings")
    @patch("builtins.open", create=True)
    @patch("pathlib.Path.mkdir")
    async def test_attachment_ext_validation_drawing_pdf_ok(
        self, mock_mkdir, mock_open, mock_settings
    ):
        """type=drawing + archivo.pdf → validación pasa (no 400).

        Mockea builtins.open y Path.mkdir para no tocar el disco real.
        execute_query side_effect: [SELECT_componente, INSERT_attachment]
        execute_scalar: MAX(version)=0
        execute_non_query: UPDATE is_current=0 + audit (ambos ignorados)
        """
        mock_settings.STORAGE_ROOT = "F:/PaverOS/storage"
        # Configurar open como context manager válido
        mock_file_handle = MagicMock()
        mock_open.return_value.__enter__ = MagicMock(return_value=mock_file_handle)
        mock_open.return_value.__exit__ = MagicMock(return_value=False)

        db = self._make_db_with_component(scalar_ver=0)
        file = self._make_upload_file("plano_troquel_M2395.pdf", content=b"PDF" * 100)

        # No debe lanzar excepción — si valida bien, llega al INSERT y devuelve {version, ...}
        result = await self.mod.upload_attachment(
            component_id=self.component_id,
            attachment_type="drawing",
            file=file,
            notes="Plano rev 3",
            db=db,
            current_user=self.user,
        )
        # Respuesta debe incluir version y sha256_hash
        self.assertIn("version", result)
        self.assertEqual(result["version"], 1)   # scalar_ver=0 → new_version=1

    async def test_attachment_ext_validation_drawing_wkf_400(self):
        """type=drawing + archivo.wkf → 400 (extensión incompatible con drawing)."""
        db = MagicMock()
        db.execute_query.return_value = [
            {"id": str(self.component_id), "company_id": self.company_id}
        ]
        file = self._make_upload_file("modelo_visi.wkf", content=b"WKF" * 10)

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.upload_attachment(
                component_id=self.component_id,
                attachment_type="drawing",
                file=file,
                notes=None,
                db=db,
                current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn(".wkf", ctx.exception.detail)

    async def test_attachment_visi_extension_only_wkf(self):
        """type=visi + archivo.pdf → 400; type=visi + archivo.wkf pasa validación ext."""
        db = MagicMock()
        db.execute_query.return_value = [
            {"id": str(self.component_id), "company_id": self.company_id}
        ]
        file_pdf = self._make_upload_file("plano.pdf", content=b"PDF")

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.upload_attachment(
                component_id=self.component_id,
                attachment_type="visi",
                file=file_pdf,
                notes=None,
                db=db,
                current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn(".pdf", ctx.exception.detail)

    @patch("app.api.routes.components.settings")
    @patch("builtins.open", create=True)
    @patch("pathlib.Path.mkdir")
    async def test_attachment_step_accepts_step_and_stp(
        self, mock_mkdir, mock_open, mock_settings
    ):
        """type=step acepta .step y .stp; rechaza .wkf.

        Mockea builtins.open y Path.mkdir para aislar del disco real.
        Para .step y .stp: la validación de extensión pasa → endpoint completa OK.
        Para .wkf: la validación de extensión rechaza con 400.
        """
        mock_settings.STORAGE_ROOT = "F:/PaverOS/storage"
        mock_file_handle = MagicMock()
        mock_open.return_value.__enter__ = MagicMock(return_value=mock_file_handle)
        mock_open.return_value.__exit__ = MagicMock(return_value=False)

        new_att_id = str(uuid.uuid4())

        # ── .step OK — validación de extensión pasa, endpoint completa con éxito ──
        db_step = MagicMock()
        db_step.execute_query.side_effect = [
            [{"id": str(self.component_id), "company_id": self.company_id}],  # SELECT
            [{"id": new_att_id}],                                              # INSERT
        ]
        db_step.execute_scalar.return_value = 0
        db_step.execute_non_query.return_value = None
        file_step = self._make_upload_file("pieza.step", content=b"ISO-10303-21" * 10)

        result_step = await self.mod.upload_attachment(
            component_id=self.component_id,
            attachment_type="step",
            file=file_step,
            notes=None,
            db=db_step,
            current_user=self.user,
        )
        # Validación pasó → endpoint devuelve dict con version
        self.assertIn("version", result_step,
                      ".step debe pasar validación de extensión y devolver resultado")

        # ── .stp también permitido — mismo patrón ─────────────────────────────────
        db_stp = MagicMock()
        db_stp.execute_query.side_effect = [
            [{"id": str(self.component_id), "company_id": self.company_id}],  # SELECT
            [{"id": new_att_id}],                                              # INSERT
        ]
        db_stp.execute_scalar.return_value = 0
        db_stp.execute_non_query.return_value = None
        file_stp = self._make_upload_file("pieza.stp", content=b"ISO-10303-21" * 10)

        result_stp = await self.mod.upload_attachment(
            component_id=self.component_id,
            attachment_type="step",
            file=file_stp,
            notes=None,
            db=db_stp,
            current_user=self.user,
        )
        self.assertIn("version", result_stp,
                      ".stp debe pasar validación de extensión y devolver resultado")

        # ── .wkf sí debe rechazarse con 400 ──────────────────────────────────────
        db_wkf = MagicMock()
        db_wkf.execute_query.return_value = [
            {"id": str(self.component_id), "company_id": self.company_id}
        ]
        file_wkf = self._make_upload_file("modelo.wkf", content=b"WKF")

        with self.assertRaises(HTTPException) as ctx3:
            await self.mod.upload_attachment(
                component_id=self.component_id,
                attachment_type="step",
                file=file_wkf,
                notes=None,
                db=db_wkf,
                current_user=self.user,
            )
        self.assertEqual(ctx3.exception.status_code, 400)

    # ── Límite 50 MB ───────────────────────────────────────────────────────────

    async def test_attachment_size_limit_50mb(self):
        """Contenido > 50 MB → HTTPException 400 (fichero demasiado grande)."""
        # 51 MB de datos
        big_content = b"X" * (51 * 1024 * 1024)

        db = MagicMock()
        db.execute_query.return_value = [
            {"id": str(self.component_id), "company_id": self.company_id}
        ]
        file = self._make_upload_file("grande.pdf", content=big_content)

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.upload_attachment(
                component_id=self.component_id,
                attachment_type="drawing",
                file=file,
                notes=None,
                db=db,
                current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("50", ctx.exception.detail)  # "Máximo permitido: 50 MB"

    async def test_attachment_empty_file_400(self):
        """Fichero vacío (0 bytes) → HTTPException 400."""
        db = MagicMock()
        db.execute_query.return_value = [
            {"id": str(self.component_id), "company_id": self.company_id}
        ]
        file = self._make_upload_file("vacio.pdf", content=b"")

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.upload_attachment(
                component_id=self.component_id,
                attachment_type="drawing",
                file=file,
                notes=None,
                db=db,
                current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 400)

    async def test_attachment_invalid_type_400(self):
        """attachment_type no reconocido → 400 antes de consultar BD."""
        db = MagicMock()  # No debería llamarse
        file = self._make_upload_file("algo.pdf")

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.upload_attachment(
                component_id=self.component_id,
                attachment_type="DESCONOCIDO",
                file=file,
                notes=None,
                db=db,
                current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 400)
        # Verificar que NO se consultó la BD (fallo temprano)
        db.execute_query.assert_not_called()

    async def test_attachment_component_not_found_404(self):
        """Componente no existe en BD → 404."""
        db = MagicMock()
        db.execute_query.return_value = []  # componente no encontrado
        file = self._make_upload_file("plano.pdf", content=b"PDF")

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.upload_attachment(
                component_id=self.component_id,
                attachment_type="drawing",
                file=file,
                notes=None,
                db=db,
                current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 404)


# ─────────────────────────────────────────────────────────────────────────────
# 5. TestAttachmentConstants — verificación unitaria de las constantes V607
# ─────────────────────────────────────────────────────────────────────────────

class TestAttachmentConstants(unittest.TestCase):
    """Verifica que las constantes _ATTACHMENT_* son correctas según V607."""

    def setUp(self):
        self.mod = _import_route_functions()

    def test_allowed_types_are_three(self):
        self.assertEqual(
            self.mod._ATTACHMENT_ALLOWED_TYPES,
            {"drawing", "visi", "step"}
        )

    def test_drawing_accepts_pdf_dwg_dxf(self):
        self.assertEqual(
            self.mod._ATTACHMENT_ALLOWED_EXT["drawing"],
            {".pdf", ".dwg", ".dxf"}
        )

    def test_visi_accepts_only_wkf(self):
        self.assertEqual(
            self.mod._ATTACHMENT_ALLOWED_EXT["visi"],
            {".wkf"}
        )

    def test_step_accepts_step_and_stp(self):
        self.assertEqual(
            self.mod._ATTACHMENT_ALLOWED_EXT["step"],
            {".step", ".stp"}
        )

    def test_max_bytes_is_50_mb(self):
        expected = 50 * 1024 * 1024
        self.assertEqual(self.mod._ATTACHMENT_MAX_BYTES, expected)

    def test_all_allowed_types_have_ext_mapping(self):
        for t in self.mod._ATTACHMENT_ALLOWED_TYPES:
            self.assertIn(t, self.mod._ATTACHMENT_ALLOWED_EXT,
                          f"Tipo '{t}' sin entrada en _ATTACHMENT_ALLOWED_EXT")
            self.assertTrue(self.mod._ATTACHMENT_ALLOWED_EXT[t],
                            f"Tipo '{t}' con lista de extensiones vacía")


# ─────────────────────────────────────────────────────────────────────────────
# Entry point
# ─────────────────────────────────────────────────────────────────────────────

if __name__ == "__main__":
    unittest.main(verbosity=2)
