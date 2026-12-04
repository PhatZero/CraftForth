local ns={}
assert(loadfile("CraftForth/Engines/Leveling.lua"))("CraftForth",ns)
local L=ns.Leveling
local function recipe(id,req,out,amount,yellow,green,gray)
    return {id=id,name="Recipe "..id,professionID=171,req=req,output=out,amount=amount,yellow=yellow,green=green,gray=gray}
end
local function quote(id,n)
    local p=({[1]=10,[2]=100,[3]=80,[4]=1})[id]
    if not p then return nil,"unknown_price" end
    return {cost=p*n,units=n,source="native",freshness="fresh",depthKnown=true}
end
local a=recipe(1,{[1]=2},2,1,2,2,2)
local b=recipe(2,{[2]=1},3,1,4,4,4)
local c=recipe(3,{[4]=1},5,1,2,2,2)
-- At skill 1 a is more expensive than c, but makes the component needed at skill 2.
local p=L.Solve({start=1,target=3,cap=75,recipes={a,b,c},stock={},mode="Cheapest",buy=quote})
assert(p.reached==3 and p.cash==20 and p.steps[1].id==1 and p.steps[2].id==2 and not p.intermediateSurplus[2])
assert(p.purchases[1].units==2 and not p.purchases[2])
local q=L.Solve({start=1,target=3,cap=75,recipes={a,b,c},stock={[4]=1,[2]=1},mode="Inventory",buy=quote})
assert(q.cash==0 and q.ownedUsed[4]==1 and q.ownedUsed[2]==1)
local f=recipe(4,{[1]=1},9,1,10,10,10)
local calls={}
local depth=L.Solve({start=1,target=4,cap=75,recipes={f},stock={},mode="Guaranteed",buy=function(id,n) calls[#calls+1]=n;if n>2 then return nil,"insufficient_depth" end;return {cost=n*10,units=n,depthKnown=true,freshness="fresh"} end})
assert(depth.status=="conditional" and depth.cash==nil and depth.unpriced[1]==1 and depth.knownCash==20)
local stack=L.Solve({start=1,target=4,cap=75,recipes={f},stock={},mode="Cheapest",buy=function(id,n) local stacks=math.ceil(n/5);return {cost=stacks*10,units=stacks*5,depthKnown=true,freshness="fresh"} end})
assert(stack.cash==10 and stack.purchases[1].units==5 and stack.purchasedSurplus[1]==2)
local cap=L.Solve({start=1,target=5,cap=3,recipes={f},stock={},buy=quote})
assert(cap.reached==3 and cap.reason=="training_required" and cap.status=="partial")
local future=recipe(8,{[1]=1},9,1,10,10,10);future.learnAt=3;future.conditional=true
local r=L.Solve({start=1,target=5,cap=3,future=true,recipes={a,future},stock={},buy=quote})
assert(r.reached==2 and r.reason=="no_eligible_recipe") -- Can't bridge skill 2.
local future2=recipe(9,{[1]=1},9,1,10,10,10);future2.learnAt=2;future2.conditional=true
r=L.Solve({start=1,target=5,cap=3,future=true,recipes={a,future2},stock={},buy=quote})
assert(r.reached==5 and r.status=="conditional" and r.trainingRequired and r.trainingRecipes==1)
local enchant=recipe(10,{[1]=1},nil,0,10,10,10);enchant.nativeOnly=true
r=L.Solve({start=1,target=2,cap=75,recipes={enchant},stock={},buy=quote})
assert(r.cash==10 and r.estimatedResale==0)
local yellow=recipe(11,{[1]=1},9,1,1,3,5)
assert(L.Crafts("yellow",0,yellow,1)==1 and L.Crafts("green",0,yellow,4)==4)
r=L.Solve({start=1,target=2,cap=75,recipes={yellow},stock={},mode="Guaranteed",buy=quote})
assert(r.reached==1)
r=L.Solve({start=1,target=2,cap=75,recipes={yellow},stock={},mode="Fastest",buy=quote})
assert(r.estimatedPoints==1 and r.status=="conditional")
local gray=recipe(20,{[1]=2},2,1,2,2,2)
local fin=recipe(21,{[2]=1},3,1,10,10,10)
local made=L.Solve({start=3,target=4,cap=75,recipes={gray,fin},stock={},buy=quote})
assert(made.cash==20 and made.crafts==2 and #made.steps==2 and made.steps[1].preparation and made.steps[1].from==made.steps[1].to and made.steps[2].id==21)
local fast=L.Solve({start=3,target=4,cap=75,recipes={gray,fin},stock={},mode="Fastest",buy=quote})
assert(fast.cash==100 and fast.crafts==1)
print("Full-route leveling tests passed")
