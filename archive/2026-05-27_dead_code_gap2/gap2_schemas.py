"""
GAP 2 Schemas - Smart Notifications + Alerts System
Real-time notification engine with escalation and multi-channel delivery
"""

from pydantic import BaseModel, Field, validator, EmailStr
from typing import Optional, List
from datetime import datetime, time
from enum import Enum
from uuid import UUID


# ============================================================================
# ENUMS
# ============================================================================
class AlertTypeEnum(str, Enum):
    QUALITY_ALERT = "QUALITY_ALERT"
    PRODUCTION_ALERT = "PRODUCTION_ALERT"
    SUPPLIER_ALERT = "SUPPLIER_ALERT"
    MAINTENANCE_ALERT = "MAINTENANCE_ALERT"
    SYSTEM_ALERT = "SYSTEM_ALERT"


class SeverityEnum(str, Enum):
    CRITICAL = "CRITICAL"
    WARNING = "WARNING"
    INFO = "INFO"


class DeliveryStatusEnum(str, Enum):
    PENDING = "PENDING"
    DELIVERED = "DELIVERED"
    READ = "READ"
    FAILED = "FAILED"
    DISMISSED = "DISMISSED"


class DeliveryChannelEnum(str, Enum):
    APP = "APP"
    EMAIL = "EMAIL"
    SMS = "SMS"
    WEBHOOK = "WEBHOOK"


# ============================================================================
# REQUEST MODELS
# ============================================================================
class CreateNotificationRequest(BaseModel):
    recipient_user_id: UUID
    alert_type: AlertTypeEnum
    severity: SeverityEnum
    title: str = Field(..., min_length=3, max_length=255)
    message: str = Field(..., min_length=10, max_length=1000)
    source_table: Optional[str] = Field(None, max_length=100)
    source_record_id: Optional[str] = Field(None, max_length=100)
    action_url: Optional[str] = Field(None, max_length=500)

    class Config:
        json_schema_extra = {
            "example": {
                "recipient_user_id": "550e8400-e29b-41d4-a716-446655440000",
                "alert_type": "QUALITY_ALERT",
                "severity": "CRITICAL",
                "title": "NCR Crítica Detectada",
                "message": "Se ha detectado una no-conformidad crítica en el lote BATCH-2026-001",
                "source_table": "quality.non_conformities",
                "source_record_id": "NCR-2026-045",
                "action_url": "/quality/ncr/NCR-2026-045"
            }
        }


class CreateAlertSubscriptionRequest(BaseModel):
    alert_type: AlertTypeEnum
    notify_via_app: bool = True
    notify_via_email: bool = True
    notify_via_sms: bool = False
    min_severity: Optional[SeverityEnum] = None  # Only notify if severity >= this
    escalate_after_minutes: int = Field(default=60, ge=5, le=1440)
    quiet_hours_start: Optional[time] = None
    quiet_hours_end: Optional[time] = None

    class Config:
        json_schema_extra = {
            "example": {
                "alert_type": "QUALITY_ALERT",
                "notify_via_app": True,
                "notify_via_email": True,
                "min_severity": "WARNING",
                "escalate_after_minutes": 60,
                "quiet_hours_start": "22:00:00",
                "quiet_hours_end": "06:00:00"
            }
        }


class MarkNotificationReadRequest(BaseModel):
    notification_id: int

    class Config:
        json_schema_extra = {
            "example": {
                "notification_id": 12345
            }
        }


class SendNotificationRequest(BaseModel):
    notification_id: int
    delivery_channels: List[DeliveryChannelEnum] = Field(default=[DeliveryChannelEnum.APP])
    recipient_override: Optional[str] = None

    class Config:
        json_schema_extra = {
            "example": {
                "notification_id": 12345,
                "delivery_channels": ["APP", "EMAIL"],
                "recipient_override": "user@paver.es"
            }
        }


# ============================================================================
# RESPONSE MODELS
# ============================================================================
class NotificationResponse(BaseModel):
    notification_id: int
    alert_type: AlertTypeEnum
    severity: SeverityEnum
    title: str
    message: str
    delivery_status: DeliveryStatusEnum
    created_at: datetime
    read_at: Optional[datetime]
    delivered_at: Optional[datetime]
    action_url: Optional[str]
    action_taken: bool
    age_minutes: Optional[int] = None

    class Config:
        from_attributes = True
        json_schema_extra = {
            "example": {
                "notification_id": 12345,
                "alert_type": "QUALITY_ALERT",
                "severity": "CRITICAL",
                "title": "NCR Crítica Detectada",
                "message": "Se ha detectado una no-conformidad crítica",
                "delivery_status": "DELIVERED",
                "created_at": "2026-05-09T14:30:00",
                "read_at": None,
                "delivered_at": "2026-05-09T14:31:00",
                "action_url": "/quality/ncr/NCR-2026-045",
                "action_taken": False,
                "age_minutes": 45
            }
        }


class AlertSubscriptionResponse(BaseModel):
    subscription_id: UUID
    alert_type: AlertTypeEnum
    is_enabled: bool
    notify_via_app: bool
    notify_via_email: bool
    notify_via_sms: bool
    min_severity: Optional[SeverityEnum]
    escalate_after_minutes: int
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True


class NotificationListResponse(BaseModel):
    total_count: int
    unread_count: int
    notifications: List[NotificationResponse]

    class Config:
        json_schema_extra = {
            "example": {
                "total_count": 45,
                "unread_count": 3,
                "notifications": []
            }
        }


class ActiveAlertsResponse(BaseModel):
    notification_id: int
    alert_type: AlertTypeEnum
    severity: SeverityEnum
    title: str
    message: str
    created_at: datetime
    age_minutes: int
    delivery_status: DeliveryStatusEnum
    should_escalate: bool
    recipient_name: Optional[str]

    class Config:
        from_attributes = True


class NotificationDeliveryResponse(BaseModel):
    delivery_id: int
    notification_id: int
    delivery_channel: DeliveryChannelEnum
    recipient: str
    delivery_status: str
    delivery_attempts: int
    last_attempt_at: Optional[datetime]
    error_message: Optional[str]

    class Config:
        from_attributes = True


class SendNotificationResponse(BaseModel):
    notification_id: int
    channels_queued: List[DeliveryChannelEnum]
    message: str = "Notification queued for delivery"

    class Config:
        json_schema_extra = {
            "example": {
                "notification_id": 12345,
                "channels_queued": ["APP", "EMAIL"],
                "message": "Notification queued for delivery"
            }
        }


class BatchNotificationsResponse(BaseModel):
    sent_count: int
    failed_count: int
    total_count: int
    message: str

    class Config:
        json_schema_extra = {
            "example": {
                "sent_count": 45,
                "failed_count": 2,
                "total_count": 47,
                "message": "Batch notification sent to 47 users"
            }
        }
