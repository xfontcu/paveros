import logging
from fastapi import APIRouter, Depends, HTTPException, status, Request
from app.middleware.auth import verify_token, RLSContext
from app.schemas.gap16_schemas import ShiftScheduleRequest, ShiftScheduleResponse
from app.services.gap16_service import Gap16Service
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/gap16", tags=["gap16_hr"])

@router.post("/shifts/schedule", response_model=ShiftScheduleResponse, status_code=status.HTTP_201_CREATED)
@limiter.limit("100/minute")
async def schedule_shift(request: Request, body: ShiftScheduleRequest, rls_context: RLSContext = Depends(verify_token)):
    try:
        result = await Gap16Service.schedule_shift(rls_context.company_id, body.employee_id, body.shift_date, body.shift_start, body.shift_end)
        return ShiftScheduleResponse(**result)
    except Exception as e:
        logger.exception("gap16_hr: error scheduling shift")
        raise HTTPException(status_code=status.HTTP_500_INTERNAL_SERVER_ERROR, detail={"error": "Internal error"})
