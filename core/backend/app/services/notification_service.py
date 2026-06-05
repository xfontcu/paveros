"""
Servicio de notificaciones por email para alertas criticas.
PaverBD - GMAO

Usa smtplib + email.mime (sin dependencias externas).
Configuracion SMTP cargada desde app.config.settings.
"""

import logging
import smtplib
from datetime import datetime
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from typing import Optional

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Branding constants
# ---------------------------------------------------------------------------
_COLOR_PRIMARY = "#1E3A5F"
_COLOR_ACCENT = "#D4A843"
_COLOR_BG = "#F4F6F8"
_COLOR_TEXT = "#333333"
_COLOR_DANGER = "#C0392B"
_COLOR_WARNING = "#E67E22"
_COLOR_SUCCESS = "#27AE60"

# ---------------------------------------------------------------------------
# HTML building blocks (inline CSS for email compatibility)
# ---------------------------------------------------------------------------

_HEADER_HTML = f"""
<div style="background-color:{_COLOR_PRIMARY};padding:24px 32px;text-align:center;">
  <h1 style="margin:0;color:#FFFFFF;font-family:Arial,Helvetica,sans-serif;font-size:24px;font-weight:700;">
    Paver<span style="color:{_COLOR_ACCENT};">BD</span> PaverBD
  </h1>
  <p style="margin:4px 0 0;color:#FFFFFFCC;font-family:Arial,Helvetica,sans-serif;font-size:13px;">
    GMAO &mdash; Sistema de Gestion de Mantenimiento
  </p>
</div>
"""


def _footer_html() -> str:
    ts = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    return (
        f'<div style="background-color:{_COLOR_PRIMARY};padding:16px 32px;text-align:center;'
        f'font-family:Arial,Helvetica,sans-serif;font-size:12px;color:#FFFFFFAA;">'
        f"PaverBD - GMAO &bull; {ts}"
        f"</div>"
    )


def _wrap_body(inner_html: str) -> str:
    """Wrap content in the standard email layout (header + body + footer)."""
    return (
        '<!DOCTYPE html>'
        '<html lang="es">'
        "<head><meta charset=\"utf-8\"></head>"
        f'<body style="margin:0;padding:0;background-color:{_COLOR_BG};font-family:Arial,Helvetica,sans-serif;">'
        f'<table width="100%" cellpadding="0" cellspacing="0" border="0" '
        f'style="background-color:{_COLOR_BG};">'
        "<tr><td align=\"center\" style=\"padding:24px 0;\">"
        f'<table width="600" cellpadding="0" cellspacing="0" border="0" '
        f'style="background-color:#FFFFFF;border-radius:8px;overflow:hidden;'
        f'box-shadow:0 2px 8px rgba(0,0,0,0.08);">'
        f"<tr><td>{_HEADER_HTML}</td></tr>"
        f'<tr><td style="padding:32px;">{inner_html}</td></tr>'
        f"<tr><td>{_footer_html()}</td></tr>"
        "</table></td></tr></table></body></html>"
    )


def _table_html(rows: list[tuple[str, str]]) -> str:
    """Build a two-column key/value table with inline styles."""
    trs = "".join(
        f'<tr>'
        f'<td style="padding:8px 12px;border-bottom:1px solid #EEE;font-weight:600;'
        f'color:{_COLOR_PRIMARY};white-space:nowrap;font-size:14px;">{k}</td>'
        f'<td style="padding:8px 12px;border-bottom:1px solid #EEE;color:{_COLOR_TEXT};'
        f'font-size:14px;">{v}</td>'
        f"</tr>"
        for k, v in rows
    )
    return (
        f'<table width="100%" cellpadding="0" cellspacing="0" border="0" '
        f'style="border:1px solid #E0E0E0;border-radius:4px;border-collapse:collapse;">'
        f"{trs}</table>"
    )


def _badge_html(text: str, color: str) -> str:
    return (
        f'<span style="display:inline-block;padding:4px 12px;border-radius:4px;'
        f'background-color:{color};color:#FFFFFF;font-size:12px;font-weight:700;'
        f'text-transform:uppercase;">{text}</span>'
    )


# ---------------------------------------------------------------------------
# Service
# ---------------------------------------------------------------------------

class NotificationService:
    """Email notification service for critical alerts and digests."""

    def __init__(self) -> None:
        self._settings_loaded = False
        self._host: str = ""
        self._port: int = 587
        self._user: str = ""
        self._password: str = ""
        self._from_addr: str = ""
        self._enabled: bool = False

    # -- lazy config loading so import never fails --------------------------

    def _load_settings(self) -> None:
        """Load SMTP settings from app config. Safe to call repeatedly."""
        if self._settings_loaded:
            return
        try:
            from app.config import settings

            self._host = getattr(settings, "SMTP_HOST", "")
            self._port = int(getattr(settings, "SMTP_PORT", 587))
            self._user = getattr(settings, "SMTP_USER", "")
            self._password = getattr(settings, "SMTP_PASSWORD", "")
            self._from_addr = getattr(settings, "SMTP_FROM", self._user)
            self._enabled = bool(getattr(settings, "SMTP_ENABLED", False))
            self._settings_loaded = True
        except Exception as exc:
            logger.warning("No se pudo cargar la configuracion SMTP: %s", exc)
            self._enabled = False
            self._settings_loaded = True

    # -- public API ---------------------------------------------------------

    def send_email(
        self,
        to: str,
        subject: str,
        body_html: str,
    ) -> bool:
        """
        Send a single HTML email.

        Returns True on success, False on failure. Never raises.
        """
        self._load_settings()

        if not self._enabled:
            logger.info(
                "SMTP deshabilitado. Email a <%s> omitido: %s", to, subject
            )
            return False

        msg = MIMEMultipart("alternative")
        msg["Subject"] = subject
        msg["From"] = self._from_addr
        msg["To"] = to
        msg.attach(MIMEText(body_html, "html", "utf-8"))

        try:
            with smtplib.SMTP(self._host, self._port, timeout=15) as server:
                server.ehlo()
                if self._port != 25:
                    server.starttls()
                    server.ehlo()
                if self._user and self._password:
                    server.login(self._user, self._password)
                server.sendmail(self._from_addr, [to], msg.as_string())
            logger.info("Email enviado a <%s>: %s", to, subject)
            return True
        except smtplib.SMTPAuthenticationError as exc:
            logger.error("Autenticacion SMTP fallida: %s", exc)
        except smtplib.SMTPConnectError as exc:
            logger.error("No se pudo conectar al servidor SMTP: %s", exc)
        except smtplib.SMTPException as exc:
            logger.error("Error SMTP enviando a <%s>: %s", to, exc)
        except OSError as exc:
            logger.error("Error de red enviando email a <%s>: %s", to, exc)
        except Exception as exc:
            logger.error("Error inesperado enviando email a <%s>: %s", to, exc)
        return False

    # -- Critical alert -----------------------------------------------------

    def notify_critical_alert(
        self,
        alert_type: str,
        title: str,
        detail: str,
        recipients: list[str],
    ) -> int:
        """
        Send a formatted critical-alert email to every recipient.

        Returns the number of emails sent successfully.
        """
        badge = _badge_html(alert_type, _COLOR_DANGER)
        inner = (
            f'<div style="margin-bottom:16px;">{badge}</div>'
            f'<h2 style="margin:0 0 12px;color:{_COLOR_PRIMARY};font-size:20px;">{title}</h2>'
            f'<p style="color:{_COLOR_TEXT};font-size:14px;line-height:1.6;">{detail}</p>'
        )
        html = _wrap_body(inner)
        subject = f"[ALERTA CRITICA] {title}"
        return self._send_to_many(subject, html, recipients)

    # -- Stock critical -----------------------------------------------------

    def notify_stock_critical(
        self,
        component_name: str,
        available: int,
        minimum: int,
        recipients: list[str],
    ) -> int:
        """
        Notify that a component's stock has dropped below its minimum.

        Returns the number of emails sent successfully.
        """
        badge = _badge_html("Stock Critico", _COLOR_WARNING)
        rows = [
            ("Componente", component_name),
            ("Disponible", str(available)),
            ("Minimo requerido", str(minimum)),
            ("Deficit", str(minimum - available)),
        ]
        inner = (
            f'<div style="margin-bottom:16px;">{badge}</div>'
            f'<h2 style="margin:0 0 16px;color:{_COLOR_PRIMARY};font-size:20px;">'
            f"Stock bajo minimo: {component_name}</h2>"
            f"{_table_html(rows)}"
            f'<p style="margin-top:16px;color:{_COLOR_TEXT};font-size:13px;">'
            f"Por favor, genere una orden de compra lo antes posible.</p>"
        )
        html = _wrap_body(inner)
        subject = f"[STOCK CRITICO] {component_name} — {available}/{minimum}"
        return self._send_to_many(subject, html, recipients)

    # -- Maintenance overdue ------------------------------------------------

    def notify_maintenance_overdue(
        self,
        die_number: str,
        days_overdue: int,
        recipients: list[str],
    ) -> int:
        """
        Notify that scheduled maintenance on a die is overdue.

        Returns the number of emails sent successfully.
        """
        badge = _badge_html("Mantenimiento Vencido", _COLOR_DANGER)
        rows = [
            ("Molde N.o", die_number),
            ("Dias de retraso", str(days_overdue)),
        ]
        inner = (
            f'<div style="margin-bottom:16px;">{badge}</div>'
            f'<h2 style="margin:0 0 16px;color:{_COLOR_PRIMARY};font-size:20px;">'
            f"Mantenimiento vencido: Molde {die_number}</h2>"
            f"{_table_html(rows)}"
            f'<p style="margin-top:16px;color:{_COLOR_TEXT};font-size:13px;">'
            f"Se requiere atencion inmediata para evitar paradas no programadas.</p>"
        )
        html = _wrap_body(inner)
        subject = f"[MANT. VENCIDO] Molde {die_number} — {days_overdue} dias"
        return self._send_to_many(subject, html, recipients)

    # -- Daily digest -------------------------------------------------------

    def send_daily_digest(
        self,
        summary: dict,
        recipients: list[str],
    ) -> int:
        """
        Send a daily summary digest email.

        Expected *summary* keys (all optional):
            work_orders_created   (int)
            work_orders_closed    (int)
            work_orders_pending   (int)
            preventive_due        (int)
            stock_alerts          (int)
            critical_alerts       (int)
            uptime_pct            (float)
            notes                 (str)   — free-text notes

        Returns the number of emails sent successfully.
        """
        date_str = datetime.now().strftime("%d/%m/%Y")
        badge = _badge_html("Resumen Diario", _COLOR_PRIMARY)

        rows: list[tuple[str, str]] = []

        _optional_rows: list[tuple[str, str, Optional[str]]] = [
            ("OTs creadas", "work_orders_created", None),
            ("OTs cerradas", "work_orders_closed", None),
            ("OTs pendientes", "work_orders_pending", None),
            ("Preventivos proximos", "preventive_due", None),
            ("Alertas de stock", "stock_alerts", _COLOR_WARNING),
            ("Alertas criticas", "critical_alerts", _COLOR_DANGER),
        ]

        for label, key, color in _optional_rows:
            val = summary.get(key)
            if val is None:
                continue
            val_str = str(val)
            if color and int(val) > 0:
                val_str = f'<span style="color:{color};font-weight:700;">{val_str}</span>'
            rows.append((label, val_str))

        uptime = summary.get("uptime_pct")
        if uptime is not None:
            color = _COLOR_SUCCESS if uptime >= 90 else _COLOR_WARNING
            rows.append(
                ("Disponibilidad", f'<span style="color:{color};font-weight:700;">'
                 f'{uptime:.1f}%</span>')
            )

        notes = summary.get("notes", "")
        notes_section = ""
        if notes:
            notes_section = (
                f'<div style="margin-top:20px;padding:12px 16px;background-color:#FFF9E6;'
                f'border-left:4px solid {_COLOR_ACCENT};border-radius:4px;">'
                f'<strong style="color:{_COLOR_PRIMARY};">Notas:</strong>'
                f'<p style="margin:8px 0 0;color:{_COLOR_TEXT};font-size:14px;">{notes}</p>'
                f"</div>"
            )

        inner = (
            f'<div style="margin-bottom:16px;">{badge}</div>'
            f'<h2 style="margin:0 0 16px;color:{_COLOR_PRIMARY};font-size:20px;">'
            f"Resumen del dia &mdash; {date_str}</h2>"
            f"{_table_html(rows) if rows else ''}"
            f"{notes_section}"
        )
        html = _wrap_body(inner)
        subject = f"[RESUMEN DIARIO] PaverBD — {date_str}"
        return self._send_to_many(subject, html, recipients)

    # -- internal helpers ---------------------------------------------------

    def _send_to_many(
        self, subject: str, html: str, recipients: list[str]
    ) -> int:
        sent = 0
        for addr in recipients:
            if self.send_email(addr, subject, html):
                sent += 1
        if sent < len(recipients):
            logger.warning(
                "Solo %d/%d emails enviados para: %s",
                sent,
                len(recipients),
                subject,
            )
        return sent


# ---------------------------------------------------------------------------
# Module-level singleton
# ---------------------------------------------------------------------------
notification_service = NotificationService()
