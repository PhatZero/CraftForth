# Development roadmap

- [x] 1. Concept and naming
- [x] 2. Product specification and initial research
- [x] 3. Branding direction and interface design concept
- [ ] 4. Repository infrastructure; finish when CI and package validation pass
- [ ] 5. Forever API compatibility layer and runtime verification
- [ ] 6. Verified profession data pipeline
- [ ] 7. Crafting UI and native fallback
- [ ] 8. Inventory and material accounting
- [ ] 9. Native AH pricing and optional integrations
- [ ] 10. Dynamic full-route leveling optimization
- [ ] 11. Crafting queue and shopping list
- [ ] 12. Market, profitability, make-vs-buy
- [ ] 13. Collection, gathering, camping, eligible perks
- [ ] 14. Regression tests, performance checks, local QA build
- [ ] 15. User QA approval and explicit public release

Leveling strategies: Cheapest, Fastest, Guaranteed (where verified), Inventory, Profitable, Balanced. Consider market depth, vendor prices, owned stock, recipe learning costs, skill-up reliability, cooldowns, intermediate outputs, estimated resale and fees. Price provenance and freshness are mandatory.

QA gates: install/reload without errors; safe default UI fallback; actual craft clicks; no invalid events or taint; accurate materials and prices; recalculation after skill/inventory changes; incomplete-data handling; account isolation; map and EllesmereUI behavior; no fake data. No public release until user approval.
