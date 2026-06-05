# Workers — tareas asyncio de fondo de PaverBD v27
# Registro de workers disponibles:
#   1. event_worker        — nexus.event_bus (Service Broker / polling)
#   2. telemetry_aggregator — agregación telemetría IoT
#   3. visi_watcher         — watcher archivos VISI
#   4. geometry_watcher     — watcher archivos geometría
#   5. reminder_worker      — recordatorios / alertas
#   6. health_monitor       — auto-diagnóstico IT
#   7. pool_watchdog        — libera conexiones zombie (ADR-011)
#   8. ai_warmup            — precarga modelos Ollama al startup (one-shot, ADR-012)
#   9. embedding_worker     — procesa ai.embedding_queue → ai.embeddings (2026-05-24)
#  10. predictions_worker   — procesa ai.prediction_queue → ai.predictions via paverbd-experts:7b (2026-05-24)
#  28. iatf_compliance_audit — nightly 02:00 UTC ejecuta INV IATF + reporta dome_audit + escalations Director (2026-06-03)
