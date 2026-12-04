# CraftForth 1.0a1 — local QA

Target: WoW: Forever interface 16001. This alpha is not a public release. Back up existing CraftForth saved variables before replacing a development build. Exit the game, remove only the old CraftForth addon directory (not SavedVariables), extract the inner CraftForth-1.0a1.zip to Interface/AddOns, verify CraftForth/CraftForth.toc exists, log in and enable Lua errors with /console scriptErrors 1. Use /cf version and /cf api. /cf errors lists captured event failures. Report expected/actual behavior, screenshot and full Lua stack, character/profession/skill, client build and steps to reproduce. Do not share account credentials.

| ID | Test | Expected result |
|---|---|---|
| QA01 | Login, /reload, /cf version, /cf errors | Version 1.0a1; no Lua errors |
| QA02 | Minimap left click, drag, right click, /cf minimap; repeat with EllesmereUI | Opens, moves on rim, hides/restores; no flyout conflict |
| QA03 | Drag, resize, reload; open every section | Saved position/size, legible controls; only one section visible |
| QA04 | Open world map then close; enter/leave combat | CraftForth hides and restores when appropriate; no protected-action errors |
| QA05 | Open learned profession from spellbook; Default UI; Auto toggle | Correct profession, native fallback accessible, Auto toggle works |
| QA06 | Search recipes and reagents; All/Learned/Unlearned/Favorites/skill-up filters | Correct results, colors and favorites; filtered absence not missing |
| QA07 | Compare selected recipe, tools, live reagents and skill with native UI | Real quantities; unverified data marked reference |
| QA08 | Add/remove material, lock item, reserve material | Available craft count and missing stock update correctly |
| QA09 | Enable QA crafting; craft one standard recipe, Craft All small quantity, interrupt | Hardware-click only; actual output; no unsupported craft |
| QA10 | Bank open/close, deposit/withdraw, alt login, shared bank | Correct live/cached status; no double count; no invented access |
| QA11 | Scan faction AH, compare selected stack prices and depth, close mid scan | Correct unit/stack prices; old snapshot preserved on failure |
| QA12 | Manual override; stale/missing prices; optional Auctionator off/on; neutral market | Market isolation, provenance and unknown price handling |
| QA13 | Generate plan from live profession with all six strategies, orange-only, 10% buffer | Actual recipes; plausible route; explicit unknowns/training checkpoints |
| QA14 | Gain skill, learn recipe, train rank, acquire materials | Remaining route recalculates; no inferred skill gain |
| QA15 | Queue manual recipe, reorder, remove, reload; import leveling route | Persistent ordered queue, material reservations, explicit replacement |
| QA16 | Shopping list, extras, buy/move materials, record paid | Missing counts decrease; spending manual; no automatic purchase |
| QA17 | Craft next one item; interrupt; reload while pending; review/resume | Match actual casts and skill; no double counts, no timer craft |
| QA18 | Profit filters/sorts, quantity, fees and deposits, recursive procurement | Economic/cash estimates separate; unknowns explicit; ordered queue |
| QA19 | Collection counts/filters, teaching item shopping extra, specialization | Observed vs cached vs unknown, no false completion |
| QA20 | Mining, Herbalism, Skinning, Fishing; compare skills and zone suggestions | Rank/skill displayed; zones reference only; shortage links |
| QA21 | Inspect camp fixtures; queue one verified recipe; native placement | Actual material/cooldown info; no automatic placement |
| QA22 | Camp Benefits, Welcoming Campfire, Legacy ranks, Merchant's Favor | Compare against game; unreadable information stays unknown |
| QA23 | Switch characters, repeat core flows with and without Auctionator/EllesmereUI | Data isolated; no hard dependency; no errors |
| QA24 | Full AH scan and leveling plan; inspect FPS and addon memory via client tools | No prolonged freeze; report actual FPS/memory, no benchmark claim |

QA results: Pass / Fail / Blocked / Not run. All live cases initially Not run. Stop and report any Lua or protected action error before continuing that workflow. Do not publish to CurseForge until approval.
