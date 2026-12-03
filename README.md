# CraftForth

**Craft smarter. Level faster. Spend less.**

Standalone profession interface replacement for World of Warcraft: Forever. Target interface 16001, pending client validation.

## Status
Development infrastructure only. Not ready for gameplay or public distribution. Local QA approval is required before any release.

## Goals
- Replace the default crafting interface with a searchable recipe browser and crafting queue.
- Optimize full profession leveling routes using realm-specific auction prices, skill-up likelihood, inventory, and intermediate materials.
- Track crafting costs, shopping lists, recipe collection, gathering, and eligible Forever-specific features.
- Support optional integrations without requiring other addons.

## Development
Requires Python 3 and Lua 5.1 (`lua5.1`, `luac5.1`).
Run `python3 scripts/validate.py`, then `lua5.1 tests/bootstrap.lua` and `python3 scripts/package.py`.
The package is created in `dist/`; extract it into Interface/AddOns for local QA only. GitHub Actions validates and uploads a test artifact without publishing releases.
See docs/ for architecture and the roadmap.
