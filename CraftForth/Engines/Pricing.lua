local _,ns=...
local A=ns.API
local P={revision=0,house="faction",open=false}
ns.Pricing=P
local function int(v) return type(v)=="number" and v==v and v>=0 and v<9007199254740992 and v%1==0 end
local function pos(v) return int(v) and v>0 end
local function now() local t=A.Call(_G,"GetServerTime");return pos(t) and t or nil end
local function bump() P.revision=P.revision+1 end
local function safe(v) if type(issecretvalue)=="function" and issecretvalue(v) then return nil end;return v end
function P.Key(i,h)
    if type(i)~="table" or not pos(i.region) or type(i.realm)~="string" or i.realm=="" then return nil end
    local side=h=="neutral" and "neutral" or h=="faction" and i.faction
    if side~="Alliance" and side~="Horde" and side~="neutral" then return nil end
    return i.region..":"..i.realm..":"..side
end
function P.Market()
    local key=P.Key(ns.Inventory and ns.Inventory.identity,P.house)
    if not key or not ns.db then return nil end
    local db=ns.db
    if type(db.markets)~="table" then db.markets={} end
    local m=db.markets[key]
    if type(m)~="table" then m={};db.markets[key]=m end
    for _,k in ipairs({"items","history","manual","vendors"}) do if type(m[k])~="table" then m[k]={} end end
    return m,key
end
function P.SetHouse(h)
    if P.scan or h~="faction" and h~="neutral" then return false end
    P.house=h;bump();return true
end
function P.Age(at,t)
    if not pos(at) or not pos(t) or t<at then return "unknown" end
    if t-at<=3600 then return "fresh" elseif t-at<=86400 then return "aging" else return "stale" end
end
function P.Add(book,id,qty,buyout)
    if not pos(id) or not pos(qty) or not pos(buyout) then return false end
    local b=book[id] or {};book[id]=b
    local k=qty..":"..buyout
    if b[k] then b[k].listings=b[k].listings+1 else b[k]={quantity=qty,buyout=buyout,listings=1} end
    return true
end
function P.Finalize(book)
    local result={}
    for id,b in pairs(book) do
        local tiers,total,listings={},0,0
        for _,t in pairs(b) do tiers[#tiers+1]=t;total=total+t.quantity*t.listings;listings=listings+t.listings end
        table.sort(tiers,function(a,b) local ap,bp=a.buyout/a.quantity,b.buyout/b.quantity;if ap~=bp then return ap<bp end;return a.quantity<b.quantity end)
        local median,seen=nil,0
        for _,t in ipairs(tiers) do seen=seen+t.quantity*t.listings;if seen>=total/2 then median=math.ceil(t.buyout/t.quantity);break end end
        result[id]={tiers=tiers,quantity=total,listings=listings,minimum=math.ceil(tiers[1].buyout/tiers[1].quantity),median=median}
    end
    return result
end
function P.Commit(m,book,at,skipped)
    if not m or not pos(at) then return false end
    local items=P.Finalize(book)
    if not next(items) then return false end
    for id,r in pairs(items) do
        local h=m.history[id] or {};m.history[id]=h
        h[#h+1]={at=at,minimum=r.minimum,median=r.median,quantity=r.quantity}
        while #h>14 do table.remove(h,1) end
    end
    for id,h in pairs(m.history) do if not items[id] and h[#h] and at-h[#h].at>14*86400 then m.history[id]=nil end end
    m.items=items;m.observedAt=at;m.skipped=skipped or 0;bump();return true
end
function P.Manual(id,price)
    local m=P.Market()
    if not m or not pos(id) or price~=nil and not pos(price) then return false end
    m.manual[id]=price and {unitCopper=price,at=now()} or nil;bump();return true
end
-- Whole-stack estimate, not an exact commodity partial fill or optimal stack packing.
function P.Depth(r,qty)
    if type(r)~="table" or not pos(qty) or type(r.tiers)~="table" then return nil,"unknown_price" end
    if r.quantity<qty then return nil,"insufficient_depth" end
    local left,cost,units=qty,0,0
    for _,t in ipairs(r.tiers) do
        local n=math.min(t.listings,math.ceil(left/t.quantity))
        cost=cost+n*t.buyout;units=units+n*t.quantity;left=left-n*t.quantity
        if left<=0 then return cost,units end
    end
    return nil,"insufficient_depth"
end
function P.Quote(id,qty,opts)
    opts=opts or {}
    if not pos(id) or not pos(qty) then return nil,"invalid_quantity" end
    local m,key=P.Market()
    if not m then return nil,"market_unknown" end
    local manual=m.manual[id]
    if manual and pos(manual.unitCopper) then return {cost=manual.unitCopper*qty,unitCopper=manual.unitCopper,units=qty,source="manual",freshness="manual",market=key,depthKnown=false} end
    local r=m.items[id]
    local age=P.Age(m.observedAt,now())
    if r and (age=="fresh" or age=="aging" or opts.allowStale==true) then
        local cost,units=P.Depth(r,qty)
        if not cost then return nil,units end
        return {cost=cost,units=units,unitCopper=r.minimum,median=r.median,quantity=r.quantity,listings=r.listings,source="native",freshness=age,outlier=r.minimum*3<r.median,observedAt=m.observedAt,market=key,depthKnown=true}
    end
    if opts.allowAuctionator==true and P.house=="faction" then
        local q=A.AuctionatorPrice(id)
        if q and pos(q.unitCopper) then return {cost=q.unitCopper*qty,unitCopper=q.unitCopper,units=qty,source="Auctionator",freshness="unknown",depthKnown=false,marketVerified=false} end
    end
    return nil,r and "stale_price" or "unknown_price"
end
function P.Vendor(id,qty)
    local m=P.Market();local r=m and m.vendors[id]
    if not r or not pos(qty) or not pos(r.price) or not pos(r.bundle) or P.Age(r.at,now())~="fresh" then return nil end
    local n=math.ceil(qty/r.bundle)
    if r.available~=-1 and (not int(r.available) or r.available<n) then return nil end
    return {cost=n*r.price,units=n*r.bundle,source="vendor_observation",freshness="fresh",merchant=r.merchant,depthKnown=true}
end
function P.Buy(id,qty,opts)
    local ah,err=P.Quote(id,qty,opts);local v=P.Vendor(id,qty)
    if v and (not ah or v.cost<ah.cost) then return v end
    return ah,err
end
function P.VendorSell(id)
    local r=A.Item(id)
    if r and int(r.vendorSell) then return r.vendorSell,"live_item" end
    r=ns.Catalog.Item(id)
    if r and int(r.vendorSell) then return r.vendorSell,"reference" end
end
function P.Cut() return P.house=="neutral" and 15 or 5 end
function P.Net(gross,cut,loss)
    if not int(gross) or not int(cut) or cut>100 or not int(loss or 0) then return nil end
    return gross-math.floor(gross*cut/100)-(loss or 0)
end
function P.RecipeCost(req,stock,opts)
    if type(req)~="table" then return nil,"invalid_requirements" end
    local out={cash=0,value=0,missing={},quotes={},unknown={},surplus={}}
    for id,n in pairs(req) do
        if not pos(id) or not int(n) then return nil,"invalid_requirements" end
        local held=stock and stock[id] or 0
        if not int(held) then return nil,"invalid_stock" end
        local missing=math.max(0,n-held);out.missing[id]=missing
        if n>0 then
            local q=P.Buy(id,n,opts)
            if q then out.value=out.value+q.cost else out.valueUnknown=true end
        end
        if missing>0 then
            local q,why=P.Buy(id,missing,opts)
            if q then out.cash=out.cash+q.cost;out.quotes[id]=q;out.surplus[id]=q.units-missing else out.unknown[id]=why or "unknown";out.cashUnknown=true end
        end
    end
    if out.cashUnknown then out.cash=nil end
    if out.valueUnknown then out.value=nil end
    return out
end
function P.Compare(id,qty,recipe,stock,opts)
    local buy=P.Buy(id,qty,opts)
    if not pos(qty) or not recipe or recipe.learned~=true or recipe.schematicComplete~=true or recipe.currentSchematicComplete==false or recipe.outputItemID~=id or not pos(recipe.quantityMin) then return {buy=buy,reason="unverified_producer"} end
    local crafts=math.ceil(qty/recipe.quantityMin)
    local req=ns.Inventory.Requirements(recipe.slots,crafts)
    if not req then return {buy=buy,reason="unsupported_reagents"} end
    local make=P.RecipeCost(req,stock,opts)
    return {buy=buy,make=make,crafts=crafts,output=crafts*recipe.quantityMin,preferred=buy and make and make.cash and (make.cash<buy.cost and "make" or "buy") or nil}
end
local function read(index)
    local fn=C_AuctionHouse and C_AuctionHouse.GetReplicateItemInfo
    if type(fn)~="function" then return nil,"unavailable" end
    local ok,_,_,qty,_,_,_,_,_,_,buyout,_,_,_,_,_,_,id,all=pcall(fn,index)
    if not ok then return nil,"api_error" end
    qty,buyout,id=safe(qty),safe(buyout),safe(id)
    if not pos(id) or not pos(qty) or not int(buyout) then return nil,"incomplete" end
    if buyout==0 then return false,"bid_only" end
    local _,_,_,equip,_,class=A.Call(C_Item,"GetItemInfoInstant",id)
    if type(equip)~="string" or not int(class) then return false,"unknown_item_class" end
    if equip~="" or class==2 or class==4 or class==17 then return false,"variant_or_equipment" end
    return {id=id,quantity=qty,buyout=buyout}
end
function P.Status() return P.status or "Open an auction house and scan." end
function P.Cancel(reason) P.scan=nil;P.status=reason or "Scan cancelled.";bump() end
function P.BeginScan(confirmedHouse)
    if not P.open or not P.eventReady then return nil,"Open AH; scan event must be supported." end
    if confirmedHouse~=P.house then return nil,"Confirm selected house first." end
    if P.scan then return nil,"Scan already running." end
    local m,key=P.Market();local t=now()
    if not m or not t then return nil,"Market identity unavailable." end
    if P.lastRequest and t-P.lastRequest<900 then return nil,"Full scan cooldown: "..math.max(0,900-(t-P.lastRequest)).."s." end
    if A.Call(C_AuctionHouse,"IsThrottledMessageSystemReady")~=true then return nil,"Auction house busy." end
    if not C_AuctionHouse or type(C_AuctionHouse.ReplicateItems)~="function" then return nil,"Native scanner unavailable." end
    P.scan={market=key,started=t,phase="waiting",book={},skipped=0}
    P.lastRequest=t;P.status="Requesting full auction scan...";bump()
    local ok=pcall(C_AuctionHouse.ReplicateItems)
    if not ok then P.Cancel("Scan request blocked.");return nil,P.status end
    return true
end
function P.Results()
    local s=P.scan
    if not s or not P.open then return end
    if s.phase=="reading" then P.Cancel("Another replicate update arrived; prior prices retained.");return end
    if s.phase~="waiting" then return end
    local n=A.Call(C_AuctionHouse,"GetNumReplicateItems")
    if not pos(n) then P.Cancel("Empty or unavailable scan; previous prices preserved.");return end
    s.phase="reading";s.n=n;s.i=0;P.status="Reading "..n.." listings...";bump()
end
function P.Tick()
    local s=P.scan;if not s then return end
    local t=now();local m,key=P.Market()
    if not P.open or key~=s.market or not t or t-s.started>120 then P.Cancel("Scan expired or market changed; prior prices retained.");return end
    if s.phase~="reading" then return end
    if A.Call(C_AuctionHouse,"GetNumReplicateItems")~=s.n then P.Cancel("Results changed; prior prices retained.");return end
    for i=s.i,math.min(s.i+199,s.n-1) do
        local row,err=read(i)
        if row==nil then P.Cancel("Incomplete read ("..tostring(err).."); prior prices retained.");return end
        if row then P.Add(s.book,row.id,row.quantity,row.buyout) else s.skipped=s.skipped+1 end
    end
    s.i=s.i+200
    if s.i>=s.n then
        if P.Commit(m,s.book,t,s.skipped) then P.Cancel("Scan saved: "..s.n.." listings; "..s.skipped.." excluded.") else P.Cancel("No usable prices; prior data retained.") end
    end
end
function P.ScanMerchant()
    local m=P.Market();local t=now()
    if not m or not t then return end
    local name=A.Call(_G,"UnitName","npc");local n=A.Call(_G,"GetMerchantNumItems")
    if not pos(n) or type(name)~="string" then return end
    for i=1,n do
        local link=A.Call(_G,"GetMerchantItemLink",i);local id=type(link)=="string" and tonumber(link:match("item:(%d+)"))
        local _,_,price,bundle,available,usable,extended=A.Call(_G,"GetMerchantItemInfo",i)
        if pos(id) and pos(price) and pos(bundle) and (available==-1 or int(available)) and extended==false and usable==true then
            m.vendors[id]={price=price,bundle=bundle,available=available,at=t,merchant=name}
        end
    end
    bump()
end
function P.Start()
    if P.started then return end;P.started=true
    for _,e in ipairs(A.registered or {}) do if e=="REPLICATE_ITEM_LIST_UPDATE" then P.eventReady=true end end
    table.insert(A.listeners,function(event)
        if event=="AUCTION_HOUSE_SHOW" then P.open=true;bump()
        elseif event=="AUCTION_HOUSE_CLOSED" then P.open=false;if P.scan then P.Cancel("AH closed; prior prices retained.") end;bump()
        elseif event=="REPLICATE_ITEM_LIST_UPDATE" then P.Results()
        elseif event=="MERCHANT_SHOW" or event=="MERCHANT_UPDATE" then P.ScanMerchant() end
    end)
    local frame=CreateFrame("Frame");frame:SetScript("OnUpdate",function() if P.scan then P.Tick() end end)
end
function P.Diagnostics()
    local m,key=P.Market();ns.Print("Market: "..tostring(key or "unknown").." | "..P.Status())
    if m then local n=0;for _ in pairs(m.items) do n=n+1 end;ns.Print(n.." priced items; "..P.Age(m.observedAt,now())) end
end
