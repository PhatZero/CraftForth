local ns={db={settings={},markets={}},API={},Inventory={identity={region=1,realm="Realm",faction="Alliance"}},Catalog={Item=function() return {vendorSell=3} end}}
local A=ns.API
A.Call=function(t,k,...) if t and t[k] then return t[k](...) end end
A.AuctionatorPrice=function() return {unitCopper=8} end
A.Item=function() return nil end
GetServerTime=function() return 10000 end
assert(loadfile("CraftForth/Engines/Pricing.lua"))("CraftForth",ns)
local P=ns.Pricing
local m,key=P.Market();assert(key=="1:Realm:Alliance")
local b={};assert(P.Add(b,1,2,10));P.Add(b,1,2,10);P.Add(b,1,4,40);assert(not P.Add(b,1,4,0))
assert(P.Commit(m,b,9999,1))
assert(m.items[1].quantity==8 and m.items[1].minimum==5 and m.items[1].median==5)
assert(P.Quote(1,3).cost==20 and P.Quote(1,3).units==4)
assert(P.Quote(1,5).cost==60 and not P.Quote(1,9))
assert(P.Manual(1,12) and P.Quote(1,9).cost==108);P.Manual(1,nil)
assert(P.Quote(2,1)==nil and P.Quote(2,1,{allowAuctionator=true}).depthKnown==false)
m.vendors[1]={price=6,bundle=2,available=-1,at=9999,merchant="Test"}
assert(P.Buy(1,3).cost==12 and P.Buy(1,3).source=="vendor_observation")
local x=P.RecipeCost({[1]=3,[2]=2},{[1]=2,[2]=2})
assert(x.cash==6 and x.value==nil and x.missing[1]==1)
assert(P.RecipeCost({[2]=1},{}).cash==nil)
assert(P.Net(100,5)==95 and P.Net(198,5)==189 and P.VendorSell(1)==3)
assert(P.SetHouse("neutral") and P.Cut()==15 and not P.Quote(1,1,{allowAuctionator=true}))
assert(P.SetHouse("faction") and P.Quote(1,1).cost==10)
GetServerTime=function() return 200000 end
assert(not P.Quote(1,1) and P.Quote(1,1,{allowStale=true}).freshness=="stale")
assert(not P.Commit(m,{},200000) and m.items[1])
-- Mock full scanner, correct zero-based index and 18-field tuple.
P.open=true;P.eventReady=true
C_Item={GetItemInfoInstant=function(id) return id,"Trade Goods","Metal","",123,7,0 end}
C_AuctionHouse={IsThrottledMessageSystemReady=function() return true end,ReplicateItems=function() end,GetNumReplicateItems=function() return 2 end,GetReplicateItemInfo=function(i)
assert(i==0 or i==1);return "Copper",1,4,1,true,1,"",0,0,i==0 and 40 or 60,0,nil,nil,nil,nil,0,123,true end}
assert(P.BeginScan("faction"));P.Results();P.Tick()
assert(not P.scan and P.Quote(123,5).cost==100 and not m.items[1])
assert(not P.BeginScan("faction"))
print("Pricing and scan tests passed")
