import logging
from typing import Dict, Any
from uuid import UUID
from fastapi import HTTPException, status
from app.database import db
from datetime import datetime, date

logger = logging.getLogger(__name__)

class Gap15Service:
    @staticmethod
    async def analyze_variance(company_id: UUID, period: date) -> Dict[str, Any]:
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("SELECT SUM(budgeted_amount), SUM(actual_amount) FROM financial_analytics.budget_variance WHERE company_id = ? AND budget_period = ?", (str(company_id), period))
                    row = await cursor.fetchone()
                    return {"variance_id": 1, "budgeted": row[0] if row else 0, "actual": row[1] if row else 0, "period": period}
        except Exception as e:
            logger.error(f"Error: {str(e)}")
            raise HTTPException(status_code=status.HTTP_500_INTERNAL_SERVER_ERROR, detail={"error": str(e)})
