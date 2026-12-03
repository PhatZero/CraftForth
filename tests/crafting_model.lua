local ns={Catalog={List=function() return {{id=1,name="Alpha",reagents={{itemID=9,quantity=2}}},{id=2,name="Beta",reagents={}}} end,Item=function() return {name="Copper"} end,Difficulty=function() return "orange" end},API={AuctionatorPrice=function() return nil end}}
assert(loadfile("CraftForth/UI/CraftingModel.lua"))("CraftForth",ns)
local M=ns.CraftingModel
local live={id=1,professionID=171,learned=true,craftable=9,outputItemID=8,schematicComplete=true,disabled=false,canCraft=true,slots={{required=true,quantity=2,options={{itemID=9}}},{required=true,quantity=1,options={{itemID=9}}}}}
local rows=M.Rows(171,{[1]=live})
assert(#M.Filter(rows,"copper","All",{},171,10,"Name")==1)
assert(#M.Filter(rows,"","Learned",{},171,10,"Name")==1)
assert(#M.Filter(rows,"","Unlearned",{},171,10,"Name")==0)
assert(M.MaxCraft(live,{[9]=8})==2)
assert(M.MaxCraft(live,nil)==0)
live.slots[2].options[2]={itemID=10};assert(M.MaxCraft(live,{[9]=100})==0)
live.slots[2].options[2]=nil;live.special=true;assert(M.MaxCraft(live,{[9]=100})==0)
assert(M.Price(rows[1])==nil)
print("Crafting model tests passed")
