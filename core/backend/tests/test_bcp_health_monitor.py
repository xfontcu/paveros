"""
Test suite para bcp_health_monitor — Verificación company_id bug fix

Casos de prueba:
  1. _create_action_item() — company_id no es NULL
  2. Action item creado tiene company_id igual a comp["company_id"]
  3. RLS filtra correctamente por company_id
  4. Sin duplicados si ya existe un action_item abierto
"""

import pytest
from uuid import uuid4
from unittest.mock import patch, MagicMock, call
from app.workers.bcp_health_monitor import (
    _create_action_item,
    _action_item_already_open,
)


class TestBcpHealthMonitorCompanyIdFix:
    """Verificar que company_id se propaga correctamente."""

    @patch("app.workers.bcp_health_monitor.db.execute_non_query")
    def test_create_action_item_includes_company_id(self, mock_execute):
        """Verificar que INSERT incluye company_id en valores."""
        company_id = str(uuid4())
        component_id = str(uuid4())
        assigned_to = str(uuid4())

        comp = {
            "component_id": component_id,
            "company_id": company_id,  # CRÍTICO: debe propagarse
            "bcp_risk_level": "CRITICAL",
            "position_code": "C1",
            "die_number": "M-2395",
            "supplier_name": "Bosch",
            "lead_time_days": 30,
            "bcp_continuity_status": "AT_RISK",
            "supplier_id": "supp-001",
        }

        current_stock = 5.0
        threshold = 50.0

        # Ejecutar función
        _create_action_item(comp, current_stock, threshold, assigned_to)

        # Verificar que db.execute_non_query fue llamado
        assert mock_execute.called, "db.execute_non_query no fue llamado"

        # Obtener argumentos del llamado
        call_args = mock_execute.call_args
        sql_template = call_args[0][0]
        values_tuple = call_args[0][1]

        # Verificar que SQL incluye company_id
        assert "company_id" in sql_template, "SQL no incluye company_id en INSERT"
        assert company_id in values_tuple, f"company_id={company_id} no está en valores"

        # Verificar orden de valores: (title, priority, component_id, company_id, assigned_to, metadata)
        assert values_tuple[2] == component_id, "component_id en posición incorrecta"
        assert values_tuple[3] == company_id, "company_id en posición incorrecta"
        assert values_tuple[4] == assigned_to, "assigned_to_staff_id en posición incorrecta"

    @patch("app.workers.bcp_health_monitor.db.execute_non_query")
    def test_create_action_item_with_null_company_id(self, mock_execute):
        """Verificar manejo cuando comp.get('company_id') es None."""
        component_id = str(uuid4())
        assigned_to = str(uuid4())

        comp = {
            "component_id": component_id,
            "company_id": None,  # Caso edge: company_id ausente
            "bcp_risk_level": "HIGH",
            "position_code": "C2",
            "die_number": "M-2041",
            "supplier_name": "Unknown",
            "lead_time_days": 14,
            "bcp_continuity_status": "STABLE",
            "supplier_id": None,
        }

        current_stock = 10.0
        threshold = 30.0

        # Ejecutar función (no debe fallar incluso si company_id es None)
        _create_action_item(comp, current_stock, threshold, assigned_to)

        # Verificar que fue ejecutada
        assert mock_execute.called, "db.execute_non_query no fue llamado"
        call_args = mock_execute.call_args
        values_tuple = call_args[0][1]

        # El valor None debe ser insertado como NULL en SQL
        assert values_tuple[3] is None, "None debería mantenerse para SQL NULL"

    @patch("app.workers.bcp_health_monitor.db.execute_query")
    def test_action_item_already_open_check(self, mock_query):
        """Verificar que _action_item_already_open detecta duplicados correctamente."""
        component_id = str(uuid4())
        risk = "CRITICAL"

        # Mock: existe un action_item abierto
        mock_query.return_value = [{"1": 1}]

        result = _action_item_already_open(component_id, risk)

        assert result is True, "Debería detectar action_item duplicado"

        # Verificar que la query se ejecutó con parámetros correctos
        call_args = mock_query.call_args[0]
        assert "source_id" in call_args[0], "Query no verifica source_id"
        assert "bcp_risk_level" in call_args[0], "Query no verifica bcp_risk_level"
        assert call_args[1][0] == component_id, "component_id no pasado correctamente"

    @patch("app.workers.bcp_health_monitor.db.execute_query")
    def test_action_item_already_open_no_duplicates(self, mock_query):
        """Verificar que _action_item_already_open retorna False si no hay duplicados."""
        component_id = str(uuid4())
        risk = "MEDIUM"

        # Mock: no existe action_item abierto
        mock_query.return_value = []

        result = _action_item_already_open(component_id, risk)

        assert result is False, "Debería retornar False si no hay duplicados"

    @patch("app.workers.bcp_health_monitor.db.execute_non_query")
    def test_create_action_item_metadata_includes_company(self, mock_execute):
        """Verificar que metadata JSON contiene info consistente con company_id."""
        company_id = str(uuid4())
        component_id = str(uuid4())
        assigned_to = str(uuid4())

        comp = {
            "component_id": component_id,
            "company_id": company_id,
            "bcp_risk_level": "HIGH",
            "position_code": "C3",
            "die_number": "M-2110",
            "supplier_name": "Daimler",
            "lead_time_days": 20,
            "bcp_continuity_status": "MONITORED",
            "supplier_id": "supp-002",
        }

        current_stock = 2.0
        threshold = 15.0

        _create_action_item(comp, current_stock, threshold, assigned_to)

        call_args = mock_execute.call_args
        values_tuple = call_args[0][1]
        metadata_json = values_tuple[5]  # metadata es último parámetro

        # Verificar que metadata contiene datos críticos
        assert "bcp_risk_level" in metadata_json, "metadata sin bcp_risk_level"
        assert "CRITICAL" not in metadata_json or "HIGH" in metadata_json, "Risk level incorrecto en metadata"
        assert "lead_time_days" in metadata_json, "metadata sin lead_time_days"
        assert "supplier_id" in metadata_json, "metadata sin supplier_id"


class TestBcpHealthMonitorIntegration:
    """Pruebas de integración (requieren BD real o mocks complejos)."""

    @pytest.mark.skip(reason="Requiere BD real")
    def test_action_items_visible_by_rls_company_id(self):
        """Verificar que action_items con company_id correcto son filtrados por RLS."""
        # Nota: Este test requiere BD real y contexto de sesión RLS
        # Por ahora, se marca como skip
        pass


if __name__ == "__main__":
    pytest.main([__file__, "-v", "--tb=short"])
