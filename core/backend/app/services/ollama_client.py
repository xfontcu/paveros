"""
OllamaClient - PaverOS

Wrapper async common para llamadas a Ollama local en puerto 11435.
Centraliza:
  - URL base canonico (11435 obligatorio - 11434 lo usa wslrelay+docker)
  - Timeouts y manejo de errores estandarizado
  - Endpoints /api/generate, /api/chat y /api/tags
  - Logging consistente con context staff_id + modelo
  - Mockeable en tests: parchear app.services.ollama_client.OllamaClient

Usado por:
  - app/api/routes/security_ai.py    (paverbd-security:8b)
  - app/api/routes/ingenieria_chat.py (paverbd-experts:7b-v3.1)
  - app/api/routes/ai_chat.py         (general chat conversacional)
  - F:/PaverOS/GrupoPaver/Paver/Ingenieria/llm/rag_pipeline.py (espejo)

Director Xavier Fontcuberta 2026-06-02 PaverOS GrupoPaver
PGO: cada consumer encuentra una sola fuente de verdad para LLM local.

NO importa BD ni JWT - solo wrap HTTP + serializacion + errores.
"""
import logging
import time
from dataclasses import dataclass
from typing import Any, Optional

import httpx

logger = logging.getLogger(__name__)


# ── Constantes canonicas ────────────────────────────────────────────────────
# Puerto 11435 obligatorio: 11434 colisiona wslrelay+docker (2026-06-02 Director).
# Cualquier cambio aqui requiere sincronizar manifest.yaml + rag_pipeline.py.
OLLAMA_BASE_URL: str = "http://127.0.0.1:11435"

# Timeout HTTP por defecto (segundos). Tarea Director: 60s consulta Ollama.
DEFAULT_TIMEOUT_S: float = 60.0

# Timeout corto health check / model list
HEALTH_TIMEOUT_S: float = 5.0


# ── Excepciones especificas ─────────────────────────────────────────────────
class OllamaError(Exception):
    """Error base para llamadas Ollama envuelto por este cliente."""

    def __init__(self, message: str, *, code: str = "ollama_error",
                 status: Optional[int] = None) -> None:
        super().__init__(message)
        self.code = code
        self.status = status


class OllamaTimeoutError(OllamaError):
    """Timeout esperando respuesta de Ollama."""

    def __init__(self, message: str, *, timeout_s: float) -> None:
        super().__init__(message, code="timeout", status=504)
        self.timeout_s = timeout_s


class OllamaConnectionError(OllamaError):
    """Ollama 11435 no responde (servicio caido)."""

    def __init__(self, message: str) -> None:
        super().__init__(message, code="connection_refused", status=503)


# ── Resultado normalizado ───────────────────────────────────────────────────
@dataclass
class OllamaResult:
    """Resultado de /api/generate o /api/chat normalizado.

    Atributos:
      response: texto generado (sin trim del cliente).
      model: nombre del modelo que respondio.
      tokens_used: eval_count + prompt_eval_count (puede ser 0).
      eval_count: tokens de salida.
      prompt_eval_count: tokens de entrada.
      ms_total: latencia medida por este cliente (cliente -> ollama -> cliente).
      done: True si Ollama marco done=true.
      raw: dict crudo de Ollama (utilidad debug).
    """

    response: str
    model: str
    tokens_used: int
    eval_count: int
    prompt_eval_count: int
    ms_total: int
    done: bool
    raw: dict


# ── Cliente ─────────────────────────────────────────────────────────────────
class OllamaClient:
    """Cliente async minimo para Ollama HTTP API.

    Uso:
        async with OllamaClient(timeout_s=60.0) as client:
            result = await client.generate(
                model="paverbd-security:8b",
                prompt="...",
                temperature=0.3,
            )

    O sin context manager (crea AsyncClient interno por llamada):
        client = OllamaClient()
        result = await client.generate(...)
    """

    def __init__(
        self,
        base_url: str = OLLAMA_BASE_URL,
        timeout_s: float = DEFAULT_TIMEOUT_S,
    ) -> None:
        self.base_url: str = base_url.rstrip("/")
        self.timeout_s: float = float(timeout_s)
        self._client: Optional[httpx.AsyncClient] = None

    async def __aenter__(self) -> "OllamaClient":
        self._client = httpx.AsyncClient(timeout=httpx.Timeout(self.timeout_s))
        return self

    async def __aexit__(self, exc_type, exc, tb) -> None:
        if self._client is not None:
            await self._client.aclose()
            self._client = None

    # ── Helpers internos ────────────────────────────────────────────────────
    async def _post_json(self, path: str, payload: dict) -> dict:
        """POST a {base_url}{path} con JSON, devuelve dict parseado."""
        url = f"{self.base_url}{path}"
        client = self._client or httpx.AsyncClient(
            timeout=httpx.Timeout(self.timeout_s)
        )
        owns_client = self._client is None
        try:
            resp = await client.post(url, json=payload)
            resp.raise_for_status()
            return resp.json()
        except httpx.TimeoutException as exc:
            logger.warning("Ollama timeout %s %s: %s", path, payload.get("model"), exc)
            raise OllamaTimeoutError(
                f"Ollama timeout {self.timeout_s}s en {path}",
                timeout_s=self.timeout_s,
            ) from exc
        except httpx.ConnectError as exc:
            logger.error("Ollama connection refused %s: %s", self.base_url, exc)
            raise OllamaConnectionError(
                f"Ollama no responde en {self.base_url}: {exc}"
            ) from exc
        except httpx.HTTPStatusError as exc:
            body = ""
            try:
                body = exc.response.text[:300]
            except Exception:
                body = ""
            logger.error(
                "Ollama HTTP %d %s: %s",
                exc.response.status_code, path, body,
            )
            raise OllamaError(
                f"Ollama HTTP {exc.response.status_code}: {body}",
                code="http_error",
                status=exc.response.status_code,
            ) from exc
        except ValueError as exc:  # json decode
            logger.error("Ollama respuesta no es JSON valido en %s: %s", path, exc)
            raise OllamaError(
                f"Respuesta no JSON desde Ollama en {path}",
                code="parse_error",
            ) from exc
        finally:
            if owns_client:
                await client.aclose()

    # ── API publica ─────────────────────────────────────────────────────────
    async def generate(
        self,
        model: str,
        prompt: str,
        *,
        temperature: float = 0.3,
        num_predict: int = 1024,
        system: Optional[str] = None,
        options: Optional[dict] = None,
    ) -> OllamaResult:
        """POST /api/generate (no-stream).

        Args:
            model: nombre exacto del modelo (e.g. "paverbd-security:8b")
            prompt: prompt completo (sistema embebido o prefijo).
            temperature: 0.0-1.0
            num_predict: max tokens a generar.
            system: opcional SYSTEM prompt (sobrescribe Modelfile).
            options: dict adicional que se pasa tal cual a Ollama options.
        """
        opts: dict[str, Any] = {
            "temperature": float(temperature),
            "num_predict": int(num_predict),
        }
        if options:
            opts.update(options)

        payload: dict[str, Any] = {
            "model": model,
            "prompt": prompt,
            "stream": False,
            "options": opts,
        }
        if system:
            payload["system"] = system

        t0 = time.time()
        data = await self._post_json("/api/generate", payload)
        ms_total = int((time.time() - t0) * 1000)

        response_text = data.get("response", "")
        if not isinstance(response_text, str):
            raise OllamaError(
                "Ollama devolvio 'response' no-string",
                code="parse_error",
            )
        eval_count = int(data.get("eval_count", 0) or 0)
        prompt_eval_count = int(data.get("prompt_eval_count", 0) or 0)

        return OllamaResult(
            response=response_text,
            model=data.get("model", model),
            tokens_used=eval_count + prompt_eval_count,
            eval_count=eval_count,
            prompt_eval_count=prompt_eval_count,
            ms_total=ms_total,
            done=bool(data.get("done", True)),
            raw=data,
        )

    async def chat(
        self,
        model: str,
        messages: list[dict],
        *,
        temperature: float = 0.3,
        num_predict: int = 1024,
        options: Optional[dict] = None,
    ) -> OllamaResult:
        """POST /api/chat (no-stream).

        Args:
            model: nombre del modelo.
            messages: lista de {role, content} (system/user/assistant).
            temperature, num_predict, options: igual que generate().
        """
        opts: dict[str, Any] = {
            "temperature": float(temperature),
            "num_predict": int(num_predict),
        }
        if options:
            opts.update(options)

        payload = {
            "model": model,
            "messages": messages,
            "stream": False,
            "options": opts,
        }
        t0 = time.time()
        data = await self._post_json("/api/chat", payload)
        ms_total = int((time.time() - t0) * 1000)

        msg = data.get("message", {}) or {}
        response_text = msg.get("content", "")
        if not isinstance(response_text, str):
            raise OllamaError(
                "Ollama chat devolvio message.content no-string",
                code="parse_error",
            )
        eval_count = int(data.get("eval_count", 0) or 0)
        prompt_eval_count = int(data.get("prompt_eval_count", 0) or 0)

        return OllamaResult(
            response=response_text,
            model=data.get("model", model),
            tokens_used=eval_count + prompt_eval_count,
            eval_count=eval_count,
            prompt_eval_count=prompt_eval_count,
            ms_total=ms_total,
            done=bool(data.get("done", True)),
            raw=data,
        )

    async def list_models(self) -> list[str]:
        """GET /api/tags. Lista los modelos disponibles localmente."""
        url = f"{self.base_url}/api/tags"
        client = self._client or httpx.AsyncClient(
            timeout=httpx.Timeout(HEALTH_TIMEOUT_S)
        )
        owns_client = self._client is None
        try:
            resp = await client.get(url)
            resp.raise_for_status()
            data = resp.json() or {}
            models = data.get("models", []) or []
            return [m.get("name", "") for m in models if isinstance(m, dict)]
        except httpx.TimeoutException as exc:
            raise OllamaTimeoutError(
                f"Timeout list_models {HEALTH_TIMEOUT_S}s",
                timeout_s=HEALTH_TIMEOUT_S,
            ) from exc
        except httpx.ConnectError as exc:
            raise OllamaConnectionError(
                f"Ollama no responde en {self.base_url}"
            ) from exc
        except httpx.HTTPStatusError as exc:
            raise OllamaError(
                f"Ollama HTTP {exc.response.status_code}",
                code="http_error",
                status=exc.response.status_code,
            ) from exc
        except (ValueError, KeyError, TypeError) as exc:
            raise OllamaError(
                "Respuesta /api/tags no parseable",
                code="parse_error",
            ) from exc
        finally:
            if owns_client:
                await client.aclose()

    async def health(self) -> dict:
        """Devuelve dict con disponibilidad Ollama y modelos.

        No lanza excepcion: degrada graceful con overall='down'.
        """
        result = {
            "ollama_url": self.base_url,
            "reachable": False,
            "models": [],
            "overall": "down",
        }
        try:
            models = await self.list_models()
            result["reachable"] = True
            result["models"] = models
            result["overall"] = "healthy" if models else "degraded"
        except OllamaError as exc:
            logger.warning("OllamaClient.health() failed: %s", exc)
        return result


# ── Singleton para reuso del AsyncClient ────────────────────────────────────
# El singleton sirve a routers que no quieren manejar context manager.
# Aceptable porque httpx.AsyncClient mantiene connection pool reusable.
_default_client: Optional[OllamaClient] = None


def get_ollama_client(
    timeout_s: float = DEFAULT_TIMEOUT_S,
) -> OllamaClient:
    """Devuelve un OllamaClient default (no async-context-managed).

    El caller no abre con async with — cada llamada crea su propio
    AsyncClient interno. Util para tests donde se mockea por instancia.
    """
    return OllamaClient(timeout_s=timeout_s)
