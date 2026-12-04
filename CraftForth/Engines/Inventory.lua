local _, ns = ...
local A=ns.API
local I={revision=0}
ns.Inventory=I
local function int(n) return type(n)=="number" and n==n and n>=0 and n<math.huge and n%1==0 end
local function id(n) return int(n) and n>0 end
local function now()
    local t=A.Call(_G,"GetServerTime")
    return id(t) and t or nil
end
local function copy(t)
    local out={}
    for k,v in pairs(t or {}) do out[k]=type(v)=="table" and copy(v) or v end
    return out
end
local function validCounts(counts)
    if type(counts)~="table" then return false end
    for k,v in pairs(counts) do if not id(k) or not int(v) then return false end end
    return true
end
local function change()
    I.revision=I.revision+1
end
function I.Identity()
    local guid=A.Call(_G,"UnitGUID","player")
    local name,realm=A.Call(_G,"UnitFullName","player")
    if type(realm)~="string" or realm=="" then realm=A.Call(_G,"GetRealmName") end
    local region=A.Call(_G,"GetCurrentRegion")
    local faction=A.Call(_G,"UnitFactionGroup","player")
    if type(guid)~="string" or guid=="" or type(name)~="string" or type(realm)~="string" or realm=="" or not id(region) then return nil end
    return {key=tostring(region)..":"..guid,name=name,realm=realm,region=region,faction=type(faction)=="string" and faction or nil}
end
function I.Init(identity)
    if not identity then return nil,"character_identity_unavailable" end
    if type(ns.db.inventory)~="table" then ns.db.inventory={} end
    local db=ns.db.inventory
    if type(db.characters)~="table" then db.characters={} end
    if type(db.shared)~="table" then db.shared={} end
    if type(db.characters[identity.key])~="table" then db.characters[identity.key]={} end
    I.db=db; I.identity=identity; I.character=db.characters[identity.key]
    I.character.identity=copy(identity)
    for _,scope in ipairs({"bags","bank"}) do
        local snap=I.character[scope]
        if snap~=nil and (type(snap)~="table" or not validCounts(snap.counts)) then I.character[scope]=nil end
    end
    if type(I.character.professions)~="table" then I.character.professions={} end
    if type(I.character.reservations)~="table" then I.character.reservations={} end
    for k,v in pairs(I.character.professions) do if not id(k) or type(v)~="table" then I.character.professions[k]=nil elseif v.recipes~=nil and type(v.recipes)~="table" then v.recipes={} end end
    for k,v in pairs(I.character.reservations) do if type(k)~="string" or not validCounts(v) then I.character.reservations[k]=nil end end
    I.bagCurrent=false;I.bankCurrent=false;I.sharedCurrent=false;I.bankOpen=false
    I.delta=nil;I.sessionBagBaseline=false
    return true
end
function I.SaveSnapshot(target,scope,counts,observedAt,extras)
    if type(target)~="table" or not validCounts(counts) or not id(observedAt) then return nil,"invalid_snapshot" end
    local previous=target[scope]
    local delta={}
    if type(previous)=="table" and validCounts(previous.counts) then
        for k,v in pairs(previous.counts) do delta[k]=(counts[k] or 0)-v end
        for k,v in pairs(counts) do if previous.counts[k]==nil then delta[k]=v end end
        for k,v in pairs(delta) do if v==0 then delta[k]=nil end end
    end
    target[scope]={counts=copy(counts),observedAt=observedAt,extras=copy(extras)}
    return true,delta,previous~=nil
end
function I.ScanBags()
    if not I.character then return nil end
    local bags=A.Bags()
    local t=now()
    if not bags or not t then I.bagCurrent=false;change();return nil end
    local unlocked={}
    for _,item in ipairs(bags.items or {}) do
        if item.locked==false then unlocked[item.itemID]=(unlocked[item.itemID] or 0)+item.count end
    end
    local ok,delta,previous=I.SaveSnapshot(I.character,"bags",bags.counts,t,{unlocked=unlocked})
    I.bagCurrent=ok==true
    if ok then I.delta=I.sessionBagBaseline and previous and delta or nil;I.sessionBagBaseline=true end
    change()
    return ok
end
-- Forever bank tabs are purchased containers, not legacy bag numbers.
function I.BankCounts(bankType,prefix)
    if not I.bankOpen or bankType==nil then return nil,"bank_closed" end
    if A.Call(C_Bank,"CanViewBank",bankType)~=true then return nil,"bank_unavailable" end
    local ids=A.Call(C_Bank,"FetchPurchasedBankTabIDs",bankType)
    local n=A.Call(C_Bank,"FetchNumPurchasedBankTabs",bankType)
    if type(ids)~="table" or not int(n) or #ids~=n then return nil,"tabs_not_ready" end
    local allowed={}
    for k,v in pairs(Enum and Enum.BagIndex or {}) do
        if type(k)=="string" and k:match("^"..prefix.."%d+$") and int(v) then allowed[v]=true end
    end
    local counts,seen={},{}
    for _,bag in ipairs(ids) do
        if not allowed[bag] or seen[bag] then return nil,"unexpected_tab" end
        seen[bag]=true
        local slots=A.Call(C_Container,"GetContainerNumSlots",bag)
        -- A purchased but inaccessible/unloaded tab must not erase a cache.
        if not id(slots) then return nil,"tab_not_ready" end
        local rows,err=A.Container(bag)
        if not rows then return nil,err end
        for _,item in ipairs(rows) do counts[item.itemID]=(counts[item.itemID] or 0)+item.count end
    end
    return counts
end
function I.ScanBank()
    if not I.character or not I.bankOpen then return end
    local types=Enum and Enum.BankType or {}
    local t=now()
    local personal=I.BankCounts(types.Character,"CharacterBankTab_")
    local shared=I.BankCounts(types.Account,"AccountBankTab_")
    I.bankCurrent=false;I.sharedCurrent=false
    if personal and t then I.bankCurrent=I.SaveSnapshot(I.character,"bank",personal,t)==true end
    if shared and t then
        local key=tostring(I.identity.region)
        if type(I.db.shared[key])~="table" then I.db.shared[key]={} end
        I.sharedCurrent=I.SaveSnapshot(I.db.shared[key],"bank",shared,t)==true
    end
    change()
end
function I.ScanSkills()
    if not I.character then return end
    local rows=A.SkillLines()
    local t=now()
    if not rows or not t then return end
    local allowed={[129]=true,[164]=true,[165]=true,[171]=true,[182]=true,[185]=true,[186]=true,[197]=true,[202]=true,[333]=true,[356]=true,[393]=true}
    for _,r in ipairs(rows) do
        if allowed[r.id] and r.header~=true and int(r.rank) and int(r.maxRank) then
            local p=I.character.professions[r.id] or {}
            p.name=r.name;p.rank=r.rank;p.maxRank=r.maxRank;p.skillObservedAt=t
            I.character.professions[r.id]=p
        end
    end
    change()
end
function I.ObserveRecipes(ctx,recipes,source)
    if not I.character or type(ctx)~="table" or not id(ctx.id) or type(recipes)~="table" then return false end
    if ctx.linked==true or ctx.guild==true or ctx.npc==true or ctx.guildMember==true then return false end
    local t=now()
    if not t then return false end
    local p=I.character.professions[ctx.id] or {}
    p.recipes=type(p.recipes)=="table" and p.recipes or {}
    local any=false
    for key,r in pairs(recipes) do
        if id(key) and r.id==key and r.professionID==ctx.id and type(r.learned)=="boolean"
            and A.Call(C_TradeSkillUI,"IsRecipeProfessionLearned",key)==true then
            local previous=p.recipes[key] or {}
            if r.schematicComplete==true then
                previous.schematic=copy({id=r.id,professionID=r.professionID,outputItemID=r.outputItemID,quantityMin=r.quantityMin,quantityMax=r.quantityMax,recipeType=r.recipeType,special=r.special,disabled=r.disabled,hasCooldown=r.hasCooldown,cooldownRemaining=r.cooldownRemaining,slots=r.slots,schematicComplete=true,currentSchematicComplete=false,learned=r.learned})
                previous.schematicObservedAt=t
            end
            previous.learned=r.learned;previous.observedAt=t;previous.name=r.name
            if previous.schematic then previous.schematic.learned=r.learned end
            p.recipes[key]=previous
            any=true
        end
    end
    if not any then return false end
    p.name=ctx.name or p.name;p.rank=ctx.skill or p.rank;p.maxRank=ctx.maxSkill or p.maxRank
    p.recipeObservedAt=t;p.recipeSource=source
    I.character.professions[ctx.id]=p
    change();return true
end
function I.Freshness(snapshot,current,t)
    if type(snapshot)~="table" or not id(snapshot.observedAt) then return "unknown" end
    if current then return "live" end
    if not id(t) or t<snapshot.observedAt then return "cached" end
    local age=t-snapshot.observedAt
    if age<60 then return "cached <1m" end
    if age<3600 then return "cached "..math.floor(age/60).."m" end
    if age<86400 then return "cached "..math.floor(age/3600).."h" end
    return "cached "..math.floor(age/86400).."d"
end
local function count(snapshot,item)
    if type(snapshot)=="table" and type(snapshot.counts)=="table" then
        local value=snapshot.counts[item]
        if value==nil then return 0 end
        if int(value) then return value end
    end
end
function I.Sources(item)
    if not I.character or not id(item) then return {} end
    local out,t={},now()
    local function add(label,snapshot,current,kind,key)
        local n=count(snapshot,item)
        out[#out+1]={label=label,count=n,state=I.Freshness(snapshot,current,t),kind=kind,key=key}
    end
    add("Bags",I.character.bags,I.bagCurrent,"bags",I.identity.key)
    add("Personal bank",I.character.bank,I.bankOpen and I.bankCurrent,"bank",I.identity.key)
    local shared=I.db.shared[tostring(I.identity.region)]
    add("Shared bank",shared and shared.bank,I.bankOpen and I.sharedCurrent,"shared","shared")
    local keys={}
    for k,c in pairs(I.db.characters) do
        if k~=I.identity.key and type(c.identity)=="table" and c.identity.region==I.identity.region then keys[#keys+1]=k end
    end
    table.sort(keys)
    for _,k in ipairs(keys) do
        local c=I.db.characters[k];local who=(c.identity.name or "?").." - "..(c.identity.realm or "?")
        if (count(c.bags,item) or 0)>0 then add(who.." bags",c.bags,false,"alt",k) end
        if (count(c.bank,item) or 0)>0 then add(who.." bank",c.bank,false,"alt",k) end
    end
    return out
end
function I.BagCounts()
    if I.bagCurrent and I.character and I.character.bags then return I.character.bags.counts end
end
function I.UnlockedCounts()
    if I.bagCurrent and I.character and I.character.bags and I.character.bags.extras then
        return I.character.bags.extras.unlocked
    end
end
function I.AvailableCounts(counts,except)
    if not validCounts(counts) then return nil end
    local out={}
    for k,n in pairs(counts) do out[k]=math.max(0,n-I.Reserved(k,except)) end
    return out
end
function I.LiveCraftCounts(bags,except)
    if not bags or type(bags.items)~="table" then return nil end
    local counts={}
    for _,item in ipairs(bags.items) do
        if item.locked==false and id(item.itemID) and id(item.count) then counts[item.itemID]=(counts[item.itemID] or 0)+item.count end
    end
    return I.AvailableCounts(counts,except)
end
function I.Reserve(plan,requirements)
    if not I.character or type(plan)~="string" or plan=="" or #plan>100 or not validCounts(requirements) then return nil,"invalid_reservation" end
    I.character.reservations[plan]=copy(requirements);change();return true
end
function I.Release(plan)
    if I.character then I.character.reservations[plan]=nil;change() end
end
function I.Reserved(item,except)
    local n=0
    for key,req in pairs(I.character and I.character.reservations or {}) do
        if key~=except and validCounts(req) then n=n+(req[item] or 0) end
    end
    return n
end
function I.Requirements(slots,qty)
    if not id(qty) or type(slots)~="table" then return nil,"invalid_requirements" end
    local req={}
    for _,s in ipairs(slots) do
        if s.required==nil then return nil,"unknown_slot" end
        if s.required then
            if type(s.options)~="table" or #s.options~=1 or not id(s.options[1].itemID) or s.options[1].currencyID or not id(s.quantity) then return nil,"choose_reagents_in_native_ui" end
            local k=s.options[1].itemID
            req[k]=(req[k] or 0)+s.quantity*qty
        end
    end
    return req
end
function I.Missing(req,except)
    if not validCounts(req) then return nil end
    local bags=I.BagCounts()
    local unlocked=I.UnlockedCounts()
    local result={}
    for k,n in pairs(req) do
        local held=bags and (bags[k] or 0)
        local reserved=I.Reserved(k,except)
        local usable=unlocked and (unlocked[k] or 0)
        local free=usable and math.max(0,usable-reserved)
        result[k]={required=n,bags=held,unlocked=usable,reserved=reserved,available=free,missing=free and math.max(0,n-free)}
    end
    return result
end
-- Explicit producer selection; never assume a static recipe is learned or free.
-- choices[itemID] = verified recipe {outputItemID,quantityMin,slots,learned,schematicComplete}.
function I.Expand(requirements,stock,choices)
    if not validCounts(requirements) or not validCounts(stock) then return nil,"invalid_counts" end
    local remaining=copy(stock);local buy,steps={},{};local visiting={};local work=0
    local function need(item,n)
        work=work+1;if work>10000 then return false,"dependency_limit" end
        local take=math.min(n,remaining[item] or 0);remaining[item]=(remaining[item] or 0)-take;n=n-take
        if n==0 then return true end
        local r=choices and choices[item]
        if not r then buy[item]=(buy[item] or 0)+n;return true end
        if visiting[item] then return false,"dependency_cycle" end
        if r.learned~=true or r.schematicComplete~=true or r.currentSchematicComplete==false or r.outputItemID~=item or not id(r.quantityMin) then return false,"unverified_producer" end
        local crafts=math.ceil(n/r.quantityMin)
        local req,err=I.Requirements(r.slots,crafts);if not req then return false,err end
        visiting[item]=true
        local keys={};for k in pairs(req) do keys[#keys+1]=k end;table.sort(keys)
        for _,k in ipairs(keys) do local ok,e=need(k,req[k]);if not ok then return false,e end end
        visiting[item]=nil
        remaining[item]=(remaining[item] or 0)+crafts*r.quantityMin-n
        steps[#steps+1]={recipeID=r.id,professionID=r.professionID,itemID=item,crafts=crafts}
        return true
    end
    local keys={};for k in pairs(requirements) do keys[#keys+1]=k end;table.sort(keys)
    for _,k in ipairs(keys) do local ok,err=need(k,requirements[k]);if not ok then return nil,err end end
    return {missing=buy,steps=steps,remaining=remaining}
end
function I.Diagnostics()
    if not I.character then ns.Print("Inventory not ready.");return end
    local n=0;for _ in pairs(I.db.characters) do n=n+1 end
    ns.Print("Tracked characters: "..n.."; bags: "..I.Freshness(I.character.bags,I.bagCurrent,now()).."; bank: "..I.Freshness(I.character.bank,I.bankOpen and I.bankCurrent,now()))
end
function I.Start()
    if I.started then return end
    I.started=true
    local function init()
        if not I.character then I.Init(I.Identity()) end
        if I.character then I.ScanBags();I.ScanSkills() end
    end
    local function schedule(bank)
        if bank then I.bankCurrent=false;I.sharedCurrent=false;change() end
        I.pending=true
        if I.timer then return end
        I.timer=true
        local function run()
            I.timer=false
            if not I.pending then return end
            I.pending=false
            if I.character then I.ScanBags();if I.bankOpen then I.ScanBank() end end
        end
        if C_Timer and C_Timer.After then C_Timer.After(.35,run) else run() end
    end
    table.insert(A.listeners,function(event)
        if event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD" then init()
        elseif event=="BAG_UPDATE_DELAYED" or event=="ITEM_LOCK_CHANGED" then I.bagCurrent=false;change();schedule(I.bankOpen)
        elseif event=="BANKFRAME_OPENED" then I.bankOpen=true;schedule(true)
        elseif event=="BANKFRAME_CLOSED" then I.bankOpen=false;I.bankCurrent=false;I.sharedCurrent=false;change()
        elseif event=="PLAYERBANKSLOTS_CHANGED" or event=="PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED" or event=="BANK_TABS_CHANGED" then if I.bankOpen then schedule(true) end
        elseif event=="SKILL_LINES_CHANGED" then I.ScanSkills()
        elseif event=="PLAYER_LOGOUT" then if I.character then I.ScanBags();I.ScanSkills() end end
    end)
    if IsLoggedIn and IsLoggedIn() then init() end
end
