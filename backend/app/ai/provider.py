"""The one place that calls an AI service (H-CQ-3, H-REL-1, H-AI-1).

Ollama Cloud (default): POST {base}/api/chat with `Authorization: Bearer <key>`,
`format` set to a JSON schema, `stream: false`; answer in `message.content`,
token counts in `prompt_eval_count` / `eval_count` (docs.ollama.com, 26 Dec 2026).
OpenRouter: OpenAI-style /chat/completions, kept as a switchable alternative.
"""

import random
import time
from dataclasses import dataclass
from typing import Any, Protocol

import httpx

from app.config import get_settings


@dataclass(frozen=True)
class Prompt:
    """Messages plus the JSON schema the answer must follow."""

    messages: list[dict[str, str]]
    schema: dict[str, Any]


class ProviderError(Exception):
    """Any failure talking to the AI service (timeout, HTTP error, empty answer)."""


@dataclass(frozen=True)
class ChatResult:
    """Model answer plus usage numbers (never logged with text)."""

    content: str
    model: str
    input_tokens: int
    output_tokens: int
    latency_ms: int


class Provider(Protocol):
    """A chat backend."""

    def chat(self, model: str, prompt: Prompt, timeout_s: float) -> ChatResult:
        """Return the model's answer or raise ProviderError."""
        ...


class OllamaCloud:
    """Ollama's hosted API."""

    def chat(self, model: str, prompt: Prompt, timeout_s: float) -> ChatResult:
        """Call /api/chat with a JSON-schema format and thinking off."""
        s = get_settings()
        payload = {
            "model": model,
            "messages": prompt.messages,
            "format": prompt.schema,
            "stream": False,
            "think": False,
            "options": {"temperature": 0.3, "num_predict": 600},
        }
        data, ms = _post(f"{s.ollama_base_url}/api/chat", s.ollama_api_key, payload, timeout_s)
        content = str((data.get("message") or {}).get("content") or "").strip()
        if not content:
            raise ProviderError("empty answer (reasoning only or no content)")
        return ChatResult(
            content,
            model,
            int(data.get("prompt_eval_count") or 0),
            int(data.get("eval_count") or 0),
            ms,
        )


class OpenRouter:
    """OpenRouter's OpenAI-compatible API."""

    def chat(self, model: str, prompt: Prompt, timeout_s: float) -> ChatResult:
        """Call /chat/completions with a JSON-schema response format."""
        s = get_settings()
        payload = {
            "model": model,
            "messages": prompt.messages,
            "max_tokens": 600,
            "temperature": 0.3,
            "response_format": {
                "type": "json_schema",
                "json_schema": {"name": "answer", "strict": True, "schema": prompt.schema},
            },
        }
        data, ms = _post(
            f"{s.openrouter_base_url}/chat/completions", s.openrouter_api_key, payload, timeout_s
        )
        try:
            content = str(data["choices"][0]["message"]["content"] or "").strip()
        except (KeyError, IndexError, TypeError) as exc:
            raise ProviderError("unexpected response shape") from exc
        if not content:
            raise ProviderError("empty answer")
        usage = data.get("usage") or {}
        return ChatResult(
            content,
            model,
            int(usage.get("prompt_tokens") or 0),
            int(usage.get("completion_tokens") or 0),
            ms,
        )


def _post(
    url: str, key: Any, payload: dict[str, Any], timeout_s: float
) -> tuple[dict[str, Any], int]:
    secret = key.get_secret_value() if key is not None else ""
    if not secret:
        raise ProviderError("no API key configured")
    start = time.perf_counter()
    try:
        r = httpx.post(
            url,
            json=payload,
            timeout=timeout_s,
            headers={"Authorization": f"Bearer {secret}"},
        )
        r.raise_for_status()
        data = r.json()
    except (httpx.HTTPError, ValueError) as exc:
        raise ProviderError(type(exc).__name__) from exc
    if not isinstance(data, dict):
        raise ProviderError("response is not an object")
    return data, int((time.perf_counter() - start) * 1000)


def get_provider(name: str) -> Provider:
    """Provider by config name."""
    return OpenRouter() if name == "openrouter" else OllamaCloud()


def call_with_retry(provider: Provider, model: str, prompt: Prompt, timeout_s: float) -> ChatResult:
    """One try plus one retry with backoff and jitter (H-AI-1, H-REL-1)."""
    try:
        return provider.chat(model, prompt, timeout_s)
    except ProviderError:
        time.sleep(0.3 + random.random() * 0.4)  # noqa: S311 - jitter, not crypto
        return provider.chat(model, prompt, timeout_s)
