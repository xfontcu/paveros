# Mapa schema.tabla -> {lock_column, pk_column} para optimistic locking.
# Verificado contra PaverBD el 2026-05-22.
#
# Estado actual: 15 tablas de negocio (excluidas _History) con optimistic locking.
# PK varia segun tabla: la mayoria usa 'id', pero algunas (consumable_batches,
# tool_instances) usan PKs especificas. Necesario soportar PKs variables sin
# parches WHERE id=? hardcoded.

OPTIMISTIC_LOCKING_TABLES: dict[str, dict[str, str]] = {
    # V398b
    "maintenance.work_orders":           {"lock_column": "row_version",        "pk_column": "id"},
    "maintenance.stock_reservations":    {"lock_column": "row_version",        "pk_column": "id"},
    "maintenance.maintenance_schedules": {"lock_column": "row_version",        "pk_column": "id"},
    "master.consumable_batches":         {"lock_column": "row_version",        "pk_column": "batch_id"},
    "master.tool_instances":             {"lock_column": "row_version",        "pk_column": "instance_id"},
    "rrhh.empleados":                    {"lock_column": "row_version",        "pk_column": "id"},
    "box00_adn.staff_assignments":       {"lock_column": "row_version",        "pk_column": "id"},
    # V395
    "commercial.cost_estimates":         {"lock_column": "row_version",        "pk_column": "id"},
    # V399
    "maintenance.work_order_spare_parts":   {"lock_column": "row_version",     "pk_column": "id"},
    "maintenance.work_order_cost_summary":  {"lock_column": "row_version",     "pk_column": "id"},
    "maintenance.component_regrind_log":    {"lock_column": "row_version",     "pk_column": "id"},
    "engineering.component_treatment_log":  {"lock_column": "row_version",     "pk_column": "id"},
    # V398c_v2
    "engineering.product_versions":      {"lock_column": "row_version",        "pk_column": "id"},
    # V401 (Opus, 2026-05-21)
    "engineering.dies":                  {"lock_column": "concurrency_token",  "pk_column": "id"},
    "box00_adn.staff":                   {"lock_column": "concurrency_token",  "pk_column": "id"},
}
