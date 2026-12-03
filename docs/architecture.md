# Architecture

Runtime code lives under CraftForth/. The TOC explicitly lists executable files in dependency order. Only manifest-listed runtime files and explicitly approved media will be packaged. No mock recipes in production.

| Layer | Contract |
| --- | --- |
| Core | Saved-variable migrations, event lifecycle, diagnostics |
| API | Feature-detected Forever API adapters; no unverified events registered |
| Data | Verified recipe/item/source records with client version and provenance |
| Engines | Pure Lua pricing, inventory accounting, dependency resolution and leveling optimization |
| Modules | Crafting, leveling, market, materials, collection, gathering, camping |
| UI | Native WoW frames; scalable, movable, resizable; safe Blizzard fallback |
| Integrations | Optional Auctionator and other verified providers; no hard dependencies |
| Media | Licensed original logo, icons, textures |

## Data and safety
Use integer copper amounts. Unknown price is nil, never zero; retain source, observation timestamp, market identity and available quantity when known. Separate bag availability from cached bank and alt counts; never assume alt items can be accessed immediately. Preserve existing inventory value separately from out-of-pocket spending. Skill-up probabilities must be evidence-based or explicitly uncertain. Retain completed steps and account for intermediate materials when replanning. Optimize a bounded full route with a documented approximation if exact optimization is impractical. Never silently auto-purchase or automate protected actions. Keep native UI usable until replacement is validated.

## UI
Dark steel and Forge Gold (#D9B267); native fonts; default 960x620, minimum 720x460; 75–150% scale; persistent window position; Escape closes; /cf and /craftforth; optional minimap button, map visibility and EllesmereUI compatibility. Sections: Overview, Crafting, Leveling, Market, Materials, Collection, Gathering, Camping, Settings. Opening a learned crafting profession should route directly to its recipe browser after the adapter is validated.

## Client gate
16001 is the initial target, not proof of compatibility. Verify GetBuildInfo, trade/craft APIs and events, secure interaction requirements, auction scanning/throttles and price-provider signatures, bank/bag data, skill thresholds, camp/Legacy perks, and all supported professions in the live client. Do not suppress the original frame until recovery and close behavior are tested.
