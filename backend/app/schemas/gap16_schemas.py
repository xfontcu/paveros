from pydantic import BaseModel, Field, ConfigDict
from datetime import date, datetime, time

class ShiftScheduleRequest(BaseModel):
    employee_id: str = Field(..., min_length=1)
    shift_date: date
    shift_start: datetime
    shift_end: datetime
    shift_type: str = "NORMAL"

class ShiftScheduleResponse(BaseModel):
    schedule_id: int
    employee_id: str
    shift_date: date
    shift_type: str
    created_date: datetime
    model_config = ConfigDict(from_attributes=True)
