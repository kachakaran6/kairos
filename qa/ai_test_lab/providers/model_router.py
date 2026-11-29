from __future__ import annotations

from dataclasses import dataclass
from typing import Any

from .openrouter import ModelCapability, OpenRouterClient, OpenRouterError
from .rate_limiter import RateLimiter


@dataclass
class ModelRouter:
    """Routes logical agent roles to verified OpenRouter models with fallback."""

    client: OpenRouterClient
    limiter: RateLimiter
    roles: dict[str, str]
    _catalog_cache: dict[str, ModelCapability] | None = None

    def refresh_catalog(self) -> dict[str, ModelCapability]:
        models = self.client.fetch_models()
        self._catalog_cache = {m.id: m for m in models}
        return self._catalog_cache

    def select_model(self, role: str, require_vision: bool = False) -> str:
        preferred = self.roles.get(role) or self.roles.get("fallback", "openrouter/free")
        fallback = self.roles.get("fallback", "openrouter/free")

        if self.limiter.is_cooled_down(preferred):
            return fallback

        if self._catalog_cache is not None and preferred in self._catalog_cache:
            cap = self._catalog_cache[preferred]
            if require_vision and not cap.supports_image_input:
                # Find any free vision-capable model in catalog
                for candidate in self._catalog_cache.values():
                    if candidate.is_free and candidate.supports_image_input:
                        return candidate.id
                return fallback
        return preferred

    def complete(
        self,
        role: str,
        messages: list[dict[str, Any]],
        max_tokens: int = 900,
        require_vision: bool = False,
    ) -> tuple[str, str, dict[str, Any]]:
        """Returns `(model_used, text_content, usage_dict)`."""
        model = self.select_model(role, require_vision=require_vision)
        fallback = self.roles.get("fallback", "openrouter/free")

        try:
            resp = self.limiter.run_with_limits(
                model,
                lambda: self.client.chat_completion(
                    model=model,
                    messages=messages,
                    max_tokens=max_tokens,
                ),
            )
        except OpenRouterError:
            if model == fallback:
                raise
            resp = self.limiter.run_with_limits(
                fallback,
                lambda: self.client.chat_completion(
                    model=fallback,
                    messages=messages,
                    max_tokens=max_tokens,
                ),
            )
            model = fallback

        choices = resp.get("choices") or []
        content = ""
        if choices:
            msg = choices[0].get("message") or {}
            content = str(msg.get("content") or "")
        usage = resp.get("usage") or {}
        return model, content, usage

    def health_check(self) -> dict[str, Any]:
        catalog = self.refresh_catalog()
        free_models = [m for m in catalog.values() if m.is_free]
        vision_free = [m for m in free_models if m.supports_image_input]
        return {
            "has_api_key": self.client.has_key,
            "total_models": len(catalog),
            "free_models": len(free_models),
            "free_vision_models": len(vision_free),
            "configured_roles": dict(self.roles),
            "roles_present_in_catalog": {
                role: (mid in catalog) for role, mid in self.roles.items()
            },
        }
