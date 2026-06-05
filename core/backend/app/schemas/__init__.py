"""
Esquemas Pydantic centralizados de PaverBD.
Cada modulo tiene su propio archivo de schemas.
"""

from app.schemas.common import *  # noqa: F401,F403
from app.schemas.commercial import *  # noqa: F401,F403
from app.schemas.rrhh import *  # noqa: F401,F403
from app.schemas.quality import *  # noqa: F401,F403
from app.schemas.maintenance import *  # noqa: F401,F403
from app.schemas.production import *  # noqa: F401,F403
from app.schemas.engineering import *  # noqa: F401,F403
