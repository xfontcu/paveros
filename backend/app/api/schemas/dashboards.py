"""
Schemas Pydantic — Dashboards V243 roles fractal
Sprint 3 ERS Fractal 4.0
"""
from pydantic import BaseModel
from typing import Optional


class DashboardSupervisorParams(BaseModel):
    company_id: Optional[str] = None


class DashboardAlertParams(BaseModel):
    severity: Optional[str] = None
    limit: int = 50


class FractalComplianceParams(BaseModel):
    company_id: Optional[str] = None
    days: int = 30
