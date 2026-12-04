local ns={API={},Catalog={},Inventory={},Pricing={},db={settings={}}}
local A,C,I,P=ns.API,ns.Catalog,ns.Inventory,ns.Pricing
A.Call=function(t,k,...) if t and t[k] then return t[k](...) end end
A.Skill=function(pid) return {rank=50,maxRank=75} end
C.List=function(pid) if pid==171 then return {{id=1,name="Mana Well",outputItemID=10,complete=true,reagents={{itemID=7,quantity=2}},sourceHints={"trainer"}},{id=2,name="Other",sourceHints={"item"}},{id=3,name="Third",sourceHints={}}} end return {} end
C.Item=function(id) if id==10 then return {name="Mana Well"} end end
I.UnlockedCounts=function() return {[7]=1} end
I.AvailableCounts=function(v) return v end
I.BagCounts=function() return {[10]=2} end
P.RecipeCost=function() return {cash=100} end
assert(loadfile("CraftForth/Data/ProfessionReference.lua"))("CraftForth",ns)
assert(loadfile("CraftForth/Engines/Discovery.lua"))("CraftForth",ns)
local E=ns.Discovery
local rows,stats=E.Collection(171,{[1]={learned=true},[4]={learned=false,name="Extra"}},{[2]={id=2,professionID=171,learned=false},[5]={id=5,professionID=171,learned=true,name="New"}},true)
assert(stats.total==5 and stats.learned==2 and stats.missing==2 and stats.unknown==1 and stats.percent==40 and stats.cached==2)
assert(#E.Filter(rows,"","Learned")==2 and #E.Filter(rows,"","Missing")==2 and #E.Filter(rows,"","Unknown")==1)
assert(#E.Filter(rows,"trainer","All")==1)
local _,cached=E.Collection(171,{}, {[5]={id=5,professionID=171,learned=true}},false)
assert(cached.total==3 and cached.unknown==3)
local g=E.Gather(182,75,"Horde");assert(g[2].current and not g[1].current and g[2].zones:find("Barrens"))
assert(E.Gather(356,225,"Alliance")[4].current)
assert(E.CampRecipe(171,"Mana Well").id==1 and E.CampRecipe(182,"Missing")==nil)
A.ProfessionContext=function() return nil end
local camp=E.Camp({})
local found;for _,r in ipairs(camp) do if r.name=="Mana Well" then found=r end end
assert(found and found.held==2 and found.cash==100 and found.status=="Unknown" and found.source=="reference")
C_CurrencyInfo={GetCurrencyInfo=function(id) assert(id==3402);return {name="Merchant's Favor",quantity=77} end}
assert(E.Currency()==77)
C_CurrencyInfo.GetCurrencyInfo=function() return {name="Different",quantity=77} end
assert(E.Currency()==nil)
GetTime=function() return 100 end
C_UnitAuras={GetPlayerAuraBySpellID=function(id) return {expirationTime=160} end}
assert(E.CampAura(1229741)==60)
InCombatLockdown=function() return true end;assert(E.CampAura(1229741)==nil);InCombatLockdown=function() return false end
C_Container={GetItemCooldown=function() return 90,60,1 end}
assert(E.ItemCooldown(10)==50)
C_TradeSkillUI={GetRecipeCooldown=function() return 22 end}
assert(E.Cooldown({id=1,learned=true})==22 and E.Cooldown({id=1,learned=false})==nil)
C_Traits={GetConfigIDByTreeID=function(tree) if tree==1187 then return 1 end end,GetConfigInfo=function() return {treeIDs={1187}} end,GetTreeNodes=function() return {2} end,GetNodeInfo=function() return {activeRank=3,activeEntry={entryID=4}} end,GetEntryInfo=function() return {definitionID=5} end,GetDefinitionInfo=function() return {overrideName="Working Overtime"} end}
assert(E.Legacy()["Working Overtime"]==3)
C_Traits=nil;assert(next(E.Legacy())==nil)
ns.Queue={Shopping=function() return {rows={{id=7,missing=3},{id=8,missing=0},{id=9}}} end}
assert(E.Shortages()[7]==3 and E.Shortages()[8]==nil and E.Shortages()[9]==nil)
print("Discovery tests passed")
