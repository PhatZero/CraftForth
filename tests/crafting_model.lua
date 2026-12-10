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
live.special=false;live.recipeType=1
local a=M.Availability(rows[1],{[9]=8},nil,true);assert(a.state=="ready" and a.count==2 and a.text=="Make 2")
a=M.Availability(rows[1],{[9]=8},function() return 6 end,true);assert(a.state=="missing" and a.count==0)
a=M.Availability(rows[1],{},nil,false);assert(a.state=="unknown")
live.special=true;a=M.Availability(rows[1],{[9]=8},nil,true);assert(a.state=="nativeReady" and a.count==2)
live.special=false;live.disabled=true;a=M.Availability(rows[1],{[9]=8},nil,true);assert(a.state=="blocked")
live.disabled=false;live.cooldownRemaining=10;a=M.Availability(rows[1],{[9]=8},nil,true);assert(a.text=="Cooldown")
live.cooldownRemaining=0;rows[1].availability=M.Availability(rows[1],{[9]=8},nil,true);rows[2].availability={state="unknown"}
local grouped=M.AvailabilityGroups({rows[2],rows[1]},{});assert(grouped[1].state=="ready" and grouped[2]==rows[1] and grouped[3].state=="unknown")
assert(#M.Filter(rows,"","Craftable",{},171,10,"Name")==1)
rows[1].availability={state="missing",count=0};assert(#M.Filter(rows,"","Craftable",{},171,10,"Name")==0)
print("Crafting model tests passed")
