# 1.0a11 — Premium materials and inventory workspace

- Replace inventory debug text with reusable gold-trimmed material cards and framed item icons.
- Show aligned bag, reserved, and free quantities; retain unknown values and cached storage provenance.
- Add direct Inventory, Recipe, Characters and Reservations tabs, structured summaries, source tooltips and item-based pagination.
- Include reservation-only materials in inventory; search by item, ID or source. Preserve native-style recipe list and crafting queues.

# 1.0a10 — Native-style recipe browser

- Default to a compact category-based, single-line recipe list, difficulty-colored names and small item icons.
- Show available quantities only when verified; keep native-only actions distinct and hide zero-count clutter.
- Keep the larger availability-first layout as an optional saved view. Preserve recipe details, pricing, leveling, reservations and queues.

# 1.0a9 — Availability-first recipe browser

- Group learned recipes by ready, native crafting, missing materials, unavailable and unverified status; preserve optional category view.
- Replace bracketed counts with explicit Make N and material status; separate difficulty from availability.
- Larger framed icons, two-line recipe cards, concise headers and ready summary. Filter cycles directly from Learned to Can make.
- Calculate availability against unlocked bag materials and reservations, with conservative native recipe and cooldown handling.

# 1.0a8 — Premium recipe detail panel

- Gold-trimmed recipe header, larger framed item icons, distinct learning state, favorite indicator and queue controls.
- Replace cramped raw metadata with aligned recipe facts, colored skill thresholds and readable market estimates; collapse wholly unknown prices into one prompt.
- Prioritize individually framed reagent rows with colored owned/required counts and retained inventory tooltips.
- One scrolling detail region; pinned crafting footer. Correct recipe list row alignment. Keep existing queue and native crafting behavior.

# 1.0a7 — Continuous crafting queue

- Start queue requests the available batch, tracks confirmed casts, then advances to the next saved recipe using the native API when allowed.
- Pause after current batch; preserve progress on interruption, combat, missing materials, recipe changes, or client restrictions.
- Client-rejected transitions wait for explicit input; no protection bypass or automatic retry. Different professions require opening the next profession.

# 1.0a6 — Native UI fallback repair

- Stop resizing or changing native profession frame strata; preserve attached addon layout.
- Restore original native alpha and interactive child mouse states when handing back to Default UI; validate native crafting controls.
- Honor Replace OFF during event and polling paths; add `/cf replace off` recovery command.
- Fail open if protected controls cannot be safely concealed.

# 1.0a5 — Crafting queue batches and clearer progress

- Craft available quantity for the current step in one native batch request; retain Craft 1.
- Show next recipe, requested batch progress, confirmed crafts and remaining quantities; display blocking reasons.
- Leveling batches are bounded by remaining skill points and trained cap; no unattended next-recipe casting.

# 1.0a4 — Profession book and crafting redesign

- Detect learned professions, replace the profession book entry point, and retain native fallback.
- Group recipes by observed native category with collapsible headers; unknown categories remain explicit.
- Restyle crafting controls, add recipe/reagent icons and dynamic character-specific navigation.

# 1.0a3 — Live profession detection repair

- Normalize parent and child skill lines, use positive skill/max pairs and verified native list membership.
- Prevent repeated list updates from restarting active scans; report learned counts and rejected IDs.
- Default to Learned when opening a profession; replacement enabled for unset preferences. Add /cf refresh.

# 1.0a2 — Native profession replacement

- Replace the visible native profession panel by default, retaining its internal session for data and crafting.
- Default UI and /cf native restore the panel, X/Escape close it, and /cf switches back.
- Standard direct crafting defaults on for new settings; unsupported recipes retain native fallback.
- Add simulated native replacement, restoration, linked-view and close tests.

# 1.0a1 — Local QA alpha

- Integrated all major CraftForth modules for Forever interface 16001.
- Add original packaged hammer/anvil icon, combat/map safeguards, event diagnostics and cross-module UI smoke test.
- No public release; see docs/qa-1.0a1.md.

# Changelog

## 0.1.0-dev
- Establish Forever-only development target and project architecture.
- Add saved-variable bootstrap and diagnostic slash commands.
- Add manifest validation, Lua syntax checks, bootstrap tests and development-only ZIP packaging.
- No crafting interface or profession optimization implemented yet.

- Add Forever API capability detection and normalized skill, recipe, bag, item and price readers.
- Add guarded event registration and /cf api diagnostics; keep native crafting UI unchanged.
- Add API contract regression tests; live client verification pending.

- Import 2485 client-derived profession-recipe records and 4151 linked item records with source attribution.
- Add reproducible generator, catalog indexes, search, conservative live-eligibility gate and regression tests.

- Add dark steel/gold crafting window, profession selector, search, filters, favorites, reagent details and native fallback.
- Add opt-in experimental standard crafting and crafting model tests.

- Add character-scoped bag and bank snapshots, shared bank deduplication, skill/recipe observations, material reservations and dependency expansion.
- Add Materials screen, source tooltips, missing quantities and inventory regression tests.

- Add native full AH scan, market snapshots, bounded scan history, quantity-aware stack quotes and explicit missing/stale states.
- Add optional Auctionator fallback, observed vendor prices, manual overrides, fee estimates and Market screen.

- Add six-mode full-route leveling optimizer, cumulative market-depth pricing, intermediate output reuse, conditional trainer hints, orange-only option and skill-up estimates.
- Add Leveling screen with consolidated acquisition list, live recalculation and next-recipe navigation.

- Add persistent manual and leveling queues, dependency-aware material reservations, live shopping deficits, acquisition tracking and explicit spend recording.
- Add queue craft requests, matching cast tracking, skill-based advancement, manual confirmation and guarded recovery.

- Add recipe profitability rankings, cash versus economic cost, vendor/AH comparisons, ROI, margins, deposit scenarios and supply observations.
- Add recursive procurement estimates, optional cached account recipes and atomic multi-step queue import.

- Add profitability scanner with economic profit, cash gain, ROI, margins, break-even asks, vendor/AH comparisons and deposit scenarios.
- Add recursive procurement and atomically queue verified craft sequences; include cached character opportunities as reference only.

- Add observed recipe collection, teaching-item acquisition hints, specialization checks, gathering zone references and queue shopping links.
- Add camping fixture browser, live camp aura and held-item cooldown timers, Merchant's Favor and read-only profession Legacy perks.
