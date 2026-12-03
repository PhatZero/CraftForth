local _, ns = ...
local C = {}
ns.Catalog = C
local byID, byOutput, byReagent = {}, {}, {}
local function append(index,key,value)
    if not key then return end
    index[key]=index[key] or {}
    index[key][#index[key]+1]=value
end
for pid,recipes in pairs(ns.StaticRecipes or {}) do
    byID[pid]={}
    for _,r in ipairs(recipes) do
        assert(not byID[pid][r.id], "Duplicate recipe within profession")
        byID[pid][r.id]=r
        append(byOutput,r.outputItemID,r)
        for _,reagent in ipairs(r.reagents) do append(byReagent,reagent.itemID,r) end
    end
end
function C.Get(pid,id) return byID[pid] and byID[pid][id] end
function C.List(pid) return (ns.StaticRecipes or {})[pid] or {} end
function C.Item(id) return (ns.StaticItems or {})[id] end
function C.Output(id) return byOutput[id] or {} end
function C.Uses(id) return byReagent[id] or {} end
function C.Meta() return ns.StaticMeta end
function C.Search(pid,query)
    local results={}
    query=string.lower(tostring(query or ""))
    for _,r in ipairs(C.List(pid)) do
        local match=string.find(string.lower(r.name),query,1,true) or tostring(r.id)==query
        if not match then
            for _,ingredient in ipairs(r.reagents) do
                local item=C.Item(ingredient.itemID)
                if tostring(ingredient.itemID)==query or (item and item.name and string.find(string.lower(item.name),query,1,true)) then match=true;break end
            end
        end
        if match then results[#results+1]=r end
    end
    return results
end
-- Static difficulty is a color estimate, never a measured skill-up probability.
function C.Difficulty(r,skill)
    if not r or type(skill)~="number" or not r.yellow or not r.gray then return nil end
    if skill>=r.gray then return "gray" end
    if skill>=r.green then return "green" end
    if skill>=r.yellow then return "yellow" end
    return "orange"
end
-- The planner must not confuse static existence with live availability or known recipes.
function C.Eligible(r,live,skill)
    if not r or not r.complete or not live or live.learned~=true or live.id~=r.id or live.professionID~=r.professionID then return false end
    if live.schematicComplete~=true or live.currentSchematicComplete==false then return false end
    if type(skill)~="number" or skill<0 or skill>=300 then return false end
    local color=C.Difficulty(r,skill)
    return color~=nil and color~="gray"
end
-- Caller supplies a character/profession scoped cache. Never delete unseen recipes.
function C.MergeObservation(cache,pid,recipe)
    if type(cache)~="table" or type(recipe)~="table" or type(pid)~="number" or type(recipe.id)~="number" then return false end
    if recipe.professionID~=pid then return false end
    cache[pid]=cache[pid] or {}
    local prev=cache[pid][recipe.id] or {}
    for k,v in pairs(recipe) do
        if k~="slots" and k~="schematicComplete" then prev[k]=v end
    end
    if recipe.schematicComplete then prev.slots=recipe.slots;prev.schematicComplete=true
    elseif not prev.schematicComplete then prev.slots=recipe.slots;prev.schematicComplete=false end
    -- A partial refresh must not leave an old schematic flagged as freshly validated.
    prev.currentSchematicComplete=recipe.schematicComplete==true
    cache[pid][recipe.id]=prev
    return true
end
-- General primary-profession rank references; live training rules override these.
local crafting={[171]=true,[164]=true,[333]=true,[202]=true,[165]=true,[197]=true}
local gathering={[182]=true,[186]=true,[393]=true}
local ranks={{cap=75,skill=0,craftLevel=0,gatherLevel=0},{cap=150,skill=50,craftLevel=10,gatherLevel=0},{cap=225,skill=125,craftLevel=20,gatherLevel=10},{cap=300,skill=200,craftLevel=35,gatherLevel=25}}
function C.NextRankHint(pid,cap)
    if not crafting[pid] and not gathering[pid] then return nil end
    if type(cap)~="number" then return nil end
    for _,r in ipairs(ranks) do
        if r.cap>cap then return {cap=r.cap,requiredSkill=r.skill,requiredLevel=crafting[pid] and r.craftLevel or r.gatherLevel,verifiedLive=false,source="Icy Veins Forever professions overview"} end
    end
end
function C.Diagnostics()
    local m=C.Meta()
    if m then ns.Print("Catalog: "..m.recipeCount.." profession-recipe records; "..m.itemCount.." items; build "..m.build.." (static, live availability unverified)") end
end
