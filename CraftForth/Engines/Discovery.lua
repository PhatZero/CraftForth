local _,ns=...
local D,C,I,A,P=ns.ProfessionReference,ns.Catalog,ns.Inventory,ns.API,ns.Pricing
local E={}
ns.Discovery=E
local function safe(v) if type(issecretvalue)=="function" and issecretvalue(v) then return nil end;return v end
local function int(n) n=safe(n);return type(n)=="number" and n==n and n>=0 and n<math.huge and n%1==0 end
local function own(c) return c and c.linked~=true and c.guild~=true and c.npc~=true and c.guildMember~=true end
local function norm(s) return string.lower(tostring(s or "")):gsub("[^%w]","") end
function E.Collection(pid,cache,live,verified)
    local rows,seen={},{}
    local function append(id,st,ob,r)
        local status="Unknown"
        if verified and r and r.professionID==pid and type(r.learned)=="boolean" then status=r.learned and "Learned" or "Missing"
        elseif ob and type(ob.learned)=="boolean" then status=ob.learned and "Cached learned" or "Cached missing" end
        rows[#rows+1]={id=id,pid=pid,name=r and r.name or st and st.name or ob and ob.name or tostring(id),status=status,static=st,observed=ob and ob.observedAt,live=verified and r or nil}
        seen[id]=true
    end
    for _,st in ipairs(C.List(pid)) do append(st.id,st,cache and cache[st.id],live and live[st.id]) end
    for id,ob in pairs(cache or {}) do if not seen[id] then append(id,nil,ob,live and live[id]) end end
    if verified then for id,r in pairs(live or {}) do if not seen[id] and r.professionID==pid then append(id,nil,nil,r) end end end
    table.sort(rows,function(a,b) if a.name~=b.name then return a.name<b.name end;return a.id<b.id end)
    local stats={total=#rows,learned=0,missing=0,unknown=0,cached=0}
    for _,r in ipairs(rows) do
        if r.status=="Learned" or r.status=="Cached learned" then stats.learned=stats.learned+1
        elseif r.status=="Missing" or r.status=="Cached missing" then stats.missing=stats.missing+1 else stats.unknown=stats.unknown+1 end
        if r.status:match("^Cached") then stats.cached=stats.cached+1 end
    end
    stats.percent=stats.total>0 and math.floor(stats.learned/stats.total*100+.5) or nil
    return rows,stats
end
function E.Filter(rows,query,filter)
    local out={};query=string.lower(query or "")
    for _,r in ipairs(rows) do
        local sources=r.static and table.concat(r.static.sourceHints or {},", ") or ""
        local matches=query=="" or string.find(string.lower(r.name.." "..sources),query,1,true) or tostring(r.id)==query
        if matches and (filter=="All" or filter=="Learned" and r.status:find("learned",1,true) or filter=="Learned" and r.status=="Learned" or filter=="Missing" and (r.status=="Missing" or r.status=="Cached missing") or filter=="Unknown" and r.status=="Unknown") then out[#out+1]=r end
    end
    return out
end
function E.Context(U,pid)
    local c=A.ProfessionContext()
    return own(c) and U.session and not U.scan and not U.delay and U.context and U.context.id==pid and c.id==pid
end
function E.CurrentCollection(U,pid)
    local c=I.character
    local p=c and c.professions and c.professions[pid]
    local verified=E.Context(U,pid)
    local live={}
    if verified then for id,r in pairs(U.live or {}) do if A.Call(C_TradeSkillUI,"IsRecipeProfessionLearned",id)==true then live[id]=r end end end
    return E.Collection(pid,p and p.recipes,live,verified)
end
function E.Specializations(pid)
    local out={}
    for _,s in ipairs(D.Specializations[pid] or {}) do
        local name=A.Call(C_Spell,"GetSpellName",s[1])
        local known
        -- Check identity before using classic-derived spell ID references.
        if type(name)=="string" and norm(name):find(norm(s[2]),1,true) then
            known=A.Call(C_SpellBook,"IsSpellKnown",s[1])
            if type(known)~="boolean" then known=A.Call(_G,"IsSpellKnown",s[1]) end
        end
        out[#out+1]={name=s[2],known=type(known)=="boolean" and known or nil}
        if known==false then out[#out].known=false end
    end
    return out
end
function E.Gather(pid,rank,faction)
    local rows={}
    for _,r in ipairs(D.Gather[pid] or {}) do
        rows[#rows+1]={low=r[1],high=r[2],name=r[3],zones=faction=="Horde" and (r[5] or r[4]) or faction=="Alliance" and r[4] or (r[4]..(r[5] and (" / "..r[5]) or "")),items=r[6],current=int(rank) and rank>=r[1] and rank<=r[2]}
    end
    return rows
end
function E.Shortages()
    local out={}
    local q=ns.Queue and ns.Queue.Shopping()
    for _,r in ipairs(q and q.rows or {}) do if r.missing and r.missing>0 then out[r.id]=r.missing end end
    return out
end
function E.CampRecipe(pid,name)
    local matches={}
    local n=norm(name)
    for _,r in ipairs(C.List(pid)) do
        local item=r.outputItemID and C.Item(r.outputItemID)
        local rn,iname=norm(r.name),norm(item and item.name)
        if rn==n or rn==n.."kit" or iname==n or iname==n.."kit" then matches[#matches+1]=r end
    end
    if #matches==1 then return matches[1] end
    local output=D.CampItems[name]
    if output then for _,r in ipairs(matches) do if r.outputItemID==output then return r end end end
end
function E.Camp(U)
    local out={}
    local free=I.UnlockedCounts();free=free and I.AvailableCounts(free)
    local bags=I.BagCounts()
    for _,v in ipairs(D.Camp) do
        local pid,rank,name=v[1],v[2],v[3]
        local skill=A.Skill(pid)
        local r=E.CampRecipe(pid,name)
        local live=r and E.Context(U,pid) and U.live[r.id]
        if not live and E.Context(U,pid) then
            local match
            for _,candidate in pairs(U.live or {}) do
                local n=norm(candidate.name);local wanted=norm(name)
                if candidate.professionID==pid and (n==wanted or n==wanted.."kit") then if match then match=nil;break else match=candidate end end
            end
            live=match
        end
        if live and A.Call(C_TradeSkillUI,"IsRecipeProfessionLearned",live.id)~=true then live=nil end
        local ob=I.character and I.character.professions and I.character.professions[pid]
        ob=r and ob and ob.recipes and ob.recipes[r.id]
        local learned=live and live.learned
        local status="Unknown"
        if learned==true then status="Learned" elseif learned==false then status="Missing" elseif ob and ob.learned==true then status="Cached learned" end
        local req,source
        if live and live.schematicComplete then req=I.Requirements(live.slots,1);source="live"
        elseif r and r.complete then req={};for _,m in ipairs(r.reagents or {}) do req[m.itemID]=(req[m.itemID] or 0)+m.quantity end;source="reference"
        elseif D.CampMaterials[name] then req=D.CampMaterials[name];source="guide reference" end
        local cost=req and P.RecipeCost(req,free or {},{allowAuctionator=ns.db.settings.auctionatorFallback==true})
        local output=live and live.outputItemID or r and r.outputItemID or D.CampItems[name]
        local held=output and bags and (bags[output] or 0)
        local cooldown=held and held>0 and E.ItemCooldown(output) or nil
        out[#out+1]={pid=pid,skill=rank,name=name,benefit=v[4],recipe=r,live=live,status=status,rank=skill and skill.rank,req=req,source=source,cash=free and cost and cost.cash or nil,held=held,cooldown=cooldown,acquisition=D.CampSources[name] or (rank<=20 and "Camping 101: "..D.Names[pid] or nil)}
    end
    return out
end
function E.Currency()
    local r=safe(A.Call(C_CurrencyInfo,"GetCurrencyInfo",3402))
    if type(r)=="table" and type(safe(r.name))=="string" and norm(safe(r.name))=="merchantsfavor" and int(safe(r.quantity)) then return safe(r.quantity) end
end
function E.Legacy()
    local result={}
    local constants=Constants and Constants.LegacyConsts
    local trees={constants and constants.LEGACY_TREE_PROFESSIONS_ID or 1187,constants and constants.LEGACY_TREE_ADVENTURE_ID or 1188,constants and constants.LEGACY_TREE_PROGRESSION_ID or 1189}
    for _,tree in ipairs(trees) do
        local config=A.Call(C_Traits,"GetConfigIDByTreeID",tree)
        local info=config and A.Call(C_Traits,"GetConfigInfo",config)
        local belongs=false
        for _,id in ipairs(type(info)=="table" and info.treeIDs or {}) do if id==tree then belongs=true end end
        if belongs then
            local nodes=A.Call(C_Traits,"GetTreeNodes",tree)
            for _,id in ipairs(type(nodes)=="table" and nodes or {}) do
                local node=A.Call(C_Traits,"GetNodeInfo",config,id)
                if type(node)=="table" and type(node.activeEntry)=="table" and int(node.activeRank) then
                    local entry=A.Call(C_Traits,"GetEntryInfo",config,node.activeEntry.entryID)
                    local def=type(entry)=="table" and A.Call(C_Traits,"GetDefinitionInfo",entry.definitionID)
                    local name=type(def)=="table" and (safe(def.overrideName) or safe(A.Call(C_Spell,"GetSpellName",def.spellID)))
                    if type(name)=="string" and D.Perks[name] then result[name]=safe(node.activeRank) end
                end
            end
        end
    end
    return result
end
function E.ItemCooldown(id)
    if InCombatLockdown and InCombatLockdown() then return nil end
    local start,duration,enabled=A.Call(C_Container,"GetItemCooldown",id)
    start,duration,enabled=safe(start),safe(duration),safe(enabled)
    local now=safe(A.Call(_G,"GetTime"))
    if type(start)=="number" and type(duration)=="number" and enabled==1 and type(now)=="number" and start>=0 and duration>=0 then return math.max(0,math.ceil(start+duration-now)) end
end
function E.CampAura(id)
    if InCombatLockdown and InCombatLockdown() then return nil end
    local aura=safe(A.Call(C_UnitAuras,"GetPlayerAuraBySpellID",id))
    if type(aura)~="table" then return nil end
    local expiry=safe(aura.expirationTime);local now=safe(A.Call(_G,"GetTime"))
    if type(expiry)=="number" and type(now)=="number" and expiry>0 then return math.max(0,math.ceil(expiry-now)) end
end
function E.Cooldown(r)
    if not r or r.learned~=true then return nil end
    local seconds=safe(A.Call(C_TradeSkillUI,"GetRecipeCooldown",r.id))
    if type(seconds)=="number" and seconds==seconds and seconds>=0 and seconds<math.huge then return seconds end
end
