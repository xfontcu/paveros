# Dead code archive — gap2_notifications (2026-05-27)

Eliminado:
- backend/app/services/gap2_service.py (542 LOC)
- backend/app/api/routes/gap2_notifications.py (369 LOC)
- backend/app/schemas/gap2_schemas.py (215 LOC)

## Motivo
Schema `communication.*` y todos sus SPs (sp_create_notification, sp_send_notification, etc.) **nunca se crearon** en PaverBD. Router incluido en routes/__init__.py pero NUNCA montado en main.py. 0 frontend refs. 0 tests. Endpoint inaccesible.

Verificación 100% via sqlcmd: schema communication NO existe; 0 SPs *notification*; tabla dome_core.notifications cubre 90% del modelo pero schema gap2 diseñado contra spec no implementado.

## Si se reactiva
Refactor a `dome_core.notifications` (existe) + diseñar tabla `alert_subscriptions` desde cero. Schema `communication` no se usará (deuda invento histórica).
