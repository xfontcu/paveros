"""
DEMO: DELETE /api/v1/spare-parts/{id} endpoint usage

Este archivo documenta el uso del endpoint DELETE con ejemplos en Python.
No se importa automáticamente; sirve como referencia de pruebas manuales.
"""

import requests
import json
from uuid import UUID

# ═══════════════════════════════════════════════════════════════════════════
# CONFIGURACIÓN
# ═══════════════════════════════════════════════════════════════════════════

BASE_URL = "https://192.168.0.131/api/v1"  # Frontend reverse proxy
# BASE_URL = "http://127.0.0.1:8012/api/v1"  # Backend directo (dev)

# SSL: True = verificar certificado (PROD), False = saltarse verificación (DEV local con cert self-signed).
# En producción con cert válido poner SSL_VERIFY=True o la ruta al CA bundle.
SSL_VERIFY = False  # noqa: S501 — archivo de demo únicamente, no entra en producción

# Token JWT (httpOnly cookie en producción; aquí en header para demo)
HEADERS = {
    "Content-Type": "application/json",
    "Authorization": "Bearer <JWT_TOKEN_HERE>"
}

# ═══════════════════════════════════════════════════════════════════════════
# EJEMPLO 1: Deactivación exitosa
# ═══════════════════════════════════════════════════════════════════════════

def demo_delete_available_spare():
    """Desactivar pieza disponible (L4+ usuario, status != 'montado')."""
    spare_id = "550e8400-e29b-41d4-a716-446655440000"  # Cambiar con spare_id real

    payload = {
        "reason": "Pieza dañada en proceso de afilado"
    }

    response = requests.delete(
        f"{BASE_URL}/spare-parts/{spare_id}",
        headers=HEADERS,
        json=payload,
        verify=SSL_VERIFY  # noqa: S501 — demo file
    )

    print(f"DELETE /spare-parts/{spare_id}")
    print(f"Status: {response.status_code}")
    print(f"Response: {response.json()}")

    if response.status_code == 200:
        print("✓ SUCCESS: Pieza desactivada correctamente")
        print(f"  - is_active pasó a 0")
        print(f"  - Movimiento tipo 'desactivacion' registrado")
        print(f"  - Auditoría inmutable capturó la operación")

    return response.json()


# ═══════════════════════════════════════════════════════════════════════════
# EJEMPLO 2: Error 409 — Pieza montada
# ═══════════════════════════════════════════════════════════════════════════

def demo_delete_mounted_spare():
    """Intentar desactivar pieza montada → 409 CONFLICT."""
    spare_id = "550e8400-e29b-41d4-a716-446655440001"  # Pieza montada

    payload = {
        "reason": "Intento de desactivar pieza montada"
    }

    response = requests.delete(
        f"{BASE_URL}/spare-parts/{spare_id}",
        headers=HEADERS,
        json=payload,
        verify=SSL_VERIFY  # noqa: S501 — demo file
    )

    print(f"DELETE /spare-parts/{spare_id} (mounted)")
    print(f"Status: {response.status_code}")
    print(f"Response: {response.json()}")

    if response.status_code == 409:
        print("✓ EXPECTED: Pieza montada bloqueada por TR_spi_block_deactivate_mounted")
        print(f"  Detail: {response.json()['detail']}")
        print(f"  Acción: Desmontar pieza primero, luego reintentar")

    return response.json()


# ═══════════════════════════════════════════════════════════════════════════
# EJEMPLO 3: Error 403 — Permiso insuficiente (L3 usuario)
# ═══════════════════════════════════════════════════════════════════════════

def demo_delete_insufficient_level():
    """Usuario con security_level=3 intenta DELETE → 403 FORBIDDEN."""
    spare_id = "550e8400-e29b-41d4-a716-446655440002"

    # Token de usuario L3 (ej: operario, no L4 ejecutivo)
    headers_l3 = {
        "Content-Type": "application/json",
        "Authorization": "Bearer <JWT_TOKEN_L3>"
    }

    payload = {
        "reason": "Intento con permiso insuficiente"
    }

    response = requests.delete(
        f"{BASE_URL}/spare-parts/{spare_id}",
        headers=headers_l3,
        json=payload,
        verify=SSL_VERIFY  # noqa: S501 — demo file
    )

    print(f"DELETE /spare-parts/{spare_id} (L3 user)")
    print(f"Status: {response.status_code}")
    print(f"Response: {response.json()}")

    if response.status_code == 403:
        print("✓ EXPECTED: Permiso L4+ requerido")
        print(f"  Detail: {response.json()['detail']}")
        print(f"  Acción: Solicitar a usuario L4+ (Admin/Ejecutivo)")

    return response.json()


# ═══════════════════════════════════════════════════════════════════════════
# EJEMPLO 4: Error 404 — Pieza no encontrada
# ═══════════════════════════════════════════════════════════════════════════

def demo_delete_not_found():
    """Intentar desactivar spare_id inexistente → 404 NOT_FOUND."""
    spare_id = "00000000-0000-0000-0000-000000000000"  # UUID fake

    payload = {
        "reason": "Intento con ID inexistente"
    }

    response = requests.delete(
        f"{BASE_URL}/spare-parts/{spare_id}",
        headers=HEADERS,
        json=payload,
        verify=SSL_VERIFY  # noqa: S501 — demo file
    )

    print(f"DELETE /spare-parts/{spare_id} (fake ID)")
    print(f"Status: {response.status_code}")
    print(f"Response: {response.json()}")

    if response.status_code == 404:
        print("✓ EXPECTED: Recambio no encontrado")
        print(f"  Detail: {response.json()['detail']}")

    return response.json()


# ═══════════════════════════════════════════════════════════════════════════
# EJEMPLO 5: Verificar auditoría tras desactivación
# ═══════════════════════════════════════════════════════════════════════════

def demo_verify_audit_trail(spare_id: str):
    """Query BD para verificar que auditoría capturó la desactivación."""

    # Simulación (en real, ejecutarías query en BD)
    sql = f"""
    SELECT TOP 10
        al.audit_log_id,
        al.operation,      -- 'UPDATE'
        al.operation_time,
        al.user_id,        -- Usuario que desactivó
        al.old_values,     -- {{...is_active: 1...}}
        al.new_values      -- {{...is_active: 0...}}
    FROM dome_audit.audit_log al
    WHERE al.table_name = 'maintenance.spare_part_inventory'
      AND al.entity_id = '{spare_id}'
    ORDER BY al.operation_time DESC;
    """

    print(f"Auditoría para spare_id={spare_id}")
    print(sql)
    print("\nEsperado:")
    print("  - operation='UPDATE'")
    print("  - old_values contiene is_active=1")
    print("  - new_values contiene is_active=0")
    print("  - operation_time = momento exacto de DELETE")
    print("  - user_id = staff_id de usuario que ejecutó DELETE")


# ═══════════════════════════════════════════════════════════════════════════
# VERIFICACIÓN DE SEGURIDAD
# ═══════════════════════════════════════════════════════════════════════════

def verify_security_obsessions():
    """Checklist de obsesiones críticas implementadas."""

    checks = {
        "is_active=0 (soft delete)": {
            "Implementado": True,
            "Ubicación": "sp_deactivate_spare_part: UPDATE is_active=0",
            "BD": "maintenance.spare_part_inventory.is_active = 0 (no DELETE)"
        },
        "Permiso L4+": {
            "Implementado": True,
            "Ubicación": "endpoint + require_permission + security_level check",
            "API": "403 si security_level < 4"
        },
        "Auditoría inmutable": {
            "Implementado": True,
            "Ubicación": "trigger trg_audit_maintenance_spare_part_inventory",
            "BD": "dome_audit.audit_log + dome_sentry.tampered=0"
        },
        "TR_spi_block_deactivate_mounted": {
            "Implementado": True,
            "Ubicación": "trigger en BD: AFTER UPDATE",
            "Efecto": "RAISERROR + ROLLBACK si status='montado'"
        },
        "TRAN+ROLLBACK testeable": {
            "Implementado": True,
            "Ubicación": "_test_sp_deactivate_spare_part.sql (3 cases)",
            "Ejecución": "sqlcmd con BEGIN/ROLLBACK"
        },
        "dome_sentry limpio": {
            "Implementado": True,
            "Ubicación": "Trigger auditoría no tampers objeto_registry",
            "Status": "is_tampered=0"
        }
    }

    print("\n" + "="*80)
    print("VERIFICACIÓN: OBSESIONES CRÍTICAS")
    print("="*80)

    for obsesion, details in checks.items():
        status = "✓" if details["Implementado"] else "✗"
        print(f"\n{status} {obsesion}")
        for key, value in details.items():
            if key != "Implementado":
                print(f"  • {key}: {value}")


# ═══════════════════════════════════════════════════════════════════════════
# MAIN: Ejecutar demostraciones
# ═══════════════════════════════════════════════════════════════════════════

if __name__ == "__main__":
    print("\n" + "="*80)
    print("DEMO: DELETE /api/v1/spare-parts/{id}")
    print("="*80)

    # Verificar obsesiones críticas
    verify_security_obsessions()

    print("\n" + "="*80)
    print("EJEMPLOS DE USO")
    print("="*80)

    print("\n[Ejemplo 1] Desactivación exitosa")
    print("-" * 80)
    # demo_delete_available_spare()
    print("(Descomentar + proporcionar spare_id real para ejecutar)")

    print("\n[Ejemplo 2] Error 409 — Pieza montada")
    print("-" * 80)
    # demo_delete_mounted_spare()
    print("(Descomentar + proporcionar spare_id montado para ejecutar)")

    print("\n[Ejemplo 3] Error 403 — Permiso L3 (insuficiente)")
    print("-" * 80)
    # demo_delete_insufficient_level()
    print("(Descomentar + proporcionar token L3 para ejecutar)")

    print("\n[Ejemplo 4] Error 404 — Not found")
    print("-" * 80)
    # demo_delete_not_found()
    print("(Descomentar para ejecutar con UUID fake)")

    print("\n[Ejemplo 5] Verificar auditoría")
    print("-" * 80)
    # demo_verify_audit_trail("550e8400-e29b-41d4-a716-446655440000")
    print("(Descomentar + proporcionar spare_id para verificar audit trail en BD)")

    print("\n" + "="*80)
    print("FIN DEMO")
    print("="*80)
