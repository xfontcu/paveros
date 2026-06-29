"""Helpers compartidos para tests de work_orders (FASE 1B bulletproof).

Constantes reales de PaverBD_STAGING (verificadas en SSMS 2026-06-29).
"""
import pyodbc
from app.config import settings

# Constantes reales de STAGING
COMPANY_UUID  = "1960BF0D-541E-F111-BD92-3CE9F7C1ABEB"   # Pàver (empresa 20)
STAFF_UUID    = "444EFE76-0C1F-F111-BD93-3CE9F7C1ABEB"   # admin@paver.com (ROL24, box00_adn.staff)
DIE_UUID      = "11FDCD66-F516-48CB-A2EC-82AE7807CCD8"   # M-2395 (tiene die_components)
LOCATION_UUID = "A6AE6642-581E-F111-BD92-3CE9F7C1ABEB"   # Almacén principal
IAM_USER_UUID = "6C044108-DF7E-4271-808F-0433735CF224"   # xfontcuberta@paver.es (dome_iam.users, FK approved_by)
MATERIAL_UUID = "ADF9A0EA-3C27-4CB2-AFA4-0B44E81154BE"   # DP980 (master.materials, FK material_id en die_components)


def raw_conn() -> pyodbc.Connection:
    """Conexión pyodbc directa con session context security_level=7 (bypass RLS).

    Para usar en setup/teardown de fixtures: INSERT/DELETE quirúrgico de datos de test.
    """
    conn = pyodbc.connect(settings.get_connection_string())
    cur = conn.cursor()
    cur.execute("SET QUOTED_IDENTIFIER ON")
    cur.execute("SET ANSI_NULLS ON")
    cur.execute("EXEC sp_set_session_context @key=N'security_level', @value=7, @read_only=0")
    cur.execute("EXEC sp_set_session_context @key=N'see_demo_data', @value=N'true', @read_only=0")
    cur.close()
    return conn
