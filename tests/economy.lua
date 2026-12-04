local ns={API={},Inventory={},Pricing={}}
local A,P=ns.API,ns.Pricing
A.Call=function(t,k,...) if t and t[k] then return t[k](...) end end
A.AuctionatorPrice=function() return nil end
GetServerTime=function() return 10000 end
local book={items={[3]={minimum=100,median=120,quantity=1,listings=1}},manual={},history={},observedAt=9999}
P.Market=function() return book,"realm" end
P.Age=function() return "fresh" end
P.Cut=function() return 5 end
P.Net=function(g,c,l) return g-math.floor(g*c/100)-(l or 0) end
P.VendorSell=function(id) return id==3 and 30 or nil,"live_item" end
P.Buy=function(id,n)
    local p=({[1]=10,[2]=90})[id]
    if p then return {cost=p*n,units=n,source="native",freshness="fresh",depthKnown=true} end
end
C_Item={GetItemInfo=function() return "Item",nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,0 end}
assert(loadfile("CraftForth/Engines/Economy.lua"))("CraftForth",ns)
local E=ns.Economy
local a={id=1,pid=171,name="Intermediate",output=2,amount=2,req={[1]=2}}
local b={id=2,pid=171,name="Final",output=3,amount=1,req={[2]=2}}
local r=E.Evaluate(b,1,{}, {[2]={a}}, {deposit=5,failed=1})
assert(r.plan.cash==20 and r.plan.value==20 and r.direct.cash==180)
assert(#r.plan.steps==2 and r.plan.steps[1].id==1 and r.plan.steps[2].id==2)
assert(r.sale.auction==90 and r.sale.vendor==30 and r.profit==70 and r.upfront==25)
assert(r.breakEven==27 and r.roi==350)
r=E.Evaluate(b,2,{[1]=4},{[2]={a}},{deposit=0})
assert(r.plan.cash==0 and r.plan.value==40 and r.output==2 and r.sale.auction==190)
assert(r.cashGain==190 and r.profit==150)
local unknown=E.Evaluate({id=4,pid=171,name="Unknown",output=3,amount=1,req={[99]=1}},1,{}, {},{})
assert(unknown.profit==nil and unknown.plan.cash==nil and unknown.plan.unknown==1)
local owned=E.Evaluate({id=4,pid=171,name="Unknown",output=3,amount=1,req={[99]=1}},1,{[99]=1},{},{deposit=0})
assert(owned.plan.cash==0 and owned.plan.value==nil and owned.profit==nil)
local s=E.Sale(3,2,{failed=1});assert(s.auction==nil and s.vendor==60)
C_Item.GetItemInfo=function() return "Bound",nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,1 end
s=E.Sale(3,2,{deposit=0});assert(s.auction==nil and s.vendor==60 and s.trade==false)
local vendorOnly=E.Evaluate(b,1,{}, {[2]={a}}, {})
assert(vendorOnly.sale.preferred=="Vendor only priced" and vendorOnly.upfront==20 and vendorOnly.profit==10)
assert(E.Sale(3,1,{cut=101})==nil)
assert(E.Recipe({id=1,professionID=171,learned=true,schematicComplete=true,recipeType=1,outputItemID=3,quantityMin=1})==nil)
C_Item.GetItemInfo=function() return "Item",nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,0 end
book.history[3]={{at=100,quantity=20},{at=200,quantity=12}};assert(E.Supply(3).change==-8)
assert(E.Sort({unknown,r},"Profit")[1]==r)
-- Two intermediate branches share one cumulative material price curve.
local c={id=5,pid=171,name="Other",output=4,amount=1,req={[1]=2}}
local d={id=6,pid=171,name="Pair",output=3,amount=1,req={[2]=2,[4]=1}}
P.Buy=function(id,n) if id==1 then return {cost=math.min(n,2)*10+math.max(0,n-2)*50,units=n,depthKnown=true,freshness="fresh"} end end
local p=E.Procure(d,1,{}, {[2]={a},[4]={c}},{})
assert(p.cash==120 and p.bought[1].units==4 and #p.steps==3)
local cyclic={id=7,pid=171,name="Cycle",output=2,amount=1,req={[2]=1}}
p=E.Procure(b,1,{}, {[2]={cyclic}},{})
assert(p.cash==nil and p.unknown>0)
print("Economy tests passed")
