local _,ns=...
local L={}
ns.Leveling=L
L.Strategies={"Cheapest","Fastest","Guaranteed","Inventory","Profitable","Balanced"}
local modes={Cheapest=true,Fastest=true,Guaranteed=true,Inventory=true,Profitable=true,Balanced=true}
local function int(n) return type(n)=="number" and n==n and n>=0 and n<9007199254740992 and n%1==0 end
local function pos(n) return int(n) and n>0 end
local function copy(t) local x={};for k,v in pairs(t or {}) do x[k]=v end;return x end
local function keys(t) local a={};for k in pairs(t or {}) do a[#a+1]=k end;table.sort(a);return a end
local function validCounts(t)
    if type(t)~="table" then return false end
    for k,v in pairs(t) do if not pos(k) or not int(v) then return false end end
    return true
end
local function get(t,k) return t[k] or 0 end
local function inc(t,k,n) local v=get(t,k)+n;t[k]=v~=0 and v or nil end
-- These rates are planning assumptions, not measured game probabilities.
function L.Crafts(color,buffer,recipe,skill)
    if color=="orange" then return 1 end
    if color=="yellow" or color=="green" then
        local chance=recipe and skill and recipe.gray>recipe.yellow and (recipe.gray-skill)/(recipe.gray-recipe.yellow) or (color=="yellow" and .5 or .25)
        if chance<=0 then return nil end
        local n=math.ceil((1+(buffer or 0)/100)/math.min(1,chance))
        if n<=50 then return n end -- Avoid pathological near-gray estimates.
    end
end
function L.Prepare(pid,live,start,includeFuture)
    local out,omitted={},0
    for id,r in pairs(live or {}) do
        local st=ns.Catalog.Get(pid,id)
        local req
        if r.schematicComplete==true then req=ns.Inventory.Requirements(r.slots,1) end
        -- Current ownership is independently checked by the UI before supplying live data.
        -- Disabled due solely to materials can still be planned; special recipes cannot.
        local standard=r.recipeType==1 and pos(r.outputItemID) and pos(r.quantityMin)
        local enchant=r.recipeType==3 and pid==333
        local supported=standard and not r.special or enchant
        if r.learned==true and r.professionID==pid and st and st.complete and pos(st.yellow) and pos(st.gray)
           and int(st.green) and st.yellow<=st.green and st.green<=st.gray and req and validCounts(req)
           and supported and not (r.currentSchematicComplete==false)
           and not (r.disabled==true and r.craftable==nil)
           and not (r.hasCooldown==true or r.cooldown==true or (type(r.cooldownRemaining)=="number" and r.cooldownRemaining>0)) then
            local color=ns.CraftingModel and ns.CraftingModel.Color({live=r,static=st},start)
            local predicted=ns.Catalog.Difficulty(st,start)
            -- Do not project a threshold table contradicted by a known current color.
            if not color or color==predicted then
                out[#out+1]={id=id,name=r.name or st.name,professionID=pid,req=req,output=standard and r.outputItemID or nil,amount=standard and r.quantityMin or 0,nativeOnly=enchant or r.disabled==true,yellow=st.yellow,green=st.green,gray=st.gray,
                    tools=st.tools,station=st.station}
            else omitted=omitted+1 end
        elseif r.learned==true then omitted=omitted+1 end
    end
    if includeFuture then
        for _,st in ipairs(ns.Catalog.List(pid)) do
            local seen=live and live[st.id]
            local trainer=false;for _,source in ipairs(st.sourceHints or {}) do if source=="trainer" then trainer=true end end
            if trainer and st.complete and int(st.trainerSkillHint) and pos(st.yellow) and pos(st.gray) and int(st.green) and st.yellow<=st.green and st.green<=st.gray and st.trainerSkillHint<st.gray and not (seen and seen.learned==true) and (pos(st.outputItemID) and pos(st.outputQuantity) or pid==333) then
                local req={};for _,g in ipairs(st.reagents or {}) do inc(req,g.itemID,g.quantity) end
                if validCounts(req) then out[#out+1]={id=st.id,name=st.name,professionID=pid,req=req,output=st.outputItemID,amount=st.outputQuantity or 0,yellow=st.yellow,green=st.green,gray=st.gray,learnAt=st.trainerSkillHint,conditional=true,nativeOnly=true,tools=st.tools,station=st.station} end
            end
        end
    end
    table.sort(out,function(a,b) return a.id<b.id end)
    return out,omitted
end
local function color(r,skill)
    if skill>=r.gray then return "gray" elseif skill>=r.green then return "green" elseif skill>=r.yellow then return "yellow" else return "orange" end
end
local function clone(s)
    return {owned=copy(s.owned),made=copy(s.made),extra=copy(s.extra),bought=copy(s.bought),missing=copy(s.missing),
        cash=s.cash,ownedCost=s.ownedCost,ownedUnknown=s.ownedUnknown,credit=s.credit,units=s.units,crafts=s.crafts,
        unknown=s.unknown,lowConfidence=s.lowConfidence,estimated=s.estimated,trained=copy(s.trained),trainingCount=s.trainingCount,parent=s.parent,step=s.step}
end
local function rank(s,mode)
    local net=s.cash+s.ownedCost-s.credit
    if mode=="Fastest" then return {s.unknown,s.crafts,s.cash,net}
    elseif mode=="Inventory" then return {s.unknown,s.units,s.cash,s.crafts,net}
    elseif mode=="Balanced" then return {s.unknown,net+s.crafts*100,s.crafts,s.cash}
    elseif mode=="Guaranteed" then return {s.unknown,net,s.crafts,s.cash}
    elseif mode=="Profitable" then return {s.unknown,net,s.cash,s.crafts}
    else return {s.unknown,net,s.cash,s.crafts} end
end
local function less(a,b,mode)
    local x,y=rank(a,mode),rank(b,mode)
    for i=1,#x do if x[i]~=y[i] then return x[i]<y[i] end end
    if a.trainingCount~=b.trainingCount then return a.trainingCount<b.trainingCount end
    if a.lowConfidence~=b.lowConfidence then return a.lowConfidence<b.lowConfidence end
    if a.ownedUnknown~=b.ownedUnknown then return a.ownedUnknown<b.ownedUnknown end
    return (a.step and a.step.id or 0)<(b.step and b.step.id or 0)
end
local function sig(s)
    local a={}
    for _,t in ipairs({s.owned,s.made,s.extra,s.bought,s.missing,s.trained}) do
        local b={}
        for _,k in ipairs(keys(t)) do local v=t[k];b[#b+1]=k..":"..(type(v)=="table" and (v.units..":"..v.cost) or tostring(v)) end
        a[#a+1]=table.concat(b,",")
    end
    return table.concat(a,"|")
end
-- A full-route beam search, not a per-skill cheapest recipe chooser.
-- No game calls are made here except the supplied read-only quote functions.
function L.Solve(input,yieldWork)
    local start,target,cap=input.start,input.target,input.cap
    if not int(start) or not int(target) or not int(cap) or start>cap or target<start or target>300 or cap>300 or not validCounts(input.stock) then return nil,"invalid_plan_inputs" end
    local mode=input.mode or "Cheapest";if not modes[mode] then return nil,"invalid_strategy" end
    local buffer=input.buffer or 0;if not int(buffer) or buffer>100 then return nil,"invalid_buffer" end
    local width=math.max(1,math.min(16,input.width or 8));local limit=input.limit or 100000
    local goal=input.future and target or math.min(target,cap)
    local recipes=input.recipes or {}
    local producers,reqIDs={},{}
    for _,r in ipairs(recipes) do
        reqIDs[r.id]=keys(r.req)
        if r.output and pos(r.amount) and not r.conditional and not r.nativeOnly then
            producers[r.output]=producers[r.output] or {};producers[r.output][#producers[r.output]+1]=r
        end
    end
    local qcache,vcache,rcache={}, {}, {}
    local function quote(id,n)
        local k=id..":"..n
        if qcache[k] then return qcache[k].q,qcache[k].why end
        local q,why=input.buy(id,n)
        if q and (not int(q.cost) or not pos(q.units) or q.units<n) then q=nil;why="invalid_quote" end
        qcache[k]={q=q,why=why or "unknown_price"}
        return q,why
    end
    local function ownedValue(id)
        if vcache[id]~=nil then return vcache[id] or nil end
        local q=quote(id,1)
        local v=q and q.cost/q.units
        vcache[id]=v or false;return v
    end
    local function resale(id)
        if rcache[id]~=nil then return rcache[id] end
        local value=input.resale and input.resale(id,mode) or nil
        rcache[id]=int(value) and value or 0
        return rcache[id]
    end
    local root={owned=copy(input.stock),made={},extra={},bought={},missing={},cash=0,ownedCost=0,ownedUnknown=0,credit=0,units=0,crafts=0,unknown=0,lowConfidence=0,estimated=0,trained={},trainingCount=0}
    local function consume(s,id,n)
        local take=math.min(n,get(s.made,id));inc(s.made,id,-take);s.credit=s.credit-take*resale(id);n=n-take
        take=math.min(n,get(s.extra,id));inc(s.extra,id,-take);n=n-take
        take=math.min(n,get(s.owned,id));inc(s.owned,id,-take);n=n-take
        if take>0 then local v=ownedValue(id);if v then s.ownedCost=s.ownedCost+v*take else s.ownedUnknown=s.ownedUnknown+take end end
        if n==0 then return end
        local old=s.bought[id]
        local previous=old and old.units or 0
        -- Requote total physical units needed, so expensive tiers cannot be reused for free.
        local unresolved=get(s.missing,id)
        local q,why=quote(id,previous+unresolved+n)
        if q then
            s.cash=s.cash+q.cost-(old and old.cost or 0)
            s.units=s.units+q.units-previous-unresolved
            s.unknown=s.unknown-unresolved;s.missing[id]=nil
            inc(s.extra,id,q.units-previous-unresolved-n)
            if old and old.confidence==false then s.lowConfidence=s.lowConfidence-1 end
            local confidence=q.depthKnown==true and q.freshness~="stale" and q.freshness~="unknown"
            if not confidence then s.lowConfidence=s.lowConfidence+1 end
            s.bought[id]={units=q.units,cost=q.cost,source=q.source,freshness=q.freshness,confidence=confidence}
        else
            -- The unquoted deficit is a conditional procurement requirement, never free stock.
            s.missing[id]=get(s.missing,id)+n;s.unknown=s.unknown+n;s.units=s.units+n
        end
    end
    -- Make versus buy for already-gray, verified same-profession component recipes.
    -- Producing a still-skill-bearing component belongs in the main search instead.
    local function acquire(s,id,n,skill,visiting,depth,budget)
        local direct=clone(s);consume(direct,id,n)
        local best,bestSteps=direct,{}
        local shortage=n-get(s.made,id)-get(s.extra,id)-get(s.owned,id)
        if shortage<=0 or depth>=3 or visiting[id] or budget.left<=0 or input.makeIntermediates==false then return best,bestSteps end
        visiting[id]=true
        local considered=0
        for _,producer in ipairs(producers[id] or {}) do
            if skill>=producer.gray and budget.left>0 and considered<3 then
                considered=considered+1;budget.left=budget.left-1
                local made=clone(s);local steps={};local count=math.ceil(shortage/producer.amount)
                if count<=200 then
                    for _,mat in ipairs(reqIDs[producer.id]) do
                        local sub
                        made,sub=acquire(made,mat,producer.req[mat]*count,skill,visiting,depth+1,budget)
                        for _,step in ipairs(sub) do steps[#steps+1]=step end
                    end
                    inc(made.made,id,producer.amount*count);made.credit=made.credit+resale(id)*producer.amount*count;made.crafts=made.crafts+count
                    consume(made,id,n)
                    steps[#steps+1]={id=producer.id,name=producer.name,professionID=producer.professionID,from=skill,to=skill,crafts=count,color="gray",output=id,quantity=producer.amount*count,tools=producer.tools,station=producer.station,preparation=true}
                    if less(made,best,mode) then best,bestSteps=made,steps end
                end
            end
        end
        visiting[id]=nil;return best,bestSteps
    end
    local frontier={root};local reached=start;local work=0;local stopped
    for skill=start,goal-1 do
        local nexts,signatures={},{}
        local eligible={}
        for _,r in ipairs(recipes) do
            local c=color(r,skill);local n=L.Crafts(c,buffer,r,skill)
            if n and (not r.learnAt or skill>=r.learnAt) and (mode~="Guaranteed" or c=="orange") and (not input.orangeOnly or c=="orange") then eligible[#eligible+1]={r=r,c=c,n=n} end
        end
        for _,s in ipairs(frontier) do
            for _,choice in ipairs(eligible) do
                local r,c,n=choice.r,choice.c,choice.n
                do
                    work=work+1
                    if work>limit then stopped="search_budget";break end
                    local z=clone(s);local prep={};local budget={left=10}
                    for _,id in ipairs(reqIDs[r.id]) do
                        local sub;z,sub=acquire(z,id,r.req[id]*n,skill,{},0,budget)
                        for _,step in ipairs(sub) do prep[#prep+1]=step end
                    end
                    if r.output and r.amount>0 then
                        inc(z.made,r.output,r.amount*n)
                        z.credit=z.credit+resale(r.output)*r.amount*n
                    end
                    local learn=r.conditional and not z.trained[r.id]
                    if learn then z.trained[r.id]=true;z.trainingCount=z.trainingCount+1 end
                    z.crafts=z.crafts+n
                    if c~="orange" then z.estimated=z.estimated+1 end
                    z.parent=s;z.step={id=r.id,name=r.name,professionID=r.professionID,from=skill,to=skill+1,crafts=n,color=c,output=r.output,quantity=r.amount*n,tools=r.tools,station=r.station,learn=learn,conditional=r.conditional,nativeOnly=r.nativeOnly,prep=prep}
                    local key=sig(z)
                    local existing=signatures[key]
                    if not existing or less(z,existing,mode) then
                        if existing then for i,v in ipairs(nexts) do if v==existing then table.remove(nexts,i);break end end end
                        signatures[key]=z;nexts[#nexts+1]=z
                        table.sort(nexts,function(a,b) return less(a,b,mode) end)
                        if #nexts>width then local last=table.remove(nexts);signatures[sig(last)]=nil end
                    end
                    if yieldWork and work%40==0 then yieldWork(skill,work) end
                end
            end
            if stopped then break end
        end
        if #nexts==0 then stopped=stopped or "no_eligible_recipe";break end
        frontier=nexts;reached=skill+1
        if stopped then break end
    end
    local best=frontier[1]
    local raw={};local p=best
    while p and p.step do raw[#raw+1]=p.step;p=p.parent end
    local steps={}
    local function append(s)
        local last=steps[#steps]
        if last and last.id==s.id and last.color==s.color and last.to==s.from and not s.learn and not s.preparation and not last.preparation and not (input.future and s.from>=cap and (s.from==cap or s.from==75 or s.from==150 or s.from==225)) then
            last.to=s.to;last.crafts=last.crafts+s.crafts;last.quantity=last.quantity+s.quantity
        else local step=copy(s);step.prep=nil;steps[#steps+1]=step end
    end
    for i=#raw,1,-1 do
        local s=raw[i]
        for _,prep in ipairs(s.prep or {}) do append(prep) end
        append(s)
    end
    local used={}
    for id,n in pairs(input.stock) do local v=n-get(best.owned,id);if v>0 then used[id]=v end end
    local requirements={}
    local byID={};for _,r in ipairs(recipes) do byID[r.id]=r end
    for _,s in ipairs(steps) do
        local r=byID[s.id];s.req=copy(r.req);s.amount=r.amount
        for id,n in pairs(r.req) do inc(requirements,id,n*s.crafts) end
    end
    local reason=stopped
    if reached==goal and target>cap and not input.future then reason="training_required" end
    local training=best.trainingCount>0 or reached>cap
    local status=reached==target and ((best.unknown>0 or training or best.lowConfidence>0 or best.estimated>0 or best.ownedUnknown>0) and "conditional" or "complete") or "partial"
    return {start=start,target=target,cap=cap,reached=reached,mode=mode,status=status,reason=reason,steps=steps,crafts=best.crafts,
        cash=best.unknown==0 and best.cash or nil,knownCash=best.cash,ownedValue=best.ownedUnknown==0 and math.ceil(best.ownedCost) or nil,
        estimatedResale=best.credit,net=best.unknown==0 and best.ownedUnknown==0 and math.ceil(best.cash+best.ownedCost-best.credit) or nil,
        purchases=best.bought,unpriced=best.missing,ownedUsed=used,intermediateSurplus=best.made,purchasedSurplus=best.extra,
        requirements=requirements,unknownUnits=best.unknown,lowConfidence=best.lowConfidence,estimatedPoints=best.estimated,trainingRequired=training,trainingRecipes=best.trainingCount,work=work}
end
