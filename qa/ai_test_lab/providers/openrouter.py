from __future__ import annotations

import base64
import json
import os
import urllib.error
import urllib.request
from dataclasses import dataclass
from typing import Any


class OpenRouterError(RuntimeError):
    """Raised on OpenRouter HTTP or payload errors."""


@dataclass(frozen=True)
class ModelCapability:
    id: str
    name: str
    is_free: bool
    supports_image_input: bool
    supports_tools: bool
    context_length: int


class OpenRouterClient:
    """Minimal, zero-dependency OpenRouter API client."""

    def __init__(
        self,
        api_key: str | None = None,
        chat_url: str = "https://openrouter.ai/api/v1/chat/completions",
        models_url: str = "https://openrouter.ai/api/v1/models",
        timeout_seconds: int = 45,
    ) -> None:
        self.api_key = api_key or os.environ.get("OPENROUTER_API_KEY", "").strip()
        self.chat_url = chat_url
        self.models_url = models_url
        self.timeout_seconds = timeout_seconds

    @property
    def has_key(self) -> bool:
        return bool(self.api_key)

    def fetch_models(self) -> list[ModelCapability]:
        req = urllib.request.Request(
            self.models_url,
            headers={"Accept": "application/json"},
            method="GET",
        )
        try:
            with urllib.request.urlopen(req, timeout=self.timeout_seconds) as resp:
                data = json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as exc:
            raise OpenRouterError(f"HTTP {exc.code} fetching models") from exc
        except Exception as exc:  # noqa: BLE001
            raise OpenRouterError(f"Failed to fetch models: {exc}") from exc

        results: list[ModelCapability] = []
        for item in data.get("data", []):
            mid = str(item.get("id", ""))
            if not mid:
                continue
            pricing = item.get("pricing") or {}
            prompt_price = str(pricing.get("prompt", "1"))
            comp_price = str(pricing.get("completion", "1"))
            is_free = (
                mid.endswith(":free")
                or mid == "openrouter/free"
                or (prompt_price in ("0", "0.0") and comp_price in ("0", "0.0"))
            )
            arch = item.get("architecture") or {}
            input_mods = arch.get("input_modalities") or []
            supports_image = "image" in input_mods or "vl" in mid.lower()
            supported_params = item.get("supported_parameters") or []
            supports_tools = "tools" in supported_params
            ctx = int(item.get("context_length") or 0)
            results.append(
                ModelCapability(
                    id=mid,
                    name=str(item.get("name", mid)),
                    is_free=is_free,
                    supports_image_input=supports_image,
                    supports_tools=supports_tools,
                    context_length=ctx,
                )
            )
        return results

    def chat_completion(
        self,
        model: str,
        messages: list[dict[str, Any]],
        max_tokens: int = 1000,
        temperature: float = 0.2,
    ) -> dict[str, Any]:
        if not self.api_key:
            raise OpenRouterError("OPENROUTER_API_KEY is not set.")

        payload = {
            "model": model,
            "messages": messages,
            "max_tokens": max_tokens,
            "temperature": temperature,
        }
        body = json.dumps(payload).encode("utf-8")
        req = urllib.request.Request(
            self.chat_url,
            data=body,
            headers={
                "Authorization": f"Bearer {self.api_key}",
                "Content-Type": "application/json",
                "HTTP-Referer": "https://samyukt.pro/kairos",
                "X-Title": "Kairos AI Test Lab",
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=self.timeout_seconds) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as exc:
            err_body = ""
            try:
                err_body = exc.read().decode("utf-8", errors="ignore")[:300]
            except Exception:  # noqa: BLE001
                pass
            raise OpenRouterError(
                f"OpenRouter HTTP {exc.code} for {model}: {err_body}"
            ) from exc
        except Exception as exc:  # noqa: BLE001
            raise OpenRouterError(
                f"OpenRouter request failed for {model}: {exc}"
            ) from exc

    @staticmethod
    def encode_image_message(
        prompt: str,
        image_bytes: bytes,
        mime_type: str = "image/png",
    ) -> list[dict[str, Any]]:
        b64 = base64.b64encode(image_bytes).decode("ascii")
        return [
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": prompt},
                    {
                        "type": "image_url",
                        "image_url": {"url": f"data:{mime_type};base64,{b64}"},
                    },
                ],
            }
        ]
