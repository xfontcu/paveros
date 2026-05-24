"""
GAP 2 API Routes - Smart Notifications + Alerts System
Real-time notification engine with escalation and multi-channel delivery
"""

from fastapi import APIRouter, Depends, HTTPException, WebSocket, WebSocketDisconnect
from typing import List, Optional
from uuid import UUID
from datetime import datetime

from app.config import get_db_session
from app.api.auth import get_current_user
from app.schemas.gap2_schemas import (
    CreateNotificationRequest,
    CreateAlertSubscriptionRequest,
    MarkNotificationReadRequest,
    SendNotificationRequest,
    NotificationResponse,
    AlertSubscriptionResponse,
    NotificationListResponse,
    ActiveAlertsResponse,
    SendNotificationResponse,
    BatchNotificationsResponse,
    AlertTypeEnum,
    SeverityEnum
)
from app.services.gap2_service import Gap2NotificationService


router = APIRouter(prefix="/gap2", tags=["gap2-notifications"])


# ============================================================================
# ENDPOINT 1: Create Notification
# ============================================================================
@router.post(
    "/notifications",
    response_model=NotificationResponse,
    summary="Create a new notification",
    description="Create a notification with alert type, severity, and optional action URL"
)
async def create_notification(
    request: CreateNotificationRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Create a new notification for a recipient.

    **Compliance**: IATF 16949 8.5.1 (alerts), ISO 9001 8.6.2 (communication)

    **Rate Limit**: 50 req/min

    **Returns**: Created notification object
    """
    try:
        service = Gap2NotificationService(db_session)

        notification = await service.create_notification(
            company_id=current_user.company_id,
            request=request,
            user_id=current_user.user_id
        )

        return notification

    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


# ============================================================================
# ENDPOINT 2: Create or Update Alert Subscription
# ============================================================================
@router.post(
    "/subscriptions",
    response_model=AlertSubscriptionResponse,
    summary="Create or update alert subscription",
    description="Create/update user subscription to an alert type with delivery preferences"
)
async def create_alert_subscription(
    request: CreateAlertSubscriptionRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Create or update alert subscription preferences.

    **Features**:
    - Channel selection (APP, EMAIL, SMS)
    - Minimum severity filtering
    - Escalation timing (5-1440 minutes)
    - Quiet hours support

    **Rate Limit**: 50 req/min

    **Returns**: Alert subscription object
    """
    try:
        service = Gap2NotificationService(db_session)

        subscription = await service.create_alert_subscription(
            company_id=current_user.company_id,
            user_id=current_user.user_id,
            request=request
        )

        return subscription

    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


# ============================================================================
# ENDPOINT 3: Get User Notifications
# ============================================================================
@router.get(
    "/notifications",
    response_model=NotificationListResponse,
    summary="Get user notifications",
    description="Retrieve paginated list of notifications for current user"
)
async def get_user_notifications(
    status: Optional[str] = None,
    limit: int = 100,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Get paginated notifications for current user.

    **Parameters**:
    - status: Filter by delivery status (PENDING, DELIVERED, READ, FAILED, DISMISSED)
    - limit: Number of notifications to return (default 100, max 500)

    **Rate Limit**: 200 req/min

    **Returns**: List of notifications with total and unread counts
    """
    try:
        service = Gap2NotificationService(db_session)

        notifications = await service.get_user_notifications(
            company_id=current_user.company_id,
            user_id=current_user.user_id,
            delivery_status=status,
            limit=min(limit, 500)
        )

        return notifications

    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


# ============================================================================
# ENDPOINT 4: Mark Notification as Read
# ============================================================================
@router.post(
    "/notifications/{notification_id}/read",
    response_model=NotificationResponse,
    summary="Mark notification as read",
    description="Update notification status to READ and set read timestamp"
)
async def mark_notification_read(
    notification_id: int,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Mark a notification as read.

    **Parameters**:
    - notification_id: ID of notification to mark as read

    **Rate Limit**: 100 req/min

    **Returns**: Updated notification object
    """
    try:
        service = Gap2NotificationService(db_session)

        notification = await service.mark_notification_read(
            company_id=current_user.company_id,
            user_id=current_user.user_id,
            notification_id=notification_id
        )

        return notification

    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


# ============================================================================
# ENDPOINT 5: Get Active Alerts
# ============================================================================
@router.get(
    "/active-alerts",
    response_model=List[ActiveAlertsResponse],
    summary="Get active alerts with escalation status",
    description="Retrieve unread/pending alerts that may require escalation"
)
async def get_active_alerts(
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Get all active alerts (unread/pending) with escalation indicators.

    **Features**:
    - Auto-escalation detection (if age > subscription.escalate_after_minutes)
    - Filters by current user
    - Sorted by recency

    **Rate Limit**: 200 req/min

    **Returns**: List of active alert objects with escalation flags
    """
    try:
        service = Gap2NotificationService(db_session)

        alerts = await service.get_active_alerts(
            company_id=current_user.company_id,
            user_id=current_user.user_id
        )

        return alerts

    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


# ============================================================================
# ENDPOINT 6: Send Notification Batch
# ============================================================================
@router.post(
    "/send-batch",
    response_model=BatchNotificationsResponse,
    summary="Send notification to all subscribed users",
    description="Queue notification to all users subscribed to an alert type"
)
async def send_notification_batch(
    alert_type: AlertTypeEnum,
    title: str,
    message: str,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Send a notification to all users subscribed to an alert type.

    **Parameters**:
    - alert_type: Alert type to target (QUALITY_ALERT, PRODUCTION_ALERT, etc)
    - title: Notification title (max 255 chars)
    - message: Notification message (max 1000 chars)

    **Rate Limit**: 20 req/min (admin only)

    **Returns**: Batch send result with sent/failed counts
    """
    try:
        # Check admin privileges (level 3+)
        if not hasattr(current_user, 'security_level') or current_user.security_level < 3:
            raise HTTPException(status_code=403, detail="Admin access required")

        service = Gap2NotificationService(db_session)

        result = await service.batch_send_notifications(
            company_id=current_user.company_id,
            alert_type=alert_type,
            title=title,
            message=message,
            user_id=current_user.user_id
        )

        return result

    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


# ============================================================================
# ENDPOINT 7: WebSocket Real-Time Notifications
# ============================================================================
class ConnectionManager:
    def __init__(self):
        self.active_connections: dict = {}

    async def connect(self, websocket: WebSocket, user_id: str):
        await websocket.accept()
        if user_id not in self.active_connections:
            self.active_connections[user_id] = []
        self.active_connections[user_id].append(websocket)

    def disconnect(self, user_id: str, websocket: WebSocket):
        if user_id in self.active_connections:
            self.active_connections[user_id].remove(websocket)
            if not self.active_connections[user_id]:
                del self.active_connections[user_id]

    async def broadcast_to_user(self, user_id: str, message: dict):
        if user_id in self.active_connections:
            for connection in self.active_connections[user_id]:
                try:
                    await connection.send_json(message)
                except Exception:
                    pass


manager = ConnectionManager()


@router.websocket("/ws/notifications/{user_id}")
async def websocket_notifications(websocket: WebSocket, user_id: str):
    """
    WebSocket endpoint for real-time notifications.

    **Connection**:
    - URL: ws://localhost:8012/api/gap2/ws/notifications/{user_id}
    - Auth: WebSocket connection requires user context

    **Message Format**:
    ```json
    {
        "type": "notification",
        "notification_id": 12345,
        "alert_type": "QUALITY_ALERT",
        "severity": "CRITICAL",
        "title": "...",
        "message": "...",
        "created_at": "2026-05-09T14:30:00",
        "action_url": "/quality/ncr/NCR-2026-045"
    }
    ```

    **Features**:
    - Real-time push notifications
    - Automatic reconnection handling
    - Keep-alive ping/pong
    """
    await manager.connect(websocket, user_id)
    try:
        while True:
            data = await websocket.receive_text()
            # Echo back or handle heartbeat
            if data == "ping":
                await websocket.send_text("pong")
    except WebSocketDisconnect:
        manager.disconnect(user_id, websocket)
    except Exception as e:
        manager.disconnect(user_id, websocket)


# ============================================================================
# NOTIFICATION BROADCAST HELPER (for internal use)
# ============================================================================
async def broadcast_notification(user_id: str, notification: NotificationResponse):
    """Internal helper to broadcast notification via WebSocket"""
    message = {
        "type": "notification",
        "notification_id": notification.notification_id,
        "alert_type": notification.alert_type.value,
        "severity": notification.severity.value,
        "title": notification.title,
        "message": notification.message,
        "created_at": notification.created_at.isoformat(),
        "action_url": notification.action_url
    }
    await manager.broadcast_to_user(user_id, message)
