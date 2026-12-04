local _,ns=...
local D={}
ns.ProfessionReference=D
-- Reference zones, not spawn coordinates or guaranteed skill-ups.
-- Sources: https://space4games.com/en/games-en/wow-forever-gathering-professions/
-- https://www.wowhead.com/forever/guide/professions/fishing/overview-leveling
-- https://wowbuildsforever.com/professions/fishing
D.Names={[129]="First Aid",[164]="Blacksmithing",[165]="Leatherworking",[171]="Alchemy",[182]="Herbalism",[185]="Cooking",[186]="Mining",[197]="Tailoring",[202]="Engineering",[333]="Enchanting",[356]="Fishing",[393]="Skinning"}
D.Order={171,164,333,202,165,197,185,129,182,186,393,356}
D.Gather={
[186]={
{1,64,"Copper Ore","Elwynn Forest; Dun Morogh","Durotar; Mulgore",{2770,2835}},
{65,124,"Tin / Silver","Westfall; Loch Modan","Silverpine Forest; The Barrens",{2771,2775,2836}},
{125,174,"Iron / Gold","Arathi Highlands; Thousand Needles",nil,{2772,2776,2838}},
{175,244,"Mithril / Truesilver","Badlands; Tanaris; The Hinterlands",nil,{3858,7911,7912}},
{245,300,"Thorium","Un'Goro Crater; Silithus; Winterspring",nil,{10620,12365}}},
[182]={
{1,69,"Peacebloom / Silverleaf / Earthroot","Elwynn Forest; Teldrassil","Durotar; Mulgore",{2447,765,2449,785}},
{70,114,"Briarthorn / Bruiseweed","Darkshore; Loch Modan","Silverpine Forest; The Barrens",{2450,3820,2453}},
{115,169,"Wild Steelbloom / Kingsblood","Wetlands; Hillsbrad Foothills","Hillsbrad Foothills; Stonetalon Mountains",{3355,3369,3356,3357,3818}},
{170,204,"Goldthorn / Khadgar's Whisker","Arathi Highlands; Stranglethorn Vale",nil,{3821,3358}},
{205,229,"Firebloom / Purple Lotus","Tanaris; Searing Gorge",nil,{4625,8831}},
{230,269,"Sungrass / Gromsblood","The Hinterlands; Felwood",nil,{8838,8845,8846}},
{270,300,"High-level herbs","Felwood; Un'Goro Crater; Winterspring; Eastern Plaguelands",nil,{13463,13465,13466,13467,13468}}},
[393]={
{1,74,"Low-level beasts","Elwynn Forest; Dun Morogh","Durotar; Mulgore",{2934,2318,783}},
{75,124,"Light / Medium Leather","Darkshore; Loch Modan","The Barrens",{2318,2319}},
{125,149,"Medium / Heavy Leather","Wetlands; Ashenvale; Hillsbrad Foothills",nil,{2319,4234}},
{150,204,"Heavy / Thick Leather","Stranglethorn Vale; Desolace; Badlands",nil,{4234,4304}},
{205,259,"Thick / Rugged Leather","Feralas; Tanaris; The Hinterlands",nil,{4304,8170}},
{260,300,"Rugged Leather","Un'Goro Crater; Winterspring; Silithus",nil,{8170,8171}}},
[356]={
{1,74,"Starter waters","Elwynn Forest; Dun Morogh","Durotar; Mulgore",{6291,6289}},
{75,149,"Low-level waters","Darkshore; Loch Modan","The Barrens; Silverpine Forest",{6289,6308}},
{150,224,"Mid-level waters","Ashenvale; Wetlands; Hillsbrad Foothills",nil,{6308,8365}},
{225,300,"Higher-level waters","Feralas; Tanaris; Un'Goro Crater",nil,{8365,4603}}}
}
-- Names and thresholds are reference hints. Catalog matching supplies item/recipe IDs.
-- https://wowfwiki.com/wiki/Camping ; https://foreverguide.net/professions/gathering/
D.Camp={
{185,1,"Basic Campfire","Cooking; capacity 3"},{185,90,"Journeyman Campfire","Capacity 5"},{185,200,"Expert Campfire","Capacity 10"},
{171,20,"Mana Well","Mana regeneration"},{171,140,"Fermenter"},{171,300,"Alchemy Laboratory"},
{164,20,"Sharpening Wheel","Strength"},{164,140,"Anvil"},{164,300,"Master Forge"},
{333,20,"Enchanted Lute","Armor, stats and resistances"},{333,140,"Arcane Salvager"},{333,300,"Arcane Forge"},
{202,20,"Reagent Bot","Reagent merchant"},{202,140,"Repair Bot"},{202,300,"Anarchist's Workbench"},
{165,20,"Camp Tent","Rested XP"},{165,125,"Tanning Rack"},{165,300,"Sewing Machine"},
{197,20,"Faction Banner","Spirit"},{197,140,"Spinning Wheel"},{197,300,"Loom"},
{185,140,"Cookie's Feast"},{185,300,"Iron Oven"},
{129,20,"First Aid Kit","Stamina"},{129,140,"Toxin Study"},{129,300,"Plague Doctor's Laboratory"},
{182,20,"Incense Candle","Intellect"},{182,140,"Greenhouse"},{182,300,"Seed Hybridizer"},
{186,20,"Lodestone","Melee attack power"},{186,140,"Rock Garden"},{186,300,"Molten Foundry"},
{393,20,"Camp Chair","Critical strike"},{393,140,"Field Guide"},{393,300,"Trapper's Workbench"},
{356,20,"Fish Bowl","All stats"},{356,140,"Fishing Rack"},{356,300,"Fishing Hut"}
}
D.Specializations={[164]={{9788,"Armorsmith"},{9787,"Weaponsmith"},{17039,"Master Swordsmith"},{17040,"Master Hammersmith"},{17041,"Master Axesmith"}},[165]={{10656,"Dragonscale"},{10658,"Elemental"},{10660,"Tribal"}},[202]={{20219,"Gnomish"},{20222,"Goblin"}}}
D.Perks={["Working Overtime"]="Skill-up chance",["Bountiful Harvest"]="Scarce gathering yields",["Performance Bonus"]="Supply crate Favor",["Luremaster"]="Additional fishing catch",["Master Chef"]="Additional cooking output",["Dedicated Study"]="Tradeskill progress",["Permanence"]="Camp benefit duration",["Field Guide"]="Camp placement cooldown"}

-- Camp acquisition hints from https://www.wowhead.com/forever/guide/camping-overview-unlock-rewards .
-- Reference only; availability and loot eligibility are not live verified.
D.CampSources={
["Fermenter"]="Rath'mael — Ruins of Lordaeron",["Alchemy Laboratory"]="Ras Frostwhisper — Scholomance",
["Anvil"]="Gilnid — Deadmines",["Master Forge"]="Golem Lord Argelmach — Blackrock Depths",
["Arcane Salvager"]="Charlga Razorflank — Razorfen Kraul",["Arcane Forge"]="Nanaya — Shapers Terrace",
["Repair Bot"]="Sneed — Deadmines",["Anarchist's Workbench"]="Ezra Grimm — Stratholme",
["Greenhouse"]="Shadetooth — Excavation Site (Wetlands)",["Seed Hybridizer"]="Tendris Warpwood — Dire Maul",
["Tanning Rack"]="Razorclaw the Butcher — Shadowfang Keep",["Sewing Machine"]="Vectus — Scholomance",
["Rock Garden"]="Relic Guardian — Excavation Site (Wetlands)",["Molten Foundry"]="Ambassador Flamelash — Blackrock Depths",
["Field Guide"]="Lady Anacondra — Wailing Caverns",["Trapper's Workbench"]="The Beast — Blackrock Spire",
["Spinning Wheel"]="Unstable Sentinel — City of Dalaran",["Loom"]="Baroness Anastari — Stratholme",
["Journeyman Campfire"]="Lord Serpentis — Wailing Caverns",["Expert Campfire"]="Slavecrusher Grox — Krol'dok Stronghold",
["Cookie's Feast"]="Cookie — Deadmines",["Iron Oven"]="Quartermaster Zigris — Blackrock Spire",
["Toxin Study"]="Commander Springvale — Shadowfang Keep",["Plague Doctor's Laboratory"]="Doctor Theolen Krastinov — Scholomance",
["Fishing Rack"]="Gelihast — Blackfathom Deeps",["Fishing Hut"]="Jammal'an the Prophet — Temple of Atal'Hakkar"
}
-- Held item identities from Wowhead Forever item pages. Not recipe spell IDs.
D.CampItems={["Incense Candle"]=279962,["Greenhouse"]=279964,["Seed Hybridizer"]=279947,["Rock Garden"]=279948,["Camp Chair"]=279979,["Field Guide"]=279969,["Trapper's Workbench"]=279938,["Fish Bowl"]=279967,["Fishing Rack"]=279965,["Fishing Hut"]=279966,["Basic Campfire"]=279981}
-- Reference-only inputs from documented fixture recipes; never used to send a craft.
D.CampMaterials={
["Incense Candle"]={[2447]=1,[765]=1},["Greenhouse"]={[4470]=2,[8836]=1,[8831]=1},
["Seed Hybridizer"]={[13465]=4,[8925]=1,[14047]=2},["Rock Garden"]={[2838]=2,[2772]=1,[2842]=1},
["Camp Chair"]={[2318]=3,[4470]=2},["Field Guide"]={[2319]=3,[5784]=2,[2321]=1},
["Trapper's Workbench"]={[4470]=2,[4234]=4,[3575]=1},["Fish Bowl"]={[6291]=1,[3371]=1},
["Fishing Rack"]={[4470]=2,[8925]=1,[8365]=2}
}
