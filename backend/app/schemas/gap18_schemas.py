from pydantic import BaseModel, Field, ConfigDict
from typing import Optional
from datetime import datetime

class EventLogRequest(BaseModel):
    event_type: str = Field(..., min_length=1, max_length=100)
    event_data: str
    source_system: str = Field(..., min_length=1, max_length=100)

class EventLogResponse(BaseModel):
    event_id: int
    event_type: str
    source_system: str
    created_date: datetime
    model_config = ConfigDict(from_attributes=True)
