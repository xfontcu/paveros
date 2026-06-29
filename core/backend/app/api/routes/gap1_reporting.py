"""
GAP 1 API Routes - Advanced Reporting + BI System
Real-time business intelligence dashboards and analytics
"""

import logging
from fastapi import APIRouter, Depends, HTTPException
from datetime import datetime, date

logger = logging.getLogger(__name__)

from app.config import get_db_session
from app.api.auth import get_current_user
from app.api.dependencies import require_security_level  # authz server-side: GET = L3 supervision
from app.schemas.gap1_schemas import (
    QualityReportRequest,
    QualityReportResponse,
    ProductionAnalyticsRequest,
    ProductionAnalyticsResponse,
    SupplierPerformanceRequest,
    SupplierPerformanceResponse,
    TraceabilityAnalyticsRequest,
    TraceabilityAnalyticsResponse,
    ExecutiveSummaryRequest,
    ExecutiveSummaryResponse,
    BatchMetricsRequest,
    BatchMetricsResponse,
    DashboardExportRequest,
    DashboardExportResponse,
    MetricTypeEnum
)
from app.services.gap1_service import Gap1ReportingService


router = APIRouter(prefix="/gap1", tags=["gap1-reporting"])


# ============================================================================
# ENDPOINT 1: Quality Report
# ============================================================================
@router.post(
    "/reports/quality",
    response_model=QualityReportResponse,
    summary="Generate quality metrics report",
    description="Retrieve quality metrics (NCR, defects, response times) for date range"
)
async def get_quality_report(
    request: QualityReportRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Generate quality report with trend analysis.

    **Features**:
    - Daily NCR metrics and critical percentages
    - Response time analytics
    - Action completion rates
    - Trend analysis

    **Rate Limit**: 100 req/min

    **Returns**: Quality report with daily metrics and trends
    """
    try:
        service = Gap1ReportingService(db_session)
        report = await service.get_quality_report(
            company_id=current_user["company_id"],
            request=request
        )
        return report
    except Exception as e:
        logger.exception("gap1_reporting: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 2: Production Analytics
# ============================================================================
@router.post(
    "/reports/production",
    response_model=ProductionAnalyticsResponse,
    summary="Generate production analytics report",
    description="Retrieve production KPIs (orders, completion rates, operator utilization)"
)
async def get_production_analytics(
    request: ProductionAnalyticsRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Generate production analytics with forecasting.

    **Features**:
    - Daily order completion metrics
    - Production status distribution
    - Operator utilization trends
    - Optional production forecasting

    **Rate Limit**: 100 req/min

    **Returns**: Production analytics with KPI summary
    """
    try:
        service = Gap1ReportingService(db_session)
        report = await service.get_production_analytics(
            company_id=current_user["company_id"],
            request=request
        )
        return report
    except Exception as e:
        logger.exception("gap1_reporting: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 3: Supplier Performance
# ============================================================================
@router.post(
    "/reports/supplier-performance",
    response_model=SupplierPerformanceResponse,
    summary="Generate supplier performance report",
    description="Retrieve supplier ratings (GOLD/SILVER/BRONZE/AT_RISK) with scoring history"
)
async def get_supplier_performance(
    request: SupplierPerformanceRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Generate supplier performance rankings.

    **Features**:
    - Supplier score aggregation
    - Performance tier classification
    - Score history tracking
    - Risk assessment

    **Rate Limit**: 100 req/min

    **Returns**: Supplier performance with tier distribution
    """
    try:
        service = Gap1ReportingService(db_session)
        report = await service.get_supplier_performance(
            company_id=current_user["company_id"],
            request=request
        )
        return report
    except Exception as e:
        logger.exception("gap1_reporting: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 4: Traceability Analytics
# ============================================================================
@router.post(
    "/reports/traceability",
    response_model=TraceabilityAnalyticsResponse,
    summary="Generate traceability analytics report",
    description="Retrieve supply chain visibility metrics (events, batches, defect rates)"
)
async def get_traceability_analytics(
    request: TraceabilityAnalyticsRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Generate traceability analytics with defect analysis.

    **Features**:
    - Event tracking by type
    - Batch genealogy metrics
    - Machine and operator involvement
    - Defect rate calculations
    - Optional impact analysis

    **Rate Limit**: 100 req/min

    **Returns**: Traceability data with defect analysis
    """
    try:
        service = Gap1ReportingService(db_session)
        report = await service.get_traceability_analytics(
            company_id=current_user["company_id"],
            request=request
        )
        return report
    except HTTPException:
        raise  # deja pasar el 503 honesto (feature diferida)
    except Exception as e:
        logger.exception("gap1_reporting: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 5: Executive Summary
# ============================================================================
@router.post(
    "/reports/executive-summary",
    response_model=ExecutiveSummaryResponse,
    summary="Generate executive summary report",
    description="Retrieve high-level KPI dashboard (production, quality, supplier health)"
)
async def get_executive_summary(
    request: ExecutiveSummaryRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Generate executive-level summary dashboard.

    **Features**:
    - Production completion rates
    - Critical issue counts
    - Supplier health indicators
    - Automated alerts and recommendations
    - KPI status assessment

    **Rate Limit**: 200 req/min

    **Returns**: Executive summary with alerts and recommendations
    """
    try:
        service = Gap1ReportingService(db_session)
        report = await service.get_executive_summary(
            company_id=current_user["company_id"],
            request=request
        )
        return report
    except Exception as e:
        logger.exception("gap1_reporting: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 6: Batch Metrics (Multi-Report)
# ============================================================================
@router.post(
    "/reports/batch",
    response_model=BatchMetricsResponse,
    summary="Generate batch metrics combining multiple reports",
    description="Retrieve multiple metric types in single consolidated report"
)
async def get_batch_metrics(
    request: BatchMetricsRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Generate consolidated multi-metric batch report.

    **Features**:
    - Combine quality, production, supplier, traceability metrics
    - Flexible date ranges
    - Multiple grouping options
    - Single query optimization

    **Rate Limit**: 50 req/min

    **Returns**: Consolidated metrics with all requested report types
    """
    try:
        service = Gap1ReportingService(db_session)
        report = await service.get_batch_metrics(
            company_id=current_user["company_id"],
            request=request
        )
        return report
    except Exception as e:
        logger.exception("gap1_reporting: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 7: Export Report
# ============================================================================
@router.post(
    "/reports/export",
    response_model=DashboardExportResponse,
    summary="Export report in specified format",
    description="Generate downloadable report (JSON, CSV, PDF, Excel)"
)
async def export_report(
    request: DashboardExportRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Export report to specified format.

    **Supported Formats**:
    - json: Structured data
    - csv: Spreadsheet format
    - pdf: Formatted document with charts
    - excel: Workbook with multiple sheets

    **Rate Limit**: 30 req/min

    **Returns**: Export metadata with download URL (valid for 7 days)
    """
    try:
        service = Gap1ReportingService(db_session)
        export = await service.export_report(
            company_id=current_user["company_id"],
            request=request
        )
        return export
    except Exception as e:
        logger.exception("gap1_reporting: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 8: Dashboard Metrics (Real-time)
# ============================================================================
@router.get(
    "/dashboard/metrics",
    summary="Get real-time dashboard metrics",
    description="Retrieve current status of all key metrics",
    dependencies=[Depends(require_security_level(3))]  # GET requiere L3+ (supervision)
)
async def get_dashboard_metrics(
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Get real-time metrics for dashboard display.

    **Includes**:
    - Quality alerts (CRITICAL, WARNING)
    - Production status
    - Supplier health score
    - Traceability defect rate
    - Last update timestamp

    **Rate Limit**: 300 req/min (high-frequency dashboard polling)

    **Returns**: Current metrics snapshot
    """
    try:
        service = Gap1ReportingService(db_session)

        # Get all metrics in parallel
        quality_req = QualityReportRequest(
            start_date=(datetime.now() - __import__('datetime').timedelta(days=7)).date(),
            end_date=datetime.now().date()
        )
        quality = await service.get_quality_report(current_user["company_id"], quality_req)

        prod_req = ProductionAnalyticsRequest(days_back=7)
        production = await service.get_production_analytics(current_user["company_id"], prod_req)

        supplier_req = SupplierPerformanceRequest(limit=50)
        suppliers = await service.get_supplier_performance(current_user["company_id"], supplier_req)

        exec_req = ExecutiveSummaryRequest(include_recommendations=False)
        executive = await service.get_executive_summary(current_user["company_id"], exec_req)

        return {
            "timestamp": datetime.now(),
            "quality_summary": {
                "critical_alerts": sum(1 for m in quality.daily_metrics if m.critical_ncr_count > 0),
                "avg_response_time": sum(m.avg_response_minutes for m in quality.daily_metrics) / max(len(quality.daily_metrics), 1)
            },
            "production_summary": {
                "active_orders": sum(1 for p in production.production_data if p.status == "en_produccion"),
                "completion_rate": (sum(p.order_count for p in production.production_data if p.status == "completada") /
                                   max(sum(p.order_count for p in production.production_data), 1) * 100)
            },
            "supplier_summary": {
                "gold_count": sum(1 for s in suppliers.suppliers if s.performance_tier.value == "GOLD"),
                "at_risk_count": sum(1 for s in suppliers.suppliers if s.performance_tier.value == "AT_RISK")
            },
            "executive_kpis": executive.kpi_status
        }

    except Exception as e:
        logger.exception("gap1_reporting: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")
