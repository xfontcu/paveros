"""GAP 2 — RLS Cache con CLAVE COMPUESTA + WeakValueDictionary (auto-GC).

Depende de Gap 3 (estabilidad del pool SQL). Prerrequisito CRÍTICO de Gap 1.

Problema: sin cache cada request resuelve permisos efectivos del usuario contra
BD (joins user_roles -> role_permissions -> permissions) → latencia 5s+ bajo carga.

Solución (doctrina cero parches, fail-closed):
  1. Clave compuesta determinista  user_id::scope_id::role_name  →  SHA256.
     Evita colisiones entre scopes user_scope y permission, y cross-references
     entre cachés. El hash da claves de longitud fija aptas para Redis/in-mem.
  2. WeakValueDictionary para los OBJETOS de entrada cacheados: cuando ningún
     consumidor mantiene una referencia fuerte a la entrada, el recolector de
     basura la libera automáticamente (sin fuga por referencias circulares).
  3. Dos familias de TTL:
        - user_scope  : 3600 s  (1 h)   — qué scope/empresa ve el usuario
        - permission  : 86400 s (24 h)  — catálogo de permisos por rol (estable)
  4. Fail-closed: cualquier expiración/miss/error → None → recálculo BD con RLS.
     NUNCA se devuelven permisos obsoletos ni de otro scope.

Diseño de memoria (sin fugas):
  - `_store`  : WeakValueDictionary[clave_sha256 -> RLSCacheEntry]. Solo guarda
    referencias DÉBILES; no impide el GC.
  - `RLSCacheEntry` NO referencia de vuelta al store ni a otras entradas → no hay
    ciclos. Cuando el caller suelta la entrada, `gc.collect()` la elimina y el
    weakref desaparece del WeakValueDictionary (len decrece).
  - El TTL es un segundo guardia: aunque exista una referencia fuerte viva, una
    entrada expirada se trata como miss y se purga del store.
"""
from __future__ import annotations

import gc
import hashlib
import logging
import threading
import time
import weakref
from dataclasses import dataclass, field
from typing import Any, Dict, Optional

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# TTLs (segundos) — dos familias según volatilidad del dato.
# ---------------------------------------------------------------------------
TTL_USER_SCOPE = 3600       # 1 h  — scope/empresa efectiva del usuario
TTL_PERMISSION = 86400      # 24 h — catálogo de permisos por rol (muy estable)

# Tipos de entrada → TTL asociado.
_TTL_BY_KIND = {
    "user_scope": TTL_USER_SCOPE,
    "permission": TTL_PERMISSION,
}


# ---------------------------------------------------------------------------
# Clave compuesta determinista (SHA256 de user_id::scope_id::role_name).
# ---------------------------------------------------------------------------
@dataclass(frozen=True)
class RLSCacheKey:
    """Clave compuesta inmutable: user_id::scope_id::role_name.

    `digest` es el SHA256 hex de la representación canónica → clave de longitud
    fija, sin colisiones entre combinaciones distintas, segura para Redis/in-mem.
    """

    user_id: str
    scope_id: str
    role_name: str

    @property
    def raw(self) -> str:
        """Forma legible canónica: user_id::scope_id::role_name."""
        return f"{self.user_id}::{self.scope_id}::{self.role_name}"

    @property
    def digest(self) -> str:
        """SHA256 hex de la clave compuesta."""
        return hashlib.sha256(self.raw.encode("utf-8")).hexdigest()

    def __str__(self) -> str:  # pragma: no cover - trivial
        return self.raw


@dataclass
class RLSCacheEntry:
    """Entrada cacheada. NO referencia al store ni a otras entradas (sin ciclos).

    Debe ser un objeto (no un dict/str primitivo) para poder ser referenciado
    débilmente por WeakValueDictionary.
    """

    payload: Dict[str, Any]
    expires_at: float
    kind: str = "user_scope"
    key_raw: str = ""

    def is_fresh(self, now: Optional[float] = None) -> bool:
        return self.expires_at > (now if now is not None else time.time())


# ---------------------------------------------------------------------------
# Almacén con referencias DÉBILES (auto-GC) + lock para 4 workers/threads.
# ---------------------------------------------------------------------------
class RLSCache:
    """Cache RLS con clave compuesta SHA256 y WeakValueDictionary.

    Los valores se guardan por referencia débil: cuando nadie más sostiene la
    entrada, el GC la libera y el weakref se elimina solo del diccionario.
    """

    def __init__(self) -> None:
        # WeakValueDictionary: digest -> RLSCacheEntry (referencia débil).
        self._store: "weakref.WeakValueDictionary[str, RLSCacheEntry]" = (
            weakref.WeakValueDictionary()
        )
        self._lock = threading.RLock()
        self._stats = {
            "hits": 0,
            "misses": 0,
            "sets": 0,
            "expired": 0,
            "gc_collected": 0,
        }

    # -- API principal ----------------------------------------------------
    def get(self, key: RLSCacheKey) -> Optional[RLSCacheEntry]:
        """Devuelve la entrada viva y fresca, o None (fail-closed).

        IMPORTANTE: el caller debe mantener la referencia devuelta mientras la
        use; en cuanto la suelte, la entrada es candidata a GC.
        """
        digest = key.digest
        with self._lock:
            entry = self._store.get(digest)
            if entry is None:
                self._stats["misses"] += 1
                return None
            if not entry.is_fresh():
                # Expirada: tratar como miss y purgar.
                self._store.pop(digest, None)
                self._stats["expired"] += 1
                self._stats["misses"] += 1
                return None
            self._stats["hits"] += 1
            return entry

    def set(
        self,
        key: RLSCacheKey,
        payload: Dict[str, Any],
        kind: str = "user_scope",
        ttl: Optional[int] = None,
    ) -> RLSCacheEntry:
        """Cachea `payload`. Devuelve la entrada (referencia FUERTE para el caller).

        El TTL se deriva de `kind` (user_scope=3600s, permission=86400s) salvo
        que se pase explícito. Se devuelve la entrada para que el llamante pueda
        retener una referencia fuerte si quiere mantenerla viva.
        """
        if ttl is None:
            ttl = _TTL_BY_KIND.get(kind, TTL_USER_SCOPE)
        entry = RLSCacheEntry(
            payload=payload,
            expires_at=time.time() + ttl,
            kind=kind,
            key_raw=key.raw,
        )
        with self._lock:
            self._store[key.digest] = entry  # almacenado por referencia DÉBIL
            self._stats["sets"] += 1
        return entry

    def invalidate(self, key: RLSCacheKey) -> bool:
        """Elimina una entrada concreta. True si existía."""
        with self._lock:
            return self._store.pop(key.digest, None) is not None

    def invalidate_user(self, user_id: str) -> int:
        """Invalida todas las entradas de un usuario (logout / cambio de rol).

        Coincide por prefijo `user_id::` sobre la forma legible almacenada.
        """
        prefix = f"{user_id}::"
        removed = 0
        with self._lock:
            for digest in list(self._store.keys()):
                entry = self._store.get(digest)
                if entry is not None and entry.key_raw.startswith(prefix):
                    self._store.pop(digest, None)
                    removed += 1
        return removed

    def clear(self) -> None:
        with self._lock:
            self._store.clear()

    def __len__(self) -> int:
        with self._lock:
            return len(self._store)

    def stats(self) -> Dict[str, Any]:
        with self._lock:
            hits = self._stats["hits"]
            total = hits + self._stats["misses"]
            hit_rate = round(100.0 * hits / total, 2) if total else 0.0
            return {
                "backend": "weakvalue-inmem",
                "entries": len(self._store),
                "ttl_user_scope": TTL_USER_SCOPE,
                "ttl_permission": TTL_PERMISSION,
                "hit_rate_percent": hit_rate,
                **dict(self._stats),
            }


# Instancia compartida por proceso (cada worker tiene la suya).
_cache = RLSCache()


# ---------------------------------------------------------------------------
# Helpers a nivel de módulo (API funcional cómoda).
# ---------------------------------------------------------------------------
def make_key(user_id: str, scope_id: Any, role_name: str) -> RLSCacheKey:
    return RLSCacheKey(str(user_id), str(scope_id), str(role_name))


def get_cached(user_id: str, scope_id: Any, role_name: str) -> Optional[Dict[str, Any]]:
    entry = _cache.get(make_key(user_id, scope_id, role_name))
    return entry.payload if entry is not None else None


def set_cached(
    user_id: str,
    scope_id: Any,
    role_name: str,
    payload: Dict[str, Any],
    kind: str = "user_scope",
    ttl: Optional[int] = None,
) -> RLSCacheEntry:
    return _cache.set(make_key(user_id, scope_id, role_name), payload, kind=kind, ttl=ttl)


def invalidate_user(user_id: str) -> int:
    return _cache.invalidate_user(str(user_id))


def stats() -> Dict[str, Any]:
    return _cache.stats()


def get_cache() -> RLSCache:
    return _cache
