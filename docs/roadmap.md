# Development roadmap

- [x] 1. Concept and naming
- [x] 2. Product specification and initial research
- [x] 3. Branding direction and interface design concept
- [x] 4. Repository infrastructure; CI and package validation passed ([run 1](https://github.com/PhatZero/CraftForth/actions/runs/47122426707))
- [ ] 5. Forever API compatibility layer implemented; live-client verification and crafting actions pending
- [ ] 6. Static Forever catalog and generator implemented; baseline catalog CI passed ([run 5](https://github.com/PhatZero/CraftForth/actions/runs/47131850025)); supplemental sources and live verification pending
- [ ] 7. Crafting UI, minimap, native fallback and guarded craft request implemented; CI passed ([run 8](https://github.com/PhatZero/CraftForth/actions/runs/47231347319)); live QA and native-frame replacement pending
- [ ] 8. Inventory engine and materials UI implemented; live bank/alt and interface QA pending
- [ ] 9. Native replicate scanner, market pricing and quantity-aware estimates implemented; client QA pending
- [ ] 10. Dynamic full-route beam optimizer and Leveling interface implemented; CI passed ([run 48](https://github.com/PhatZero/CraftForth/actions/runs/47241679774)); live QA pending
- [ ] 11. Persistent queue, ordered material reservations and shopping interface implemented; CI passed ([run 67](https://github.com/PhatZero/CraftForth/actions/runs/47244400745)); live QA pending
- [ ] 12. Profitability rankings, recursive make-vs-buy, sale/deposit scenarios and atomic queue integration implemented; CI passed ([run 101](https://github.com/PhatZero/CraftForth/actions/runs/47250458266)); live QA pending
- [ ] 13. Collection, gathering reference and material integration, camping, cooldown and read-only perks implemented; baseline CI passed ([run 125](https://github.com/PhatZero/CraftForth/actions/runs/47255456335)); enriched references CI passed ([run 129](https://github.com/PhatZero/CraftForth/actions/runs/47255656812)); live QA pending
- [ ] 14. 1.0a1 local alpha, integrated UI smoke test, branding texture and QA checklist; live performance/compatibility pending
- [ ] 15. User QA approval and explicit public release

Leveling strategies: Cheapest, Fastest, Guaranteed (where verified), Inventory, Profitable, Balanced. Consider market depth, vendor prices, owned stock, recipe learning costs, skill-up reliability, cooldowns, intermediate outputs, estimated resale and fees. Price provenance and freshness are mandatory.

QA gates: install/reload without errors; safe default UI fallback; actual craft clicks; no invalid events or taint; accurate materials and prices; recalculation after skill/inventory changes; incomplete-data handling; account isolation; map and EllesmereUI behavior; no fake data. No public release until user approval.
