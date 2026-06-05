"""
FASE 2 RLS ENDPOINTS APPLICATION MAPPING
177 Endpoints categorized by department & security level
Date: 2026-04-22
"""

# ============================================================================
# RLS ENDPOINTS CONFIGURATION
# ============================================================================

RLS_ENDPOINTS = {
    # ========================================================================
    # RRHH DEPARTMENT (138 endpoints - CRÍTICO 60% RLS)
    # ========================================================================
    "rrhh": {
        "critical": 75,  # High sensitivity: salary, medical, biometric, PGO
        "normal": 63,    # Standard: assignments, schedules, records

        "endpoints": {
            # Salary Management (30 endpoints) - CRITICAL
            "GET /api/v2/rrhh/staff/{id}/salary": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": ["salary"],
                "require_department": True,
                "description": "Get staff salary details (masked: XXXXX)"
            },
            "GET /api/v2/rrhh/staff/{id}/salary/history": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": ["salary"],
                "require_department": True,
                "description": "Salary history (masked)"
            },
            "PUT /api/v2/rrhh/staff/{id}/salary": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN'])",
                "data_masking": ["salary"],
                "require_department": True,
                "description": "Update salary (ADMIN only)"
            },
            "GET /api/v2/rrhh/payroll/runs": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'PAYROLL'])",
                "data_masking": ["total_cost", "net_amount"],
                "require_department": False,
                "description": "List payroll runs (masked amounts)"
            },
            "POST /api/v2/rrhh/payroll/run": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'PAYROLL'])",
                "data_masking": ["total_cost"],
                "require_department": False,
                "description": "Create payroll run"
            },

            # Medical Data (15 endpoints) - CRITICAL
            "GET /api/v2/rrhh/staff/{id}/medical": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'HR_MANAGER'])",
                "data_masking": ["medical_data"],
                "require_department": True,
                "description": "Get medical info ([REDACTED])"
            },
            "PUT /api/v2/rrhh/staff/{id}/medical": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'HR_MANAGER'])",
                "data_masking": ["medical_data"],
                "require_department": True,
                "description": "Update medical info"
            },
            "GET /api/v2/rrhh/health-records": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MEDICAL'])",
                "data_masking": ["diagnosis", "treatment"],
                "require_department": False,
                "description": "Health records ([REDACTED])"
            },

            # Biometric Data (10 endpoints) - CRITICAL
            "GET /api/v2/rrhh/staff/{id}/biometric": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'SECURITY'])",
                "data_masking": ["fingerprint", "iris_scan"],
                "require_department": False,
                "description": "Biometric data ([ENCRYPTED])"
            },
            "POST /api/v2/rrhh/biometric/scan": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'SECURITY'])",
                "data_masking": ["scan_data"],
                "require_department": False,
                "description": "Record biometric scan"
            },

            # PGO Ranking (8 endpoints) - CRITICAL
            "GET /api/v2/rrhh/staff/{id}/pgo-ranking": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": ["pgo_score"],
                "require_department": True,
                "description": "PGO ranking (visibility controlled)"
            },

            # Staff Records (60 endpoints) - NORMAL
            "GET /api/v2/rrhh/staff": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": True,
                "description": "List staff (RLS filtered by dept)"
            },
            "POST /api/v2/rrhh/staff": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": [],
                "require_department": True,
                "description": "Create staff record"
            },
            "GET /api/v2/rrhh/staff/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": True,
                "description": "Get staff details"
            },
            "PUT /api/v2/rrhh/staff/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": [],
                "require_department": True,
                "description": "Update staff record"
            },
            "DELETE /api/v2/rrhh/staff/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN'])",
                "data_masking": [],
                "require_department": True,
                "description": "Delete staff (ADMIN only)"
            },
        }
    },

    # ========================================================================
    # ENGINEERING DEPARTMENT (56 endpoints - ALTO 75% RLS)
    # ========================================================================
    "engineering": {
        "critical": 30,  # Dies, calibration, shift handover
        "normal": 26,    # Inspections, maintenance

        "endpoints": {
            # Dies Management (20 endpoints)
            "GET /api/v2/engineering/dies": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List dies (RLS filtered)"
            },
            "POST /api/v2/engineering/dies": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Create die"
            },
            "GET /api/v2/engineering/dies/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Get die details"
            },
            "PUT /api/v2/engineering/dies/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Update die"
            },
            "GET /api/v2/engineering/dies/{id}/versions": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Die version history"
            },
            "POST /api/v2/engineering/dies/{id}/clone": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Clone die version"
            },

            # Calibration Measurements (10 endpoints)
            "GET /api/v2/engineering/calibration/measurements": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER', 'QA'])",
                "data_masking": [],
                "require_department": False,
                "description": "Calibration measurements (RLS filtered)"
            },
            "POST /api/v2/engineering/calibration/measurement": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Record measurement"
            },

            # Shift Handover (10 endpoints)
            "GET /api/v2/engineering/shift-handover": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER', 'SUPERVISOR'])",
                "data_masking": [],
                "require_department": False,
                "description": "Shift handover notes (visibility restricted)"
            },
            "POST /api/v2/engineering/shift-handover": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Create handover note"
            },

            # Inspections (16 endpoints)
            "GET /api/v2/engineering/inspections": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'ENGINEER', 'QA', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List inspections"
            },
        }
    },

    # ========================================================================
    # COMMERCIAL DEPARTMENT (101 endpoints - ALTO 70% RLS)
    # ========================================================================
    "commercial": {
        "critical": 45,  # Cost estimates, pricing, contracts
        "normal": 56,    # Orders, invoices, credits

        "endpoints": {
            # Cost Estimates (25 endpoints)
            "GET /api/v2/commercial/cost-estimates": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'SALES', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List cost estimates (RLS filtered)"
            },
            "POST /api/v2/commercial/cost-estimate": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'SALES'])",
                "data_masking": [],
                "require_department": False,
                "description": "Create estimate (4-eyes rule)"
            },
            "GET /api/v2/commercial/cost-estimate/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'SALES', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Get estimate details"
            },
            "PUT /api/v2/commercial/cost-estimate/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'SALES'])",
                "data_masking": [],
                "require_department": False,
                "description": "Update estimate"
            },
            "PUT /api/v2/commercial/cost-estimate/{id}/approve": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Approve estimate (manager signature)"
            },

            # Orders (30 endpoints)
            "GET /api/v2/commercial/orders": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'SALES', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List orders"
            },
            "POST /api/v2/commercial/order": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'SALES'])",
                "data_masking": [],
                "require_department": False,
                "description": "Create order"
            },

            # Invoices (25 endpoints)
            "GET /api/v2/commercial/invoices": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'FINANCE', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List invoices"
            },

            # Credits (10 endpoints)
            "GET /api/v2/commercial/credits": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'FINANCE', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List credit notes"
            },

            # Contracts (11 endpoints)
            "GET /api/v2/commercial/contracts": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List contracts"
            },
        }
    },

    # ========================================================================
    # QUALITY DEPARTMENT (90 endpoints - NORMAL 80% RLS)
    # ========================================================================
    "quality": {
        "critical": 20,  # NCR closure, vision inspection
        "normal": 70,    # Checks, reports, standards

        "endpoints": {
            # NCR (Non-Conformity Reports) (35 endpoints)
            "GET /api/v2/quality/ncr": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'QA', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List NCRs (RLS filtered)"
            },
            "POST /api/v2/quality/ncr": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'QA'])",
                "data_masking": [],
                "require_department": False,
                "description": "Create NCR"
            },
            "GET /api/v2/quality/ncr/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'QA', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Get NCR details"
            },
            "PUT /api/v2/quality/ncr/{id}/close": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'QA', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Close NCR with audit trail"
            },

            # Vision Inspection (15 endpoints)
            "GET /api/v2/quality/vision-inspection": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'QA', 'ENGINEER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Vision inspection results (RLS filtered)"
            },

            # Standards (20 endpoints)
            "GET /api/v2/quality/standards": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'QA', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Quality standards"
            },

            # Reports (20 endpoints)
            "GET /api/v2/quality/reports/monthly": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'QA'])",
                "data_masking": [],
                "require_department": False,
                "description": "Monthly quality report"
            },
        }
    },

    # ========================================================================
    # OPERATIONAL DEPARTMENT (193 endpoints - ALTO 70% RLS)
    # ========================================================================
    "operational": {
        "critical": 80,  # Work orders, production
        "normal": 113,   # Inventory, logistics

        "endpoints": {
            # Work Orders (100 endpoints)
            "GET /api/v2/operational/work-orders": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List work orders (RLS filtered by company)"
            },
            "POST /api/v2/operational/work-order": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Create work order"
            },
            "GET /api/v2/operational/work-order/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Get work order details"
            },
            "PUT /api/v2/operational/work-order/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Update work order"
            },
            "PUT /api/v2/operational/work-order/{id}/start": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'TECHNICIAN'])",
                "data_masking": [],
                "require_department": False,
                "description": "Start work order"
            },
            "PUT /api/v2/operational/work-order/{id}/complete": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Complete work order"
            },

            # Inventory (50 endpoints)
            "GET /api/v2/operational/inventory": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "List inventory items"
            },
            "POST /api/v2/operational/inventory-item": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Create inventory item"
            },
            "PUT /api/v2/operational/inventory/{id}": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Update inventory"
            },

            # Production (43 endpoints)
            "GET /api/v2/operational/production/schedule": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'SUPERVISOR', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Production schedule"
            },
            "GET /api/v2/operational/production/metrics": {
                "decorator": "@rls_required(allowed_access_levels=['ADMIN', 'MANAGER', 'USER'])",
                "data_masking": [],
                "require_department": False,
                "description": "Production metrics"
            },
        }
    },
}


# ============================================================================
# DECORATOR APPLICATION HELPER FUNCTIONS
# ============================================================================

def get_endpoints_by_department(department: str) -> dict:
    """Get all RLS endpoints for a department"""
    return RLS_ENDPOINTS.get(department, {})


def get_total_rls_endpoints() -> int:
    """Get total RLS endpoints"""
    total = 0
    for dept_config in RLS_ENDPOINTS.values():
        total += dept_config["critical"] + dept_config["normal"]
    return total


def get_endpoints_by_criticality(criticality: str) -> list:
    """Get endpoints by criticality level (critical/normal)"""
    endpoints = []
    for dept_config in RLS_ENDPOINTS.values():
        endpoints.append({
            "count": dept_config[criticality],
            "type": criticality
        })
    return endpoints


def print_rls_summary():
    """Print RLS endpoints summary"""
    print("\n" + "="*80)
    print("RLS ENDPOINTS SUMMARY — FASE 2 TIER 2")
    print("="*80)

    total_endpoints = 0
    total_critical = 0
    total_normal = 0

    for dept_name, dept_config in RLS_ENDPOINTS.items():
        dept_total = dept_config["critical"] + dept_config["normal"]
        total_endpoints += dept_total
        total_critical += dept_config["critical"]
        total_normal += dept_config["normal"]

        print(f"\n{dept_name.upper():20} | Critical: {dept_config['critical']:3d} | Normal: {dept_config['normal']:3d} | Total: {dept_total:3d}")

    print("\n" + "="*80)
    print(f"TOTAL ENDPOINTS: {total_endpoints} | Critical: {total_critical} | Normal: {total_normal}")
    print("="*80 + "\n")


if __name__ == "__main__":
    print_rls_summary()
