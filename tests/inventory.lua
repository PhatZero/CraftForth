local ns={db={},API={}}
local A=ns.API
A.Call=function(t,k,...) if t and t[k] then return t[k](...) end end
GetServerTime=function() return 1000 end
assert(loadfile("CraftForth/Engines/Inventory.lua"))("CraftForth",ns)
local I=ns.Inventory
local a={key="110:A",region=110,name="A",realm="R"}
local b={key="110:B",region=110,name="B",realm="R"}
assert(I.Init(a))
A.Bags=function() return {counts={[1]=8},items={{itemID=1,count=8,locked=false}}} end
assert(I.ScanBags() and I.BagCounts()[1]==8 and I.delta==nil)
assert(I.Reserve("one",{[1]=3}))
local m=I.Missing({[1]=10})
assert(m[1].available==5 and m[1].missing==5)
assert(I.Missing({[1]=10},"one")[1].missing==2)
assert(I.LiveCraftCounts({items={{itemID=1,count=4,locked=false},{itemID=1,count=9,locked=true}}})[1]==1)
assert(I.LiveCraftCounts({items={{itemID=1,count=4,locked=false}}},"one")[1]==4)
assert(I.LiveCraftCounts({items={{itemID=1,count=4}}})[1]==nil)
assert(I.Requirements({{required=true,quantity=2,options={{itemID=1}}},{required=true,quantity=3,options={{itemID=1}}}},2)[1]==10)
assert(not I.Requirements({{required=true,quantity=1,options={{itemID=1},{itemID=2}}}},1))
A.Bags=function() return nil end
assert(not I.ScanBags() and I.Missing({[1]=1})[1].missing==nil and I.character.bags.counts[1]==8)
Enum={BankType={Character=0,Account=2},BagIndex={CharacterBankTab_1=6,AccountBankTab_1=15}}
C_Bank={CanViewBank=function() return true end,FetchPurchasedBankTabIDs=function(t) return {t==0 and 6 or 15} end,FetchNumPurchasedBankTabs=function() return 1 end}
C_Container={GetContainerNumSlots=function() return 10 end}
A.Container=function(bag) return {{itemID=1,count=bag}} end
assert(not I.BankCounts(0,"CharacterBankTab_"))
I.bankOpen=true;I.ScanBank()
assert(I.character.bank.counts[1]==6 and I.db.shared["110"].bank.counts[1]==15)
C_Container.GetContainerNumSlots=function() return 0 end
I.ScanBank();assert(not I.bankCurrent and I.character.bank.counts[1]==6)
assert(I.Init(b))
A.Bags=function() return {counts={[1]=3},items={}} end
I.ScanBags()
local sources=I.Sources(1)
assert(#sources==5 and sources[1].count==3 and sources[3].count==15 and sources[4].count==8 and sources[5].count==6)
assert(I.Reserved(1)==0 and I.delta==nil)
C_TradeSkillUI={IsRecipeProfessionLearned=function() return true end}
assert(I.ObserveRecipes({id=171},{[11]={id=11,professionID=171,learned=true,schematicComplete=true,slots={}}},"filtered_api"))
assert(I.character.professions[171].recipes[11].schematic.currentSchematicComplete==false)
assert(not I.ObserveRecipes({id=171,linked=true},{[11]={id=11,professionID=171,learned=false}},"filtered_api"))
assert(I.character.professions[171].recipes[11].learned==true)
local plan=I.Expand({[10]=3},{[1]=1},{[10]={id=7,professionID=171,outputItemID=10,quantityMin=2,learned=true,schematicComplete=true,slots={{required=true,quantity=2,options={{itemID=1}}}}}})
assert(plan.missing[1]==3 and plan.steps[1].crafts==2 and plan.remaining[10]==1)
local cyc={id=9,outputItemID=10,quantityMin=1,learned=true,schematicComplete=true,slots={{required=true,quantity=1,options={{itemID=10}}}}}
local _,err=I.Expand({[10]=1},{},{[10]=cyc});assert(err=="dependency_cycle")
assert(not I.Expand({[10]=1},{},{[10]={outputItemID=10,quantityMin=1}}))
I.Init(a)
assert(I.Reserved(1)==3 and I.character.bags.counts[1]==8)
I.Release("one");assert(I.Reserved(1)==0)
print("Inventory tests passed")
