from __future__ import annotations

import argparse
import json
from pathlib import Path

from ..providers.model_router import ModelRouter
from ..providers.openrouter import OpenRouterClient
from ..providers.rate_limiter import RateLimiter
from .orchestrator import load_config, run_lab


def main() -> int:
    parser = argparse.ArgumentParser(description="Kairos AI Test Lab CLI")
    parser.add_argument("--health-check", action="store_true", help="Verify OpenRouter connectivity & model capabilities")
    parser.add_argument("--persona", default="minimal_user", help="Persona ID from personas.json")
    parser.add_argument("--scenario", default="smoke_navigation", help="Scenario ID from scenarios.json")
    parser.add_argument("--device", default=None, help="ADB device serial (optional)")
    parser.add_argument("--max-steps", type=int, default=6, help="Maximum interaction steps")
    args = parser.parse_args()

    base_dir = Path(__file__).resolve().parent.parent
    if args.health_check:
        cfg = load_config(base_dir)["models"]
        client = OpenRouterClient(
            chat_url=cfg["chat_completions_url"],
            models_url=cfg["models_url"],
        )
        router = ModelRouter(
            client=client,
            limiter=RateLimiter(),
            roles=cfg["roles"],
        )
        print(json.dumps(router.health_check(), indent=2))
        return 0

    report = run_lab(
        base_dir=base_dir,
        persona_id=args.persona,
        scenario_id=args.scenario,
        device_id=args.device,
        max_steps=args.max_steps,
    )
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
