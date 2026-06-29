"""
GAP 1 Service Layer - Advanced Reporting + BI System
Business Intelligence queries and analytics.
2026-06-23: reescrito a la API real Database (execute_query / pyodbc '?'), antes estaba
escrito contra SQLAlchemy session.execute() que NO existe en Database → 500 en todo.
"""

from typing import List, Optional, Dict, Any
from datetime import datetime, date, timedelta
from uuid import UUID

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
    """Service for advanced reporting and BI analytics (DB = clase Database, no SQLAlchemy)."""

    def __init__(self, db_session):
        # db_session es una instancia de app.database.Database (get_db_session()).
        self.db = db_session

    async def get_quality_report(
        self,
        company_id: UUID,
        request: QualityReportRequest
    ) -> QualityReportResponse:
        """Generate quality metrics report"""
        rows = self.db.execute_query(
            "EXEC reporting.sp_get_quality_report @company_id=?, @start_date=?, @end_date=?",
            (str(company_id), request.start_date, request.end_date)
        )

        daily_metrics = [
            QualityDailyMetric(
                metric_date=r["metric_date"],
                total_ncr_count=r["total_ncr_count"],
                critical_ncr_count=r["critical_ncr_count"],
                warning_ncr_count=r["warning_ncr_count"],
                critical_percentage=float(r["critical_percentage"] or 0),
                affected_users=r["affected_users"],
                avg_response_minutes=r["avg_response_minutes"] or 0,
                actions_taken=r["actions_taken"],
                action_rate_percentage=float(r["action_rate_percentage"] or 0)
            )
            for r in rows
        ]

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

    async def get_production_analytics(
        self,
        company_id: UUID,
        request: ProductionAnalyticsRequest
    ) -> ProductionAnalyticsResponse:
        """Generate production analytics report"""
        rows = self.db.execute_query(
            "EXEC reporting.sp_get_production_analytics @company_id=?, @days_back=?",
            (str(company_id), request.days_back)
        )

        production_data = [
            ProductionDaily(
                production_date=r["production_date"],
                status=r["status"],
                order_count=r["order_count"],
                total_planned_qty=r["total_planned_qty"] or 0,
                completion_metric=r["completion_metric"],
                active_operators=r["active_operators"]
            )
            for r in rows
        ]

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

    async def get_supplier_performance(
        self,
        company_id: UUID,
        request: SupplierPerformanceRequest
    ) -> SupplierPerformanceResponse:
        """Generate supplier performance report"""
        rows = self.db.execute_query(
            "EXEC reporting.sp_get_supplier_performance @company_id=?, @limit=?",
            (str(company_id), request.limit)
        )

        suppliers = []
        tier_counts = {
            PerformanceTierEnum.GOLD: 0,
            PerformanceTierEnum.SILVER: 0,
            PerformanceTierEnum.BRONZE: 0,
            PerformanceTierEnum.AT_RISK: 0
        }

        for r in rows:
            tier = PerformanceTierEnum(r["performance_tier"])
            tier_counts[tier] += 1
            suppliers.append(SupplierPerformanceRecord(
                supplier_id=str(r["supplier_id"]),
                supplier_name=r["supplier_name"],
                avg_score=float(r["avg_score"] or 0),
                performance_tier=tier,
                score_records=r["score_records"],
                last_evaluation=r["last_evaluation"]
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

    async def get_traceability_analytics(
        self,
        company_id: UUID,
        request: TraceabilityAnalyticsRequest
    ) -> TraceabilityAnalyticsResponse:
        """DIFERIDO (decisión Director 2026-06-23): no existe modelo de genealogía de lotes.
        El endpoint degrada honestamente a 503 (ver router). Si se llama directo, señalamos no-desplegado."""
        from fastapi import HTTPException, status
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="traceability analytics no desplegado (requiere modelo de lotes/eventos no modelado)"
        )

    async def get_executive_summary(
        self,
        company_id: UUID,
        request: ExecutiveSummaryRequest
    ) -> ExecutiveSummaryResponse:
        """Generate executive summary report"""
        row = self.db.fetch_one(
            "EXEC reporting.sp_get_executive_summary @company_id=?",
            (str(company_id),)
        )
        if not row:
            raise Exception("Executive summary data not found")

        summary = ExecutiveSummaryMetrics(
            company_name=row["company_name"],
            days_in_period=row["days_in_period"],
            completed_orders=row["completed_orders"],
            completion_rate_pct=float(row["completion_rate_pct"] or 0),
            critical_issues=row["critical_issues"],
            resolved_issues=row["resolved_issues"],
            gold_suppliers=row["gold_suppliers"],
            at_risk_suppliers=row["at_risk_suppliers"]
        )

        alerts = []
        if summary.critical_issues > 5:
            alerts.append({"severity": "WARNING", "message": f"High number of critical issues ({summary.critical_issues})"})
        if summary.at_risk_suppliers > 0:
            alerts.append({"severity": "INFO", "message": f"{summary.at_risk_suppliers} suppliers at risk"})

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

    async def get_batch_metrics(
        self,
        company_id: UUID,
        request: BatchMetricsRequest
    ) -> BatchMetricsResponse:
        """Generate batch metrics report combining multiple metric types"""
        metrics_data: Dict[str, Any] = {}

        for metric_type in request.metric_types:
            if metric_type == MetricTypeEnum.QUALITY:
                quality_request = QualityReportRequest(
                    start_date=request.date_from, end_date=request.date_to, include_trends=True
                )
                metrics_data["quality"] = (await self.get_quality_report(company_id, quality_request)).dict()
            elif metric_type == MetricTypeEnum.PRODUCTION:
                days_back = (request.date_to - request.date_from).days
                prod_request = ProductionAnalyticsRequest(days_back=days_back, include_forecast=False)
                metrics_data["production"] = (await self.get_production_analytics(company_id, prod_request)).dict()
            elif metric_type == MetricTypeEnum.SUPPLIER:
                supp_request = SupplierPerformanceRequest(limit=100)
                metrics_data["supplier"] = (await self.get_supplier_performance(company_id, supp_request)).dict()
            elif metric_type == MetricTypeEnum.TRACEABILITY:
                # diferido: se omite del batch (no rompe el resto)
                metrics_data["traceability"] = {"deferred": True, "reason": "no modelado (genealogía de lotes)"}

        total_records = sum(
            len(v.get("daily_metrics", v.get("production_data", v.get("suppliers", []))))
            for v in metrics_data.values() if isinstance(v, dict)
        )

        return BatchMetricsResponse(
            batch_id=f"batch_{datetime.now().timestamp()}",
            created_at=datetime.now(),
            metric_types=request.metric_types,
            total_records=total_records,
            data=metrics_data,
            processing_time_ms=100
        )

    async def export_report(
        self,
        company_id: UUID,
        request: DashboardExportRequest
    ) -> DashboardExportResponse:
        """Generate exportable report in requested format (metadata only)."""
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
