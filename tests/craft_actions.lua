local ns={}
assert(loadfile("CraftForth/API/Forever.lua"))("CraftForth",ns)
assert(loadfile("CraftForth/UI/CraftingModel.lua"))("CraftForth",ns)
local A=ns.API
local calls=0
local context={id=171}
local recipe={id=1,professionID=171,learned=true,disabled=false,canCraft=true,craftable=5,outputItemID=8,recipeType=1,schematicComplete=true,slots={{required=true,quantity=2,options={{itemID=9}}}}}
A.Build=function() return {supported=true} end
A.ProfessionContext=function() return context end
A.Recipe=function() return recipe end
A.Bags=function() return {counts={[9]=5}} end
InCombatLockdown=function() return false end
C_TradeSkillUI={IsRecipeProfessionLearned=function() return true end,CraftRecipe=function(id,q) assert(id==1 and q==2);calls=calls+1 end}
assert(not A.RequestCraft(1,2,171,false) and calls==0)
assert(not A.RequestCraft(1,3,171,true) and calls==0)
assert(not A.RequestCraft(1,2,164,true) and calls==0)
recipe.recipeType=3;assert(not A.RequestCraft(1,2,171,true) and calls==0);recipe.recipeType=1
context.linked=true;assert(not A.RequestCraft(1,2,171,true) and calls==0);context.linked=false
InCombatLockdown=function() return true end
assert(not A.RequestCraft(1,2,171,true) and calls==0)
InCombatLockdown=function() return false end
C_TradeSkillUI.IsRecipeProfessionLearned=function() return false end
assert(not A.RequestCraft(1,2,171,true) and calls==0)
C_TradeSkillUI.IsRecipeProfessionLearned=function() return true end
assert(A.RequestCraft(1,2,171,true) and calls==1)
C_TradeSkillUI.CraftRecipe=function() error("blocked") end
assert(not A.RequestCraft(1,2,171,true) and calls==1)
print("Craft action guard tests passed")
