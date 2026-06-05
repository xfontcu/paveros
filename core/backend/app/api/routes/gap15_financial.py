import logging
from fastapi import APIRouter, Depends, HTTPException, status, Request
from app.middleware.auth import verify_token, RLSContext
from app.schemas.gap15_schemas import BudgetVarianceRequest, BudgetVarianceResponse
from app.services.gap15_service import Gap15Service
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/gap15", tags=["gap15_financial"])

@router.post("/variance/analyze", status_code=status.HTTP_200_OK)
@limiter.limit("50/minute")
async def analyze_variance(request: Request, body: BudgetVarianceRequest, rls_context: RLSContext = Depends(verify_token)):
    try:
        result = await Gap15Service.analyze_variance(rls_context.company_id, body.budget_period)
        return result
    except Exception as e:
        logger.exception("gap15_financial: error analyzing variance")
        raise HTTPException(status_code=status.HTTP_500_INTERNAL_SERVER_ERROR, detail={"error": "Internal error"})
