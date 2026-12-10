local _,ns=...
local U,I,M,A=ns.UI,ns.Inventory,ns.CraftingModel,ns.API
local gold={.85,.70,.40}
local bronze={.44,.34,.19}
local ivory={.92,.91,.87}
local muted={.60,.66,.73}
local green={.45,.86,.54}
local red={.95,.42,.40}
local function tint(f,c) f:SetTextColor(unpack(c)) end
local function label(parent,template)
    local f=parent:CreateFontString(nil,"OVERLAY",template or "GameFontHighlightSmall");f:SetJustifyH("LEFT");return f
end
local function bg(parent,c,layer)
    local t=parent:CreateTexture(nil,layer or "BACKGROUND");t:SetAllPoints();t:SetColorTexture(unpack(c));return t
end
local function trim(parent,c)
    for _,e in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
        local t=parent:CreateTexture(nil,"BORDER")
        if e=="TOP" or e=="BOTTOM" then t:SetPoint(e.."LEFT");t:SetPoint(e.."RIGHT");t:SetHeight(1)
        else t:SetPoint("TOP"..e);t:SetPoint("BOTTOM"..e);t:SetWidth(1) end
        t:SetColorTexture(unpack(c))
    end
end
local function button(parent,title,w,fn)
    local b=CreateFrame("Button",nil,parent);b:SetSize(w,25)
    b.fill=bg(b,{.15,.18,.22,1});trim(b,bronze)
    bg(b,{.85,.70,.40,.15},"HIGHLIGHT")
    b:SetNormalFontObject(GameFontHighlightSmall or "GameFontHighlightSmall")
    b:SetDisabledFontObject(GameFontDisableSmall or "GameFontDisableSmall")
    b:SetText(title);b:SetScript("OnClick",fn);return b
end
local function sortedKeys(t)
    local keys={};for k in pairs(t or {}) do keys[#keys+1]=k end
    table.sort(keys);return keys
end
local function fmt(v) return v==nil and "?" or tostring(v) end
local function sourceText(s)
    return s.label..": "..fmt(s.count).."  ["..tostring(s.state or "unknown").."]"
end
local function matches(query,name,id,sources)
    if query=="" or tostring(id)==query or string.find(string.lower(name),query,1,true) then return true end
    for _,s in ipairs(sources or {}) do if string.find(string.lower(s.label),query,1,true) then return true end end
    return false
end
local function itemSort(a,b)
    local x,y=string.lower(a.name),string.lower(b.name)
    if x~=y then return x<y end
    return a.id<b.id
end
local function metric(title,value,color)
    return {title=title,value=fmt(value),color=color or ivory}
end
local function freeColor(v)
    if v==nil then return muted elseif v>0 then return green else return red end
end
local function sourceSummary(sources)
    local personal,shared,alts,detail=nil,nil,{},{}
    for _,s in ipairs(sources or {}) do
        detail[#detail+1]=sourceText(s)
        if s.kind=="bank" then personal=sourceText(s)
        elseif s.kind=="shared" then shared=sourceText(s)
        elseif s.kind=="alt" then alts[#alts+1]=s end
    end
    local first=(personal or "Personal bank: ? [unknown]").."   |   "..(shared or "Shared bank: ? [unknown]")
    local second="No additional alt stock recorded"
    if #alts==1 then second=sourceText(alts[1])
    elseif #alts>1 then
        local n=0;for _,s in ipairs(alts) do n=n+(s.count or 0) end
        second="Alt stock: "..n.." across "..#alts.." recorded locations  •  Hover for details"
    end
    return first,second,detail
end
-- Structured records, independent of the card pool; unknown stock stays unknown.
function U:MaterialRecords()
    local records={}
    local query=string.lower(self.matSearch:GetText() or "")
    local char=I.character
    if not char or not I.identity then return records,"Inventory not ready. Enter the world first." end
    if self.matMode=="Inventory" then
        local union={}
        for _,c in pairs(I.db.characters or {}) do if c.identity and c.identity.region==I.identity.region then
            for _,scope in ipairs({"bags","bank"}) do for id in pairs(c[scope] and c[scope].counts or {}) do union[id]=true end end
        end end
        local shared=I.db.shared[tostring(I.identity.region)]
        for id in pairs(shared and shared.bank and shared.bank.counts or {}) do union[id]=true end
        for _,req in pairs(char.reservations or {}) do for id in pairs(req) do union[id]=true end end
        local bags,unlocked=I.BagCounts(),I.UnlockedCounts()
        local available,held,elsewhere=0,0,0
        for _,id in ipairs(sortedKeys(union)) do
            local name=M.ItemName(id);local sources=I.Sources(id)
            if matches(query,name,id,sources) then
                local bag=bags and (bags[id] or 0)
                local reserved=I.Reserved(id)
                local free=unlocked and math.max(0,(unlocked[id] or 0)-reserved)
                local line1,line2,detail=sourceSummary(sources)
                if free and free>0 then available=available+1 end
                if reserved>0 then held=held+1 end
                if bag==0 then for _,s in ipairs(sources) do if s.kind~="bags" and (s.count or 0)>0 then elsewhere=elsewhere+1;break end end end
                records[#records+1]={name=name,id=id,metrics={metric("BAGS",bag,bag==nil and muted or ivory),metric("RESERVED",reserved,reserved>0 and gold or muted),metric("FREE",free,freeColor(free))},line1=line1,line2=line2,detail=detail}
            end
        end
        table.sort(records,itemSort)
        return records,#records.." items  •  "..available.." available  •  "..held.." reserved  •  "..elsewhere.." stored elsewhere"..(not unlocked and "  •  Bag stock unknown" or "")
    elseif self.matMode=="Recipe" then
        local row=self.row;local qty=tonumber(self.matQty:GetText()) or 0
        if not row then return records,"Select a recipe in Crafting first." end
        local slots,source=M.Reagents(row)
        local req,err=I.Requirements(slots,qty)
        if not req then return records,"Cannot calculate: "..tostring(err) end
        local missing=I.Missing(req,"recipe:"..M.Key(self.pid,row.id))
        for _,id in ipairs(sortedKeys(req)) do
            local name=M.ItemName(id);local sources=I.Sources(id);local m=missing[id]
            if matches(query,name,id,sources) then
                local line1,line2,detail=sourceSummary(sources)
                local producers=ns.Catalog.Output(id)
                if #producers>0 then detail[#detail+1]=#producers.." catalog producer(s); verify learned recipes." end
                records[#records+1]={name=name,id=id,metrics={metric("NEEDED",m.required),metric("FREE",m.available,freeColor(m.available)),metric("MISSING",m.missing,m.missing==nil and muted or m.missing>0 and red or green)},line1=line1,line2=line2,detail=detail}
            end
        end
        table.sort(records,itemSort)
        return records,row.name.." × "..qty.."  •  "..(source=="live" and "Live schematic" or "Reference only — not verified")
    elseif self.matMode=="Characters" then
        for _,key in ipairs(sortedKeys(I.db.characters)) do
            local c=I.db.characters[key]
            if c.identity and c.identity.region==I.identity.region then
                local who=(c.identity.name or "?").." - "..(c.identity.realm or "?")
                local detail={};local count,learned=0,0
                for _,pid in ipairs(sortedKeys(c.professions)) do
                    local p=c.professions[pid];local known=0
                    for _,r in pairs(p.recipes or {}) do if r.learned then known=known+1 end end
                    count=count+1;learned=learned+known
                    detail[#detail+1]=tostring(p.name or pid).." "..fmt(p.rank).."/"..fmt(p.maxRank).."  |  "..known.." observed learned"
                end
                if query=="" or string.find(string.lower(who),query,1,true) or string.find(string.lower(table.concat(detail," ")),query,1,true) then
                    records[#records+1]={name=who,icon=134157,metrics={metric("PROFESSIONS",count),metric("LEARNED",learned),metric("STATUS",key==I.identity.key and "Current" or "Cached",key==I.identity.key and green or muted)},line1=detail[1] or "No professions recorded",line2=#detail>1 and (#detail==2 and detail[2] or (#detail-1).." more professions  •  Hover for details") or "Recipe observations are not proof of current availability",detail=detail}
                end
            end
        end
        return records,#records.." characters  •  Recorded profession and recipe observations"
    else
        local unlocked=I.UnlockedCounts()
        for _,key in ipairs(sortedKeys(char.reservations)) do
            for _,id in ipairs(sortedKeys(char.reservations[key])) do
                local name=M.ItemName(id);local sources=I.Sources(id)
                if matches(query,name,id,sources) or string.find(string.lower(key),query,1,true) then
                    local line1,line2,detail=sourceSummary(sources)
                    local free=unlocked and math.max(0,(unlocked[id] or 0)-I.Reserved(id))
                    detail[#detail+1]="Reservation: "..key
                    records[#records+1]={name=name,id=id,metrics={metric("PLAN QTY",char.reservations[key][id],gold),metric("ALL RESERVED",I.Reserved(id),gold),metric("FREE",free,freeColor(free))},line1="Plan: "..key,line2=line1,detail=detail}
                end
            end
        end
        return records,#records.." reserved entries  •  Reservations apply to CraftForth requests only"
    end
end
local function createCard(parent)
    local b=CreateFrame("Button",nil,parent)
    b:SetHeight(82);bg(b,{.105,.129,.16,1});trim(b,{.32,.29,.24});bg(b,{.85,.70,.40,.07},"HIGHLIGHT")
    local mount=CreateFrame("Frame",nil,b);mount:SetSize(44,44);mount:SetPoint("LEFT",10,0);bg(mount,{.033,.042,.055,1});trim(mount,gold)
    b.icon=mount:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",3,-3);b.icon:SetPoint("BOTTOMRIGHT",-3,3);b.icon:SetTexCoord(.06,.94,.06,.94)
    b.name=label(b,"GameFontNormal");b.name:SetPoint("TOPLEFT",64,-10);b.name:SetPoint("TOPRIGHT",-258,-10);b.name:SetWordWrap(false);tint(b.name,ivory)
    b.metrics={}
    for i=1,3 do
        local m=CreateFrame("Frame",nil,b);m:SetSize(82,35);m:SetPoint("TOPRIGHT",-8-(3-i)*82,-6)
        m.title=label(m);m.title:SetPoint("TOPLEFT");m.title:SetPoint("TOPRIGHT");m.title:SetJustifyH("CENTER");tint(m.title,muted)
        m.value=label(m,"GameFontNormal");m.value:SetPoint("TOPLEFT",0,-14);m.value:SetPoint("TOPRIGHT",0,-14);m.value:SetJustifyH("CENTER")
        b.metrics[i]=m
    end
    local line=b:CreateTexture(nil,"ARTWORK");line:SetPoint("TOPLEFT",64,-40);line:SetPoint("TOPRIGHT",-10,-40);line:SetHeight(1);line:SetColorTexture(.28,.30,.34,1)
    b.line1=label(b);b.line1:SetPoint("TOPLEFT",64,-46);b.line1:SetPoint("TOPRIGHT",-10,-46);b.line1:SetWordWrap(false);tint(b.line1,ivory)
    b.line2=label(b);b.line2:SetPoint("TOPLEFT",64,-63);b.line2:SetPoint("TOPRIGHT",-10,-63);b.line2:SetWordWrap(false);tint(b.line2,muted)
    b:SetScript("OnEnter",function(self)
        local data=self.data;if not data or not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        if data.id then pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..data.id)
        elseif GameTooltip.SetText then GameTooltip:SetText(data.name) end
        if GameTooltip.AddLine then
            GameTooltip:AddLine(data.name,unpack(gold))
            for _,m in ipairs(data.metrics) do GameTooltip:AddLine(m.title..": "..m.value,unpack(m.color)) end
            for _,s in ipairs(data.detail or {}) do GameTooltip:AddLine(s,.85,.86,.88) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel",function(_,d) U.matOffset=math.max(0,U.matOffset-d);U:RefreshMaterials() end)
    return b
end
local function renderCard(b,data)
    b.data=data
    if not data then b:Hide();return end
    b.icon:SetTexture(data.icon or (data.id and A.Call(C_Item,"GetItemIconByID",data.id)) or 134400)
    b.name:SetText(data.name)
    for i,m in ipairs(b.metrics) do
        local v=data.metrics[i]
        m.title:SetText(v.title);m.value:SetText(v.value);tint(m.value,v.color)
    end
    b.line1:SetText(data.line1 or "");b.line2:SetText(data.line2 or "");b:Show()
end
function U:BuildMaterials()
    if self.materials then return end
    local p=CreateFrame("Frame",nil,self.frame);self.materials=p
    p:SetPoint("TOPLEFT",self.recipeListPanel,"TOPLEFT");p:SetPoint("BOTTOMRIGHT",self.recipeDetailPanel,"BOTTOMRIGHT")
    bg(p,{.065,.080,.101,1});trim(p,bronze)
    local header=CreateFrame("Frame",nil,p);header:SetPoint("TOPLEFT",7,-7);header:SetPoint("TOPRIGHT",-7,-7);header:SetHeight(33);bg(header,{.12,.14,.18,1});trim(header,bronze)
    local title=label(header,"GameFontNormalLarge");title:SetPoint("LEFT",10,0);title:SetText("Materials & Inventory");tint(title,gold)
    local back=button(header,"Crafting",90,function() self:HideMaterials() end);back:SetPoint("RIGHT",-5,0)
    self.matSearch=CreateFrame("EditBox",nil,p,"InputBoxTemplate");self.matSearch:SetAutoFocus(false);self.matSearch:SetHeight(24);self.matSearch:SetPoint("TOPLEFT",14,-49);self.matSearch:SetPoint("TOPRIGHT",-14,-49);self.matSearch:SetMaxLetters(100)
    self.matSearch:SetScript("OnTextChanged",function() if self.matBody then self.matOffset=0;self:RefreshMaterials() end end)
    self.matSearch:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    self.matMode="Inventory";self.matOffset=0;self.matTabs={}
    local prev
    for _,mode in ipairs({"Inventory","Recipe","Characters","Reservations"}) do
        local b=button(p,mode,mode=="Reservations" and 94 or 80,function()
            self.matMode=mode;self.matOffset=0;self:RefreshMaterials()
        end)
        if prev then b:SetPoint("LEFT",prev,"RIGHT",4,0) else b:SetPoint("TOPLEFT",12,-82) end
        self.matTabs[mode]=b;prev=b
    end
    local qty=CreateFrame("EditBox",nil,p,"InputBoxTemplate");qty:SetAutoFocus(false);qty:SetNumeric(true);qty:SetMaxLetters(4);qty:SetSize(40,24);qty:SetPoint("LEFT",prev,"RIGHT",9,0);qty:SetText("1");self.matQty=qty
    qty:SetScript("OnTextChanged",function() if self.matBody then self:RefreshMaterials() end end)
    qty:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    local reserve=button(p,"Reserve recipe",100,function()
        local row=self.row
        if not row or not row.live or row.live.learned~=true or row.live.schematicComplete~=true then self:Message("Select a live learned recipe first.");return end
        local req,err=I.Requirements(row.live.slots,tonumber(qty:GetText()) or 0)
        if not req then self:Message(err);return end
        if I.Reserve("recipe:"..M.Key(self.pid,row.id),req) then self:Message("Recipe materials reserved (planning only).");self:RefreshMaterials() end
    end);reserve:SetPoint("LEFT",qty,"RIGHT",5,0);self.matReserve=reserve
    local release=button(p,"Clear recipe",88,function()
        if self.row then I.Release("recipe:"..M.Key(self.pid,self.row.id));self:RefreshMaterials() end
    end);release:SetPoint("LEFT",reserve,"RIGHT",4,0);self.matRelease=release
    self.matStatus=label(p,"GameFontNormalSmall");self.matStatus:SetPoint("TOPLEFT",13,-116);self.matStatus:SetPoint("TOPRIGHT",-13,-116);self.matStatus:SetWordWrap(false);tint(self.matStatus,gold)
    self.matHint=label(p);self.matHint:SetPoint("TOPLEFT",13,-133);self.matHint:SetPoint("TOPRIGHT",-13,-133);self.matHint:SetText("Free = unlocked bags minus reservations. Bank and alt stock may be cached.");self.matHint:SetWordWrap(false);tint(self.matHint,muted)
    self.matBody=CreateFrame("Frame",nil,p);self.matBody:SetPoint("TOPLEFT",12,-153);self.matBody:SetPoint("BOTTOMRIGHT",-12,40);self.matBody:EnableMouseWheel(true)
    self.matBody:SetScript("OnMouseWheel",function(_,d) self.matOffset=math.max(0,self.matOffset-d);self:RefreshMaterials() end)
    self.matCards={}
    self.matEmpty=label(self.matBody,"GameFontHighlight");self.matEmpty:SetPoint("TOPLEFT",8,-12);self.matEmpty:SetText("No matching records.");tint(self.matEmpty,muted)
    self.matPrev=button(p,"<",30,function() self.matOffset=math.max(0,self.matOffset-(self.matVisible or 1));self:RefreshMaterials() end);self.matPrev:SetPoint("BOTTOMRIGHT",-48,8)
    self.matNext=button(p,">",30,function() self.matOffset=self.matOffset+(self.matVisible or 1);self:RefreshMaterials() end);self.matNext:SetPoint("BOTTOMRIGHT",-12,8)
    self.matPage=label(p);self.matPage:SetPoint("BOTTOMLEFT",12,15);tint(self.matPage,muted)
    p:SetScript("OnSizeChanged",function() if p:IsShown() then self:RefreshMaterials() end end)
    p:Hide()
end
function U:HideMaterials()
    if self.materials then self.materials:Hide() end
    if self.materialButton and self.materialButton.fill then self.materialButton.fill:SetColorTexture(.16,.19,.23,1) end
    if self.recipeListPanel then self.recipeListPanel:Show();self.recipeDetailPanel:Show() end
end
function U:ShowMaterials()
    if self.HideDiscovery then self:HideDiscovery() end
    if self.HideProfit then self:HideProfit() end
    if self.HideQueue then self:HideQueue() end
    if self.HideLeveling then self:HideLeveling() end
    if not self.frame or not self.frame:IsShown() then return end
    if self.HideMarket then self:HideMarket() end
    self:BuildMaterials();self.recipeListPanel:Hide();self.recipeDetailPanel:Hide()
    self.materials:Show();if self.materialButton and self.materialButton.fill then self.materialButton.fill:SetColorTexture(.30,.24,.13,1) end;self:RefreshMaterials()
end
function U:RefreshMaterials()
    if not self.matBody or not self.materials:IsShown() then return end
    self.materialRevision=I.revision
    local records,summary=self:MaterialRecords()
    self.matRecords=records;self.matStatus:SetText(summary)
    for mode,b in pairs(self.matTabs) do
        if mode==self.matMode then b.fill:SetColorTexture(.29,.23,.13,1) else b.fill:SetColorTexture(.15,.18,.22,1) end
    end
    local count=math.max(1,math.floor((self.matBody:GetHeight()+6)/88))
    self.matVisible=count
    self.matOffset=math.min(math.max(0,self.matOffset),math.max(0,#records-count))
    for i=1,count do
        local b=self.matCards[i]
        if not b then b=createCard(self.matBody);self.matCards[i]=b end
        b:ClearAllPoints();b:SetPoint("TOPLEFT",0,-(i-1)*88);b:SetPoint("TOPRIGHT",0,-(i-1)*88)
        renderCard(b,records[self.matOffset+i])
    end
    for i=count+1,#self.matCards do self.matCards[i].data=nil;self.matCards[i]:Hide() end
    self.matEmpty:SetShown(#records==0)
    self.matPrev:SetEnabled(self.matOffset>0);self.matNext:SetEnabled(self.matOffset+count<#records)
    self.matPage:SetText(#records==0 and "No results" or (self.matOffset+1).."–"..math.min(#records,self.matOffset+count).." of "..#records.." items")
end
