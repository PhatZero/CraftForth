local ns={}
for line in io.lines("CraftForth/CraftForth.toc") do
    if line:match("^Data/") then assert(loadfile("CraftForth/"..line))("CraftForth",ns) end
end
local C=ns.Catalog
local meta=C.Meta()
assert(meta.build:match("^1%.60%.") and meta.recipeCount>2000)
local n=0
for pid,rows in pairs(ns.StaticRecipes) do
    for _,r in ipairs(rows) do
        n=n+1
        assert(C.Get(pid,r.id)==r and r.staticOnly and r.availability=="unverified")
        for _,g in ipairs(r.reagents) do assert(g.itemID>0 and g.quantity>0 and #C.Uses(g.itemID)>0) end
        if r.outputItemID then assert(#C.Output(r.outputItemID)>0 and r.outputQuantity>0) end
        if r.yellow then assert(r.yellow<=r.green and r.green<=r.gray and C.Difficulty(r,r.gray)=="gray") end
        assert(not C.Eligible(r,nil,1))
    end
end
assert(n==meta.recipeCount)
local r=C.Get(171,1245250)
assert(r and r.outputItemID==247755 and r.yellow==10 and r.reagents[1].itemID==765)
assert(#C.Search(171,"Elixir")>0 and #C.Search(171,"[")>=0)
local cache={}
assert(C.MergeObservation(cache,171,{id=r.id,professionID=171,learned=true,schematicComplete=true,slots={{quantity=2}}}))
assert(C.MergeObservation(cache,171,{id=r.id,professionID=171,schematicComplete=false,slots={}}))
assert(cache[171][r.id].learned and #cache[171][r.id].slots==1 and not cache[171][r.id].currentSchematicComplete)
assert(not C.Eligible(r,cache[171][r.id],1))
assert(C.NextRankHint(171,225).requiredLevel==35)
assert(C.NextRankHint(186,225).requiredLevel==25)
assert(C.NextRankHint(185,225)==nil and C.NextRankHint(171,300)==nil)
assert(not C.MergeObservation(cache,171,{id=1,professionID=164}))
assert(not C.Eligible(r,{id=r.id,professionID=164,learned=true,schematicComplete=true},1))
print("Catalog validated: "..n.." records")
