"""Cache headers middleware — PaverBD v27
Adds Cache-Control headers to API responses based on endpoint type."""
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response

# Endpoints that rarely change — cache 5 min
CACHEABLE_PREFIXES = ("/api/v1/masters/",)

# Endpoints with moderate change — cache 30s
SHORT_CACHE_PREFIXES = ("/api/v1/dashboard/gmao-summary", "/api/v1/dashboard/die-status")


class CacheHeadersMiddleware(BaseHTTPMiddleware):
    async def dispatch(self, request: Request, call_next):
        response: Response = await call_next(request)
        path = request.url.path

        if request.method == "GET":
            if any(path.startswith(p) for p in CACHEABLE_PREFIXES):
                response.headers["Cache-Control"] = "private, max-age=300"
            elif any(path.startswith(p) for p in SHORT_CACHE_PREFIXES):
                response.headers["Cache-Control"] = "private, max-age=30"
            else:
                response.headers["Cache-Control"] = "no-store"
        else:
            response.headers["Cache-Control"] = "no-store"

        response.headers["Vary"] = "Authorization"

        return response
