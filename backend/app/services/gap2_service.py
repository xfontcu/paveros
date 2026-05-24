"""
GAP 2 Service Layer - Smart Notifications + Alerts System
Business logic for notification creation, delivery, and management
"""

from typing import Optional, List
from datetime import datetime, timedelta
from uuid import UUID
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import text

from app.schemas.gap2_schemas import (
    CreateNotificationRequest,
    CreateAlertSubscriptionRequest,
    MarkNotificationReadRequest,
    SendNotificationRequest,
    NotificationResponse,
    AlertSubscriptionResponse,
    NotificationListResponse,
    ActiveAlertsResponse,
    NotificationDeliveryResponse,
    SendNotificationResponse,
    BatchNotificationsResponse,
    AlertTypeEnum,
    SeverityEnum,
    DeliveryStatusEnum,
    DeliveryChannelEnum
)


class Gap2NotificationService:
    """Service for notification and alert management with multi-channel delivery"""

    def __init__(self, db_session: AsyncSession):
        self.db_session = db_session

    async def create_notification(
        self,
        company_id: UUID,
        request: CreateNotificationRequest,
        user_id: UUID
    ) -> NotificationResponse:
        """Create a new notification via stored procedure"""
        try:
            query = text("""
                EXEC communication.sp_create_notification
                    @company_id = :company_id,
                    @recipient_user_id = :recipient_user_id,
                    @alert_type = :alert_type,
                    @severity = :severity,
                    @title = :title,
                    @message = :message,
                    @source_table = :source_table,
                    @source_record_id = :source_record_id,
                    @action_url = :action_url,
                    @user_id = :user_id,
                    @notification_id = @notification_id OUTPUT,
                    @error_code = @error_code OUTPUT,
                    @error_message = @error_message OUTPUT
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "recipient_user_id": str(request.recipient_user_id),
                    "alert_type": request.alert_type.value,
                    "severity": request.severity.value,
                    "title": request.title,
                    "message": request.message,
                    "source_table": request.source_table,
                    "source_record_id": request.source_record_id,
                    "action_url": request.action_url,
                    "user_id": str(user_id)
                }
            )

            await self.db_session.commit()

            # Fetch created notification
            notification = await self.get_notification(
                company_id,
                result.scalar()
            )

            return notification

        except Exception as e:
            await self.db_session.rollback()
            raise Exception(f"Error creating notification: {str(e)}")

    async def create_alert_subscription(
        self,
        company_id: UUID,
        user_id: UUID,
        request: CreateAlertSubscriptionRequest
    ) -> AlertSubscriptionResponse:
        """Create or update alert subscription via stored procedure"""
        try:
            query = text("""
                EXEC communication.sp_create_alert_subscription
                    @company_id = :company_id,
                    @user_id = :user_id,
                    @alert_type = :alert_type,
                    @notify_via_app = :notify_via_app,
                    @notify_via_email = :notify_via_email,
                    @min_severity = :min_severity,
                    @escalate_after_minutes = :escalate_after_minutes,
                    @error_code = @error_code OUTPUT,
                    @error_message = @error_message OUTPUT
            """)

            await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "alert_type": request.alert_type.value,
                    "notify_via_app": request.notify_via_app,
                    "notify_via_email": request.notify_via_email,
                    "min_severity": request.min_severity.value if request.min_severity else None,
                    "escalate_after_minutes": request.escalate_after_minutes
                }
            )

            await self.db_session.commit()

            # Fetch subscription
            subscription = await self.get_alert_subscription(
                company_id,
                user_id,
                request.alert_type
            )

            return subscription

        except Exception as e:
            await self.db_session.rollback()
            raise Exception(f"Error creating alert subscription: {str(e)}")

    async def get_user_notifications(
        self,
        company_id: UUID,
        user_id: UUID,
        delivery_status: Optional[str] = None,
        limit: int = 100
    ) -> NotificationListResponse:
        """Get user notifications via stored procedure"""
        try:
            query = text("""
                EXEC communication.sp_get_user_notifications
                    @company_id = :company_id,
                    @user_id = :user_id,
                    @delivery_status = :delivery_status,
                    @limit = :limit,
                    @error_code = @error_code OUTPUT,
                    @error_message = @error_message OUTPUT
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "delivery_status": delivery_status,
                    "limit": limit
                }
            )

            notifications = []
            for row in result.fetchall():
                notifications.append(NotificationResponse(
                    notification_id=row[0],
                    alert_type=AlertTypeEnum(row[1]),
                    severity=SeverityEnum(row[2]),
                    title=row[3],
                    message=row[4],
                    delivery_status=DeliveryStatusEnum(row[5]),
                    created_at=row[6],
                    read_at=row[7],
                    delivered_at=row[8],
                    action_url=row[9],
                    action_taken=row[10],
                    age_minutes=None
                ))

            unread_count = sum(1 for n in notifications if n.delivery_status == DeliveryStatusEnum.PENDING)

            return NotificationListResponse(
                total_count=len(notifications),
                unread_count=unread_count,
                notifications=notifications
            )

        except Exception as e:
            raise Exception(f"Error fetching notifications: {str(e)}")

    async def mark_notification_read(
        self,
        company_id: UUID,
        user_id: UUID,
        notification_id: int
    ) -> NotificationResponse:
        """Mark notification as read"""
        try:
            query = text("""
                UPDATE communication.notifications
                SET delivery_status = 'READ',
                    read_at = GETDATE()
                WHERE notification_id = :notification_id
                  AND recipient_user_id = :user_id
                  AND company_id = :company_id
            """)

            await self.db_session.execute(
                query,
                {
                    "notification_id": notification_id,
                    "user_id": str(user_id),
                    "company_id": str(company_id)
                }
            )

            await self.db_session.commit()

            notification = await self.get_notification(company_id, notification_id)
            return notification

        except Exception as e:
            await self.db_session.rollback()
            raise Exception(f"Error marking notification as read: {str(e)}")

    async def get_notification(
        self,
        company_id: UUID,
        notification_id: int
    ) -> NotificationResponse:
        """Get a single notification by ID"""
        try:
            query = text("""
                SELECT
                    notification_id, alert_type, severity, title, message,
                    delivery_status, created_at, read_at, delivered_at,
                    action_url, action_taken,
                    DATEDIFF(MINUTE, created_at, GETDATE()) as age_minutes
                FROM communication.notifications
                WHERE notification_id = :notification_id
                  AND company_id = :company_id
            """)

            result = await self.db_session.execute(
                query,
                {
                    "notification_id": notification_id,
                    "company_id": str(company_id)
                }
            )

            row = result.fetchone()
            if not row:
                raise Exception("Notification not found")

            return NotificationResponse(
                notification_id=row[0],
                alert_type=AlertTypeEnum(row[1]),
                severity=SeverityEnum(row[2]),
                title=row[3],
                message=row[4],
                delivery_status=DeliveryStatusEnum(row[5]),
                created_at=row[6],
                read_at=row[7],
                delivered_at=row[8],
                action_url=row[9],
                action_taken=row[10],
                age_minutes=row[11]
            )

        except Exception as e:
            raise Exception(f"Error fetching notification: {str(e)}")

    async def get_alert_subscription(
        self,
        company_id: UUID,
        user_id: UUID,
        alert_type: AlertTypeEnum
    ) -> AlertSubscriptionResponse:
        """Get alert subscription"""
        try:
            query = text("""
                SELECT
                    subscription_id, alert_type, is_enabled,
                    notify_via_app, notify_via_email, notify_via_sms,
                    min_severity, escalate_after_minutes,
                    created_at, updated_at
                FROM communication.alert_subscriptions
                WHERE company_id = :company_id
                  AND user_id = :user_id
                  AND alert_type = :alert_type
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "alert_type": alert_type.value
                }
            )

            row = result.fetchone()
            if not row:
                raise Exception("Alert subscription not found")

            return AlertSubscriptionResponse(
                subscription_id=row[0],
                alert_type=AlertTypeEnum(row[1]),
                is_enabled=row[2],
                notify_via_app=row[3],
                notify_via_email=row[4],
                notify_via_sms=row[5],
                min_severity=SeverityEnum(row[6]) if row[6] else None,
                escalate_after_minutes=row[7],
                created_at=row[8],
                updated_at=row[9]
            )

        except Exception as e:
            raise Exception(f"Error fetching alert subscription: {str(e)}")

    async def send_notification_batch(
        self,
        company_id: UUID,
        request: SendNotificationRequest
    ) -> SendNotificationResponse:
        """Queue notification for delivery across multiple channels"""
        try:
            # Insert delivery records for each channel
            for channel in request.delivery_channels:
                query = text("""
                    INSERT INTO communication.notification_delivery (
                        company_id, notification_id, delivery_channel,
                        recipient, delivery_attempts, max_attempts,
                        delivery_status, created_at
                    ) VALUES (
                        :company_id, :notification_id, :delivery_channel,
                        :recipient, 0, 3, 'QUEUED', GETDATE()
                    )
                """)

                recipient = request.recipient_override or "default"
                await self.db_session.execute(
                    query,
                    {
                        "company_id": str(company_id),
                        "notification_id": request.notification_id,
                        "delivery_channel": channel.value,
                        "recipient": recipient
                    }
                )

            # Update notification delivery_status to DELIVERED
            update_query = text("""
                UPDATE communication.notifications
                SET delivery_status = 'DELIVERED',
                    delivered_at = GETDATE()
                WHERE notification_id = :notification_id
                  AND company_id = :company_id
            """)

            await self.db_session.execute(
                update_query,
                {
                    "notification_id": request.notification_id,
                    "company_id": str(company_id)
                }
            )

            await self.db_session.commit()

            return SendNotificationResponse(
                notification_id=request.notification_id,
                channels_queued=request.delivery_channels,
                message="Notification queued for delivery"
            )

        except Exception as e:
            await self.db_session.rollback()
            raise Exception(f"Error sending notification batch: {str(e)}")

    async def get_active_alerts(
        self,
        company_id: UUID,
        user_id: UUID
    ) -> List[ActiveAlertsResponse]:
        """Get active (unread/pending) alerts with escalation status"""
        try:
            query = text("""
                SELECT
                    n.notification_id, n.alert_type, n.severity, n.title, n.message,
                    n.created_at, DATEDIFF(MINUTE, n.created_at, GETDATE()) as age_minutes,
                    n.delivery_status,
                    CASE WHEN DATEDIFF(MINUTE, n.created_at, GETDATE()) >
                         ISNULL(asub.escalate_after_minutes, 60)
                         AND n.delivery_status NOT IN ('READ', 'DISMISSED')
                         THEN 1 ELSE 0 END as should_escalate,
                    u.user_fullname
                FROM communication.v_active_alerts v
                INNER JOIN communication.notifications n ON v.notification_id = n.notification_id
                LEFT JOIN dome_iam.users u ON n.created_by = u.user_id
                LEFT JOIN communication.alert_subscriptions asub
                    ON n.company_id = asub.company_id
                    AND n.recipient_user_id = asub.user_id
                    AND n.alert_type = asub.alert_type
                WHERE n.company_id = :company_id
                  AND n.recipient_user_id = :user_id
                ORDER BY n.created_at DESC
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id)
                }
            )

            alerts = []
            for row in result.fetchall():
                alerts.append(ActiveAlertsResponse(
                    notification_id=row[0],
                    alert_type=AlertTypeEnum(row[1]),
                    severity=SeverityEnum(row[2]),
                    title=row[3],
                    message=row[4],
                    created_at=row[5],
                    age_minutes=row[6],
                    delivery_status=DeliveryStatusEnum(row[7]),
                    should_escalate=row[8],
                    recipient_name=row[9]
                ))

            return alerts

        except Exception as e:
            raise Exception(f"Error fetching active alerts: {str(e)}")

    async def get_delivery_status(
        self,
        company_id: UUID,
        notification_id: int
    ) -> List[NotificationDeliveryResponse]:
        """Get delivery status for a notification across all channels"""
        try:
            query = text("""
                SELECT
                    delivery_id, notification_id, delivery_channel, recipient,
                    delivery_status, delivery_attempts, last_attempt_at, error_message
                FROM communication.notification_delivery
                WHERE notification_id = :notification_id
                  AND company_id = :company_id
                ORDER BY created_at DESC
            """)

            result = await self.db_session.execute(
                query,
                {
                    "notification_id": notification_id,
                    "company_id": str(company_id)
                }
            )

            deliveries = []
            for row in result.fetchall():
                deliveries.append(NotificationDeliveryResponse(
                    delivery_id=row[0],
                    notification_id=row[1],
                    delivery_channel=DeliveryChannelEnum(row[2]),
                    recipient=row[3],
                    delivery_status=row[4],
                    delivery_attempts=row[5],
                    last_attempt_at=row[6],
                    error_message=row[7]
                ))

            return deliveries

        except Exception as e:
            raise Exception(f"Error fetching delivery status: {str(e)}")

    async def batch_send_notifications(
        self,
        company_id: UUID,
        alert_type: AlertTypeEnum,
        title: str,
        message: str,
        user_id: UUID
    ) -> BatchNotificationsResponse:
        """Send notification to all users subscribed to an alert type"""
        try:
            # Get all subscribed users
            query = text("""
                SELECT user_id FROM communication.alert_subscriptions
                WHERE company_id = :company_id
                  AND alert_type = :alert_type
                  AND is_enabled = 1
            """)

            result = await self.db_session.execute(
                query,
                {
                    "company_id": str(company_id),
                    "alert_type": alert_type.value
                }
            )

            subscribed_users = [row[0] for row in result.fetchall()]
            sent_count = 0
            failed_count = 0

            for recipient_id in subscribed_users:
                try:
                    request = CreateNotificationRequest(
                        recipient_user_id=UUID(recipient_id),
                        alert_type=alert_type,
                        severity=SeverityEnum.INFO,
                        title=title,
                        message=message
                    )
                    await self.create_notification(company_id, request, user_id)
                    sent_count += 1
                except Exception:
                    failed_count += 1

            return BatchNotificationsResponse(
                sent_count=sent_count,
                failed_count=failed_count,
                total_count=len(subscribed_users),
                message=f"Batch notification sent to {sent_count} users"
            )

        except Exception as e:
            raise Exception(f"Error batch sending notifications: {str(e)}")
