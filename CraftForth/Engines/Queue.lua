local _,ns=...
local Q={revision=0,key="craft_queue"}
ns.Queue=Q
local I,A,P=ns.Inventory,ns.API,ns.Pricing
local function int(n) return type(n)=="number" and n==n and n>=0 and n<9007199254740992 and n%1==0 end
local function pos(n) return int(n) and n>0 end
local function copy(t) local r={};for k,v in pairs(t or {}) do r[k]=type(v)=="table" and copy(v) or v end;return r end
local function add(t,k,n) if k and n~=0 then local v=(t[k] or 0)+n;t[k]=v~=0 and v or nil end end
local function equal(a,b) for k,v in pairs(a or {}) do if not b or b[k]~=v then return false end end;for k,v in pairs(b or {}) do if not a or a[k]~=v then return false end end;return true end
local function valid(t) if type(t)~="table" then return false end;for k,n in pairs(t) do if not pos(k) or not int(n) then return false end end;return true end
local function bump() Q.revision=Q.revision+1 end
local function now() local t=A.Call(_G,"GetServerTime");return pos(t) and t or nil end
local function clock() local t=A.Call(_G,"GetTime");return type(t)=="number" and t>=0 and t or now() end
function Q.Stop(reason)
    if not Q.run then return false end
    Q.run=nil;Q.message=reason or (Q.pending and "Stopping after current batch." or "Queue paused.");bump();return true
end
function Q.State()
    if not I.character then return nil end
    local q=I.character.craftQueue
    if type(q)~="table" or q.version~=1 then q={version=1,mode="manual",steps={},history={},extras={},received={},spend=0};I.character.craftQueue=q end
    for _,k in ipairs({"steps","history","extras","received"}) do if type(q[k])~="table" then q[k]={} end end
    return q
end
local function stepOK(s)
    return type(s)=="table" and pos(s.id) and pos(s.professionID) and pos(s.crafts) and int(s.remaining) and s.remaining<=100000 and valid(s.req)
        and (not s.output or pos(s.output) and pos(s.amount)) and (not s.from or int(s.from) and int(s.to) and s.to>=s.from)
end
-- Simulate ordered consumption and minimum projected outputs. Reserve only external needs,
-- not intermediates already expected to be produced earlier in the queue.
function Q.External(steps)
    local needs,produced={},{}
    for _,s in ipairs(steps or {}) do
        if not stepOK(s) then return nil,"invalid_step" end
        if s.remaining>0 then
            for id,each in pairs(s.req) do
                local n=each*s.remaining;local reuse=math.min(n,produced[id] or 0)
                add(produced,id,-reuse);add(needs,id,n-reuse)
            end
            if s.output then add(produced,s.output,s.amount*s.remaining) end
        end
    end
    return needs
end
function Q.Sync()
    local q=Q.State();if not q then return end
    local req=Q.External(q.steps)
    if not req then q.block="Invalid saved queue; clear or rebuild.";return end
    local old=I.character.reservations and I.character.reservations[Q.key]
    if next(req) then if not equal(old,req) then I.Reserve(Q.key,req) end
    elseif old then I.Release(Q.key) end
    bump()
end
local function buildStep(recipe,qty)
    if not recipe or recipe.learned~=true or recipe.schematicComplete~=true or not pos(recipe.id) or not pos(recipe.professionID) or not pos(qty) or qty>10000 then return nil,"Select a verified learned recipe and quantity 1–10000." end
    local req=I.Requirements(recipe.slots,1)
    if not req then return nil,"Choose required reagents in the native UI." end
    local standard=recipe.recipeType==1 and not recipe.special and pos(recipe.outputItemID) and pos(recipe.quantityMin)
    local enchant=recipe.professionID==333 and recipe.recipeType==3
    if not standard and not enchant then return nil,"Unsupported recipe type." end
    return {id=recipe.id,name=recipe.name or tostring(recipe.id),professionID=recipe.professionID,req=req,crafts=qty,remaining=qty,
        output=standard and recipe.outputItemID or nil,amount=standard and recipe.quantityMin or 0,nativeOnly=not standard}
end
function Q.AddBatch(entries)
    local q=Q.State()
    if not q or Q.run or Q.pending or q.inflight then return nil,"Stop the queue before editing." end
    if q.mode=="leveling" and #q.steps>0 then return nil,"Finish or clear the leveling queue first." end
    if type(entries)~="table" or #entries==0 or #q.steps+#entries>1000 then return nil,"Queue limit or invalid entries." end
    local steps={}
    for _,entry in ipairs(entries) do
        local step,why=buildStep(entry.recipe,entry.qty)
        if not step then return nil,why end
        steps[#steps+1]=step
    end
    Q.message=nil;q.mode="manual";q.block=nil;q.target=nil
    for _,step in ipairs(steps) do q.steps[#q.steps+1]=step end
    Q.Sync();return true
end
function Q.Add(recipe,qty) return Q.AddBatch({{recipe=recipe,qty=qty}}) end
function Q.Import(plan,pid,replace)
    local q=Q.State()
    if not q or Q.run or Q.pending or q.inflight then return nil,"Stop the queue and resolve pending crafts before replacing." end
    if #q.steps>0 and not replace then return nil,"Clear the existing queue or explicitly replace it." end
    if type(plan)~="table" or not pos(pid) or type(plan.steps)~="table" or #plan.steps==0 or #plan.steps>1000 or not int(plan.start) or not int(plan.target) or not int(plan.reached) then return nil,"No valid leveling route." end
    local steps={}
    for _,s in ipairs(plan.steps) do
        if not valid(s.req) then return nil,"Missing recipe requirements." end
        local r=copy(s);r.req=copy(s.req);r.remaining=s.crafts;r.amount=s.amount
        if r.professionID~=pid or not stepOK(r) or not int(r.from) or not int(r.to) or (not r.preparation and r.to<=r.from) then return nil,"Invalid leveling recipe data." end
        steps[#steps+1]=r
    end
    local continuing=q.mode=="leveling" and q.pid==pid and q.target==plan.target
    if not continuing then q.history={};q.received={};q.spend=0;q.origin=plan.start end
    q.mode="leveling";q.steps=steps;q.inflight=nil;q.target=plan.target;q.reached=plan.reached;q.origin=q.origin or plan.start;q.pid=pid
    q.strategy=plan.mode;q.planStatus=plan.status;q.block=nil
    Q.Sync();return true
end
function Q.Clear()
    local q=Q.State();if not q or Q.run or Q.pending then return false end
    Q.message=nil;q.steps={};q.mode="manual";q.inflight=nil;q.block=nil;q.target=nil;q.pid=nil;q.history={};q.received={};q.spend=0;Q.Sync();return true
end
function Q.Remove(index)
    local q=Q.State();if not q or Q.run or Q.pending or q.inflight or q.mode~="manual" or not pos(index) or not q.steps[index] then return false end
    table.remove(q.steps,index);Q.Sync();return true
end
function Q.Move(index,delta)
    local q=Q.State();if not q or Q.pending or q.mode~="manual" or not pos(index) or (delta~=1 and delta~=-1) or not q.steps[index] or not q.steps[index+delta] then return false end
    q.steps[index],q.steps[index+delta]=q.steps[index+delta],q.steps[index];Q.Sync();return true
end
local function finish(q,why)
    local s=table.remove(q.steps,1)
    q.history[#q.history+1]={name=s.name,id=s.id,crafts=s.crafts-s.remaining,reason=why,at=now()}
    while #q.history>100 do table.remove(q.history,1) end
    q.block=nil;Q.Sync()
end
local function context(pid)
    local c=A.ProfessionContext()
    if c and c.id==pid and c.linked~=true and c.guild~=true and c.npc~=true and c.guildMember~=true then return c end
end
function Q.ReconcileSkill(pid,skill)
    local q=Q.State()
    if not q or q.mode~="leveling" or q.pid~=pid or not int(skill) then return false end
    local changed=false
    while q.steps[1] do
        local s=q.steps[1]
        -- Preparation requires actual craft confirmation. Never credit a bag delta as a cast.
        if s.preparation then break end
        if skill<s.to then break end
        finish(q,"skill target observed");changed=true
    end
    local s=q.steps[1]
    if s and not s.preparation and s.remaining==0 then
        local msg="Estimated crafts exhausted before skill target; refresh Leveling and replace the queue."
        if q.block~=msg then q.block=msg;bump() end
    end
    return changed
end
function Q.ConfirmCast(id,guid)
    local q=Q.State();local s=q and q.steps[1]
    if not s or s.id~=id or s.remaining<=0 or not guid or Q.seen and Q.seen[guid] then return false end
    Q.seen=Q.seen or {};Q.seen[guid]=true
    Q.seenOrder=Q.seenOrder or {};Q.seenOrder[#Q.seenOrder+1]=guid
    if #Q.seenOrder>256 then Q.seen[table.remove(Q.seenOrder,1)]=nil end
    s.remaining=s.remaining-1
    if q.mode=="manual" or s.preparation then
        if s.remaining==0 then finish(q,"matching cast succeeded") else Q.Sync() end
    else Q.Sync() end
    return true
end
function Q.CheckRecipe(s)
    local c=context(s.professionID)
    if not c then return nil,"Open your own "..tostring(s.professionID).." profession." end
    if s.from and (not int(c.skill) or not int(c.maxSkill)) then return nil,"Profession skill unavailable." end
    if s.from and not s.preparation and (c.skill<s.from or c.skill>=c.maxSkill) then return nil,"Train rank or reach the required skill first." end
    local r=A.CurrentRecipe and A.CurrentRecipe(s.id,c) or A.Recipe(s.id)
    if A.BindRecipe and not A.BindRecipe(r,c) then return nil,"Recipe profession not verified." end
    if not r or r.professionID~=s.professionID or r.learned~=true or r.schematicComplete~=true or A.Call(C_TradeSkillUI,"IsRecipeProfessionLearned",s.id)~=true then return nil,"Learn or verify recipe in native UI." end
    local req=I.Requirements(r.slots,1)
    if not req or not equal(req,s.req) then return nil,"Recipe requirements changed; rebuild the queue." end
    if s.output and (r.outputItemID~=s.output or r.quantityMin~=s.amount) then return nil,"Recipe output changed; rebuild the queue." end
    return r,c
end
function Q.BatchLimit(s,r,ctx,q)
    local bags=A.Bags and A.Bags()
    local counts=I.LiveCraftCounts and I.LiveCraftCounts(bags,Q.key)
    if not counts or not ns.CraftingModel then return 0,"Live craft availability unknown." end
    local limit,why=ns.CraftingModel.MaxCraft(r,counts)
    limit=math.min(limit,s.remaining)
    -- Bound leveling batches by remaining skill points, even for uncertain recipes.
    if q.mode=="leveling" and not s.preparation then limit=math.min(limit,math.max(0,s.to-ctx.skill),math.max(0,ctx.maxSkill-ctx.skill)) end
    return limit,why
end
function Q.CraftNext(enabled,batch,automatic)
    local q=Q.State();local s=q and q.steps[1]
    if Q.run and not automatic then return nil,"Queue is already running." end
    if not s or Q.pending or q.inflight then return nil,"No ready queue step or a craft is pending; review any unconfirmed cast." end
    if q.block or s.remaining<=0 then return nil,q.block or "Waiting for confirmed skill." end
    local r,ctx=Q.CheckRecipe(s)
    if not r then return nil,ctx end
    if q.mode=="leveling" and not s.preparation and ctx.skill>=s.to then
        Q.ReconcileSkill(s.professionID,ctx.skill);return nil,"Skill already reached; queue advanced. Review next step."
    end
    if s.nativeOnly or r.recipeType~=1 then return nil,"Use native UI for this recipe; matching cast events or manual confirmation track it." end
    if not Q.eventReady then return nil,"Cast tracking event unavailable; use native UI." end
    local quantity=1
    if batch then
        local limit,why=Q.BatchLimit(s,r,ctx,q)
        if limit<1 then return nil,why or "No crafts available: check materials, tools and reservations." end
        quantity=limit
    end
    -- Normal native API only; client may require hardware input. No bypass or retry.
    Q.message=nil;Q.pending={id=s.id,step=s,at=now(),started=clock(),guid=nil,requested=quantity,done=0,automatic=automatic==true};q.inflight=true;bump()
    local ok,err=A.RequestCraft(s.id,quantity,s.professionID,enabled,Q.key)
    if not ok then Q.pending=nil;q.inflight=nil;Q.message=tostring(err);bump();return nil,err end
    return true,quantity
end
function Q.StartRun(enabled)
    local q=Q.State()
    if not q or #q.steps==0 or Q.run or Q.pending or q.inflight then return nil,"No ready queue or review required." end
    Q.run={owner=I.identity.key,enabled=enabled};Q.owner=I.identity.key
    local ok,n=Q.CraftNext(enabled,true,true)
    if not ok then Q.Stop(tostring(n));return nil,n end
    return true,n
end
local function readyForNext()
    if A.Call(_G,"InCombatLockdown")~=false then return false,"Combat or combat state unavailable." end
    local speed=A.Call(_G,"GetUnitSpeed","player")
    if type(speed)~="number" or speed>0 then return false,"Movement or movement state unavailable." end
    if type(UnitCastingInfo)~="function" or type(UnitChannelInfo)~="function" then return false,"Cast state unavailable." end
    local ok,cast=pcall(UnitCastingInfo,"player");local ok2,channel=pcall(UnitChannelInfo,"player")
    if not ok or not ok2 or (type(issecretvalue)=="function" and (issecretvalue(cast) or issecretvalue(channel))) then return false,"Cast state unavailable." end
    if cast or channel then return nil,"Waiting for current cast to end." end
    return true
end
function Q.Resume()
    local q=Q.State();if not q or Q.pending or not q.inflight then return false end
    q.inflight=nil;Q.message=nil;bump();return true
end
function Q.NativeConfirm()
    local q=Q.State();local s=q and q.steps[1]
    if not s or Q.run or Q.pending or s.remaining<=0 then return false end
    if not Q.CheckRecipe(s) then return false end
    -- Explicit human confirmation, never automatically inferred from bags.
    if q.mode=="leveling" and not s.preparation then return false end
    q.inflight=nil;s.remaining=s.remaining-1
    if s.remaining==0 then finish(q,"player confirmed native craft") else Q.Sync() end
    return true
end
function Q.Event(event,unit,guid,spell)
    if type(issecretvalue)=="function" and (issecretvalue(unit) or issecretvalue(guid) or issecretvalue(spell)) then return end
    if unit~="player" or type(guid)~="string" or guid=="" or not pos(spell) then return end
    local q=Q.State();local s=q and q.steps[1]
    if not q then return end
    if event=="UNIT_SPELLCAST_SUCCEEDED" then
        if Q.seen and Q.seen[guid] then return end
        if Q.pending and Q.pending.id==spell and (not Q.pending.guid or Q.pending.guid==guid) then
            local p=Q.pending
            if p.step==s and Q.ConfirmCast(spell,guid) then
                p.done=p.done+1;p.guid=nil;p.at=now()
                if p.done>=p.requested then
                    Q.pending=nil;q.inflight=nil;Q.message="Batch complete: "..p.done.."/"..p.requested.." crafts confirmed."
                    if Q.run then
                        -- Let native batch stop and bag updates settle before starting another.
                        local t=clock();Q.run.nextAt=t and t+.8;Q.run.deadline=t and t+8
                        if not t then Q.Stop("Paused: timer unavailable.") end
                    end
                end
            else
                Q.pending=nil;Q.Stop("Unexpected queue change; review unfinished batch.");Q.message="Unexpected queue change; review unfinished batch."
            end
            bump()
        elseif not Q.pending and q and not q.inflight and s and s.id==spell and Q.CheckRecipe(s) then
            Q.ConfirmCast(spell,guid)
        end
    elseif event=="UNIT_SPELLCAST_START" and Q.pending and Q.pending.id==spell then Q.pending.guid=guid;Q.pending.stoppedAt=nil;Q.pending.at=now();Q.pending.started=nil
    elseif (event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED" or event=="UNIT_SPELLCAST_FAILED_QUIET") and Q.pending and Q.pending.id==spell then
        if not Q.pending.guid or Q.pending.guid==guid then local p=Q.pending;Q.pending=nil;q.inflight=nil;Q.Stop();Q.message="Interrupted: "..p.done.."/"..p.requested.." crafts confirmed.";bump() end
    end
end
function Q.Extra(id,n)
    local q=Q.State()
    if not q or not pos(id) or not int(n) or n>100000 then return false end
    q.extras[id]=n>0 and n or nil;bump();return true
end
-- Shopping rows are remaining physical needs, not a historical purchase receipt.
function Q.Shopping()
    local q=Q.State();if not q then return nil end
    local req=Q.External(q.steps);if not req then return nil end
    for id,n in pairs(q.extras) do if pos(id) and pos(n) then add(req,id,n) end end
    local counts=I.UnlockedCounts()
    local free=counts and I.AvailableCounts(counts,Q.key)
    local rows,known,unknown={},0,0
    local opts={allowAuctionator=ns.db and ns.db.settings.auctionatorFallback==true}
    for id,n in pairs(req) do
        local held=free and (free[id] or 0);local missing=held and math.max(0,n-held)
        local quote,reason
        if missing and missing>0 then quote,reason=P.Buy(id,missing,opts);if quote then known=known+quote.cost else unknown=unknown+1 end
        elseif missing==nil then unknown=unknown+1 end
        rows[#rows+1]={id=id,required=n,held=held,missing=missing,quote=quote,reason=reason,received=q.received[id] or 0}
    end
    table.sort(rows,function(a,b) return a.id<b.id end)
    return {rows=rows,cost=unknown==0 and known or nil,known=known,unknown=unknown}
end
function Q.RecordStock()
    local q=Q.State();local stock=I.BagCounts()
    if not q or not stock then return end
    if Q.stockOwner~=I.identity.key then Q.stockOwner=I.identity.key;Q.lastStock=nil end
    local req=Q.External(q.steps) or {}
    for id,n in pairs(q.extras) do add(req,id,n) end
    if Q.lastStock then
        for id in pairs(req) do
            local diff=(stock[id] or 0)-(Q.lastStock[id] or 0)
            if diff>0 then add(q.received,id,diff) end
        end
    end
    Q.lastStock=copy(stock)
end
function Q.RecordSpend(copper)
    local q=Q.State();if not q or not int(copper) then return false end
    q.spend=(q.spend or 0)+copper;bump();return true
end
function Q.Tick()
    local q=Q.State()
    if not q then return end
    if Q.owner~=I.identity.key then Q.Stop("Character changed.");Q.owner=I.identity.key;Q.pending=nil;Q.Sync() end
    if Q.inventoryRevision~=I.revision then Q.inventoryRevision=I.revision;Q.RecordStock();bump() end
    if Q.pending then
        local t=now();local p=Q.pending
        local c=clock()
        if p.automatic and p.started and p.done==0 and c and c-p.started>=8 and not p.guid then
            Q.pending=nil;Q.Stop("No cast confirmation. Review / resume, then click Start queue.");q.inflight=true;bump()
        elseif t and p.stoppedAt and t-p.stoppedAt>=2 then
            Q.pending=nil;q.inflight=nil;Q.Stop();Q.message="Batch stopped: "..p.done.."/"..p.requested.." crafts confirmed. Check remaining quantity.";bump()
        elseif t and p.at and t-p.at>60 then Q.pending=nil;Q.Stop();Q.message="Cast confirmation timed out ("..p.done.."/"..p.requested.."); verify queue before retry.";bump() end
    end
    local s=q.steps[1]
    if s and q.mode=="leveling" and not Q.pending and not q.inflight then
        local c=context(s.professionID)
        if c then Q.ReconcileSkill(s.professionID,c.skill) end
    end
    local run=Q.run
    if run and not Q.pending and not q.inflight then
        if #q.steps==0 then Q.Stop("Queue complete: all saved steps finished.");return end
        local t=clock()
        if not t or not run.nextAt then Q.Stop("Paused: queue timing unavailable.");return end
        if t<run.nextAt then return end
        if q.block then Q.Stop(q.block);return end
        local ready,why=readyForNext()
        if ready==nil and t<run.deadline then return end
        if ready~=true then Q.Stop(why);return end
        if not context(q.steps[1].professionID) then Q.Stop("Open the next profession, then click Start queue.");return end
        run.nextAt=nil;run.deadline=nil
        local ok,err=Q.CraftNext(run.enabled,true,true)
        if not ok then Q.Stop("Paused: "..tostring(err)..". Click Start queue to continue.");return end
    end
end
function Q.Start()
    if Q.started then return end;Q.started=true
    for _,e in ipairs(A.registered or {}) do if e=="UNIT_SPELLCAST_SUCCEEDED" then Q.eventReady=true end end
    table.insert(A.listeners,function(event,...)
        if event:match("^UNIT_SPELLCAST_") then Q.Event(event,...)
        elseif event=="UPDATE_TRADESKILL_CAST_STOPPED" and Q.pending then Q.pending.stoppedAt=now();bump()
        elseif event=="TRADE_SKILL_CLOSE" or event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_LOGOUT" then Q.Stop("Queue paused: profession closed, combat, or logout.")
        elseif event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
            local addon,fn=...
            if addon=="CraftForth" and Q.pending and Q.run then
                local p=Q.pending;Q.Stop("Client blocked crafting. Click Start queue to continue.")
                if p.done==0 and not p.guid then local q=Q.State();Q.pending=nil;if q then q.inflight=nil end end
                bump()
            end
        end
    end)
    local frame=CreateFrame("Frame");local elapsed=0
    frame:SetScript("OnUpdate",function(_,dt) elapsed=elapsed+dt;if elapsed>=.25 then elapsed=0;Q.Tick() end end)
end
