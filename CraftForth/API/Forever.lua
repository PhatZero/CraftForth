local _, ns = ...
local A = {}
ns.API = A

local function readable(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
end

local function field(t, key)
    if type(readable(t)) ~= "table" then return nil end
    local ok, value = pcall(function() return t[key] end)
    if ok then return readable(value) end
end

local function number(v)
    v = readable(v)
    if type(v) == "number" and v == v and v >= 0 and v < math.huge then return v end
end

local function integer(v)
    v = number(v)
    if v and v % 1 == 0 then return v end
end

local function positive(v)
    v = integer(v)
    if v and v > 0 then return v end
end

local function str(v)
    v = readable(v)
    if type(v) == "string" then return v end
end

local function bool(v)
    v = readable(v)
    if type(v) == "boolean" then return v end
end

local function has(t, key) return type(field(t, key)) == "function" end
local function call(t, key, ...)
    local fn = field(t, key)
    if type(fn) ~= "function" then return nil, "unsupported" end
    local ok, a, b, c, d, e, f, g, h, i, j, k = pcall(fn, ...)
    if not ok then return nil, "api_error" end
    return readable(a), readable(b), readable(c), readable(d), readable(e), readable(f), readable(g), readable(h), readable(i), readable(j), readable(k)
end
A.Call = call

function A.Build()
    local version, build, _, toc = call(_G, "GetBuildInfo")
    return {version=str(version), build=str(build) or integer(build), interface=integer(toc), supported=toc == 16001}
end

function A.Capabilities()
    return {
        skills=has(C_SkillInfo,"GetSkillLineInfoByID"),
        skillList=has(C_SkillInfo,"GetNumSkillLines") and has(C_SkillInfo,"GetSkillLineInfo"),
        recipes=has(C_TradeSkillUI,"GetRecipeInfo") and has(C_TradeSkillUI,"GetRecipeSchematic"),
        filteredRecipes=has(C_TradeSkillUI,"GetFilteredRecipeIDs"),
        allRecipeIDs=has(C_TradeSkillUI,"GetAllRecipeIDs"),
        professionContext=has(C_TradeSkillUI,"GetBaseProfessionInfo"),
        craft=has(C_TradeSkillUI,"CraftRecipe"),
        enchant=has(C_TradeSkillUI,"CraftEnchant"),
        inventory=has(C_Container,"GetContainerNumSlots") and has(C_Container,"GetContainerItemInfo"),
        items=has(C_Item,"GetItemInfo"),
        auctionBrowse=has(C_AuctionHouse,"GetBrowseResults"),
        auctionSearch=has(C_AuctionHouse,"SendSearchQuery"),
        auctionator=has(field(field(Auctionator,"API"),"v1"),"GetAuctionPriceByItemID"),
        merchant=has(C_MerchantFrame,"GetItemInfo"),
    }
end

function A.Skill(id)
    if not positive(id) then return nil,"invalid_skill" end
    local v, err = call(C_SkillInfo,"GetSkillLineInfoByID",id)
    if type(v) ~= "table" then return nil,err or "unavailable" end
    local rank, max = integer(field(v,"rank")), integer(field(v,"maxRank"))
    if rank == nil or max == nil then return nil,"incomplete" end
    return {id=positive(field(v,"skillID")) or id,name=str(field(v,"name")),rank=rank,maxRank=max,
        modifier=number(field(v,"modifier")),temporary=number(field(v,"tempPoints")),categoryID=integer(field(v,"skillLineCategoryID"))}
end

-- Native profession book uses spellbook indices and skill-line IDs.
function A.KnownProfessions()
    local out={}
    local a,b,c,d,e,f,g=call(_G,"GetProfessions")
    if has(_G,"GetProfessions") and has(_G,"GetProfessionInfo") then
        for _,index in pairs({a,b,c,d,e,f,g}) do
            if positive(index) then
                local name,icon,rank,max,_,_,id=call(_G,"GetProfessionInfo",index)
                if positive(id) and positive(rank) and positive(max) then out[id]={id=id,name=str(name),icon=positive(icon),rank=rank,maxRank=max} end
            end
        end
    end
    for _,id in ipairs({129,164,165,171,182,185,186,197,202,333,356,393}) do
        local r=A.Skill(id)
        if r and r.rank>0 and r.maxRank>0 and not out[id] then out[id]=r end
    end
    return out
end
function A.SkillLines()
    local count, err = call(C_SkillInfo,"GetNumSkillLines")
    if not integer(count) then return nil,err or "unavailable" end
    local rows = {}
    for i=1,count do
        local v = call(C_SkillInfo,"GetSkillLineInfo",i)
        if type(v) == "table" then
            rows[#rows+1]={id=positive(field(v,"skillID")),name=str(field(v,"name")),
                header=bool(field(v,"isHeader")),collapsed=bool(field(v,"isCollapsed")),
                rank=integer(field(v,"rank")),maxRank=integer(field(v,"maxRank")),
                categoryID=integer(field(v,"skillLineCategoryID"))}
        else
            return nil,"incomplete"
        end
    end
    return rows
end

local function positivePair(a,b)
    local rank,max=positive(a),positive(b)
    if rank and max and rank<=max then return rank,max end
end
function A.ProfessionContext()
    if call(C_TradeSkillUI,"IsDataSourceChanging") == true then return nil,"loading" end
    local base, err = call(C_TradeSkillUI,"GetBaseProfessionInfo")
    if type(base) ~= "table" then return nil,err or "not_open" end
    local child = call(C_TradeSkillUI,"GetChildProfessionInfo")
    local id = positive(field(base,"professionID"))
    if not id then return nil,"not_open" end
    local linked = call(C_TradeSkillUI,"IsTradeSkillLinked")
    local guild = call(C_TradeSkillUI,"IsTradeSkillGuild")
    local npc = call(C_TradeSkillUI,"IsNPCCrafting")
    local guildMember = call(C_TradeSkillUI,"IsTradeSkillGuildMember")
    local childID=positive(field(child,"professionID"))
    local rank,max=positivePair(field(child,"skillLevel"),field(child,"maxSkillLevel"))
    if not rank then rank,max=positivePair(field(base,"skillLevel"),field(base,"maxSkillLevel")) end
    if not rank then
        local info=call(C_TradeSkillUI,"GetProfessionInfoBySkillLineID",id)
        rank,max=positivePair(field(info,"skillLevel"),field(info,"maxSkillLevel"))
    end
    if not rank then local skill=A.Skill(id);if skill then rank,max=positivePair(skill.rank,skill.maxRank) end end
    return {id=id,childID=childID,name=str(field(base,"professionName")),
        skill=rank,maxSkill=max,
        linked=bool(linked),guild=bool(guild),npc=bool(npc),guildMember=bool(guildMember)}
end

function A.RecipeIDs()
    if call(C_TradeSkillUI,"IsDataSourceChanging") == true then return nil,"loading" end
    local ids = call(C_TradeSkillUI,"GetAllRecipeIDs")
    local source = "all_api"
    if type(ids) ~= "table" then
        ids = call(C_TradeSkillUI,"GetFilteredRecipeIDs")
        source = "filtered_api"
    end
    if type(ids) ~= "table" then return nil,"enumeration_unavailable" end
    local out, seen = {}, {}
    for _, id in ipairs(ids) do
        if not positive(id) then return nil,"incomplete" end
        if not seen[id] then out[#out+1]=id; seen[id]=true end
    end
    table.sort(out)
    return out,source
end

function A.Recipe(id)
    if not positive(id) then return nil,"invalid_recipe" end
    local info, err = call(C_TradeSkillUI,"GetRecipeInfo",id)
    if type(info) ~= "table" then return nil,err or "not_loaded" end
    local schematic = call(C_TradeSkillUI,"GetRecipeSchematic",id,false)
    local owner = call(C_TradeSkillUI,"GetProfessionInfoByRecipeID",id)
    local out = {id=id,professionID=positive(field(owner,"parentProfessionID")) or positive(field(owner,"professionID")),recipeSkillLineID=positive(field(owner,"professionID")),name=str(field(info,"name")),icon=positive(field(info,"icon")),
        categoryID=positive(field(info,"categoryID")),learned=bool(field(info,"learned")),disabled=bool(field(info,"disabled")),canCraft=bool(field(info,"craftable")),canCreateMultiple=bool(field(info,"canCreateMultiple")),disabledReason=str(field(info,"disabledReason")),special=field(info,"isEnchantingRecipe")==true or field(info,"isSalvageRecipe")==true or field(info,"isGatheringRecipe")==true or field(info,"isRecraft")==true or field(info,"isDummyRecipe")==true or field(info,"supportsQualities")==true,difficulty=integer(field(info,"relativeDifficulty")),
        craftable=integer(call(C_TradeSkillUI,"GetCraftableCount",id)),slots={},schematicComplete=false}
    local remaining=call(C_TradeSkillUI,"GetRecipeCooldown",id)
    out.cooldownRemaining=number(remaining)
    out.hasCooldown=bool(field(info,"hasCooldown"))
    out.canSkillUp=bool(field(info,"canSkillUp"))
    out.numSkillUps=integer(field(info,"numSkillUps"))
    if type(schematic) ~= "table" then return out,"schematic_unavailable" end
    out.outputItemID=positive(field(schematic,"outputItemID"))
    out.quantityMin=positive(field(schematic,"quantityMin"))
    out.quantityMax=positive(field(schematic,"quantityMax"))
    out.recipeType=integer(field(schematic,"recipeType"))
    local slots=field(schematic,"reagentSlotSchematics")
    if type(slots) ~= "table" then return out,"slots_unavailable" end
    local complete=true
    for _, slot in ipairs(slots) do
        local s={required=bool(field(slot,"required")),quantity=integer(field(slot,"quantityRequired")),
            slotIndex=positive(field(slot,"slotIndex")),dataSlotIndex=positive(field(slot,"dataSlotIndex")),
            reagentType=integer(field(slot,"reagentType")),options={}}
        local opts=field(slot,"reagents")
        if type(opts) == "table" then
            for _, reagent in ipairs(opts) do
                local item=positive(field(reagent,"itemID"))
                local currency=positive(field(reagent,"currencyID"))
                if not item and not currency then complete=false end
                s.options[#s.options+1]={itemID=item,currencyID=currency}
            end
        end
        if s.required == nil or s.quantity == nil or (s.required and #s.options == 0) then complete=false end
        out.slots[#out.slots+1]=s
    end
    out.schematicComplete=complete
    return out,complete and "observed" or "incomplete"
end

-- Membership evidence must come from the current profession or its child skill line.
function A.Category(id)
    if not positive(id) then return nil end
    local info=call(C_TradeSkillUI,"GetCategoryInfo",id)
    if type(info)=="string" and info~="" then return info end
    local name=str(field(info,"name"))
    local parent=positive(field(info,"parentCategoryID"))
    if parent and parent~=id then
        local p=call(C_TradeSkillUI,"GetCategoryInfo",parent)
        local pn=type(p)=="string" and p or str(field(p,"name"))
        if pn and name and pn~=name then return pn.." / "..name end
    end
    return name
end
function A.BindRecipe(r,ctx,filtered)
    if not r or not ctx then return false end
    if r.professionID==ctx.id or (ctx.childID and r.professionID==ctx.childID) then r.professionID=ctx.id;return true end
    if r.professionID then return false end
    if call(C_TradeSkillUI,"IsRecipeInSkillLine",r.id,ctx.id)==true or (ctx.childID and call(C_TradeSkillUI,"IsRecipeInSkillLine",r.id,ctx.childID)==true) or (filtered and filtered[r.id]) then r.professionID=ctx.id;return true end
    return false
end
function A.CurrentRecipe(id,ctx)
    local r=A.Recipe(id)
    if A.BindRecipe(r,ctx) then return r end
    local ids=call(C_TradeSkillUI,"GetFilteredRecipeIDs")
    if type(ids)=="table" then for _,rid in ipairs(ids) do if rid==id and A.BindRecipe(r,ctx,{[id]=true}) then return r end end end
end
function A.Container(bag)
    if type(bag) ~= "number" or bag % 1 ~= 0 then return nil,"invalid_bag" end
    local slots,err = call(C_Container,"GetContainerNumSlots",bag)
    if not integer(slots) then return nil,err or "unavailable" end
    local items = {}
    for slot=1,slots do
        local info,e = call(C_Container,"GetContainerItemInfo",bag,slot)
        if info then
            local id, qty = positive(field(info,"itemID")),positive(field(info,"stackCount"))
            if not id or not qty then return nil,"incomplete" end
            items[#items+1]={itemID=id,count=qty,bag=bag,slot=slot,link=str(field(info,"hyperlink")),locked=bool(field(info,"isLocked"))}
        elseif e then return nil,e end
    end
    return items
end

function A.Bags()
    local n=integer(NUM_BAG_SLOTS)
    if not n then return nil,"bag_count_unavailable" end
    local ids,seen={},{}
    for bag=0,n do ids[#ids+1]=bag;seen[bag]=true end
    local reagent=Enum and Enum.BagIndex and integer(Enum.BagIndex.ReagentBag)
    if reagent and not seen[reagent] then ids[#ids+1]=reagent end
    local counts,rows={},{}
    for _,bag in ipairs(ids) do
        local items,err=A.Container(bag)
        if not items then return nil,err end
        for _, item in ipairs(items) do
            counts[item.itemID]=(counts[item.itemID] or 0)+item.count
            rows[#rows+1]=item
        end
    end
    return {counts=counts,items=rows,scope="bags"}
end

function A.Item(id)
    if not positive(id) then return nil,"invalid_item" end
    local name,link,quality,level,required,category,subcategory,stack,equip,icon,vendor=call(C_Item,"GetItemInfo",id)
    if not str(name) then
        call(C_Item,"RequestLoadItemDataByID",id)
        return nil,"not_loaded"
    end
    return {id=id,name=name,link=str(link),quality=integer(quality),itemLevel=integer(level),requiredLevel=integer(required),
        category=str(category),subcategory=str(subcategory),stackSize=positive(stack),equipLocation=str(equip),icon=positive(icon),vendorSell=integer(vendor)}
end

function A.AuctionatorPrice(id)
    if not positive(id) then return nil,"invalid_item" end
    local api=field(field(Auctionator,"API"),"v1")
    local price,err=call(api,"GetAuctionPriceByItemID","CraftForth",id)
    price=positive(price)
    if not price then return nil,err or "no_price" end
    -- Retrieval time is not the age of the underlying auction scan.
    return {itemID=id,unitCopper=price,source="Auctionator",observedAt=nil,
        retrievedAt=number(call(_G,"GetServerTime")),quantity=nil,freshness="unknown"}
end

function A.AuctionBrowse()
    local rows,err=call(C_AuctionHouse,"GetBrowseResults")
    if type(rows) ~= "table" then return nil,err or "unavailable" end
    local result={}
    for _,row in ipairs(rows) do
        local key=field(row,"itemKey")
        local id=positive(field(key,"itemID"))
        local min=positive(field(row,"minPrice"))
        if id and min then
            result[#result+1]={itemID=id,itemLevel=integer(field(key,"itemLevel")),
                itemSuffix=integer(field(key,"itemSuffix")),battlePetSpeciesID=integer(field(key,"battlePetSpeciesID")),
                minimumCopper=min,quantity=integer(field(row,"totalQuantity")),source="native_browse",freshness="unknown"}
        end
    end
    return result
end

-- Actions are intentionally not called by any event/timer. The future UI must invoke
-- from a direct hardware click. Do not pretend pcall grants protected permissions.
function A.RequestCraft(id,quantity,pid,enabled,reservation)
    if ns.Queue and (ns.Queue.run or ns.Queue.pending) and reservation~=ns.Queue.key then return nil,"Queue craft pending" end
    if not positive(id) or not positive(quantity) then return nil,"invalid_request" end
    if not has(_G,"InCombatLockdown") then return nil,"combat_state_unavailable" end
    local combat=call(_G,"InCombatLockdown")
    if combat ~= false then return nil,"combat_or_unknown" end
    if not enabled then return nil,"native_crafting_required_until_validated" end
    if not A.Build().supported then return nil,"Unsupported client" end
    local ctx=A.ProfessionContext()
    if not ctx or ctx.id~=pid or ctx.linked==true or ctx.guild==true or ctx.npc==true or ctx.guildMember==true then return nil,"Open your own profession" end
    local recipe=A.CurrentRecipe(id,ctx)
    if not recipe or recipe.professionID~=pid or recipe.learned~=true or not ns.CraftingModel then return nil,"Recipe not verified as learned" end
    if call(C_TradeSkillUI,"IsRecipeProfessionLearned",id)~=true then return nil,"Own profession not verified; use Default UI" end
    if recipe.recipeType~=1 then return nil,"Use Default UI for special recipes" end
    local bags=A.Bags()
    local counts=bags and bags.counts
    if ns.Inventory then counts=ns.Inventory.LiveCraftCounts(bags,reservation or ("recipe:"..tostring(pid)..":"..tostring(id))) end
    if ns.CraftingModel.MaxCraft(recipe,counts)<quantity then return nil,"Insufficient verified materials or unsupported recipe" end
    if not has(C_TradeSkillUI,"CraftRecipe") then return nil,"Use Default UI to craft" end
    local ok,accepted=pcall(C_TradeSkillUI.CraftRecipe,id,quantity)
    if not ok or accepted==false then return nil,"Craft request blocked; use Default UI" end
    return true
end

local events={"ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN","UPDATE_TRADESKILL_CAST_STOPPED","UNIT_SPELLCAST_START","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_FAILED_QUIET","REPLICATE_ITEM_LIST_UPDATE","MERCHANT_SHOW","MERCHANT_UPDATE","ITEM_LOCK_CHANGED","PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","PLAYERBANKSLOTS_CHANGED","PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED","BANK_TABS_CHANGED","SKILL_LINES_CHANGED","TRADE_SKILL_SHOW","TRADE_SKILL_CLOSE","ADDON_LOADED","TRADE_SKILL_NAME_UPDATE",
    "TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_DATA_SOURCE_CHANGED","TRADE_SKILL_DATA_SOURCE_CHANGING","NEW_RECIPE_LEARNED",
    "BAG_UPDATE_DELAYED","BANKFRAME_OPENED","BANKFRAME_CLOSED","AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED","AUCTION_HOUSE_BROWSE_RESULTS_UPDATED","ITEM_DATA_LOAD_RESULT","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}
function A.RegisterEvents(frame,callback)
    local registered,unsupported={},{}
    for _,event in ipairs(events) do
        local ok=pcall(frame.RegisterEvent,frame,event)
        if ok then registered[#registered+1]=event else unsupported[#unsupported+1]=event end
    end
    frame:SetScript("OnEvent",callback)
    return registered,unsupported
end

function A.Start()
    if A.frame then return end
    A.frame=CreateFrame("Frame")
    A.revisions={}
    A.listeners={}
    A.registered,A.unsupported=A.RegisterEvents(A.frame,function(_,event,...)
        A.revisions[event]=(A.revisions[event] or 0)+1
        for _,listener in ipairs(A.listeners) do
            local ok,err=pcall(listener,event,...)
            if not ok and ns.RecordError then ns.RecordError("event "..event,err) end
        end
    end)
end

function A.Diagnostics()
    local b=A.Build()
    ns.Print("Client "..tostring(b.version).." / build "..tostring(b.build).." / interface "..tostring(b.interface))
    for k,v in pairs(A.Capabilities()) do ns.Print(k..": "..(v and "available" or "unavailable")) end
    for _,e in ipairs(A.unsupported or {}) do ns.Print("Unsupported event: "..e) end
    local skills,err=A.SkillLines()
    ns.Print("Skill rows: "..(skills and tostring(#skills) or tostring(err)))
    local bags,bagErr=A.Bags()
    ns.Print("Occupied bag slots: "..(bags and tostring(#bags.items) or tostring(bagErr)))
    local context,contextErr=A.ProfessionContext()
    if context then
        ns.Print("Open profession: "..tostring(context.name or context.id).." ("..tostring(context.skill).."/"..tostring(context.maxSkill)..")")
        local ids,source=A.RecipeIDs()
        if ns.UI and ns.UI.scanReport then ns.Print(ns.UI.scanReport) end
        ns.Print("Recipe enumeration: "..(ids and tostring(#ids).." ("..source..")" or tostring(source)))
        if ids and ids[1] then
            local recipe,status=A.Recipe(ids[1])
            ns.Print("First recipe: "..tostring(recipe and recipe.name or ids[1]).." / "..tostring(status))
        end
    else ns.Print("Open profession: "..tostring(contextErr)) end
end
