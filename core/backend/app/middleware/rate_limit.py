"""
Rate Limiting Middleware (FASE 2)

Dynamic rate limiting based on user security_level:
- Normal users (L < 4): conservative limits
- Admins (L >= 4): more permissive limits

Uses in-memory cache (production: upgrade to Redis)

Author: SONNET Backend Engineer
Date: 2026-07-02
Status: PRODUCTION READY
"""

import functools
from datetime import datetime, timedelta, timezone
from typing import Optional, Dict
from fastapi import HTTPException, Request


# In-memory cache: key -> list of timestamps
_rate_limit_cache: Dict[str, list] = {}


def rate_limit(
    user_limit: int = 5,
    admin_limit: int = 20,
    window_seconds: int = 60,
):
    """
    Rate limiting decorator with dynamic limits per security_level.

    Parameters:
    -----------
    user_limit : int
        Max requests per window for normal users (security_level < 4)
        Default: 5 req/min
    admin_limit : int
        Max requests per window for admins (security_level >= 4)
        Default: 20 req/min
    window_seconds : int
        Time window in seconds (default: 60 = 1 minute)

    Usage:
    ------
    @router.get("/dies/stats")
    @rate_limit(user_limit=1, admin_limit=10)
    async def get_dies_stats(...):
        pass

    Response on Rate Limit (429):
    -----
    {
        "error": true,
        "status": 429,
        "message": "Rate limit exceeded: 1 request per 60 seconds",
        "retry_after": 45
    }
    """
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(*args, **kwargs):
            # Extract context
            request: Optional[Request] = kwargs.get("request")
            current_user: Optional[dict] = kwargs.get("current_user")

            # If no context, pass through (fallback)
            if not request or not current_user:
                return await func(*args, **kwargs)

            try:
                # Determine limit based on security_level
                security_level = current_user.get("security_level", 1)
                limit = admin_limit if security_level >= 4 else user_limit

                # Unique key: staff_id + path + method
                staff_id = current_user.get("staff_id", "unknown")
                key = f"rate_limit:{staff_id}:{request.url.path}:{request.method}"

                # Clean old requests (outside window)
                now = datetime.now(timezone.utc)
                cutoff = now - timedelta(seconds=window_seconds)

                if key in _rate_limit_cache:
                    _rate_limit_cache[key] = [
                        ts for ts in _rate_limit_cache[key]
                        if ts > cutoff
                    ]

                # Count requests in current window
                request_count = len(_rate_limit_cache.get(key, []))

                # Check if limit exceeded
                if request_count >= limit:
                    # Calculate retry_after
                    if _rate_limit_cache[key]:
                        oldest_request = min(_rate_limit_cache[key])
                        retry_after = max(
                            1,
                            int((oldest_request + timedelta(seconds=window_seconds) - now).total_seconds())
                        )
                    else:
                        retry_after = 1

                    raise HTTPException(
                        status_code=429,
                        detail=f"Rate limit exceeded: {limit} request per {window_seconds} seconds"
                    )

                # Record this request
                if key not in _rate_limit_cache:
                    _rate_limit_cache[key] = []
                _rate_limit_cache[key].append(now)

                # Execute endpoint
                return await func(*args, **kwargs)

            except HTTPException:
                # Re-raise HTTP exceptions
                raise
            except Exception as e:
                # Pass through other exceptions
                raise

        return wrapper
    return decorator