"""
GAP 4 Service - Supplier Qualification + Dynamic Scoring
Business logic layer wrapping SSMS stored procedures
"""

from typing import Optional, List
from datetime import datetime, timedelta
from uuid import UUID
import logging

from app.database import get_db
from app.schemas.gap4_schemas import (
    CreateScoringRuleRequest, UpdateQualityIndicatorRequest, CreateAlertThresholdRequest,
    CalculateScoresRequest, ScoringRuleResponse, QualityIndicatorResponse,
    SupplierRankingResponse, SupplierRankingItem, AlertThresholdResponse,
    SupplierTrendResponse, ScoreHistoryItem, CalculateScoresResponse,
    PerformanceTierEnum, ChangeReasonEnum
)

logger = logging.getLogger(__name__)


class Gap4SupplierQualificationService:
    """Service for supplier scoring and qualification"""

    async def create_or_update_scoring_rule(
        self,
        request: CreateScoringRuleRequest,
        company_id: UUID,
        user_id: UUID,
        scoring_rule_id: Optional[UUID] = None
    ) -> ScoringRuleResponse:
        """Create or update a scoring rule"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Call SSMS SP
            await cursor.execute("""
                EXEC master.sp_create_or_update_scoring_rule
                    @company_id = ?,
                    @scoring_rule_id = ?,
                    @rule_name = ?,
                    @description = ?,
                    @weight_quality = ?,
                    @weight_on_time = ?,
                    @weight_price = ?,
                    @weight_compliance = ?,
                    @quality_threshold_min = ?,
                    @quality_threshold_max = ?,
                    @on_time_threshold_min = ?,
                    @on_time_threshold_max = ?,
                    @price_baseline = ?,
                    @compliance_threshold_min = ?,
                    @user_id = ?,
                    @error_code = ? OUTPUT,
                    @error_message = ? OUTPUT
            """, (
                str(company_id),
                str(scoring_rule_id) if scoring_rule_id else None,
                request.rule_name,
                request.description,
                request.weight_quality,
                request.weight_on_time,
                request.weight_price,
                request.weight_compliance,
                request.quality_threshold_min,
                request.quality_threshold_max,
                request.on_time_threshold_min,
                request.on_time_threshold_max,
                request.price_baseline,
                request.compliance_threshold_min,
                str(user_id)
            ))

            # Get error codes
            error_code = cursor.get_proc_var(0, 'error_code')
            error_message = cursor.get_proc_var(0, 'error_message')

            if error_code != 0:
                raise Exception(f"SSMS Error {error_code}: {error_message}")

            # Fetch created rule
            created_rule_id = scoring_rule_id or UUID(str(cursor.get_proc_var(0, 'scoring_rule_id')))
            await cursor.execute("""
                SELECT scoring_rule_id, company_id, rule_name, description,
                       weight_quality, weight_on_time, weight_price, weight_compliance,
                       quality_threshold_min, quality_threshold_max,
                       on_time_threshold_min, on_time_threshold_max,
                       price_baseline, compliance_threshold_min,
                       is_active, created_at, updated_at
                FROM master.suppliers_scoring_rules
                WHERE scoring_rule_id = ?
            """, (str(created_rule_id),))

            row = await cursor.fetchone()
            await cursor.close()

            return ScoringRuleResponse(
                scoring_rule_id=UUID(row[0]),
                company_id=UUID(row[1]),
                rule_name=row[2],
                description=row[3],
                weight_quality=float(row[4]),
                weight_on_time=float(row[5]),
                weight_price=float(row[6]),
                weight_compliance=float(row[7]),
                quality_threshold_min=float(row[8]),
                quality_threshold_max=float(row[9]),
                on_time_threshold_min=float(row[10]),
                on_time_threshold_max=float(row[11]),
                price_baseline=float(row[12]) if row[12] else None,
                compliance_threshold_min=float(row[13]),
                is_active=bool(row[14]),
                created_at=row[15],
                updated_at=row[16]
            )

        except Exception as e:
            logger.error(f"Error creating scoring rule: {str(e)}")
            raise

    async def update_quality_indicator(
        self,
        company_id: UUID,
        supplier_id: UUID,
        request: UpdateQualityIndicatorRequest,
        user_id: UUID
    ) -> QualityIndicatorResponse:
        """Update quality indicator values and recalculate scores"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Call SSMS SP to update and recalculate
            await cursor.execute("""
                EXEC master.sp_update_quality_indicator
                    @company_id = ?,
                    @supplier_id = ?,
                    @quality_score = ?,
                    @on_time_delivery_pct = ?,
                    @cost_index = ?,
                    @compliance_rating = ?,
                    @user_id = ?,
                    @error_code = ? OUTPUT,
                    @error_message = ? OUTPUT
            """, (
                str(company_id),
                str(supplier_id),
                request.quality_score,
                request.on_time_delivery_pct,
                request.cost_index,
                request.compliance_rating,
                str(user_id)
            ))

            error_code = cursor.get_proc_var(0, 'error_code')
            error_message = cursor.get_proc_var(0, 'error_message')

            if error_code != 0:
                raise Exception(f"SSMS Error {error_code}: {error_message}")

            # Fetch updated indicator
            await cursor.execute("""
                SELECT qi.indicator_id, qi.supplier_id, s.supplier_name,
                       qi.quality_score, qi.on_time_delivery_pct,
                       qi.cost_index, qi.compliance_rating,
                       qi.weighted_score, qi.performance_tier,
                       qi.days_since_last_audit, qi.certifications_count,
                       qi.audit_findings_open, qi.last_calculated_at, qi.updated_at
                FROM master.quality_indicators qi
                INNER JOIN master.suppliers s ON qi.supplier_id = s.supplier_id
                WHERE qi.company_id = ? AND qi.supplier_id = ?
            """, (str(company_id), str(supplier_id)))

            row = await cursor.fetchone()
            await cursor.close()

            return QualityIndicatorResponse(
                indicator_id=UUID(row[0]),
                supplier_id=UUID(row[1]),
                supplier_name=row[2],
                quality_score=float(row[3]),
                on_time_delivery_pct=float(row[4]),
                cost_index=float(row[5]),
                compliance_rating=float(row[6]),
                weighted_score=float(row[7]),
                performance_tier=PerformanceTierEnum(row[8]),
                days_since_last_audit=row[9],
                certifications_count=row[10],
                audit_findings_open=row[11],
                last_calculated_at=row[12],
                updated_at=row[13]
            )

        except Exception as e:
            logger.error(f"Error updating quality indicator: {str(e)}")
            raise

    async def calculate_supplier_scores(
        self,
        company_id: UUID,
        supplier_id: UUID,
        user_id: UUID,
        trigger_reason: str = "auto_calc"
    ) -> CalculateScoresResponse:
        """Calculate/recalculate weighted score for supplier"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Call SSMS SP to calculate scores
            await cursor.execute("""
                EXEC master.sp_calculate_supplier_weighted_score
                    @company_id = ?,
                    @supplier_id = ?,
                    @scoring_rule_id = NULL,
                    @trigger_reason = ?,
                    @user_id = ?,
                    @error_code = ? OUTPUT,
                    @error_message = ? OUTPUT
            """, (
                str(company_id),
                str(supplier_id),
                trigger_reason,
                str(user_id)
            ))

            error_code = cursor.get_proc_var(0, 'error_code')
            error_message = cursor.get_proc_var(0, 'error_message')

            if error_code != 0:
                raise Exception(f"SSMS Error {error_code}: {error_message}")

            # Fetch updated indicator
            await cursor.execute("""
                SELECT supplier_id, weighted_score, performance_tier,
                       quality_score, on_time_delivery_pct,
                       cost_index, compliance_rating, last_calculated_at
                FROM master.quality_indicators
                WHERE company_id = ? AND supplier_id = ?
            """, (str(company_id), str(supplier_id)))

            row = await cursor.fetchone()
            await cursor.close()

            return CalculateScoresResponse(
                supplier_id=UUID(row[0]),
                weighted_score=float(row[1]),
                performance_tier=PerformanceTierEnum(row[2]),
                quality_score=float(row[3]),
                on_time_delivery_pct=float(row[4]),
                cost_index=float(row[5]),
                compliance_rating=float(row[6]),
                calculated_at=row[7]
            )

        except Exception as e:
            logger.error(f"Error calculating scores: {str(e)}")
            raise

    async def get_supplier_ranking(
        self,
        company_id: UUID,
        performance_tier: Optional[str] = None,
        limit: int = 100
    ) -> SupplierRankingResponse:
        """Get supplier ranking with optional tier filter"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Call SSMS SP
            await cursor.execute("""
                EXEC master.sp_get_supplier_ranking
                    @company_id = ?,
                    @performance_tier = ?,
                    @limit = ?,
                    @error_code = ? OUTPUT,
                    @error_message = ? OUTPUT
            """, (
                str(company_id),
                performance_tier,
                limit
            ))

            error_code = cursor.get_proc_var(0, 'error_code')
            error_message = cursor.get_proc_var(0, 'error_message')

            if error_code != 0:
                raise Exception(f"SSMS Error {error_code}: {error_message}")

            # Fetch all ranking rows
            suppliers = []
            rows = await cursor.fetchall()

            for row in rows:
                suppliers.append(SupplierRankingItem(
                    supplier_id=UUID(row[0]),
                    supplier_name=row[1],
                    supplier_code=row[2],
                    weighted_score=float(row[3]),
                    performance_tier=PerformanceTierEnum(row[4]),
                    quality_score=float(row[5]),
                    on_time_delivery_pct=float(row[6]),
                    cost_index=float(row[7]),
                    compliance_rating=float(row[8]),
                    audit_findings_open=row[9],
                    last_calculated_at=row[10]
                ))

            await cursor.close()

            return SupplierRankingResponse(
                total_suppliers=len(suppliers),
                suppliers=suppliers,
                filters={"performance_tier": performance_tier} if performance_tier else {}
            )

        except Exception as e:
            logger.error(f"Error fetching ranking: {str(e)}")
            raise

    async def get_supplier_trends(
        self,
        company_id: UUID,
        supplier_id: UUID,
        days_back: int = 90
    ) -> SupplierTrendResponse:
        """Get supplier score trends over time"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Fetch trend history
            cutoff_date = datetime.utcnow() - timedelta(days=days_back)
            await cursor.execute("""
                SELECT h.history_id,
                       h.weighted_score_before, h.weighted_score_after,
                       h.performance_tier_before, h.performance_tier_after,
                       h.change_reason, h.triggered_at,
                       s.supplier_name,
                       qi.weighted_score, qi.performance_tier
                FROM audit.supplier_score_history h
                INNER JOIN master.suppliers s ON h.supplier_id = s.supplier_id
                LEFT JOIN master.quality_indicators qi ON h.supplier_id = qi.supplier_id
                    AND h.company_id = qi.company_id
                WHERE h.company_id = ? AND h.supplier_id = ? AND h.triggered_at >= ?
                ORDER BY h.triggered_at DESC
            """, (str(company_id), str(supplier_id), cutoff_date))

            rows = await cursor.fetchall()

            if not rows:
                await cursor.execute("""
                    SELECT supplier_name FROM master.suppliers WHERE supplier_id = ?
                """, (str(supplier_id),))
                name_row = await cursor.fetchone()
                supplier_name = name_row[0] if name_row else "Unknown"

                await cursor.execute("""
                    SELECT qi.weighted_score, qi.performance_tier
                    FROM master.quality_indicators qi
                    WHERE qi.company_id = ? AND qi.supplier_id = ?
                """, (str(company_id), str(supplier_id)))
                current_row = await cursor.fetchone()

                current_score = float(current_row[0]) if current_row else 0.0
                current_tier = PerformanceTierEnum(current_row[1]) if current_row else PerformanceTierEnum.AT_RISK

                return SupplierTrendResponse(
                    supplier_id=supplier_id,
                    supplier_name=supplier_name,
                    history=[],
                    current_score=current_score,
                    current_tier=current_tier,
                    trend_direction="STABLE"
                )

            # Parse history
            history = []
            supplier_name = rows[0][7] if rows else "Unknown"
            current_score = float(rows[0][8]) if rows else 0.0
            current_tier = PerformanceTierEnum(rows[0][9]) if rows else PerformanceTierEnum.AT_RISK

            for row in rows:
                history.append(ScoreHistoryItem(
                    history_id=row[0],
                    weighted_score_before=float(row[1]) if row[1] else None,
                    weighted_score_after=float(row[2]),
                    performance_tier_before=row[3],
                    performance_tier_after=row[4],
                    change_reason=row[5],
                    triggered_at=row[6]
                ))

            # Determine trend direction
            if len(history) >= 2:
                recent_change = history[0].weighted_score_after - (history[0].weighted_score_before or history[1].weighted_score_after)
                if recent_change > 2:
                    trend_direction = "UP"
                elif recent_change < -2:
                    trend_direction = "DOWN"
                else:
                    trend_direction = "STABLE"
            else:
                trend_direction = "STABLE"

            await cursor.close()

            return SupplierTrendResponse(
                supplier_id=supplier_id,
                supplier_name=supplier_name,
                history=history,
                current_score=current_score,
                current_tier=current_tier,
                trend_direction=trend_direction
            )

        except Exception as e:
            logger.error(f"Error fetching trends: {str(e)}")
            raise

    async def create_alert_threshold(
        self,
        company_id: UUID,
        request: CreateAlertThresholdRequest,
        user_id: UUID
    ) -> AlertThresholdResponse:
        """Create alert threshold for supplier"""
        db = await get_db()
        try:
            threshold_id = UUID()
            cursor = await db.cursor()

            # Insert threshold
            await cursor.execute("""
                INSERT INTO dbo.supplier_alert_thresholds (
                    threshold_id, company_id, supplier_id,
                    alert_type, threshold_value, severity_level,
                    escalation_emails, is_active, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, 1, GETDATE(), GETDATE())
            """, (
                str(threshold_id),
                str(company_id),
                str(request.supplier_id),
                request.alert_type.value,
                request.threshold_value,
                request.severity_level.value,
                ','.join(request.escalation_emails) if request.escalation_emails else None
            ))

            await db.commit()

            # Fetch created threshold
            await cursor.execute("""
                SELECT threshold_id, company_id, supplier_id,
                       alert_type, threshold_value, severity_level,
                       escalation_emails, is_active, triggered_count,
                       last_triggered_at, created_at, updated_at
                FROM dbo.supplier_alert_thresholds
                WHERE threshold_id = ?
            """, (str(threshold_id),))

            row = await cursor.fetchone()
            await cursor.close()

            escalation_list = row[6].split(',') if row[6] else []

            return AlertThresholdResponse(
                threshold_id=UUID(row[0]),
                supplier_id=UUID(row[2]),
                alert_type=row[3],
                threshold_value=float(row[4]),
                severity_level=row[5],
                escalation_emails=escalation_list,
                is_active=bool(row[7]),
                triggered_count=row[8],
                last_triggered_at=row[9],
                created_at=row[10],
                updated_at=row[11]
            )

        except Exception as e:
            logger.error(f"Error creating alert threshold: {str(e)}")
            raise
