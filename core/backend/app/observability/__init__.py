# Observability module
# Lazy imports to avoid import errors
try:
    from . import metrics
except ImportError:
    metrics = None

try:
    from . import logging as obs_logging
except ImportError:
    obs_logging = None

