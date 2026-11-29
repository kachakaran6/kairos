# Kairos AI Test Lab — Architecture & Setup

Inspired by `pierridotite/mobile-agent-testers` (MIT), adapted from Claude Code to **OpenRouter** with zero Anthropic subscription required.

## Structure
- `qa/ai_test_lab/config/` — `models.json`, `devices.json`, `personas.json`, `scenarios.json`
- `qa/ai_test_lab/providers/` — `openrouter.py`, `model_router.py`, `rate_limiter.py`
- `qa/ai_test_lab/automation/` — `adb_driver.py` (allowlisted actions only), `screenshot.py`, `logcat.py`
- `qa/ai_test_lab/agents/` — `planner.py`, `explorer.py`, `visual_qa.py`, `accessibility.py`, `functional.py`, `reviewer.py`
- `qa/ai_test_lab/engine/` — `execution_loop.py`, `orchestrator.py`, `runner.py`
- `qa/ai_test_lab/reporting/` — `deduplicator.py`, `exporters.py` (Markdown, JSON, HTML, CSV)
- `.github/workflows/kairos-ai-test-lab.yml` — Manual `workflow_dispatch` Android emulator CI

## Quick Start
```bash
export OPENROUTER_API_KEY="sk-or-v1-..."
python -m unittest discover -s qa/ai_test_lab/tests
python -m qa.ai_test_lab.engine.runner --health-check
python -m qa.ai_test_lab.engine.runner --persona minimal_user --scenario smoke_navigation --max-steps 6
```

## Known Limitations
- **iOS Simulator execution** requires macOS GitHub Actions runners (paid) and is not enabled in the default Linux CI workflow.
- **Free model rate limits**: OpenRouter `:free` endpoints have per-minute/daily quotas; `RateLimiter` enforces `max_requests_per_run=40` and falls back to `openrouter/free`.
