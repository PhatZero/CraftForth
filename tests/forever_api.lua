local ns={Print=function() end}
assert(loadfile("CraftForth/API/Forever.lua"))("CraftForth",ns)
local A=ns.API
assert(A.Capabilities().recipes==false)
assert(A.Recipe(1)==nil)
assert(A.Bags()==nil)
assert(A.AuctionatorPrice(1)==nil)
GetBuildInfo=function() return "1.60.1","70959","Nov 2026",16001 end
assert(A.Build().supported)
C_SkillInfo={GetSkillLineInfoByID=function(id) return {skillID=id,name="Alchemy",rank=50,maxRank=75} end,
GetNumSkillLines=function() return 1 end,GetSkillLineInfo=function() return {skillID=171,rank=50,maxRank=75,isHeader=false} end}
assert(A.Skill(171).rank==50 and A.SkillLines()[1].id==171)
C_TradeSkillUI={
GetBaseProfessionInfo=function() return {professionID=171,professionName="Alchemy",skillLevel=50,maxSkillLevel=75} end,
GetRecipeInfo=function(id) return {name="Example",learned=false,relativeDifficulty=0} end,
GetRecipeSchematic=function() return {outputItemID=10,quantityMin=1,quantityMax=2,reagentSlotSchematics={
{required=true,quantityRequired=2,reagents={{itemID=20},{itemID=21}}},
{required=false,quantityRequired=1,reagents={{currencyID=9}}}}} end,
GetCraftableCount=function() return 0 end,
GetFilteredRecipeIDs=function() return {3,2,3} end,
CraftRecipe=function() error("must not be called") end}
assert(A.ProfessionContext().id==171)
C_TradeSkillUI.GetChildProfessionInfo=function() return {professionID=999,skillLevel=0,maxSkillLevel=0} end
assert(A.ProfessionContext().skill==50 and A.ProfessionContext().maxSkill==75)
C_TradeSkillUI.GetProfessionInfoByRecipeID=function() return {professionID=999,parentProfessionID=171} end
assert(A.Recipe(3).professionID==171)
C_TradeSkillUI.GetProfessionInfoByRecipeID=function() return {professionID=999} end
assert(A.BindRecipe(A.Recipe(3),A.ProfessionContext()))
C_TradeSkillUI.GetProfessionInfoByRecipeID=function() return nil end
assert(A.CurrentRecipe(3,A.ProfessionContext()).professionID==171)
assert(not A.CurrentRecipe(9999,A.ProfessionContext()))
C_TradeSkillUI.GetProfessionInfoByRecipeID=function() return {professionID=333} end
assert(not A.CurrentRecipe(3,A.ProfessionContext()))
C_TradeSkillUI.GetProfessionInfoByRecipeID=nil
local ids,source=A.RecipeIDs()
assert(#ids==2 and ids[1]==2 and source=="filtered_api")
C_TradeSkillUI.IsDataSourceChanging=function() return true end
assert(A.ProfessionContext()==nil and A.RecipeIDs()==nil)
C_TradeSkillUI.IsDataSourceChanging=function() return false end
local recipe=A.Recipe(3)
assert(recipe.learned==false and recipe.difficulty==0 and recipe.craftable==0)
assert(recipe.schematicComplete and recipe.slots[2].required==false and #recipe.slots[1].options==2)
assert(recipe.quantityMax==2 and recipe.slots[2].options[1].currencyID==9)
C_TradeSkillUI.GetRecipeSchematic=function() return {reagentSlotSchematics={{required=true,quantityRequired=1,reagents={}}}} end
assert(not A.Recipe(3).schematicComplete)
C_TradeSkillUI.GetRecipeSchematic=function() error("not loaded") end
assert(not A.Recipe(3).schematicComplete)
NUM_BAG_SLOTS=1
C_Container={GetContainerNumSlots=function() return 2 end,GetContainerItemInfo=function(bag,slot)
if slot==1 then return {itemID=20,stackCount=bag+2,isLocked=false} end end}
assert(A.Bags().counts[20]==5 and A.Bags().items[1].locked==false)
C_Container.GetContainerItemInfo=function() error("bad read") end
assert(A.Bags()==nil)
C_Item={GetItemInfo=function() return "Example","item:20",1,2,3,"Trade","Other",20,"",123,0 end}
assert(A.Item(20).vendorSell==0)
C_Item.GetItemInfo=function() return nil end
assert(A.Item(20)==nil)
Auctionator={API={v1={GetAuctionPriceByItemID=function(caller,id) assert(caller=="CraftForth" and id==20);return 42 end}}}
GetServerTime=function() return 100 end
local price=A.AuctionatorPrice(20)
assert(price.unitCopper==42 and price.observedAt==nil and price.retrievedAt==100)
Auctionator.API.v1.GetAuctionPriceByItemID=function() return 0 end
assert(A.AuctionatorPrice(20)==nil)
C_AuctionHouse={GetBrowseResults=function() return {{itemKey={itemID=20,itemSuffix=3},minPrice=40,totalQuantity=7},{itemKey={itemID=21}}} end}
assert(#A.AuctionBrowse()==1 and A.AuctionBrowse()[1].itemSuffix==3)
InCombatLockdown=function() return false end
local ok,err=A.RequestCraft(3,1)
assert(ok==nil and err=="native_crafting_required_until_validated")
InCombatLockdown=function() return true end
ok,err=A.RequestCraft(3,1)
assert(ok==nil and err=="combat_or_unknown")
local frame={RegisterEvent=function(self,event) if event=="TRADE_SKILL_LIST_UPDATE" then error("unsupported") end end,
SetScript=function(self,_,callback) self.callback=callback end}
local supported,unsupported=A.RegisterEvents(frame,function() end)
assert(#unsupported==1 and #supported>0 and frame.callback)
print("Forever API adapter tests passed")
