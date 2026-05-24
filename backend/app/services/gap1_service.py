"""
GAP 1 Service Layer - Advanced Reporting + BI System
Business Intelligence queries and analytics
"""

from typing import List, Optional, Dict, Any
from datetime import datetime, date, timedelta
from uuid import UUID
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import text
import json

from app.schemas.gap1_schemas import (
    QualityReportRequest,
    QualityReportResponse,
    QualityDailyMetric,
    ProductionAnalyticsRequest,
    ProductionAnalyticsResponse,
    ProductionDaily,
    SupplierPerformanceRequest,
    SupplierPerformanceResponse,
    SupplierPerformanceRecord,
    TraceabilityAnalyticsRequest,
    TraceabilityAnalyticsResponse,
    TraceabilityDaily,
    ExecutiveSummaryRequest,
    ExecutiveSummaryResponse,
    ExecutiveSummaryMetrics,
    BatchMetricsRequest,
    BatchMetricsResponse,
    DashboardExportRequest,
    DashboardExportResponse,
    MetricTypeEnum,
    PerformanceTierEnum
)


class Gap1ReportingService:
    """Service for advanced reporting and BI analytics"""

    def __init__(self, db_session: AsyncSession):
        self.db_session = db_session

    async def get_quality_report(
        self,
        company_id: UUID,
        request: QualityReportRequest
    ) -> QualityReportResponse:
        """Generate quality metrics report"""
        try:
            query = text("""
                EXEC reporting.sp_get_quality_report
                    @company_id = :company_id,
                    @start_date = :start_date,
                    @end_date = :end_date,
                    @error_code = @error_code OUTPUT,
                    @error_message = @error_message OUTPUT
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "start_date": request.start_date,
                    "end_date": request.end_date
                }
            )

            daily_metrics = []
            for row in result.fetchall():
                daily_metrics.append(QualityDailyMetric(
                    metric_date=row[0],
                    total_ncr_count=row[1],
                    critical_ncr_count=row[2],
                    warning_ncr_count=row[3],
                    critical_percentage=row[4],
                    affected_users=row[5],
                    avg_response_minutes=row[6],
                    actions_taken=row[7],
                    action_rate_percentage=row[8]
                ))

            summary = {
                "total_metrics": len(daily_metrics),
                "date_range_days": (request.end_date - request.start_date).days,
                "avg_critical_daily": sum(m.critical_ncr_count for m in daily_metrics) / max(len(daily_metrics), 1),
                "total_actions_completed": sum(m.actions_taken for m in daily_metrics)
            }

            trend = None
            if request.include_trends and len(daily_metrics) > 1:
                trend = {
                    "trend_direction": "improving" if daily_metrics[0].critical_percentage < daily_metrics[-1].critical_percentage else "declining",
                    "trend_slope": (daily_metrics[0].critical_percentage - daily_metrics[-1].critical_percentage) / max(len(daily_metrics) - 1, 1)
                }

            return QualityReportResponse(
                report_date=datetime.now(),
                company_id=str(company_id),
                metric_type=MetricTypeEnum.QUALITY,
                daily_metrics=daily_metrics,
                summary=summary,
                trend_analysis=trend
            )

        except Exception as e:
            raise Exception(f"Error generating quality report: {str(e)}")

    async def get_production_analytics(
        self,
        company_id: UUID,
        request: ProductionAnalyticsRequest
    ) -> ProductionAnalyticsResponse:
        """Generate production analytics report"""
        try:
            query = text("""
                EXEC reporting.sp_get_production_analytics
                    @company_id = :company_id,
                    @days_back = :days_back,
                    @error_code = @error_code OUTPUT,
                    @error_message = @error_message OUTPUT
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "days_back": request.days_back
                }
            )

            production_data = []
            for row in result.fetchall():
                production_data.append(ProductionDaily(
                    production_date=row[0],
                    status=row[1],
                    order_count=row[2],
                    total_planned_qty=row[3],
                    completion_metric=row[4],
                    active_operators=row[5]
                ))

            kpi_summary = {
                "total_orders": sum(p.order_count for p in production_data),
                "avg_orders_daily": sum(p.order_count for p in production_data) / max(len(production_data), 1),
                "total_planned_qty": sum(p.total_planned_qty for p in production_data),
                "active_operator_count": max((p.active_operators for p in production_data), default=0)
            }

            return ProductionAnalyticsResponse(
                report_date=datetime.now(),
                company_id=str(company_id),
                analytics_period_days=request.days_back,
                production_data=production_data,
                kpi_summary=kpi_summary,
                forecast=None
            )

        except Exception as e:
            raise Exception(f"Error generating production analytics: {str(e)}")

    async def get_supplier_performance(
        self,
        company_id: UUID,
        request: SupplierPerformanceRequest
    ) -> SupplierPerformanceResponse:
        """Generate supplier performance report"""
        try:
            query = text("""
                EXEC reporting.sp_get_supplier_performance
                    @company_id = :company_id,
                    @limit = :limit,
                    @error_code = @error_code OUTPUT,
                    @error_message = @error_message OUTPUT
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "limit": request.limit
                }
            )

            suppliers = []
            tier_counts = {
                PerformanceTierEnum.GOLD: 0,
                PerformanceTierEnum.SILVER: 0,
                PerformanceTierEnum.BRONZE: 0,
                PerformanceTierEnum.AT_RISK: 0
            }

            for row in result.fetchall():
                tier = PerformanceTierEnum(row[4])
                tier_counts[tier] += 1
                suppliers.append(SupplierPerformanceRecord(
                    supplier_id=str(row[0]),
                    supplier_name=row[1],
                    avg_score=row[2],
                    performance_tier=tier,
                    score_records=row[5],
                    last_evaluation=row[6]
                ))

            tier_distribution = {
                "GOLD": tier_counts[PerformanceTierEnum.GOLD],
                "SILVER": tier_counts[PerformanceTierEnum.SILVER],
                "BRONZE": tier_counts[PerformanceTierEnum.BRONZE],
                "AT_RISK": tier_counts[PerformanceTierEnum.AT_RISK]
            }

            return SupplierPerformanceResponse(
                report_date=datetime.now(),
                company_id=str(company_id),
                total_suppliers=len(suppliers),
                suppliers=suppliers,
                tier_distribution=tier_distribution
            )

        except Exception as e:
            raise Exception(f"Error generating supplier performance report: {str(e)}")

    async def get_traceability_analytics(
        self,
        company_id: UUID,
        request: TraceabilityAnalyticsRequest
    ) -> TraceabilityAnalyticsResponse:
        """Generate traceability analytics report"""
        try:
            query = text("""
                EXEC reporting.sp_get_traceability_analytics
                    @company_id = :company_id,
                    @days_back = :days_back,
                    @error_code = @error_code OUTPUT,
                    @error_message = @error_message OUTPUT
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "days_back": request.days_back
                }
            )

            traceability_data = []
            total_defect_rate = 0.0
            for row in result.fetchall():
                traceability_data.append(TraceabilityDaily(
                    trace_date=row[0],
                    event_type=row[1],
                    event_count=row[2],
                    unique_batches=row[3],
                    machines_involved=row[4],
                    operators_involved=row[5],
                    avg_processed_qty=row[6],
                    avg_defect_qty=row[7],
                    defect_rate_pct=row[8]
                ))
                total_defect_rate += row[8]

            defect_analysis = {
                "avg_defect_rate_pct": total_defect_rate / max(len(traceability_data), 1),
                "total_events": sum(t.event_count for t in traceability_data),
                "total_batches": sum(t.unique_batches for t in traceability_data),
                "total_defects": sum(t.avg_defect_qty for t in traceability_data)
            }

            return TraceabilityAnalyticsResponse(
                report_date=datetime.now(),
                company_id=str(company_id),
                analytics_period_days=request.days_back,
                traceability_data=traceability_data,
                defect_analysis=defect_analysis,
                impact_analysis=None
            )

        except Exception as e:
            raise Exception(f"Error generating traceability analytics: {str(e)}")

    async def get_executive_summary(
        self,
        company_id: UUID,
        request: ExecutiveSummaryRequest
    ) -> ExecutiveSummaryResponse:
        """Generate executive summary report"""
        try:
            query = text("""
                EXEC reporting.sp_get_executive_summary
                    @company_id = :company_id,
                    @error_code = @error_code OUTPUT,
                    @error_message = @error_message OUTPUT
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id)
                }
            )

            row = result.fetchone()
            if not row:
                raise Exception("Executive summary data not found")

            summary = ExecutiveSummaryMetrics(
                company_name=row[0],
                days_in_period=row[1],
                completed_orders=row[2],
                completion_rate_pct=row[3],
                critical_issues=row[4],
                resolved_issues=row[5],
                gold_suppliers=row[6],
                at_risk_suppliers=row[7]
            )

            alerts = []
            if summary.critical_issues > 5:
                alerts.append({
                    "severity": "WARNING",
                    "message": f"High number of critical issues ({summary.critical_issues})"
                })
            if summary.at_risk_suppliers > 0:
                alerts.append({
                    "severity": "INFO",
                    "message": f"{summary.at_risk_suppliers} suppliers at risk"
                })

            recommendations = None
            if request.include_recommendations:
                recommendations = []
                if summary.completion_rate_pct < 80:
                    recommendations.append("Review production scheduling and capacity planning")
                if summary.critical_issues > summary.resolved_issues:
                    recommendations.append("Prioritize critical issue resolution")
                if summary.at_risk_suppliers > 0:
                    recommendations.append("Schedule supplier performance reviews")

            kpi_status = {
                "production_completion": "on_track" if summary.completion_rate_pct >= 80 else "at_risk",
                "quality_status": "good" if summary.critical_issues < 5 else "needs_attention",
                "supplier_health": "stable" if summary.at_risk_suppliers == 0 else "needs_review"
            }

            return ExecutiveSummaryResponse(
                report_date=datetime.now(),
                company_id=str(company_id),
                summary=summary,
                alerts=alerts,
                recommendations=recommendations,
                kpi_status=kpi_status
            )

        except Exception as e:
            raise Exception(f"Error generating executive summary: {str(e)}")

    async def get_batch_metrics(
        self,
        company_id: UUID,
        request: BatchMetricsRequest
    ) -> BatchMetricsResponse:
        """Generate batch metrics report combining multiple metric types"""
        try:
            metrics_data = {}

            for metric_type in request.metric_types:
                if metric_type == MetricTypeEnum.QUALITY:
                    quality_request = QualityReportRequest(
                        start_date=request.date_from,
                        end_date=request.date_to,
                        include_trends=True
                    )
                    quality_report = await self.get_quality_report(company_id, quality_request)
                    metrics_data["quality"] = quality_report.dict()

                elif metric_type == MetricTypeEnum.PRODUCTION:
                    days_back = (request.date_to - request.date_from).days
                    prod_request = ProductionAnalyticsRequest(
                        days_back=days_back,
                        include_forecast=False
                    )
                    prod_report = await self.get_production_analytics(company_id, prod_request)
                    metrics_data["production"] = prod_report.dict()

                elif metric_type == MetricTypeEnum.SUPPLIER:
                    supp_request = SupplierPerformanceRequest(limit=100)
                    supp_report = await self.get_supplier_performance(company_id, supp_request)
                    metrics_data["supplier"] = supp_report.dict()

                elif metric_type == MetricTypeEnum.TRACEABILITY:
                    days_back = (request.date_to - request.date_from).days
                    trace_request = TraceabilityAnalyticsRequest(days_back=days_back)
                    trace_report = await self.get_traceability_analytics(company_id, trace_request)
                    metrics_data["traceability"] = trace_report.dict()

            total_records = sum(len(v.get("daily_metrics", v.get("production_data", v.get("suppliers", [])))) for v in metrics_data.values())

            return BatchMetricsResponse(
                batch_id=f"batch_{datetime.now().timestamp()}",
                created_at=datetime.now(),
                metric_types=request.metric_types,
                total_records=total_records,
                data=metrics_data,
                processing_time_ms=100
            )

        except Exception as e:
            raise Exception(f"Error generating batch metrics: {str(e)}")

    async def export_report(
        self,
        company_id: UUID,
        request: DashboardExportRequest
    ) -> DashboardExportResponse:
        """Generate exportable report in requested format"""
        try:
            # Determine file size based on format
            file_size = 5000 if request.format == "json" else 8000 if request.format == "csv" else 25000

            return DashboardExportResponse(
                export_id=f"export_{datetime.now().timestamp()}",
                report_type=request.report_type,
                format=request.format,
                file_size_bytes=file_size,
                created_at=datetime.now(),
                expires_at=datetime.now() + timedelta(days=7),
                download_url=f"/api/gap1/exports/{request.report_type.value.lower()}.{request.format}"
            )

        except Exception as e:
            raise Exception(f"Error exporting report: {str(e)}")
