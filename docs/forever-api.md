# Forever API compatibility

Target: interface 16001, modern namespaces. Reference snapshots include build 70790 and 70959; not a live-client certification.

References:
- https://github.com/Atraeau/WoW-Addons/blob/main/docs/api/README.md
- https://wowaddons.gg/forever-api/C_TradeSkillUI
- https://wowaddons.gg/forever-api/C_SkillInfo
- https://wowaddons.gg/forever-api/C_Container
- https://wowaddons.gg/forever-api/C_Item
- https://github.com/Atraeau/WoW-Addons/blob/main/docs/api/Auction-Mail-Trade/C_AuctionHouse.md
- https://github.com/Gethe/wow-ui-source/tree/forever
- https://professionsforever.github.io/

Runtime layer: ns.API. Skill(id), SkillLines(), ProfessionContext(), RecipeIDs(), Recipe(id), Container(bag), Bags(), Item(id), AuctionatorPrice(id), AuctionBrowse(), Capabilities(), Build(), Diagnostics(). Return nil and a reason when data cannot be read; some recipe records are intentionally partial. Recipe slots preserve alternatives and currency IDs; don't flatten to independent mandatory materials. Relative difficulty is raw, not a probability. Enumeration API names are feature-detected candidates, not a guarantee; filtered results are not a full catalog. Current profession can be linked/remote; consumers must validate ownership and context. Bag counts exclude bank and alts; bank snapshots require explicit verified container scope and open-bank lifecycle. Auction browse prices are raw observations, not executable quotes; no queries or purchases in this phase. Auctionator retrieval time is not market data age. Market partitioning and price normalization belong to phase 9.

Client verification: /cf api prints client version and capabilities. Open each crafting profession and compare skill, recipe enumeration, output quantities, mandatory and optional reagent slots with native UI. Verify enchanting separately. Test bag, bank and AH lifecycle events; validate recipe events and catalog scope. Confirm crafting action signatures, hardware-click behavior and secure restrictions before enabling custom craft controls. RequestCraft intentionally refuses all custom craft actions until that verification; Blizzard UI remains unchanged. No automated casting or purchasing. Camping and Legacy APIs need separate research; no invented events. Tests are synthetic API contract tests only, not in-game QA.

Known Forever behavior: GetAllRecipeIDs may be absent; filtered enumeration is partial, never use it to remove learned records. Skip reads while IsDataSourceChanging reports true. See https://www.curseforge.com/wow/addons/togprofessionmaster/files/9649375/additional-files and https://github.com/sjdodge123/mailworthy . Diagnostics also read skill rows, bag slots and the open profession's first visible recipe without modifying filters or initiating crafts.
