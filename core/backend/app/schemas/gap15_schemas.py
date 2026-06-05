from pydantic import BaseModel, Field, ConfigDict
from typing import Optional
from datetime import date, datetime

class BudgetVarianceRequest(BaseModel):
    department_id: str = Field(..., min_length=1)
    budget_period: date
    budgeted_amount: float
    actual_amount: float

class BudgetVarianceResponse(BaseModel):
    variance_id: int
    department_id: str
    variance_amount: float
    variance_pct: float
    created_date: datetime
    model_config = ConfigDict(from_attributes=True)
