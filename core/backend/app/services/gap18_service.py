import logging
from typing import Dict, Any
from uuid import UUID
from fastapi import HTTPException, status
from app.database import db
from datetime import datetime

logger = logging.getLogger(__name__)

class Gap18Service:
    @staticmethod
    async def log_event(company_id: UUID, event_type: str, event_data: str, source: str) -> Dict[str, Any]:
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    event_id = 0
                    await cursor.execute("DECLARE @event_id INT; EXEC integration_api.sp_log_event @company_id=?, @event_type=?, @event_data=?, @source_system=?, @event_id=@event_id OUTPUT; SELECT @event_id", (str(company_id), event_type, event_data, source))
                    row = await cursor.fetchone()
                    if row:
                        return {"event_id": row[0], "event_type": event_type, "source_system": source, "created_date": datetime.utcnow()}
        except Exception as e:
            logger.error(f"Error: {str(e)}")
            raise HTTPException(status_code=status.HTTP_500_INTERNAL_SERVER_ERROR, detail={"error": str(e)})
