import logging
from fastapi import APIRouter, Depends, HTTPException, status, Request
from app.middleware.auth import verify_token, RLSContext
from app.schemas.gap18_schemas import EventLogRequest, EventLogResponse
from app.services.gap18_service import Gap18Service
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/gap18", tags=["gap18_integration"])

@router.post("/events/log", response_model=EventLogResponse, status_code=status.HTTP_201_CREATED)
@limiter.limit("200/minute")
async def log_event(request: Request, body: EventLogRequest, rls_context: RLSContext = Depends(verify_token)):
    try:
        result = await Gap18Service.log_event(rls_context.company_id, body.event_type, body.event_data, body.source_system)
        return EventLogResponse(**result)
    except Exception as e:
        logger.exception("gap18_integration: error logging event")
        raise HTTPException(status_code=status.HTTP_500_INTERNAL_SERVER_ERROR, detail={"error": "Internal error"})
