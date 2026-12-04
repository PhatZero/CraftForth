local _,ns=...
local U,E,D,I,A,M,Q,P=ns.UI,ns.Discovery,ns.ProfessionReference,ns.Inventory,ns.API,ns.CraftingModel,ns.Queue,ns.Pricing
local function label(p,t) local f=p:CreateFontString(nil,"OVERLAY",t or "GameFontHighlightSmall");f:SetJustifyH("LEFT");return f end
local function button(p,t,w,fn) local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate");b:SetSize(w,24);b:SetText(t);b:SetScript("OnClick",fn);return b end
local function money(n) if n==nil then return "Unknown" end;return string.format("%dg %02ds %02dc",math.floor(n/10000),math.floor(n/100)%100,n%100) end
local function sorted(t) local ids={};for id in pairs(t or {}) do ids[#ids+1]=id end;table.sort(ids);return ids end
local filters={"All","Learned","Missing","Unknown"}
local gathers={182,186,393,356}
local function cycle(list,x) for i,v in ipairs(list) do if x==v then return list[i%#list+1] end end;return list[1] end
function U:BuildDiscovery()
    if self.discoveryPanel then return end
    local p=CreateFrame("Frame",nil,self.frame);self.discoveryPanel=p
    p:SetPoint("TOPLEFT",self.recipeListPanel,"TOPLEFT");p:SetPoint("BOTTOMRIGHT",self.recipeDetailPanel,"BOTTOMRIGHT")
    local bg=p:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.10,.12,.15,1)
    self.discoveryTitle=label(p,"GameFontNormalLarge");self.discoveryTitle:SetPoint("TOPLEFT",12,-10)
    local back=button(p,"Crafting",80,function() self:HideDiscovery() end);back:SetPoint("TOPRIGHT",-10,-8)
    self.discoveryMode="Collection";self.discoveryFilter="All";self.discoveryPID=self.pid;self.discoveryOffset=0
    local previous
    for _,mode in ipairs({"Collection","Gathering","Camping","Perks"}) do
        local tab=mode
        local b=button(p,tab,96,function() self:SetDiscoveryMode(tab) end)
        if previous then b:SetPoint("LEFT",previous,"RIGHT",5,0) else b:SetPoint("TOPLEFT",12,-42) end;previous=b
    end
    self.discoveryProf=button(p,"Profession",120,function()
        self.discoveryPID=cycle(self.discoveryMode=="Gathering" and gathers or D.Order,self.discoveryPID)
        self.discoverySelected=nil;self.discoveryOffset=0;self:RefreshDiscovery()
    end);self.discoveryProf:SetPoint("TOPLEFT",12,-73)
    self.discoveryFilterButton=button(p,"All",80,function() self.discoveryFilter=cycle(filters,self.discoveryFilter);self.discoverySelected=nil;self.discoveryOffset=0;self:RefreshDiscovery() end);self.discoveryFilterButton:SetPoint("LEFT",self.discoveryProf,"RIGHT",5,0)
    self.discoverySearch=CreateFrame("EditBox",nil,p,"InputBoxTemplate");self.discoverySearch:SetHeight(24);self.discoverySearch:SetPoint("LEFT",self.discoveryFilterButton,"RIGHT",10,0);self.discoverySearch:SetPoint("RIGHT",-12,0);self.discoverySearch:SetAutoFocus(false);self.discoverySearch:SetMaxLetters(100)
    self.discoverySearch:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    self.discoverySearch:SetScript("OnTextChanged",function() self.discoveryOffset=0;self.discoverySelected=nil;if self.discoveryList then self:RefreshDiscovery() end end)
    self.discoveryStatus=label(p);self.discoveryStatus:SetPoint("TOPLEFT",12,-107);self.discoveryStatus:SetPoint("TOPRIGHT",-12,-107);self.discoveryStatus:SetWordWrap(true)
    self.discoveryList=CreateFrame("Frame",nil,p);self.discoveryList:SetPoint("TOPLEFT",12,-147);self.discoveryList:SetPoint("BOTTOMRIGHT",p,"RIGHT",-12,6);self.discoveryList:EnableMouseWheel(true)
    self.discoveryList:SetScript("OnMouseWheel",function(_,d) self.discoveryOffset=math.max(0,self.discoveryOffset-d*3);self:RefreshDiscovery() end)
    self.discoveryRows={}
    local prev=button(p,"<",28,function() self.discoveryOffset=math.max(0,self.discoveryOffset-1);self:RefreshDiscovery() end);prev:SetPoint("TOPRIGHT",p,"RIGHT",-44,0)
    local nextb=button(p,">",28,function() self.discoveryOffset=self.discoveryOffset+1;self:RefreshDiscovery() end);nextb:SetPoint("LEFT",prev,"RIGHT",2,0)
    self.discoveryPage=label(p);self.discoveryPage:SetPoint("TOPLEFT",p,"LEFT",12,-8)
    local scroll=CreateFrame("ScrollFrame",nil,p,"UIPanelScrollFrameTemplate");scroll:SetPoint("TOPLEFT",p,"LEFT",12,-30);scroll:SetPoint("BOTTOMRIGHT",-30,47);self.discoveryScroll=scroll
    local child=CreateFrame("Frame",nil,scroll);child:SetSize(350,100);scroll:SetScrollChild(child);self.discoveryChild=child
    self.discoveryDetails=label(child,"GameFontHighlight");self.discoveryDetails:SetPoint("TOPLEFT");self.discoveryDetails:SetPoint("TOPRIGHT");self.discoveryDetails:SetJustifyV("TOP");self.discoveryDetails:SetWordWrap(true)
    self.discoveryAction=button(p,"Add to shopping",135,function() self:DiscoveryAction() end);self.discoveryAction:SetPoint("BOTTOMLEFT",12,10)
    self.discoveryQty=CreateFrame("EditBox",nil,p,"InputBoxTemplate");self.discoveryQty:SetSize(55,24);self.discoveryQty:SetNumeric(true);self.discoveryQty:SetMaxLetters(5);self.discoveryQty:SetAutoFocus(false);self.discoveryQty:SetText("1");self.discoveryQty:SetPoint("LEFT",self.discoveryAction,"RIGHT",8,0)
    self.discoveryQty:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    self.discoveryHint=label(p);self.discoveryHint:SetPoint("LEFT",self.discoveryQty,"RIGHT",8,0);self.discoveryHint:SetText("Quantity (0 clears shopping extra)")
    p:SetScript("OnSizeChanged",function() if p:IsShown() then self:RefreshDiscovery() end end)
    p:Hide()
end
function U:ShowDiscovery(mode)
    if not self.frame or not self.frame:IsShown() then return end
    if self.HideProfit then self:HideProfit() end;if self.HideQueue then self:HideQueue() end
    if self.HideLeveling then self:HideLeveling() end;if self.HideMarket then self:HideMarket() end;if self.HideMaterials then self:HideMaterials() end
    self:BuildDiscovery();self.recipeListPanel:Hide();self.recipeDetailPanel:Hide();self.discoveryPanel:Show()
    self:SetDiscoveryMode(mode or "Collection")
end
function U:HideDiscovery()
    if self.discoveryPanel and self.discoveryPanel:IsShown() then
        self.discoveryPanel:Hide();self.recipeListPanel:Show();self.recipeDetailPanel:Show()
    end
end
function U:SetDiscoveryMode(mode)
    self.discoveryMode=mode;self.discoverySelected=nil;self.discoveryOffset=0
    if mode=="Collection" then self.discoveryPID=D.Names[self.pid] and self.pid or 171
    elseif mode=="Gathering" then self.discoveryPID=D.Gather[self.pid] and self.pid or 182 end
    self.discoverySearch:SetText("");self:RefreshDiscovery()
end
function U:RefreshDiscovery()
    if not self.discoveryPanel or not self.discoveryPanel:IsShown() then return end
    local mode,pid=self.discoveryMode,self.discoveryPID
    self.discoveryTitle:SetText("CraftForth | "..mode)
    self.discoveryProf:SetShown(mode=="Collection" or mode=="Gathering")
    self.discoveryProf:SetText(D.Names[pid] or "?")
    self.discoveryFilterButton:SetShown(mode=="Collection");self.discoveryFilterButton:SetText(self.discoveryFilter)
    self.discoverySearch:SetShown(mode~="Perks")
    local query=string.lower(self.discoverySearch:GetText() or "")
    local rows={}
    local function add(key,title,detail,action)
        if query=="" or string.find(string.lower(title.." "..detail),query,1,true) then rows[#rows+1]={key=key,title=title,detail=detail,action=action} end
    end
    if mode=="Collection" then
        local collection,stats=E.CurrentCollection(self,pid)
        self.discoveryStatus:SetText(stats.total.." catalog/observed recipes | "..stats.learned.." learned ("..tostring(stats.percent or "?").."%) | "..stats.missing.." observed missing | "..stats.unknown.." unknown | "..stats.cached.." cached")
        for _,r in ipairs(E.Filter(collection,query,self.discoveryFilter)) do
            local st=r.static;local lines={r.name.." | "..r.status}
            if r.observed then lines[#lines+1]="Observation: "..I.Freshness({observedAt=r.observed},false,A.Call(_G,"GetServerTime")) end
            local actions={}
            if st then
                lines[#lines+1]="Source hints: "..(#(st.sourceHints or {})>0 and table.concat(st.sourceHints,", ") or "Unknown")
                local campSource=D.CampSources[r.name]
                if campSource then lines[#lines+1]="Camp blueprint source hint: "..campSource end
                lines[#lines+1]="Required learning skill hint: "..tostring(st.learnSkillHint or "?")
                for _,item in ipairs(st.teachingItems or {}) do
                    local id=item.itemID
                    if id then
                        local quote=P.Quote(id,1,{allowAuctionator=ns.db.settings.auctionatorFallback==true})
                        lines[#lines+1]="Teaching item: "..M.ItemName(id).." | "..money(quote and quote.cost).."; vendor/drop/quest location unverified."
                        local vendor=P.Vendor(id,1)
                        if vendor then lines[#lines+1]="Observed merchant: "..tostring(vendor.merchant).." | "..money(vendor.cost) end
                        if not actions.id then actions={kind="shop",id=id} end
                    end
                end
                if st.station then lines[#lines+1]="Station: "..st.station end
                for _,v in ipairs(st.tools or {}) do lines[#lines+1]="Tool: "..v end
            else lines[#lines+1]="No catalog source available." end
            if r.live and r.live.learned and (r.live.hasCooldown or (r.live.cooldownRemaining or 0)>0) then local cd=E.Cooldown(r.live);if cd~=nil and (cd>0 or r.live.hasCooldown) then lines[#lines+1]="Live cooldown: "..math.ceil(cd).." seconds" end end
            add("recipe:"..r.id,r.name.." | "..r.status,table.concat(lines,"\n"),actions.id and actions or nil)
        end
        for _,v in ipairs(E.Specializations(pid)) do add("spec:"..v.name,"Specialization: "..v.name,v.known==true and "Known in spellbook" or v.known==false and "Not observed as known" or "Unknown; verify in native UI") end
    elseif mode=="Gathering" then
        local skill=A.Skill(pid);local rank=skill and skill.rank;local faction=I.identity and I.identity.faction
        self.discoveryStatus:SetText((D.Names[pid] or "").." | Skill "..tostring(rank or "?").." / "..tostring(skill and skill.maxRank or "?").." | Zone bands are reference suggestions, not node locations.")
        local shortages=E.Shortages()
        for _,r in ipairs(E.Gather(pid,rank,faction)) do
            local lines={r.low.."–"..r.high.." | "..r.name,"Suggested zones: "..r.zones,"Check actual node or water requirements. Higher-tier materials may require more skill."}
            for _,id in ipairs(r.items) do
                local q=P.Quote(id,1,{allowAuctionator=ns.db.settings.auctionatorFallback==true})
                local bags=I.BagCounts();local missing=shortages[id]
                add("g:"..r.low..":"..id,(r.current and "NOW | " or "")..r.low.."–"..r.high.." | "..M.ItemName(id)..(missing and (" | Need "..missing) or ""),table.concat(lines,"\n").."\nMaterial: "..M.ItemName(id).." | Bags "..tostring(bags and (bags[id] or 0) or "?").." | Market quote "..money(q and q.cost).."\nRecipe uses in catalog: "..#ns.Catalog.Uses(id)..(missing and ("\nQueue shopping shortage: "..missing) or ""),{kind="shop",id=id})
            end
        end
        if pid==356 then add("fish-ranks","Fishing rank checkpoints","Train first two ranks. Expert: vendor book from Old Man Heming, Booty Bay; Artisan: Nat Pagle quest. Verify eligibility before travel.")
        elseif skill then local hint=ns.Catalog.NextRankHint(pid,skill.maxRank);if hint then add("rank","Next rank: "..hint.cap,"Reference: skill "..hint.requiredSkill..", character level "..hint.requiredLevel..". Confirm at trainer.") end end
    elseif mode=="Camping" then
        local camp,rest=E.CampAura(1229741),E.CampAura(1229739)
        self.discoveryStatus:SetText("Camp Benefits: "..(camp and (math.floor(camp/60).."m "..(camp%60).."s") or "Not observed").." | Welcoming Campfire: "..(rest and (rest.."s") or "Not observed").." | Held fixture cooldowns shown when available.")
        for _,r in ipairs(E.Camp(self)) do
            local lines={r.name.." | "..D.Names[r.pid].." | Skill "..r.skill.." (reference)",r.benefit or "Advanced fixture: inspect in-game tooltip.", "Learning status: "..r.status.." | Current skill: "..tostring(r.rank or "?"),"Bag count: "..tostring(r.held or "?").." | Missing-material estimate: "..money(r.cash)}
            if r.acquisition then lines[#lines+1]="Acquisition hint: "..r.acquisition.." (guide reference; verify)" end
            if r.cooldown~=nil then lines[#lines+1]="Held item cooldown: "..r.cooldown.." seconds (live API; not camp lifetime)" end
            if r.recipe then lines[#lines+1]="Catalog recipe: "..r.recipe.name else lines[#lines+1]="No unique catalog match; open native profession to inspect." end
            if r.req then local missing=I.Missing(r.req);for _,id in ipairs(sorted(r.req)) do local m=missing and missing[id];lines[#lines+1]=M.ItemName(id).." × "..r.req[id].." | Missing "..tostring(m and m.missing or "?").." ("..r.source..")" end end
            if r.live then local cd=E.Cooldown(r.live);if cd then lines[#lines+1]="Recipe cooldown: "..math.ceil(cd).." seconds (not placement cooldown)" end end
            local action=r.live and r.live.learned==true and {kind="craft",pid=r.pid,id=r.live.id} or nil
            add("camp:"..r.pid..":"..r.name,r.name.." | "..D.Names[r.pid].." "..r.skill,table.concat(lines,"\n"),action)
        end
    else
        local favor=E.Currency();self.discoveryStatus:SetText("Merchant's Favor: "..tostring(favor or "Unknown").." | Read-only Legacy ranks; absent data is unknown.")
        local legacy=E.Legacy()
        for name,effect in pairs(D.Perks) do add("perk:"..name,name.." | "..tostring(legacy[name] or "?"),effect..". Rank from live trait tree when available; effects are not automatically applied to cost or skill-up estimates.") end
        add("favor","Merchant's Favor","Earn through supply crate turn-ins and eligible writs. Spend at faction trade vendors on recipes. CraftForth does not assume crate rewards or automatically spend currency.")
        table.sort(rows,function(a,b) return a.title<b.title end)
    end
    local selected;for _,r in ipairs(rows) do if r.key==self.discoverySelected then selected=r;break end end
    selected=selected or rows[1];self.discoverySelected=selected and selected.key
    local n=math.max(1,math.floor(self.discoveryList:GetHeight()/22))
    self.discoveryOffset=math.max(0,math.min(self.discoveryOffset,math.max(0,#rows-n)))
    for i=1,n do
        local b=self.discoveryRows[i]
        if not b then
            b=CreateFrame("Button",nil,self.discoveryList);b:SetHeight(21);b.text=label(b);b.text:SetPoint("LEFT",4,0);b.text:SetPoint("RIGHT",-4,0);b.text:SetWordWrap(false)
            b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints();b.bg:SetColorTexture(.28,.23,.14,1)
            b:SetScript("OnClick",function(btn) if btn.row then self.discoverySelected=btn.row.key;self:RefreshDiscovery() end end);self.discoveryRows[i]=b
        end
        b:ClearAllPoints();b:SetPoint("TOPLEFT",0,-(i-1)*22);b:SetPoint("TOPRIGHT",0,-(i-1)*22)
        local r=rows[self.discoveryOffset+i];b.row=r;b.text:SetText(r and r.title or "");b.bg:SetShown(r~=nil and r==selected);b:SetShown(r~=nil)
    end
    for i=n+1,#self.discoveryRows do self.discoveryRows[i]:Hide() end
    self.discoveryPage:SetText(#rows.." results")
    self.discoveryDetails:SetText(selected and selected.detail or "No matching records. Open a profession to observe live recipes.")
    self.discoveryChild:SetWidth(math.max(100,self.discoveryScroll:GetWidth()));self.discoveryChild:SetHeight(math.max(100,self.discoveryDetails:GetStringHeight()+8))
    self.discoverySelection=selected
    self.discoveryAction:SetEnabled(selected~=nil and selected.action~=nil)
    self.discoveryAction:SetText(selected and selected.action and selected.action.kind=="craft" and "Queue camp craft" or "Set shopping extra")
end
function U:DiscoveryAction()
    local selected=self.discoverySelection;local action=selected and selected.action
    local qty=tonumber(self.discoveryQty:GetText())
    if not action or not qty or qty%1~=0 or qty<0 or qty>10000 then return end
    local ok,why
    if action.kind=="shop" then ok=Q.Extra(action.id,qty)
    elseif qty>0 and E.Context(self,action.pid) then
        local r=A.CurrentRecipe(action.id,A.ProfessionContext())
        if r and r.professionID==action.pid and A.Call(C_TradeSkillUI,"IsRecipeProfessionLearned",r.id)==true then ok,why=Q.Add(r,qty) end
    end
    self:Message(ok and "Shopping or crafting queue updated." or tostring(why or "Verify the live profession and recipe first."))
    if ok then self:RefreshDiscovery() end
end
function U:DiscoveryTick(elapsed)
    if not self.discoveryPanel or not self.discoveryPanel:IsShown() then return end
    self.discoveryCheck=(self.discoveryCheck or 0)-(elapsed or 0)
    if self.discoveryCheck>0 then return end
    self.discoveryCheck=2
    if self.scan or self.delay then return end
    local fp=table.concat({I.revision,P.revision,Q.revision,self.liveRevision or 0,tostring(self.session),tostring(self.pid)},":")
    if fp~=self.discoveryFingerprint or self.discoveryMode=="Camping" or self.discoveryMode=="Perks" then
        self.discoveryFingerprint=fp;self:RefreshDiscovery()
    end
end
