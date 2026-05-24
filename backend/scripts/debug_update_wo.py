"""Debug script: reproducir UPDATE work_orders directo via pyodbc."""
import sys
sys.path.insert(0, "F:/PaverOS/backend")
from app.database import db

wo_id = "AA000001-0001-0001-0001-000000000008"
try:
    db.execute_non_query(
        "UPDATE maintenance.work_orders SET description = ?, modified_at = SYSDATETIME() WHERE id = ? AND is_active = 1",
        ["debug-test-" + wo_id[-8:], wo_id]
    )
    print("UPDATE OK")
except Exception as e:
    print(f"ERROR TYPE: {type(e).__name__}")
    print(f"ERROR MSG: {e}")
    import traceback
    traceback.print_exc()
