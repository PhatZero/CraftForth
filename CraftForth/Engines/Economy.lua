local _,ns=...
local E={}
ns.Economy=E
local P,I,A=ns.Pricing,ns.Inventory,ns.API
local function int(n) return type(n)=="number" and n==n and n>=0 and n<9007199254740992 and n%1==0 end
local function pos(n) return int(n) and n>0 end
local function copy(t) local r={};for k,v in pairs(t or {}) do r[k]=type(v)=="table" and copy(v) or v end;return r end
local function keys(t) local r={};for k in pairs(t or {}) do r[#r+1]=k end;table.sort(r);return r end
local function add(t,k,n) local v=(t[k] or 0)+n;t[k]=v~=0 and v or nil end
function E.Recipe(r,cached)
    if type(r)~="table" or r.learned~=true or r.schematicComplete~=true or (not cached and r.currentSchematicComplete==false) or r.recipeType~=1 or r.special or not pos(r.id) or not pos(r.professionID) or not pos(r.outputItemID) or not pos(r.quantityMin) then return nil end
    if r.hasCooldown==true or (type(r.cooldownRemaining)=="number" and r.cooldownRemaining>0) or r.disabled==true then return nil end
    if type(r.slots)~="table" then return nil end
    -- Optional or alternative reagent choices are not automatically selected.
    local req={}
    for _,s in ipairs(r.slots or {}) do
        if s.required~=true or not pos(s.quantity) or type(s.options)~="table" or #s.options~=1 or not pos(s.options[1].itemID) or s.options[1].currencyID then return nil end
        add(req,s.options[1].itemID,s.quantity)
    end
    return {id=r.id,pid=r.professionID,name=r.name or tostring(r.id),output=r.outputItemID,amount=r.quantityMin,req=req,raw=r,cached=cached==true}
end
-- Sale asking price is independent of the quantity buyers have listed. No demand claim.
function E.Ask(id,opts)
    opts=opts or {}
    local m,key=P.Market();if not m then return nil end
    local manual=m.manual[id]
    if manual and pos(manual.unitCopper) then return {unit=manual.unitCopper,source="manual",freshness="manual",market=key} end
    local r=m.items[id];local age=P.Age(m.observedAt,A.Call(_G,"GetServerTime"))
    if r and pos(r.minimum) and (age=="fresh" or age=="aging" or opts.allowStale and age=="stale") then
        local unit=opts.median and r.median or r.minimum
        if not pos(unit) then return nil end
        return {unit=unit,source="native",freshness=age,market=key,quantity=r.quantity,listings=r.listings,median=r.median,outlier=r.median and r.minimum*3<r.median}
    end
    if opts.allowAuctionator and P.house=="faction" then local q=A.AuctionatorPrice(id);if q and pos(q.unitCopper) then return {unit=q.unitCopper,source="Auctionator",freshness="unknown"} end end
end
function E.Tradable(id)
    -- GetItemInfo bindType is return 14. Never infer tradability from an absent value.
    local fn=C_Item and C_Item.GetItemInfo
    if type(fn)~="function" then return nil end
    local ok,bind=pcall(function() return select(14,fn(id)) end)
    if not ok or type(issecretvalue)=="function" and issecretvalue(bind) or not int(bind) then return nil end
    -- None, bind on equip, bind on use. Other binding types are not assumed sellable.
    return bind==0 or bind==2 or bind==3
end
function E.Deposit(id,qty,duration,bagSnapshot)
    if not pos(id) or not pos(qty) or not pos(duration) or duration>3 or not P.open then return nil end
    -- Commodity status takes an ItemLocation, not an item ID. Use an actual bag item.
    local bags=bagSnapshot or A.Bags()
    if not bags or not ItemLocation or type(ItemLocation.CreateFromBagAndSlot)~="function" then return nil end
    for _,r in ipairs(bags.items or {}) do
        if r.itemID==id and r.locked==false then
            local ok,loc=pcall(ItemLocation.CreateFromBagAndSlot,ItemLocation,r.bag,r.slot)
            if ok and loc then
                local status=A.Call(C_AuctionHouse,"GetItemCommodityStatus",loc)
                local e=Enum and Enum.ItemCommodityStatus
                local d
                if e and e.Commodity~=nil and status==e.Commodity then d=A.Call(C_AuctionHouse,"CalculateCommodityDeposit",id,duration,qty)
                elseif e and e.Item~=nil and status==e.Item and qty<=r.count then d=A.Call(C_AuctionHouse,"CalculateItemDeposit",loc,duration,qty) end
                if int(d) then return d end
            end
        end
    end
end
function E.Sale(id,qty,opts)
    opts=opts or {};if not pos(qty) then return nil end
    local vendor,vs=P.VendorSell(id)
    if not pos(vendor) then vendor=nil;vs=nil end
    local ask=E.Ask(id,opts);local trade=E.Tradable(id)
    local cut=opts.cut or P.Cut()
    if not int(cut) or cut>100 then return nil end
    local deposit=opts.deposit
    local depositSource=deposit~=nil and "manual" or nil
    if deposit==nil then deposit=E.Deposit(id,qty,opts.duration or 1,opts.bags);if deposit~=nil then depositSource="live API" end end
    if deposit~=nil and not int(deposit) then return nil end
    local failed=opts.failed or 0;if not int(failed) or failed>100 then return nil end
    local loss=failed==0 and 0 or deposit and deposit*failed
    if loss~=nil and not int(loss) then return nil end
    local result={vendor=vendor and vendor*qty or nil,vendorSource=vs,ask=ask,trade=trade,deposit=deposit,depositSource=depositSource,loss=loss,cut=cut}
    if ask and trade~=false and loss~=nil then
        result.gross=ask.unit*qty
        result.auction=P.Net(result.gross,cut,loss)
        result.conditional=trade~=true or ask.source~="native" or ask.freshness~="fresh" or deposit==nil or ask.outlier==true
    end
    if result.auction~=nil and result.vendor~=nil then
        result.preferred=result.auction>result.vendor and "Auction" or "Vendor"
    elseif result.auction~=nil then result.preferred="Auction estimate"
    elseif result.vendor~=nil then result.preferred="Vendor only priced" end
    return result
end
-- Evaluate separate procurement branches; cumulative purchases prevent reusing cheap depth.
-- A bounded greedy tree comparison is not a global procurement optimum.
function E.Procure(recipe,qty,stock,producers,opts)
    opts=opts or {};if not pos(qty) or qty>1000 or not recipe then return nil end
    local root={stock=copy(stock),made={},extra={},bought={},missing={},cash=0,owned=0,unknownOwned=0,unknown=0,steps={},used={},conditional=false}
    local function score(s)
        return s.unknown,s.unknownOwned,s.cash+s.owned,s.cash
    end
    local function better(a,b)
        local x,y,z,w=score(a);local xx,yy,zz,ww=score(b)
        if x~=xx then return x<xx end
        if opts.cashFirst then if w~=ww then return w<ww end;if y~=yy then return y<yy end
        elseif y~=yy then return y<yy end
        if z~=zz then return z<zz end
        return #a.steps<#b.steps
    end
    local cache={}
    local function buy(id,n)
        local k=id..":"..n
        if cache[k]~=nil then return cache[k] or nil end
        local q=P.Buy(id,n,opts)
        if not q or not int(q.cost) or not pos(q.units) or q.units<n then q=nil end
        cache[k]=q or false;return q
    end
    local function consume(s,id,n)
        for _,k in ipairs({"made","extra","stock"}) do
            local take=math.min(n,s[k][id] or 0);add(s[k],id,-take);n=n-take
            if k=="stock" and take>0 then
                add(s.used,id,take)
                local q=buy(id,1)
                if q then s.owned=s.owned+q.cost/q.units*take;if not q.depthKnown or q.freshness~="fresh" then s.conditional=true end else s.unknownOwned=s.unknownOwned+take end
            end
        end
        return n
    end
    local function direct(s,id,n)
        local old=s.bought[id];local prev=old and old.units or 0
        local unresolved=s.missing[id] or 0
        local q=buy(id,prev+unresolved+n)
        if q then
            s.cash=s.cash+q.cost-(old and old.cost or 0);s.bought[id]=q
            s.unknown=s.unknown-unresolved;s.missing[id]=nil
            add(s.extra,id,q.units-prev-unresolved-n)
            if not q.depthKnown or q.freshness~="fresh" then s.conditional=true end
        else add(s.missing,id,n);s.unknown=s.unknown+n end
        return s
    end
    local budget=60
    local visiting={[recipe.output]=true}
    local function need(s,id,n,depth)
        n=consume(s,id,n);if n==0 then return s end
        local best=direct(copy(s),id,n)
        if opts.recursive==false or depth>=3 or visiting[id] or budget<=0 then return best end
        visiting[id]=true
        local count=0
        for _,r in ipairs(producers[id] or {}) do
            if not r.cached and count<3 and budget>0 and r.output==id then
                count=count+1;budget=budget-1
                local crafts=math.ceil(n/r.amount)
                if crafts<=1000 then
                    local candidate=copy(s)
                    for _,mat in ipairs(keys(r.req)) do candidate=need(candidate,mat,r.req[mat]*crafts,depth+1) end
                    candidate.steps[#candidate.steps+1]={id=r.id,pid=r.pid,name=r.name,crafts=crafts,req=copy(r.req),output=r.output,amount=r.amount}
                    add(candidate.made,id,crafts*r.amount-n)
                    if better(candidate,best) then best=candidate end
                end
            end
        end
        visiting[id]=nil;return best
    end
    local s=root
    for _,id in ipairs(keys(recipe.req)) do s=need(s,id,recipe.req[id]*qty,0) end
    s.steps[#s.steps+1]={id=recipe.id,pid=recipe.pid,name=recipe.name,crafts=qty,req=copy(recipe.req),output=recipe.output,amount=recipe.amount}
    s.cashKnown=s.unknown==0;s.valueKnown=s.cashKnown and s.unknownOwned==0
    s.value=s.valueKnown and math.ceil(s.cash+s.owned) or nil
    if not s.cashKnown then s.knownCash=s.cash;s.cash=nil end
    return s
end
function E.Evaluate(r,qty,stock,producers,opts)
    opts=opts or {}
    local directOpts={};for k,v in pairs(opts) do directOpts[k]=v end;directOpts.recursive=false
    local direct=E.Procure(r,qty,stock,{},directOpts)
    local make=E.Procure(r,qty,stock,producers,opts)
    if not direct or not make then return nil end
    local sale=E.Sale(r.output,r.amount*qty,opts)
    if not sale then return nil end
    local revenue=sale.vendor
    if sale.auction~=nil and (revenue==nil or sale.auction>revenue) then revenue=sale.auction end
    local profit=revenue~=nil and make.value~=nil and revenue-make.value or nil
    local breakeven
    if make.value~=nil and sale.loss~=nil and sale.cut<100 then breakeven=math.ceil((make.value+sale.loss)*100/(100-sale.cut)/(r.amount*qty)) end
    return {recipe=r,qty=qty,output=r.amount*qty,breakEven=breakeven,upfront=make.cash~=nil and (sale.preferred=="Vendor" or sale.preferred=="Vendor only priced") and make.cash or (make.cash~=nil and sale.deposit~=nil and make.cash+sale.deposit or nil),direct=direct,plan=make,sale=sale,revenue=revenue,profit=profit,
        cashGain=revenue~=nil and make.cash~=nil and revenue-make.cash or nil,
        roi=profit and make.value>0 and profit/make.value*100 or nil,margin=profit and revenue>0 and profit/revenue*100 or nil,
        conditional=r.cached or make.conditional or sale.conditional or (sale.vendorSource=="reference" and sale.preferred~="Auction" and sale.preferred~="Auction estimate")}
end
function E.Sort(rows,mode)
    table.sort(rows,function(a,b)
        local function metric(x) if mode=="Margin" then return x.margin elseif mode=="ROI" then return x.roi elseif mode=="Cash gain" then return x.cashGain elseif mode=="Cash cost" then return x.plan.cash and -x.plan.cash else return x.profit end end
        local x,y=metric(a),metric(b)
        if x~=y then if x==nil then return false elseif y==nil then return true else return x>y end end
        if a.recipe.name~=b.recipe.name then return a.recipe.name<b.recipe.name end
        return a.recipe.id<b.recipe.id
    end)
    return rows
end
function E.Supply(id)
    local m=P.Market();local h=m and m.history[id]
    if not h or #h<2 then return nil end
    local old,new=h[#h-1],h[#h]
    if new.at<=old.at then return nil end
    return {change=new.quantity-old.quantity,seconds=new.at-old.at,previous=old.quantity,current=new.quantity}
end
