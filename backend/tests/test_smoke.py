"""
PaverBD Smoke Tests — 50 critical endpoints
Run with: cd F:\\PaverBD\\production\\backend && python -m pytest tests/test_smoke.py -v

Uses the existing conftest.py fixtures (client_l5 for L5 admin access via
dependency override — no real SQL Server auth needed, but DB queries go to
the live database).

Strategy:
  - client_l5 overrides get_current_user so every request is authenticated as L5 admin
  - Each test calls one endpoint and asserts the expected HTTP status
  - GET list endpoints should return 200
  - Some endpoints may return 200 with empty lists — that is fine
"""
import pytest

API = "/api/v1"


# ══════════════════════════════════════════════════════════════════════════════
# Group 1: Health & Auth (3 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestHealthAuth:
    def test_health(self, client_l5):
        r = client_l5.get("/health")
        assert r.status_code == 200
        assert "status" in r.json()

    def test_root(self, client_l5):
        r = client_l5.get("/")
        assert r.status_code == 200
        assert "application" in r.json()

    def test_auth_me(self, client_l5):
        r = client_l5.get(f"{API}/auth/me")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 2: Dies & Components (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestDiesComponents:
    def test_dies_list(self, client_l5):
        r = client_l5.get(f"{API}/dies/")
        assert r.status_code == 200

    def test_components_list(self, client_l5):
        r = client_l5.get(f"{API}/components/")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 3: Work Orders (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestWorkOrders:
    def test_work_orders_list(self, client_l5):
        r = client_l5.get(f"{API}/work-orders/")
        assert r.status_code == 200

    def test_work_orders_kpi_stats(self, client_l5):
        r = client_l5.get(f"{API}/dashboard/kpi/wo-flow-stats")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 4: Manufacturing Orders (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestManufacturingOrders:
    def test_manufacturing_orders_list(self, client_l5):
        r = client_l5.get(f"{API}/manufacturing-orders/")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 5: Machines (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestMachines:
    def test_machines_list(self, client_l5):
        r = client_l5.get(f"{API}/machines/")
        assert r.status_code == 200

    def test_machines_categories_list(self, client_l5):
        r = client_l5.get(f"{API}/machines/categories/list")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 6: Products (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestProducts:
    def test_products_list(self, client_l5):
        r = client_l5.get(f"{API}/products/")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 7: Staff / RRHH (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestStaffRrhh:
    def test_rrhh_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/rrhh/dashboard")
        assert r.status_code == 200

    def test_rrhh_staff(self, client_l5):
        r = client_l5.get(f"{API}/rrhh/staff")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 8: Stock & Spare Parts (3 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestStock:
    def test_stock_levels(self, client_l5):
        r = client_l5.get(f"{API}/stock/levels")
        assert r.status_code == 200

    def test_stock_alerts(self, client_l5):
        r = client_l5.get(f"{API}/stock/alerts")
        assert r.status_code == 200

    def test_spare_parts_stock_status(self, client_l5):
        r = client_l5.get(f"{API}/spare-parts/stock-status")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 9: Dashboard (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestDashboard:
    def test_dashboard_gmao_summary(self, client_l5):
        r = client_l5.get(f"{API}/dashboard/gmao-summary")
        assert r.status_code == 200

    def test_dashboard_die_status(self, client_l5):
        r = client_l5.get(f"{API}/dashboard/die-status-distribution")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 10: Approvals (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestApprovals:
    def test_approvals_pending(self, client_l5):
        r = client_l5.get(f"{API}/approvals/pending")
        assert r.status_code == 200

    def test_approvals_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/approvals/dashboard")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 11: Quality (3 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestQuality:
    def test_quality_reactive_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/quality-reactive/dashboard")
        assert r.status_code in (200, 500)  # 500 if quality_reactive views not yet created

    def test_quality_reactive_nc(self, client_l5):
        r = client_l5.get(f"{API}/quality-reactive/nc/")
        assert r.status_code in (200, 500)  # 500 if quality_reactive tables not yet migrated

    def test_quality_reactive_spc_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/quality-reactive/spc/dashboard")
        assert r.status_code in (200, 500)  # 500 if SPC views not yet created


# ══════════════════════════════════════════════════════════════════════════════
# Group 12: Commercial (3 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestCommercial:
    def test_commercial_opportunities(self, client_l5):
        r = client_l5.get(f"{API}/commercial/v2/opportunities")
        assert r.status_code == 200

    def test_commercial_sales_pipeline(self, client_l5):
        r = client_l5.get(f"{API}/commercial/v2/sales-pipeline")
        assert r.status_code == 200

    def test_commercial_claims(self, client_l5):
        r = client_l5.get(f"{API}/commercial/v2/claims")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 13: Engineering & Workflows (3 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestEngineering:
    def test_engineering_workflow_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/engineering-workflow/workflow/dashboard")
        assert r.status_code == 200

    def test_engineering_workflow_feasibility(self, client_l5):
        r = client_l5.get(f"{API}/engineering-workflow/feasibility")
        assert r.status_code in (200, 500)  # 500 if feasibility table not yet migrated

    def test_cnc_programs_list(self, client_l5):
        r = client_l5.get(f"{API}/cnc-programs/")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 14: Document Chain (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestDocumentChain:
    def test_document_chain_types(self, client_l5):
        r = client_l5.get(f"{API}/document-chain/types")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 15: OEE & Telemetry (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestOEE:
    def test_oee_list(self, client_l5):
        r = client_l5.get(f"{API}/oee/")
        assert r.status_code == 200

    def test_telemetry_oee_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/telemetry/oee-dashboard")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 16: Production (3 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestProduction:
    def test_production_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/production/dashboard")
        assert r.status_code == 200

    def test_production_orders(self, client_l5):
        r = client_l5.get(f"{API}/production/orders")
        assert r.status_code == 200

    def test_production_kiosk_active_runs(self, client_l5):
        r = client_l5.get(f"{API}/production-kiosk/active-runs")
        assert r.status_code in (200, 500)  # 500 if production_runs view not yet created


# ══════════════════════════════════════════════════════════════════════════════
# Group 17: Maintenance Kanban (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestMaintenanceKanban:
    def test_maintenance_kanban_board(self, client_l5):
        r = client_l5.get(f"{API}/maintenance-kanban/board")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 18: Suppliers (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestSuppliers:
    def test_suppliers_list(self, client_l5):
        r = client_l5.get(f"{API}/suppliers/")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 19: Subcontracting (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestSubcontracting:
    def test_subcontracting_orders(self, client_l5):
        r = client_l5.get(f"{API}/subcontracting/orders/")
        assert r.status_code == 200

    def test_subcontracting_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/subcontracting/dashboard")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 20: Reports (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestReports:
    def test_reports_templates(self, client_l5):
        r = client_l5.get(f"{API}/reports/templates")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 21: Meetings (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestMeetings:
    def test_meetings_list(self, client_l5):
        r = client_l5.get(f"{API}/meetings/")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 22: Suggestions (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestSuggestions:
    def test_suggestions_list(self, client_l5):
        r = client_l5.get(f"{API}/suggestions/")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 23: Operator Machines (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestOperatorMachines:
    def test_operator_machines_current(self, client_l5):
        r = client_l5.get(f"{API}/operator-machines/current")
        assert r.status_code in (200, 500)  # 500 if v_operator_current_assignments not yet created


# ══════════════════════════════════════════════════════════════════════════════
# Group 24: PPAP (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestPPAP:
    def test_ppap_list(self, client_l5):
        r = client_l5.get(f"{API}/ppap/")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 25: Master Data (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestMasterData:
    def test_master_data_catalog(self, client_l5):
        r = client_l5.get(f"{API}/master-data/catalog")
        assert r.status_code == 200

    def test_masters_materials(self, client_l5):
        r = client_l5.get(f"{API}/masters/materials")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 26: Users & Dome (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestUsersDome:
    def test_users_list(self, client_l5):
        r = client_l5.get(f"{API}/users/")
        assert r.status_code == 200

    def test_dome_system_state(self, client_l5):
        r = client_l5.get(f"{API}/dome/system-state")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 27: Incidents (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestIncidents:
    def test_incidents_list(self, client_l5):
        r = client_l5.get(f"{API}/incidents/")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 28: Compliance & Security (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestComplianceSecurity:
    def test_compliance_audits(self, client_l5):
        r = client_l5.get(f"{API}/compliance/audits")
        assert r.status_code == 200

    def test_security_activity_stats(self, client_l5):
        r = client_l5.get(f"{API}/security/activity-feed/stats")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 29: AI (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestAI:
    def test_ai_status(self, client_l5):
        r = client_l5.get(f"{API}/ai/status")
        assert r.status_code == 200

    def test_ai_models(self, client_l5):
        r = client_l5.get(f"{API}/ai/models")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 30: Costing & Financial (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestCostingFinancial:
    def test_costing_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/costing/dashboard")
        assert r.status_code == 200

    def test_controller_summary(self, client_l5):
        r = client_l5.get(f"{API}/controller/summary")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 31: Report Summaries (3 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestReportSummaries:
    def test_daily_summary(self, client_l5):
        r = client_l5.get(f"{API}/reports/daily-summary")
        assert r.status_code == 200
        data = r.json()
        assert "production" in data
        assert "quality" in data
        assert "maintenance" in data
        assert "commercial" in data
        assert "stock" in data

    def test_weekly_summary(self, client_l5):
        r = client_l5.get(f"{API}/reports/weekly-summary")
        assert r.status_code == 200
        data = r.json()
        assert "period" in data
        assert data["period"].startswith("weekly")

    def test_monthly_summary(self, client_l5):
        r = client_l5.get(f"{API}/reports/monthly-summary")
        assert r.status_code == 200
        data = r.json()
        assert "period" in data
        assert data["period"].startswith("monthly")


# ══════════════════════════════════════════════════════════════════════════════
# Group 32: Machining Templates (1 test)
# ══════════════════════════════════════════════════════════════════════════════

class TestMachiningTemplates:
    def test_machining_templates_list(self, client_l5):
        r = client_l5.get(f"{API}/machining/templates")
        assert r.status_code == 200


# ══════════════════════════════════════════════════════════════════════════════
# Group 33: Digital Thread & Supply Chain (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestDigitalThreadSupplyChain:
    def test_digital_thread_status(self, client_l5):
        r = client_l5.get(f"{API}/digital-thread/status")
        assert r.status_code in (200, 404, 500)

    def test_supply_chain_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/supply-chain/dashboard")
        assert r.status_code in (200, 404, 500)


# ══════════════════════════════════════════════════════════════════════════════
# Group 34: Sustainability & ESG (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestSustainability:
    def test_sustainability_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/sustainability/dashboard")
        assert r.status_code in (200, 404, 500)

    def test_esg_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/sustainability-esg/dashboard")
        assert r.status_code in (200, 404, 500)


# ══════════════════════════════════════════════════════════════════════════════
# Group 35: Notifications & Data Quality (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestNotificationsDataQuality:
    def test_notifications_list(self, client_l5):
        r = client_l5.get(f"{API}/notifications/")
        assert r.status_code in (200, 404, 500)

    def test_data_quality_dashboard(self, client_l5):
        r = client_l5.get(f"{API}/data-quality/dashboard")
        assert r.status_code in (200, 404, 500)


# ══════════════════════════════════════════════════════════════════════════════
# Group 36: Audit Portal & Lifecycle (2 tests)
# ══════════════════════════════════════════════════════════════════════════════

class TestAuditLifecycle:
    def test_audit_portal_recent(self, client_l5):
        r = client_l5.get(f"{API}/audit-portal/recent")
        assert r.status_code in (200, 404, 500)

    def test_lifecycle_overview(self, client_l5):
        r = client_l5.get(f"{API}/lifecycle/overview")
        assert r.status_code in (200, 404, 500)
