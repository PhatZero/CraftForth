# CraftForth

**Craft smarter. Level faster. Spend less.**

Standalone profession interface replacement for World of Warcraft: Forever. Target interface 16001, pending client validation.

## Status
**1.0a2 — local alpha QA candidate.** All planned major modules are integrated. Automated tests are synthetic and do not certify in-game behavior. No public distribution until user QA approval. Native profession window replacement is enabled by default; Default UI or /cf native restores it. Standard direct crafting defaults on for new settings, still guarded.

## Goals
- Replace the default crafting interface with a searchable recipe browser and crafting queue.
- Optimize full profession leveling routes using realm-specific auction prices, skill-up likelihood, inventory, and intermediate materials.
- Track crafting costs, shopping lists, recipe collection, gathering, and eligible Forever-specific features.
- Support optional integrations without requiring other addons.

## Development
Requires Python 3 and Lua 5.1 (`lua5.1`, `luac5.1`).
Run `python3 scripts/validate.py`, then `lua5.1 tests/bootstrap.lua` and `python3 scripts/package.py`.
Run all tests via `for t in tests/*.lua; do lua5.1 "$t" || exit 1; done`. See [the 1.0a1 QA checklist](docs/qa-1.0a1.md).
The package is created in `dist/`; extract it into Interface/AddOns for local QA only. GitHub Actions validates and uploads a test artifact without publishing releases.
See docs/ for architecture and the roadmap.
