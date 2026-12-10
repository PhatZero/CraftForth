local ns={db={settings={}},API={},Inventory={},Pricing={}}
local I,A,P=ns.Inventory,ns.API,ns.Pricing
I.character={reservations={}};I.identity={key="A"}
local counts={[1]=4}
function I.Requirements(slots,n) local r={};for _,s in ipairs(slots) do if s.required and #s.options==1 then local id=s.options[1].itemID;r[id]=(r[id] or 0)+s.quantity*n else return nil end end;return r end
function I.Reserve(k,r) I.character.reservations[k]=r end
function I.Release(k) I.character.reservations[k]=nil end
function I.UnlockedCounts() return counts end
function I.BagCounts() return counts end
function I.AvailableCounts(c,except) local r={};for id,n in pairs(c) do for k,v in pairs(I.character.reservations) do if k~=except then n=n-(v[id] or 0) end end;r[id]=math.max(0,n) end;return r end
function A.Call(t,k,...) if t and t[k] then return t[k](...) end end
function P.Buy(id,n) if id==1 then return {cost=n*10,units=n,source="native",freshness="fresh"} end end
GetServerTime=function() return 1000 end
C_TradeSkillUI={IsRecipeProfessionLearned=function() return true end}
local ctx={id=171,skill=1,maxSkill=75}
A.ProfessionContext=function() return ctx end
local function recipe(id,mat,n,out,amount)
return {id=id,professionID=171,name="Recipe "..id,learned=true,schematicComplete=true,recipeType=1,outputItemID=out,quantityMin=amount,slots={{required=true,quantity=n,options={{itemID=mat}}}}} end
local a=recipe(10,1,2,2,1)
local b=recipe(11,2,1,3,1)
A.Recipe=function(id) return id==10 and a or id==11 and b end
local requests=0
A.RequestCraft=function(id,n,pid,enabled,reservation) assert(n>=1 and reservation=="craft_queue");requests=requests+1;A.lastQty=n;return enabled or nil,"blocked" end
assert(loadfile("CraftForth/Engines/Queue.lua"))("CraftForth",ns)
local Q=ns.Queue
assert(Q.Add(a,3));assert(Q.Add(b,3))
local q=Q.State()
assert(I.character.reservations[Q.key][1]==6 and not I.character.reservations[Q.key][2])
local shop=Q.Shopping();assert(shop.cost==20 and shop.rows[1].missing==2)
assert(Q.Move(2,-1));assert(I.character.reservations[Q.key][2]==3)
assert(Q.Shopping().cost==nil);assert(Q.Move(1,1))
assert(Q.Extra(1,2));assert(Q.Shopping().rows[1].required==8)
assert(Q.Extra(1,0))
Q.RecordStock();counts[1]=6;Q.RecordStock()
assert(q.received[1]==2 and Q.Shopping().cost==0)
assert(Q.RecordSpend(20) and q.spend==20)
Q.eventReady=true
assert(Q.CraftNext(true));assert(q.inflight and requests==1)
assert(not Q.CraftNext(true));assert(not Q.Remove(1))
Q.Event("UNIT_SPELLCAST_START","player","cast1",10)
Q.Event("UNIT_SPELLCAST_SUCCEEDED","player","other",10)
assert(Q.pending and q.steps[1].remaining==3)
Q.Event("UNIT_SPELLCAST_SUCCEEDED","player","cast1",10)
assert(not Q.pending and not q.inflight and q.steps[1].remaining==2)
Q.Event("UNIT_SPELLCAST_SUCCEEDED","player","cast1",10)
assert(q.steps[1].remaining==2)
assert(Q.CraftNext(true))
Q.Event("UNIT_SPELLCAST_INTERRUPTED","player","cast2",10)
assert(not Q.pending and not q.inflight and q.steps[1].remaining==2)
assert(Q.CraftNext(true));Q.pending=nil
assert(not Q.CraftNext(true));assert(Q.Resume())
assert(Q.NativeConfirm() and q.steps[1].remaining==1)
assert(Q.Clear() and not I.character.reservations[Q.key])
local plan={start=1,target=3,reached=3,mode="Cheapest",status="complete",steps={
{id=10,name="A",professionID=171,req={[1]=2},crafts=2,amount=1,output=2,from=1,to=2},
{id=11,name="B",professionID=171,req={[2]=1},crafts=1,amount=1,output=3,from=2,to=3}}}
assert(Q.Import(plan,171,false));assert(not Q.Import(plan,171,false));assert(not Q.Move(1,1))
assert(Q.ConfirmCast(10,"cast3"));assert(q.steps[1].remaining==1)
assert(Q.ReconcileSkill(171,2));assert(q.steps[1].id==11)
assert(Q.ConfirmCast(11,"cast4"));Q.ReconcileSkill(171,2);assert(q.block)
assert(Q.ReconcileSkill(171,3));assert(#q.steps==0 and not I.character.reservations[Q.key])
assert(Q.Add(a,2));local saved=I.character;I.character={reservations={}};I.identity={key="B"};Q.Tick();assert(#Q.State().steps==0)
I.character=saved;I.identity={key="A"};Q.Tick();assert(#Q.State().steps==1)
assert(Q.Clear())
assert(not Q.AddBatch({{recipe=a,qty=2},{recipe=b,qty=0}}))
assert(#Q.State().steps==0 and not I.character.reservations[Q.key])
assert(Q.AddBatch({{recipe=a,qty=2},{recipe=b,qty=2}}))
assert(#Q.State().steps==2 and I.character.reservations[Q.key][1]==4 and not I.character.reservations[Q.key][2])
assert(Q.Clear())
-- Native batch, one request and three independently confirmed casts.
A.Bags=function() return {counts=counts} end
I.LiveCraftCounts=function() return I.AvailableCounts(counts,Q.key) end
ns.CraftingModel={MaxCraft=function(r,c) return math.floor((c[1] or 0)/2) end}
ctx.skill=1;ctx.maxSkill=75
assert(Q.Add(a,5));counts[1]=6
local ok,n=Q.CraftNext(true,true)
assert(ok and n==3 and A.lastQty==3 and Q.pending.requested==3)
local requested=requests
for i=1,2 do
    local guid="batch"..i
    Q.Event("UNIT_SPELLCAST_START","player",guid,10)
    Q.Event("UNIT_SPELLCAST_SUCCEEDED","player",guid,10)
    Q.Event("UNIT_SPELLCAST_SUCCEEDED","player",guid,10)
    assert(Q.pending and Q.pending.done==i and Q.State().steps[1].remaining==5-i)
end
Q.Event("UNIT_SPELLCAST_START","player","batch3",10)
Q.Event("UNIT_SPELLCAST_SUCCEEDED","player","batch3",10)
assert(not Q.pending and not Q.State().inflight and Q.State().steps[1].remaining==2 and requests==requested)
assert(Q.CraftNext(true,true) and A.lastQty==2)
Q.Event("UNIT_SPELLCAST_SUCCEEDED","player","batch4",10)
Q.Event("UNIT_SPELLCAST_INTERRUPTED","player","batch5",10)
assert(not Q.pending and Q.State().steps[1].remaining==1)
assert(Q.Clear())
assert(Q.Import(plan,171,false))
assert(Q.CraftNext(true,true) and A.lastQty==1) -- target is one skill point away
Q.Event("UNIT_SPELLCAST_SUCCEEDED","player","batch6",10)
assert(Q.Clear())
-- One click, two distinct batches, with confirmed casts and a settle interval.
local t=100
GetTime=function() return t end
GetServerTime=function() return math.floor(t)+1000 end
InCombatLockdown=function() return false end
GetUnitSpeed=function() return 0 end
UnitCastingInfo=function() return nil end
UnitChannelInfo=function() return nil end
ns.CraftingModel.MaxCraft=function(r,c) local req=I.Requirements(r.slots,1);local n=10000;for id,v in pairs(req) do n=math.min(n,math.floor((c[id] or 0)/v)) end;return n end
counts={[1]=20,[2]=0}
assert(Q.Add(a,10));assert(Q.Add(b,9))
local before=requests
assert(Q.StartRun(true) and A.lastQty==10 and Q.run)
for i=1,10 do
    local guid="runA"..i;Q.Event("UNIT_SPELLCAST_START","player",guid,10)
    counts[1]=counts[1]-2;counts[2]=counts[2]+1
    Q.Event("UNIT_SPELLCAST_SUCCEEDED","player",guid,10)
end
assert(requests==before+1 and not Q.pending and q.steps[1].id==11)
Q.Tick();assert(requests==before+1)
t=t+1;Q.Tick();assert(requests==before+2 and A.lastQty==9 and Q.pending.id==11)
for i=1,9 do
    local guid="runB"..i;Q.Event("UNIT_SPELLCAST_START","player",guid,11)
    counts[2]=counts[2]-1;Q.Event("UNIT_SPELLCAST_SUCCEEDED","player",guid,11)
end
Q.Tick();assert(not Q.run and not Q.pending and #q.steps==0 and not I.character.reservations[Q.key])
-- Pause after batch, preserve remaining recipe.
counts={[1]=20,[2]=20}
assert(Q.Add(a,1));assert(Q.Add(b,1));assert(Q.StartRun(true));before=requests
assert(Q.Stop());Q.Event("UNIT_SPELLCAST_SUCCEEDED","player","pausedA",10);t=t+1;Q.Tick()
assert(requests==before and not Q.run and q.steps[1].id==11);assert(Q.Clear())
-- API denial at next batch must stop once and retain the queue.
assert(Q.Add(a,1));assert(Q.Add(b,1));assert(Q.StartRun(true))
Q.Event("UNIT_SPELLCAST_SUCCEEDED","player","blockedA",10)
local realRequest=A.RequestCraft
A.RequestCraft=function() requests=requests+1;return nil,"hardware input required" end
before=requests;t=t+1;Q.Tick();t=t+10;Q.Tick()
assert(requests==before+1 and not Q.run and not Q.pending and q.steps[1].remaining==1)
A.RequestCraft=realRequest;assert(Q.Clear())
-- Missing materials, combat, or movement should never dispatch the next batch.
assert(Q.Add(a,1));assert(Q.Add(b,1));assert(Q.StartRun(true))
Q.Event("UNIT_SPELLCAST_SUCCEEDED","player","combatA",10)
before=requests;InCombatLockdown=function() return true end;t=t+1;Q.Tick()
assert(requests==before and not Q.run and q.steps[1].id==11);assert(Q.Clear())
InCombatLockdown=function() return false end
assert(Q.Add(a,1));assert(Q.StartRun(true));t=t+9;Q.Tick()
assert(not Q.run and not Q.pending and q.inflight and q.steps[1].remaining==1)
assert(Q.Resume());assert(Q.Clear())
print("Queue, shopping and continuous batch tests passed")
