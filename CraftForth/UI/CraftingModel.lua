local _, ns = ...
local M = {}
ns.CraftingModel = M
M.Professions={{129,"First Aid"},{164,"Blacksmithing"},{165,"Leatherworking"},{171,"Alchemy"},{185,"Cooking"},{186,"Mining / Smelting"},{197,"Tailoring"},{202,"Engineering"},{333,"Enchanting"},{182,"Herbalism"},{393,"Skinning"},{356,"Fishing"}}
function M.Key(pid,id) return tostring(pid)..":"..tostring(id) end
function M.Color(row,skill)
    local d=row.live and row.live.difficulty
    local e=Enum and Enum.TradeskillRelativeDifficulty
    if e and d~=nil then
        if d==e.Optimal then return "orange" end
        if d==e.Medium then return "yellow" end
        if d==e.Easy then return "green" end
        if d==e.Trivial then return "gray" end
    end
    return row.static and ns.Catalog.Difficulty(row.static,skill) or nil
end
function M.Rows(pid,live)
    local rows,seen={},{}
    for _,r in ipairs(ns.Catalog.List(pid)) do
        local l=live and live[r.id]
        rows[#rows+1]={id=r.id,name=(l and l.name) or r.name,static=r,live=l}
        seen[r.id]=true
    end
    for id,l in pairs(live or {}) do
        if not seen[id] and l.professionID==pid then rows[#rows+1]={id=id,name=l.name or tostring(id),live=l} end
    end
    return rows
end
function M.Reagents(row)
    if row.live and row.live.schematicComplete then return row.live.slots,"live" end
    local slots={}
    for _,r in ipairs(row.static and row.static.reagents or {}) do
        slots[#slots+1]={required=true,quantity=r.quantity,options={{itemID=r.itemID}}}
    end
    return slots,"reference"
end
function M.ItemName(id)
    local item=ns.Catalog.Item(id)
    if item and item.name then return item.name end
    local live=ns.API and ns.API.Item and ns.API.Item(id)
    return live and live.name or ("Item "..tostring(id))
end
function M.Filter(rows,query,filter,favorites,pid,skill,sort)
    local out={}
    query=string.lower(tostring(query or ""))
    for _,r in ipairs(rows) do
        local favorite=favorites[M.Key(pid,r.id)]
        local learned=r.live and r.live.learned
        local color=M.Color(r,skill)
        local matches=query=="" or string.find(string.lower(r.name),query,1,true) or tostring(r.id)==query
        if not matches then
            for _,s in ipairs(M.Reagents(r)) do
                for _,o in ipairs(s.options or {}) do
                    if o.itemID and (tostring(o.itemID)==query or string.find(string.lower(M.ItemName(o.itemID)),query,1,true)) then matches=true end
                end
            end
        end
        local pass=filter=="All" or (filter=="Learned" and learned==true) or (filter=="Unlearned" and learned==false)
          or (filter=="Craftable" and learned==true and (r.live.craftable or 0)>0)
          or (filter=="Skill-up" and learned==true and color and color~="gray")
          or (filter=="Favorites" and favorite) or filter==color
        if matches and pass then out[#out+1]=r end
    end
    local order={orange=1,yellow=2,green=3,gray=4}
    table.sort(out,function(a,b)
        local af,bf=not not favorites[M.Key(pid,a.id)],not not favorites[M.Key(pid,b.id)]
        if af~=bf then return af end
        if sort=="Difficulty" then
            local ac,bc=order[M.Color(a,skill)] or 5,order[M.Color(b,skill)] or 5
            if ac~=bc then return ac<bc end
        elseif sort=="Craftable" then
            local ac,bc=a.live and a.live.craftable or -1,b.live and b.live.craftable or -1
            if ac~=bc then return ac>bc end
        end
        if a.name~=b.name then return a.name<b.name end
        return a.id<b.id
    end)
    return out
end
function M.SimpleRequirements(recipe)
    if not recipe or recipe.schematicComplete~=true or not recipe.outputItemID then return nil,"Use native UI for this recipe" end
    if recipe.special or (recipe.recipeType and recipe.recipeType~=1) or recipe.disabled~=false or recipe.canCraft~=true then return nil,"Recipe unavailable or special; use native UI" end
    local req={}
    for _,s in ipairs(recipe.slots or {}) do
        if s.required~=true or #s.options~=1 or not s.options[1].itemID or s.options[1].currencyID or not s.quantity or s.quantity<1 then
            return nil,"Use native UI for optional or alternative reagents"
        end
        local id=s.options[1].itemID
        req[id]=(req[id] or 0)+s.quantity
    end
    return req
end
function M.MaxCraft(recipe,counts)
    local req,err=M.SimpleRequirements(recipe)
    if not req or not counts or type(recipe.craftable)~="number" then return 0,err or "Live quantities unavailable" end
    local n=math.max(0,math.floor(recipe.craftable))
    for id,count in pairs(req) do n=math.min(n,math.floor((counts[id] or 0)/count)) end
    if recipe.canCreateMultiple==false then n=math.min(n,1) end
    return n
end
function M.Price(row,stock,crafts)
    if ns.Pricing and ns.Inventory then
        if not row.live or row.live.schematicComplete~=true then return nil end
        crafts=crafts or 1
        local req=ns.Inventory.Requirements(row.live.slots,crafts)
        if not req then return nil end
        local opts={allowAuctionator=ns.db.settings.auctionatorFallback==true}
        local plan=ns.Pricing.RecipeCost(req,stock or {},opts)
        local qty=row.live.quantityMin and row.live.quantityMin*crafts
        local out=qty and row.live.outputItemID and ns.Pricing.Quote(row.live.outputItemID,qty,opts)
        return plan and plan.value,out and out.unitCopper*qty or nil,stock and plan and plan.cash or nil
    end
    local req=M.SimpleRequirements(row.live)
    if not req then return nil end
    local cost=0
    for id,n in pairs(req) do local p=ns.API.AuctionatorPrice(id);if not p then return nil end;cost=cost+p.unitCopper*n end
    local output=ns.API.AuctionatorPrice(row.live.outputItemID)
    local qty=row.live.quantityMin
    return cost,output and qty and output.unitCopper*qty or nil
end

-- Headers are presentation records, not craftable recipes.
function M.Group(rows,collapsed)
    local groups,order={},{}
    for _,r in ipairs(rows) do
        local id=r.live and r.live.categoryID
        local key=id and tostring(id) or "unknown"
        local g=groups[key]
        if not g then
            local name=id and ns.API.Category(id)
            g={key=key,name=name or (id and ("Category "..id) or "Uncategorized"),rows={}}
            groups[key]=g;order[#order+1]=g
        end
        g.rows[#g.rows+1]=r
    end
    table.sort(order,function(a,b) if a.key=="unknown" then return false elseif b.key=="unknown" then return true end;if a.name~=b.name then return a.name<b.name end;return a.key<b.key end)
    local result={}
    for _,g in ipairs(order) do
        result[#result+1]={header=true,key=g.key,name=g.name,count=#g.rows}
        if not collapsed[g.key] then for _,r in ipairs(g.rows) do result[#result+1]=r end end
    end
    return result
end
