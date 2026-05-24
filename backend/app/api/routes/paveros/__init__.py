"""
paveros/ — Router agregador PaverOS Fase 1 Recambios (ADR-004).

Monta los 11 sub-routers bajo el prefijo /paveros que registra main.py.
Cada sub-router cubre un grupo logico de tablas nuevas del schema master.*
y extensiones de engineering.*.

Sub-routers incluidos (orden logico de dependencias):
  1. categories        — master.item_categories (GET readonly)
  2. manufacturers     — master.manufacturers (GET + POST)
  3. component_instances_paveros — engineering.component_instances extensiones
  4. control_fixtures  — engineering.control_fixtures + fixture_lifecycle_log
  5. minimum_stock_levels — master.minimum_stock_levels (role-enforced)
  6. inter_company_loans  — master.inter_company_loans + workflow acciones
  7. consumable_batches   — master.consumable_batches
  8. tools_inventory      — master.tools_inventory
  9. zero_typing          — Zero-Typing SPs (request + resolve)
 10. admin_jobs           — SPs nocturnos expuestos como endpoints admin
"""
from fastapi import APIRouter

from . import (
    categories,
    manufacturers,
    master_data_paveros,
    component_instances_paveros,
    control_fixtures,
    minimum_stock_levels,
    inter_company_loans,
    consumable_batches,
    tools_inventory,
    zero_typing,
    admin_jobs,
)

router = APIRouter()

# Datos maestros (lectura + alta)
router.include_router(categories.router, tags=["PaverOS | Categorias"])
router.include_router(manufacturers.router, tags=["PaverOS | Fabricantes"])
router.include_router(master_data_paveros.router, tags=["PaverOS | Datos Maestros Complementarios"])

# Ingenieria — extensiones ADR-004
router.include_router(component_instances_paveros.router, tags=["PaverOS | Instancias Componente"])
router.include_router(control_fixtures.router, tags=["PaverOS | Utillajes Control"])

# Stock / Logistica
router.include_router(minimum_stock_levels.router, tags=["PaverOS | Stock Minimo"])
router.include_router(inter_company_loans.router, tags=["PaverOS | Prestamos Inter-Empresa"])
router.include_router(consumable_batches.router, tags=["PaverOS | Lotes Consumibles"])
router.include_router(tools_inventory.router, tags=["PaverOS | Inventario Herramientas"])

# IA / Zero-Typing
router.include_router(zero_typing.router, tags=["PaverOS | Zero-Typing IA"])

# Admin
router.include_router(admin_jobs.router, tags=["PaverOS | Admin Jobs"])

__all__ = ["router"]
