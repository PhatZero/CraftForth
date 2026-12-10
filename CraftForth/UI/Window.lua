local _, ns = ...
local A,M=ns.API,ns.CraftingModel
local U={}
ns.UI=U
local gold={.85,.70,.40}
local colors={orange={1,.50,.15},yellow={1,.83,.22},green={.40,.80,.42},gray={.58,.62,.65}}
local filters={"Learned","Craftable","All","Skill-up","Favorites","Unlearned","orange","yellow","green","gray"}
local availabilityColors={ready={.45,.86,.54},nativeReady={.52,.72,.91},missing={.86,.50,.45},blocked={.64,.67,.70},unknown={.58,.62,.67},unlearned={.58,.62,.67}}
local sorts={"Name","Difficulty","Craftable"}
local function tint(fs,c) fs:SetTextColor(unpack(c or {.86,.88,.90})) end
local function label(parent,template)
    local fs=parent:CreateFontString(nil,"OVERLAY",template or "GameFontHighlight")
    fs:SetJustifyH("LEFT"); return fs
end
local function bg(frame,r,g,b,a)
    local t=frame:CreateTexture(nil,"BACKGROUND");t:SetAllPoints();t:SetColorTexture(r,g,b,a or 1);return t
end
-- Original, resolution-independent steel/gold trim. No raster mockup or external art.
local muted={.60,.66,.73}
local ivory={.92,.91,.87}
local bronze={.44,.34,.19}
local function trim(frame,c)
    c=c or bronze
    for _,edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
        local t=frame:CreateTexture(nil,"BORDER")
        if edge=="TOP" or edge=="BOTTOM" then
            t:SetPoint(edge.."LEFT");t:SetPoint(edge.."RIGHT");t:SetHeight(1)
        else
            t:SetPoint("TOP"..edge);t:SetPoint("BOTTOM"..edge);t:SetWidth(1)
        end
        t:SetColorTexture(unpack(c))
    end
end
local function accent(frame,c)
    local t=frame:CreateTexture(nil,"ARTWORK");t:SetPoint("TOPLEFT",1,-1);t:SetPoint("TOPRIGHT",-1,-1);t:SetHeight(1);t:SetColorTexture(unpack(c or gold))
end
local function section(parent,title)
    local f=CreateFrame("Frame",nil,parent);bg(f,.065,.080,.101);trim(f,{.26,.29,.33});accent(f,bronze)
    f.heading=label(f,"GameFontNormal");f.heading:SetPoint("TOPLEFT",10,-9);f.heading:SetText(title);tint(f.heading,gold)
    f.rule=f:CreateTexture(nil,"ARTWORK");f.rule:SetPoint("TOPLEFT",10,-28);f.rule:SetPoint("TOPRIGHT",-10,-28);f.rule:SetHeight(1);f.rule:SetColorTexture(.28,.24,.17,1)
    f.rows={}
    return f
end
-- Reusable key/value rows, with space for wrapped acquisition/source notes.
local function fact(card,index,key,value,color)
    local row=card.rows[index]
    if not row then
        row=CreateFrame("Frame",nil,card)
        row.key=label(row,"GameFontHighlightSmall");row.key:SetPoint("TOPLEFT",2,-3);row.key:SetPoint("TOPRIGHT",row,"TOP",-3,-3);row.key:SetWordWrap(true);row.key:SetJustifyV("TOP");tint(row.key,muted)
        row.value=label(row,"GameFontHighlight");row.value:SetPoint("TOPLEFT",row,"TOP",3,-2);row.value:SetPoint("TOPRIGHT",-2,-2);row.value:SetJustifyH("RIGHT");row.value:SetJustifyV("TOP");row.value:SetWordWrap(true)
        card.rows[index]=row
    end
    row.key:SetText(key);row.value:SetText(value);tint(row.value,color or ivory)
    row:Show()
    return row
end
local function facts(card,rows)
    local y=33
    for i,v in ipairs(rows) do
        local row=fact(card,i,v[1],v[2],v[3])
        row:ClearAllPoints();row:SetPoint("TOPLEFT",9,-y);row:SetPoint("TOPRIGHT",-9,-y)
        local h=math.max(20,row.key:GetStringHeight()+6,row.value:GetStringHeight()+6)
        row:SetHeight(h);y=y+h
    end
    for i=#rows+1,#card.rows do card.rows[i]:Hide() end
    card:SetHeight(y+8)
    return y+8
end
local function button(parent,text,w,h,fn)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(w,h or 24)
    local normal=b:CreateTexture(nil,"BACKGROUND");normal:SetAllPoints();normal:SetColorTexture(.16,.19,.23,1);b.fill=normal
    local hover=b:CreateTexture(nil,"HIGHLIGHT");hover:SetAllPoints();hover:SetColorTexture(.85,.70,.40,.16)
    local line=b:CreateTexture(nil,"ARTWORK");line:SetPoint("BOTTOMLEFT");line:SetPoint("BOTTOMRIGHT");line:SetHeight(1);line:SetColorTexture(.39,.33,.23,1)
    b:SetNormalFontObject(GameFontHighlightSmall or "GameFontHighlightSmall")
    b:SetDisabledFontObject(GameFontDisableSmall or "GameFontDisableSmall")
    b:SetText(text);b:SetScript("OnClick",fn);return b
end
local function coin(c)
    if c==nil then return "Unknown" end
    local sign=c<0 and "-" or "";c=math.abs(math.floor(c))
    return sign..string.format("%dg %02ds %02dc",math.floor(c/10000),math.floor(c/100)%100,c%100)
end
local function itemTooltip(frame,id)
    frame.itemID=id
    frame:SetScript("OnEnter",function(self)
        if self.itemID and GameTooltip then
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..self.itemID)
            GameTooltip:Show()
        end
    end)
    frame:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
end
local function settings()
    if type(ns.db.settings.craftingUI)~="table" then ns.db.settings.craftingUI={} end
    local s=ns.db.settings.craftingUI
    if type(s.favorites)~="table" then s.favorites={} end
    if s.customCraft==nil then s.customCraft=true end
    if s.autoOpen==nil then s.autoOpen=true end
    -- New default follows the game profession browser; the expanded status view is opt-in.
    if s.recipeListMode~="native" and s.recipeListMode~="status" then s.recipeListMode="native" end
    return s
end
local function finite(v,default,min,max)
    if type(v)~="number" or v~=v then return default end
    return math.max(min,math.min(max,v))
end
function U:Message(text) self.status:SetText(text or "") end
function U:Persist()
    local s=settings()
    local x,y=self.frame:GetCenter()
    local px,py=UIParent:GetCenter()
    local scale=self.frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    if x and y and px and py and scale>0 then s.x=x-px/scale;s.y=y-py/scale end;s.width=self.frame:GetWidth();s.height=self.frame:GetHeight()
end
function U:RefreshProfessionNav()
    if not self.profButtons then return end
    local known=A.KnownProfessions()
    local ctx=A.ProfessionContext()
    if self.session and ctx and ctx.id and ctx.skill and ctx.skill>0 and ctx.linked~=true and ctx.guild~=true and ctx.npc~=true then known[ctx.id]=known[ctx.id] or {rank=ctx.skill,maxRank=ctx.maxSkill} end
    self.known=known
    local n,first=0,nil
    for _,p in ipairs(M.Professions) do
        local b=self.profButtons[p[1]];local k=known[p[1]]
        if k then
            first=first or p[1];n=n+1;b:ClearAllPoints();b:SetPoint("TOPLEFT",8,-32-(n-1)*27);b:SetText(p[2].."  "..k.rank);b:Show()
        else b:Hide() end
    end
    if not known[self.pid] and first and not self.session then self.pid=first;self.selected=nil;self.offset=0 end
    local y=-32-n*27-12
    self.toolsLabel:ClearAllPoints();self.toolsLabel:SetPoint("TOPLEFT",8,y)
    for i,b in ipairs({self.materialButton,self.marketButton,self.levelButton,self.queueButton,self.discoveryButton}) do b:ClearAllPoints();b:SetPoint("TOPLEFT",8,y-23-(i-1)*29) end
end
function U:OpenProfession(pid)
    if self.HideDiscovery then self:HideDiscovery() end
    if self.HideProfit then self:HideProfit() end
    if self.HideQueue then self:HideQueue() end
    if self.HideLeveling then self:HideLeveling() end
    if self.HideMarket then self:HideMarket() end
    if self.HideMaterials then self:HideMaterials() end
    self:CancelScan()
    self.collapsed={};self.pid=pid;self.selected=nil;self.offset=0;self.qty=1;self.suppress=false;self.emptyRetries=0
    self.filter="Learned";self.filterButton:SetText(self.filter)
    self:RefreshList()
    if InCombatLockdown and InCombatLockdown() then self:Message("Cannot open a profession in combat.");return end
    local skill=A.KnownProfessions()[pid]
    local info=A.Call(C_TradeSkillUI,"GetProfessionInfoBySkillLineID",pid)
    local rank=skill and skill.rank
    if not rank or rank<=0 then rank=type(info)=="table" and info.skillLevel end
    if type(rank)~="number" or rank<1 then self:Message("Reference catalog. Select All to browse, or open a learned profession to craft.");return end
    if type(C_TradeSkillUI)=="table" and type(C_TradeSkillUI.OpenTradeSkill)=="function" then
        if type(ProfessionsFrame_LoadUI)=="function" then pcall(ProfessionsFrame_LoadUI) end
        local ok,opened=pcall(C_TradeSkillUI.OpenTradeSkill,pid)
        if not ok or opened==false then self:Message("Open this profession from your spellbook.") end
    else self:Message("Open this profession from your spellbook.") end
end
function U:CancelScan()
    self.scan=nil
    self.live={}
    self.context=nil;self.row=nil
    self.liveRevision=(self.liveRevision or 0)+1
end
function U:BeginScan()
    if not self.session then self:CancelScan();return end
    if self.scan then return end
    local ctx,why=A.ProfessionContext()
    if not ctx then self:CancelScan();self:Message("Waiting for profession data ("..tostring(why)..")");self.delay=.5;return end
    if ctx.id~=self.pid then
        self.collapsed={};self.pid=ctx.id;self.selected=nil;self.offset=0;self.qty=1;self.live={}
        self.filter="Learned";self.filterButton:SetText(self.filter)
    end
    local ids,source=A.RecipeIDs()
    local filtered,seen={},{}
    local native=A.Call(C_TradeSkillUI,"GetFilteredRecipeIDs")
    if type(native)=="table" then for _,id in ipairs(native) do if type(id)=="number" and id>0 then filtered[id]=true end end end
    if not ids then ids={};source="catalog_probe" end
    for _,id in ipairs(ids) do seen[id]=true end
    for id in pairs(filtered) do if not seen[id] then ids[#ids+1]=id;seen[id]=true end end
    -- Probe catalog entries as well when the client enumeration is filtered or empty.
    if source~="all_api" or #ids==0 then
        for _,r in ipairs(ns.Catalog.List(ctx.id)) do if not seen[r.id] then ids[#ids+1]=r.id;seen[r.id]=true end end
    end
    if #ids==0 then self:CancelScan();self:Message("No live recipe IDs available; open Default UI or /cf refresh.");return end
    self.context=ctx
    self.scan={ids=ids,i=1,pid=ctx.id,childID=ctx.childID,source=source,filtered=filtered,live={},read=0,rejected=0,learned=0}
    self:Message("Reading "..#ids.." recipes...")
    self:RefreshList()
end
function U:ScanTick()
    local scan=self.scan
    if not scan then return end
    local ctx=A.ProfessionContext()
    if not self.session or not ctx or ctx.id~=scan.pid or ctx.childID~=scan.childID then
        self:CancelScan();self:RefreshList();if self.session then self.delay=.5 end;return
    end
    for i=scan.i,math.min(scan.i+24,#scan.ids) do
        local r=A.Recipe(scan.ids[i])
        if r then
            scan.read=scan.read+1
            if A.BindRecipe(r,ctx,scan.filtered) then
                scan.live[r.id]=r
                if r.learned==true then scan.learned=scan.learned+1 end
            else scan.rejected=scan.rejected+1 end
        end
    end
    scan.i=scan.i+25
    if scan.i>#scan.ids then
        self.scan=nil;self.context=ctx;self.live=scan.live
        self.liveRevision=(self.liveRevision or 0)+1
        self.scanReport="Scan "..scan.source..": "..#scan.ids.." IDs, "..scan.read.." read, "..scan.rejected.." other/unverified, "..scan.learned.." learned"
        if ns.Inventory then ns.Inventory.ObserveRecipes(ctx,self.live,scan.source) end
        if scan.learned==0 then
            self:Message("No learned recipes detected. /cf refresh to retry; /cf api for scan details.")
            if (self.emptyRetries or 0)<2 then self.emptyRetries=(self.emptyRetries or 0)+1;self.delay=.75 end
        else self.emptyRetries=0;self:Message(self.scanReport) end
        self:RefreshList()
    end
end
function U:RefreshProfession()
    self.emptyRetries=0;self:CancelScan();self.delay=nil
    self:BeginScan();self:RefreshList()
end
function U:RefreshList()
    if not self.frame then return end
    local p
    for _,v in ipairs(M.Professions) do if v[1]==self.pid then p=v[2] end end
    local skill=(self.known or {})[self.pid] or A.Skill(self.pid)
    local ctx=self.context and self.context.id==self.pid and self.context
    local rank=ctx and ctx.skill or skill and skill.rank
    local max=ctx and ctx.maxSkill or skill and skill.maxRank
    if not rank or rank<=0 or not max or max<=0 then rank=nil;max=nil end
    self.rank=rank
    self.heading:SetText(p or (ctx and ctx.name) or ("Profession "..tostring(self.pid)))
    self.skillText:SetText(rank and max and (rank.." / "..max) or "Skill unknown")
    self.progress:SetMinMaxValues(0,math.max(1,max or 1));self.progress:SetValue(rank or 0)
    local rows=M.Rows(self.pid,ctx and self.live or nil)
    local stock
    local bags=A.Bags()
    if bags and type(bags.items)=="table" then
        stock={};for _,item in ipairs(bags.items) do if item.locked==false then stock[item.itemID]=(stock[item.itemID] or 0)+item.count end end
    end
    local active=self.session and ctx~=nil and not self.scan and not self.delay and ctx.linked~=true and ctx.guild~=true and ctx.npc~=true and ctx.guildMember~=true
    local ready,native=0,0
    for _,row in ipairs(rows) do
        row.availability=M.Availability(row,stock,function(id,rid) return ns.Inventory and ns.Inventory.Reserved(id,"recipe:"..M.Key(self.pid,rid)) or 0 end,active)
        if row.availability.state=="ready" then ready=ready+1 elseif row.availability.state=="nativeReady" then native=native+1 end
    end
    self.rows=M.Filter(rows,self.search:GetText(),self.filter,settings().favorites,self.pid,rank,self.sort)
    self.collapsed=self.collapsed or {}
    local nativeStyle=settings().recipeListMode=="native"
    self.displayRows=nativeStyle and M.Group(self.rows,self.collapsed) or M.AvailabilityGroups(self.rows,self.collapsed)
    self.readySummary:SetText(active and stock and (ready.." ready"..(native>0 and ("  •  "..native.." native") or "")) or "Availability not verified")
    tint(self.readySummary,ready>0 and availabilityColors.ready or muted)
    self.offset=math.max(0,math.min(self.offset,math.max(0,#self.displayRows-#self.buttons)))
    self.count:SetText(#self.rows.." recipes")
    for i,b in ipairs(self.buttons) do
        local r=self.displayRows[self.offset+i]
        b.row=r
        if r and r.header then
            local category=r.state and r.name or (r.name:match("([^/]+)$") or r.name):match("^%s*(.-)%s*$")
            b.name:SetText((self.collapsed[r.key] and "+  " or "−  ")..category)
            tint(b.name,r.state and availabilityColors[r.state] or gold);b.value:ClearAllPoints();b.value:SetPoint("RIGHT",-8,0);b.value:SetText(tostring(r.count));tint(b.value,muted);b.selection:SetShown(false)
            b.name:ClearAllPoints();b.name:SetPoint("LEFT",8,0);b.name:SetPoint("RIGHT",-36,0)
            b.icon:Hide();b.iconMount:Hide();b.difficulty:Hide();b.stateBG:Hide();b.headerBG:Show();b.rowBG:Hide();b:Show()
        elseif r then
            local item=r.live and r.live.outputItemID or r.static and r.static.outputItemID
            b.icon:SetTexture(r.live and r.live.icon or item and A.Call(C_Item,"GetItemIconByID",item) or 134400);b.icon:Show()
            local favorite=settings().favorites[M.Key(self.pid,r.id)]
            b.name:SetText((favorite and "* " or "")..r.name)
            local learned=r.live and r.live.learned
            local c=M.Color(r,rank)
            local av=r.availability or {state="unknown",text="Reference"}
            b.name:ClearAllPoints();b.value:ClearAllPoints()
            if nativeStyle then
                -- Native-style single row: difficulty colored name, quantity only when usable.
                tint(b.name,learned==true and (colors[c] or ivory) or muted)
                b.name:SetPoint("LEFT",36,0);b.name:SetPoint("RIGHT",-66,0)
                b.value:SetPoint("RIGHT",-7,0)
                local status=av.state=="ready" and tostring(av.count) or av.state=="nativeReady" and (tostring(av.count).." (UI)") or av.state=="unlearned" and "Unlearned" or av.state=="blocked" and av.text=="Cooldown" and "Cooldown" or ""
                b.value:SetText(status);tint(b.value,availabilityColors[av.state] or muted)
                b.difficulty:Hide();b.stateBG:Hide();b.rowBG:Hide()
            else
                tint(b.name,learned==true and ivory or muted)
                b.name:SetPoint("LEFT",42,7);b.name:SetPoint("RIGHT",-8,7)
                local status=av.state=="nativeReady" and ("Native UI  ·  "..av.count) or av.text
                b.value:SetPoint("BOTTOMRIGHT",-8,5);b.value:SetText(status);tint(b.value,availabilityColors[av.state] or muted)
                b.difficulty:SetText(c and (c:sub(1,1):upper()..c:sub(2)) or "");tint(b.difficulty,colors[c] or muted)
                b.difficulty:Show();b.stateBG:Show();b.rowBG:Show()
            end
            b.headerBG:Hide();b.iconMount:Show()
            b.selection:SetShown(r.id==self.selected)
            b:Show()
        else b:Hide() end
    end
    local chosen
    for _,r in ipairs(self.rows) do if r.id==self.selected then chosen=r;break end end
    if not chosen then chosen=self.rows[1];self.selected=chosen and chosen.id;self.qty=1 end
    for _,b in ipairs(self.buttons) do if b.row then b.selection:SetShown(not b.row.header and b.row.id==self.selected) end end
    self:Details(chosen)
end
function U:Details(row)
    local changed=(self.detailRecipeID~=(row and row.id) or self.detailProfession~=self.pid)
    self.detailRecipeID=row and row.id;self.detailProfession=self.pid
    if changed and self.detailScroll and self.detailScroll.SetVerticalScroll then self.detailScroll:SetVerticalScroll(0) end
    self.row=row
    self.title:SetText(row and row.name or self.scan and "Loading recipes..." or "No recipes selected")
    local favorite=row and settings().favorites[M.Key(self.pid,row.id)]
    self.favorite:SetText(favorite and "Favorited" or "Favorite")
    self.favoriteMark:SetColorTexture(favorite and .85 or .30,favorite and .70 or .33,favorite and .40 or .37,1)
    self.favorite:SetEnabled(row~=nil)
    self.queueAdd:SetEnabled(row~=nil and row.live~=nil and row.live.learned==true and row.live.schematicComplete==true)
    if self.queueQty.SetEnabled then self.queueQty:SetEnabled(row~=nil) end
    self.max=0
    local bag=A.Bags()
    local counts=bag and bag.counts
    local live=row and row.live
    local output=live and live.outputItemID or row and row.static and row.static.outputItemID
    itemTooltip(self.output,output)
    self.icon:SetTexture(output and (A.Call(C_Item,"GetItemIconByID",output) or 134400) or live and live.icon or 134400)
    self.recipeMeta:SetText(row and (live and live.learned==true and "Learned recipe" or live and live.learned==false and "Not learned" or "Reference recipe") or "Select a recipe")
    tint(self.recipeMeta,row and live and live.learned==true and colors.green or muted)
    self.recipeFacts:SetShown(row~=nil);self.marketFacts:SetShown(row~=nil);self.reagentCard:SetShown(row~=nil)
    self.emptyDetail:SetShown(row==nil)
    if row then
        local slots,source=M.Reagents(row)
        local st=row.static
        local info={}
        local c=M.Color(row,self.rank)
        if c then info[#info+1]={"Difficulty",c:sub(1,1):upper()..c:sub(2),colors[c]} end
        if st then
            local function threshold(v,color) return "|cFF"..color..tostring(v or "—").."|r" end
            info[#info+1]={"Skill (green est.)",threshold(st.yellow,"E9C34F").."  /  "..threshold(st.green,"75BF7E").."  /  "..threshold(st.gray,"969FA9")}
            if st.learnSkillHint then info[#info+1]={"Learning skill (hint)",tostring(st.learnSkillHint)} end
            if st.sourceHints and #st.sourceHints>0 then info[#info+1]={"Source",table.concat(st.sourceHints,", ")} end
            if st.tools and #st.tools>0 then info[#info+1]={"Tools",table.concat(st.tools,", ")} end
            if st.station then info[#info+1]={"Station",tostring(st.station)} end
        end
        if live and live.quantityMin then
            local lo,hi=live.quantityMin,live.quantityMax or live.quantityMin
            info[#info+1]={"Output per craft",lo==hi and tostring(lo) or (lo.."–"..hi)}
        end
        if live and live.disabledReason and live.disabledReason~="" then info[#info+1]={"Availability",live.disabledReason,{.95,.60,.39}} end
        if #info==0 then info[1]={"Recipe data","Not available",muted} end
        local h1=facts(self.recipeFacts,info)
        local available=counts
        if ns.Inventory then available=ns.Inventory.LiveCraftCounts(bag,"recipe:"..M.Key(self.pid,row.id)) end
        self.max=M.MaxCraft(live,available)
        if not self.session or self.scan or self.delay or not self.context or self.context.id~=self.pid or not live or live.learned~=true then self.max=0 end
        self.qty=math.max(1,math.min(self.qty or 1,math.max(1,self.max)))
        local cost,value,cash=M.Price(row,available,self.qty)
        local market={}
        if cost==nil and value==nil and cash==nil then
            market[1]={"No price estimates","Scan AH in Market",muted}
        else
            market[1]={"Material value",coin(cost),cost and ivory or muted}
            market[2]={"Additional cash",coin(cash),cash and ivory or muted}
            market[3]={"AH asking value",coin(value),value and ivory or muted}
            if value and ns.Pricing then market[#market+1]={"After AH cut (est.)",coin(ns.Pricing.Net(value,ns.Pricing.Cut()))} end
            market[#market+1]={"Price details","See Market",muted}
        end
        -- Keep required materials visible before secondary price estimates.
        self.reagentCard:ClearAllPoints();self.reagentCard:SetPoint("TOPLEFT",self.recipeFacts,"BOTTOMLEFT",0,-9);self.reagentCard:SetPoint("TOPRIGHT",self.recipeFacts,"BOTTOMRIGHT",0,-9)
        self.reagentCard.heading:SetText("REAGENTS  /  IN BAGS")
        self.reagentNote:SetText(source=="live" and "Owned / Required   •   Current craft quantity" or "Reference ingredients   •   Verify in game")
        local y=52
        for i,slot in ipairs(slots) do
            local btn=self.reagents[i]
            if not btn then
                btn=CreateFrame("Button",nil,self.reagentChild)
                bg(btn,.105,.127,.158);trim(btn,{.25,.28,.32})
                local hover=btn:CreateTexture(nil,"HIGHLIGHT");hover:SetAllPoints();hover:SetColorTexture(.85,.70,.40,.10)
                local mount=CreateFrame("Frame",nil,btn);mount:SetSize(32,32);mount:SetPoint("LEFT",6,0);bg(mount,.035,.041,.052);trim(mount,bronze)
                btn.icon=mount:CreateTexture(nil,"ARTWORK");btn.icon:SetPoint("TOPLEFT",2,-2);btn.icon:SetPoint("BOTTOMRIGHT",-2,2);btn.icon:SetTexCoord(.07,.93,.07,.93)
                btn.name=label(btn);btn.name:SetPoint("LEFT",44,0);btn.name:SetPoint("RIGHT",-84,0);btn.name:SetWordWrap(true);tint(btn.name,ivory)
                btn.count=label(btn,"GameFontNormal");btn.count:SetPoint("RIGHT",-8,0);btn.count:SetJustifyH("RIGHT")
                self.reagents[i]=btn
            end
            local names={}
            for _,o in ipairs(slot.options or {}) do names[#names+1]=o.itemID and M.ItemName(o.itemID) or ("Currency "..tostring(o.currencyID or "?")) end
            local one=slot.options and #slot.options==1 and slot.options[1].itemID
            local need=(slot.quantity or 0)*self.qty
            local have=one and counts and (counts[one] or 0)
            btn:ClearAllPoints();btn:SetPoint("TOPLEFT",8,-y);btn:SetPoint("TOPRIGHT",-8,-y)
            btn.icon:SetTexture(one and A.Call(C_Item,"GetItemIconByID",one) or 134400)
            btn.name:SetText((slot.required==false and "Optional: " or "")..(#names>0 and table.concat(names," / ") or "Unknown reagent"))
            btn.count:SetText((have~=nil and tostring(have) or "—").." / "..need)
            tint(btn.count,have and have>=need and colors.green or have and {.96,.40,.39} or muted)
            local height=math.max(38,btn.name:GetStringHeight()+12)
            btn:SetHeight(height)
            itemTooltip(btn,one)
            if one and ns.Inventory then
                btn:SetScript("OnEnter",function(b)
                    if not GameTooltip then return end
                    GameTooltip:SetOwner(b,"ANCHOR_RIGHT");pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..one)
                    for _,src in ipairs(ns.Inventory.Sources(one)) do GameTooltip:AddLine(src.label..": "..tostring(src.count or "?").." ("..src.state..")",.85,.8,.65) end
                    local reserved=ns.Inventory.Reserved(one);if reserved>0 then GameTooltip:AddLine("Reserved: "..reserved,1,.75,.25) end
                    GameTooltip:Show()
                end)
            end
            btn:Show();y=y+height+4
        end
        for i=#slots+1,#self.reagents do self.reagents[i]:Hide() end
        self.noReagents:SetShown(#slots==0)
        if #slots==0 then y=y+25 end
        self.reagentCard:SetHeight(y+5)
        self.marketFacts:ClearAllPoints();self.marketFacts:SetPoint("TOPLEFT",self.reagentCard,"BOTTOMLEFT",0,-9);self.marketFacts:SetPoint("TOPRIGHT",self.reagentCard,"BOTTOMRIGHT",0,-9)
        local h2=facts(self.marketFacts,market)
        self.infoChild:SetHeight(h1+h2+y+31)
    else
        for _,btn in ipairs(self.reagents) do btn:Hide() end
        self.infoChild:SetHeight(95)
    end
    self.quantity:SetText(tostring(self.qty or 1))
    self.quantityStatus:SetText("Available crafts: "..self.max)
    tint(self.quantityStatus,self.max>0 and colors.green or muted)
    local enabled=self.max>0 and settings().customCraft==true and (not InCombatLockdown or not InCombatLockdown()) and not (ns.Queue and (ns.Queue.run or ns.Queue.pending))
    self.craft:SetEnabled(enabled);self.craftAll:SetEnabled(enabled)
    self.minus:SetEnabled(row~=nil and self.qty>1);self.plus:SetEnabled(self.qty<self.max);self.maxButton:SetEnabled(self.max>0)
    self.qa:SetText(settings().customCraft and "Direct craft: ON" or "Direct craft: OFF")
end
function U:Craft(all)
    if not self.row or not self.session or self.scan or self.delay then return end
    if ns.Queue and (ns.Queue.run or ns.Queue.pending) then self:Message("A queued craft is active.");return end
    local ok,why=A.RequestCraft(self.row.id,all and self.max or self.qty,self.pid,settings().customCraft==true)
    self:Message(ok and "Craft requested; check game cast and inventory." or tostring(why))
end
function U:Build()
    if self.frame then return end
    local s=settings()
    local f=CreateFrame("Frame","CraftForthWindow",UIParent,"BackdropTemplate")
    self.frame=f
    f:SetSize(finite(s.width,1080,900,1500),finite(s.height,690,600,1000))
    f:SetPoint("CENTER",UIParent,"CENTER",finite(s.x,0,-2000,2000),finite(s.y,0,-2000,2000))
    f:SetScale(finite(s.scale,1,.75,1.5));f:SetClampedToScreen(true);f:SetMovable(true);f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(900,600,1500,1000) elseif f.SetMinResize then f:SetMinResize(900,600) end
    f:SetFrameStrata("DIALOG");f:EnableMouse(true);bg(f,.075,.09,.11,1)
    if f.SetBackdrop then f:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12});f:SetBackdropBorderColor(.34,.30,.23,1) end
    f:Hide()
    local header=CreateFrame("Frame",nil,f);header:SetPoint("TOPLEFT",8,-5);header:SetPoint("TOPRIGHT",-250,-5);header:SetHeight(32)
    header:EnableMouse(true);header:RegisterForDrag("LeftButton");header:SetScript("OnDragStart",function() f:StartMoving() end)
    header:SetScript("OnDragStop",function() f:StopMovingOrSizing();self:Persist() end)
    local emblem=header:CreateTexture(nil,"ARTWORK");emblem:SetSize(26,26);emblem:SetPoint("LEFT",6,0);emblem:SetTexture("Interface\\AddOns\\CraftForth\\Media\\Icon")
    local logo=label(header,"GameFontNormalLarge");logo:SetPoint("LEFT",emblem,"RIGHT",7,0);logo:SetText("CraftForth  |  "..ns.version);tint(logo,gold)
    local close=button(f,"X",28,25,function() self:Close() end);close:SetPoint("TOPRIGHT",-10,-8)
    local native=button(f,"Default UI",95,25,function() self:Native() end);native:SetPoint("RIGHT",close,"LEFT",-6,0)
    local auto=button(f,s.autoOpen==false and "Replace: OFF" or "Replace: ON",105,25,function(b) s.autoOpen=s.autoOpen==false;b:SetText(s.autoOpen and "Replace: ON" or "Replace: OFF");if not s.autoOpen then self:Native() else self.suppress=false;self:ClaimNative() end end)
    auto:SetPoint("RIGHT",native,"LEFT",-6,0)
    local left=CreateFrame("Frame",nil,f);left:SetPoint("TOPLEFT",12,-45);left:SetPoint("BOTTOMLEFT",12,40);left:SetWidth(168);bg(left,.09,.11,.14)
    local list=CreateFrame("Frame",nil,f);list:SetPoint("TOPLEFT",left,"TOPRIGHT",8,0);list:SetPoint("BOTTOMRIGHT",f,"BOTTOM",35,40);bg(list,.10,.12,.15)
    local right=CreateFrame("Frame",nil,f);right:SetPoint("TOPLEFT",list,"TOPRIGHT",8,0);right:SetPoint("BOTTOMRIGHT",-12,40);bg(right,.11,.13,.16)
    self.pid=171;self.live={};self.offset=0;self.qty=1;self.filter="Learned";self.sort="Name";self.buttons={};self.reagents={}
    local nav=label(left,"GameFontNormal");nav:SetPoint("TOPLEFT",8,-8);nav:SetText("MY PROFESSIONS");tint(nav,gold)
    self.profButtons={}
    for i,p in ipairs(M.Professions) do
        local id,name=p[1],p[2]
        local b=button(left,name,144,25,function() self:OpenProfession(id) end)
        b:SetPoint("TOPLEFT",8,-30-(i-1)*26);self.profButtons[id]=b
    end
    self.materialButton=button(left,"Materials",144,25,function() if self.materials and self.materials:IsShown() then self:HideMaterials() else self:ShowMaterials() end end)
    self.materialButton:SetPoint("TOPLEFT",8,-270)
    self.marketButton=button(left,"Market",144,25,function() self:ShowMarket() end);self.marketButton:SetPoint("TOPLEFT",8,-297)
    self.levelButton=button(left,"Leveling",144,25,function() self:ShowLeveling() end);self.levelButton:SetPoint("TOPLEFT",8,-324)
    self.queueButton=button(left,"Queue / Shopping",144,25,function() self:ShowQueue("Queue") end);self.queueButton:SetPoint("TOPLEFT",8,-351)
    self.discoveryButton=button(left,"Collection / World",144,25,function() self:ShowDiscovery("Collection") end);self.discoveryButton:SetPoint("TOPLEFT",8,-378)
    self.toolsLabel=label(left,"GameFontNormalSmall");self.toolsLabel:SetText("WORKSPACE");tint(self.toolsLabel,gold)
    self.recipeListPanel=list;self.recipeDetailPanel=right

    self.heading=label(list,"GameFontNormalLarge");self.heading:SetPoint("TOPLEFT",8,-8);tint(self.heading,gold)
    self.skillText=label(list,"GameFontHighlightSmall");self.skillText:SetPoint("TOPRIGHT",-8,-12)
    self.progress=CreateFrame("StatusBar",nil,list);self.progress:SetPoint("TOPLEFT",8,-30);self.progress:SetPoint("TOPRIGHT",-8,-30);self.progress:SetHeight(8);self.progress:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar");self.progress:SetStatusBarColor(unpack(gold));bg(self.progress,.22,.24,.27)
    self.search=CreateFrame("EditBox",nil,list,"InputBoxTemplate");self.search:SetAutoFocus(false);self.search:SetHeight(24);self.search:SetPoint("TOPLEFT",10,-48);self.search:SetPoint("TOPRIGHT",-10,-48);self.search:SetMaxLetters(100)
    self.search:SetScript("OnTextChanged",function() if self.count then self.offset=0;self:RefreshList() end end)
    self.search:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    local filter=button(list,"Learned",84,24,function(b)
        local i=1;for k,v in ipairs(filters) do if v==self.filter then i=k end end
        self.filter=filters[i%#filters+1];b:SetText(self.filter=="Craftable" and "Can make" or self.filter);self.offset=0;self:RefreshList()
    end);filter:SetPoint("TOPLEFT",6,-78);self.filterButton=filter
    local sort=button(list,"Name",78,24,function(b)
        local i=1;for k,v in ipairs(sorts) do if v==self.sort then i=k end end
        self.sort=sorts[i%#sorts+1];b:SetText(self.sort);self:RefreshList()
    end);sort:SetPoint("LEFT",filter,"RIGHT",4,0)
    local group=button(list,s.recipeListMode=="native" and "Classic list" or "By status",86,24,function(b)
        s.recipeListMode=s.recipeListMode=="native" and "status" or "native";b:SetText(s.recipeListMode=="native" and "Classic list" or "By status");self.offset=0;self:Layout()
    end);group:SetPoint("LEFT",sort,"RIGHT",4,0);self.groupButton=group
    self.readySummary=label(list,"GameFontHighlightSmall");self.readySummary:SetPoint("TOPLEFT",10,-111);self.readySummary:SetPoint("TOPRIGHT",-10,-111);self.readySummary:SetWordWrap(false)
    self.count=label(list,"GameFontHighlightSmall");self.count:SetPoint("BOTTOMLEFT",8,9)
    local prev=button(list,"<",28,21,function() self.offset=math.max(0,self.offset-#self.buttons);self:RefreshList() end);prev:SetPoint("BOTTOMRIGHT",-40,5)
    local nextb=button(list,">",28,21,function() self.offset=self.offset+#self.buttons;self:RefreshList() end);nextb:SetPoint("BOTTOMRIGHT",-8,5)
    local area=CreateFrame("Frame",nil,list);area:SetPoint("TOPLEFT",5,-132);area:SetPoint("BOTTOMRIGHT",-5,32);area:EnableMouseWheel(true)
    area:SetScript("OnMouseWheel",function(_,delta) self.offset=self.offset-delta*3;self:RefreshList() end)
    self.area=area
    -- Premium recipe header, anchored controls and one scrollable content region.
    trim(right,{.31,.28,.23})
    local headerCard=CreateFrame("Frame",nil,right);headerCard:SetPoint("TOPLEFT",7,-7);headerCard:SetPoint("TOPRIGHT",-7,-7);headerCard:SetHeight(116);bg(headerCard,.072,.087,.111);trim(headerCard,bronze);accent(headerCard,gold)
    self.output=CreateFrame("Button",nil,headerCard);self.output:SetSize(52,52);self.output:SetPoint("TOPLEFT",10,-11);bg(self.output,.025,.031,.041);trim(self.output,gold)
    self.icon=self.output:CreateTexture(nil,"ARTWORK");self.icon:SetPoint("TOPLEFT",3,-3);self.icon:SetPoint("BOTTOMRIGHT",-3,3);self.icon:SetTexCoord(.06,.94,.06,.94)
    self.title=label(headerCard,"GameFontNormalLarge");self.title:SetPoint("TOPLEFT",self.output,"TOPRIGHT",10,-2);self.title:SetPoint("TOPRIGHT",-10,-13);self.title:SetWordWrap(true);if self.title.SetMaxLines then self.title:SetMaxLines(2) end;tint(self.title,gold)
    self.recipeMeta=label(headerCard,"GameFontHighlightSmall");self.recipeMeta:SetPoint("BOTTOMLEFT",self.output,"BOTTOMRIGHT",10,0);self.recipeMeta:SetPoint("RIGHT",-10,0);self.recipeMeta:SetWordWrap(false);tint(self.recipeMeta,muted)
    self.favorite=button(headerCard,"Favorite",105,25,function()
        if not self.row then return end
        local k=M.Key(self.pid,self.row.id);s.favorites[k]=not s.favorites[k] or nil;self:RefreshList()
    end);self.favorite:SetPoint("BOTTOMLEFT",10,10);trim(self.favorite,{.30,.33,.37});self.favoriteMark=self.favorite:CreateTexture(nil,"ARTWORK");self.favoriteMark:SetPoint("TOPLEFT",1,-1);self.favoriteMark:SetPoint("TOPRIGHT",-1,-1);self.favoriteMark:SetHeight(2);self.favoriteMark:SetColorTexture(.30,.33,.37,1)
    self.queueQty=CreateFrame("EditBox",nil,headerCard,"InputBoxTemplate");self.queueQty:SetSize(44,25);self.queueQty:SetAutoFocus(false);self.queueQty:SetNumeric(true);self.queueQty:SetMaxLetters(5);self.queueQty:SetText("1");self.queueQty:SetPoint("LEFT",self.favorite,"RIGHT",12,0)
    local qlabel=label(headerCard,"GameFontHighlightSmall");qlabel:SetPoint("BOTTOMLEFT",self.queueQty,"TOPLEFT",0,1);qlabel:SetText("Queue qty");tint(qlabel,muted)
    self.queueQty:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    self.queueAdd=button(headerCard,"Add to queue",106,25,function() self:QueueAddSelected() end);self.queueAdd:SetPoint("LEFT",self.queueQty,"RIGHT",8,0);trim(self.queueAdd,gold);accent(self.queueAdd,gold)
    local infoScroll=CreateFrame("ScrollFrame",nil,right,"UIPanelScrollFrameTemplate");infoScroll:SetPoint("TOPLEFT",9,-131);infoScroll:SetPoint("BOTTOMRIGHT",-28,119);self.detailScroll=infoScroll
    local infoChild=CreateFrame("Frame",nil,infoScroll);infoChild:SetSize(200,95);infoScroll:SetScrollChild(infoChild);self.infoChild=infoChild
    self.recipeFacts=section(infoChild,"RECIPE DETAILS");self.recipeFacts:SetPoint("TOPLEFT");self.recipeFacts:SetPoint("TOPRIGHT")
    self.marketFacts=section(infoChild,"MARKET ESTIMATES")
    self.reagentCard=section(infoChild,"REAGENTS  /  IN BAGS")
    self.reagentChild=self.reagentCard
    self.reagentNote=label(self.reagentCard,"GameFontHighlightSmall");self.reagentNote:SetPoint("TOPLEFT",10,-34);self.reagentNote:SetPoint("TOPRIGHT",-10,-34);self.reagentNote:SetWordWrap(false);tint(self.reagentNote,muted)
    self.noReagents=label(self.reagentCard,"GameFontHighlightSmall");self.noReagents:SetPoint("TOPLEFT",10,-54);self.noReagents:SetText("No verified reagent list");tint(self.noReagents,muted)
    self.emptyDetail=label(infoChild,"GameFontHighlight");self.emptyDetail:SetPoint("TOPLEFT",10,-10);self.emptyDetail:SetPoint("TOPRIGHT",-10,-10);self.emptyDetail:SetText("Open a learned profession or browse the reference catalog.");self.emptyDetail:SetWordWrap(true);tint(self.emptyDetail,muted)
    local footer=CreateFrame("Frame",nil,right);footer:SetPoint("BOTTOMLEFT",7,7);footer:SetPoint("BOTTOMRIGHT",-7,7);footer:SetHeight(104);bg(footer,.071,.086,.109);trim(footer,bronze);accent(footer,bronze)
    local qtyLabel=label(footer,"GameFontHighlightSmall");qtyLabel:SetPoint("TOPLEFT",10,-8);self.quantityStatus=qtyLabel
    local minus=button(footer,"-",28,24,function() self.qty=math.max(1,self.qty-1);self:Details(self.row) end);minus:SetPoint("TOPLEFT",10,-28);self.minus=minus
    self.quantity=label(footer,"GameFontNormal");self.quantity:SetPoint("LEFT",minus,"RIGHT",8,0);self.quantity:SetWidth(40);self.quantity:SetJustifyH("CENTER")
    self.plus=button(footer,"+",28,24,function() self.qty=math.min(self.max,self.qty+1);self:Details(self.row) end);self.plus:SetPoint("LEFT",self.quantity,"RIGHT",3,0)
    self.maxButton=button(footer,"Max",48,24,function() self.qty=math.max(1,self.max);self:Details(self.row) end);self.maxButton:SetPoint("LEFT",self.plus,"RIGHT",4,0)
    self.craft=button(footer,"Craft",82,26,function() self:Craft(false) end);self.craft:SetPoint("TOPLEFT",10,-63);trim(self.craft,gold);accent(self.craft,gold)
    self.craftAll=button(footer,"Craft All",90,26,function() self:Craft(true) end);self.craftAll:SetPoint("LEFT",self.craft,"RIGHT",5,0);trim(self.craftAll,bronze)
    self.qa=button(footer,"Direct craft: ON",120,24,function()
        s.customCraft=not s.customCraft;self:Details(self.row)
        self:Message(s.customCraft and "Direct crafting enabled. Use Default UI for unsupported recipes." or "Direct crafting disabled.")
    end);self.qa:SetPoint("TOPRIGHT",-9,-28)
    self.status=label(f,"GameFontHighlightSmall");self.status:SetPoint("BOTTOMLEFT",12,13);self.status:SetPoint("RIGHT",-30,0);self.status:SetWordWrap(false)
    local grip=CreateFrame("Button",nil,f);grip:SetSize(20,20);grip:SetPoint("BOTTOMRIGHT",-2,2)
    local gt=grip:CreateTexture(nil,"ARTWORK");gt:SetAllPoints();gt:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetScript("OnMouseDown",function() f:StartSizing("BOTTOMRIGHT") end);grip:SetScript("OnMouseUp",function() f:StopMovingOrSizing();self:Persist() end)
    function self:Layout()
        local nativeStyle=settings().recipeListMode=="native"
        local stride=nativeStyle and 29 or 43
        self.groupButton:SetText(nativeStyle and "Classic list" or "By status")
        local n=math.max(1,math.floor(area:GetHeight()/stride))
        self.buttons=self.buttons or {}
        for i=1,n do
            local b=self.buttons[i] or (self.rowPool and self.rowPool[i])
            if b then self.buttons[i]=b;if self.rowPool then self.rowPool[i]=nil end end
            if not b then
                b=CreateFrame("Button",nil,area);b:SetHeight(40)
                b.rowBG=bg(b,.12,.15,.19);b.headerBG=b:CreateTexture(nil,"BACKGROUND",nil,1);b.headerBG:SetAllPoints();b.headerBG:SetColorTexture(.075,.09,.12,1)
                b.selection=b:CreateTexture(nil,"BACKGROUND",nil,2);b.selection:SetAllPoints();b.selection:SetColorTexture(.28,.23,.15,1)
                local hover=b:CreateTexture(nil,"HIGHLIGHT");hover:SetAllPoints();hover:SetColorTexture(.85,.70,.40,.10)
                b.iconMount=CreateFrame("Frame",nil,b);b.iconMount:SetSize(32,32);b.iconMount:SetPoint("LEFT",5,0);bg(b.iconMount,.035,.04,.05);trim(b.iconMount,bronze)
                b.icon=b.iconMount:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",2,-2);b.icon:SetPoint("BOTTOMRIGHT",-2,2);b.icon:SetTexCoord(.06,.94,.06,.94)
                b.name=label(b,"GameFontHighlight");b.name:SetWordWrap(false)
                b.value=label(b,"GameFontHighlightSmall");b.value:SetJustifyH("RIGHT")
                b.difficulty=label(b,"GameFontHighlightSmall");b.difficulty:SetPoint("BOTTOMLEFT",42,5)
                b.stateBG=b:CreateTexture(nil,"ARTWORK");b.stateBG:SetPoint("BOTTOMLEFT",1,1);b.stateBG:SetPoint("BOTTOMRIGHT",-1,1);b.stateBG:SetHeight(1);b.stateBG:SetColorTexture(.28,.31,.35,1)
                b:SetScript("OnClick",function(btn) if btn.row then if btn.row.header then self.collapsed[btn.row.key]=not self.collapsed[btn.row.key] else self.selected=btn.row.id;self.qty=1 end;self:RefreshList() end end)
                b:SetScript("OnEnter",function(btn) if btn.row and GameTooltip then
                    local id=btn.row.live and btn.row.live.outputItemID or btn.row.static and btn.row.static.outputItemID
                    if not btn.row.header then
                        GameTooltip:SetOwner(btn,"ANCHOR_RIGHT")
                        if id then pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..id) elseif GameTooltip.SetText then GameTooltip:SetText(btn.row.name) end
                        local av=btn.row.availability
                        if av and GameTooltip.AddLine then GameTooltip:AddLine(av.state=="nativeReady" and ("Native UI: "..av.count.." available") or av.text,unpack(availabilityColors[av.state] or muted)) end
                        GameTooltip:Show()
                    end
                end end);b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
                self.buttons[i]=b
            end
            b:SetHeight(stride-2);b.iconMount:SetSize(nativeStyle and 24 or 32,nativeStyle and 24 or 32)
            b:ClearAllPoints();b:SetPoint("TOPLEFT",0,-(i-1)*stride);b:SetPoint("TOPRIGHT",0,-(i-1)*stride)
        end
        for i=#self.buttons,n+1,-1 do self.buttons[i]:Hide();self.rowPool=self.rowPool or {};self.rowPool[i]=self.buttons[i];self.buttons[i]=nil end
        infoChild:SetWidth(math.max(100,infoScroll:GetWidth()))
        self:RefreshList()
    end
    f:SetScript("OnSizeChanged",function() if f:IsShown() then self:Layout() end end)
    f:SetScript("OnShow",function() self:Layout() end)
    f:SetScript("OnHide",function()
        if GameTooltip then GameTooltip:Hide() end
        if not self.intentionalHide and not self.mapHidden and not self.combatHidden and self.nativeState then self:Close() end
    end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"CraftForthWindow") end
    self:RefreshProfessionNav()
    self:Message("Select a learned profession to begin.")
end
function U:Show()
    self:Build()
    if (InCombatLockdown and InCombatLockdown()) or (WorldMapFrame and WorldMapFrame:IsShown()) then return end
    self.suppress=false;self.bookBypass=nil;self:RefreshProfessionNav();self.frame:Show()
    if self.session then self:BeginScan();if settings().autoOpen~=false then self:ClaimNative() end end
end
function U:Toggle()
    self:Build()
    if self.frame:IsShown() then self:Close() else self:Show() end
end
function U:Start()
    if self.started then return end
    self.started=true
    self:Build()
    if self.StartMinimap then self:StartMinimap() end
    local timer=CreateFrame("Frame")
    timer:SetScript("OnUpdate",function(_,elapsed)
        self.nativeCheck=(self.nativeCheck or 0)-elapsed
        if self.nativeCheck<=0 then self.nativeCheck=.25;if self.NativeTick then self:NativeTick() end end
        if not self.frame:IsShown() then return end
        if InCombatLockdown and InCombatLockdown() then self.combatHidden=true;self.frame:Hide();return end
        if WorldMapFrame and WorldMapFrame:IsShown() then self.mapHidden=true;self.frame:Hide();return end
        if self.delay and not self.scan then self.delay=self.delay-elapsed;if self.delay<=0 then self.delay=nil;self:BeginScan();self:RefreshList() end end
        if ns.Pricing and self.priceRevision~=ns.Pricing.revision then
            self.priceRevision=ns.Pricing.revision
            if self.marketPanel and self.marketPanel:IsShown() then self:RefreshMarket() elseif not self.scan then self.detailDirty=true end
        end
        if ns.Inventory and self.inventoryRevision~=ns.Inventory.revision then
            self.inventoryRevision=ns.Inventory.revision
            if self.materials and self.materials:IsShown() then self:RefreshMaterials() end
            if not self.scan then self.listDirty=true end
        end
        if self.scan then self:ScanTick() elseif self.listDirty then self.listDirty=false;self.detailDirty=false;self:RefreshList() elseif self.detailDirty then self.detailDirty=false;self:Details(self.row) end
        if self.LevelingTick then self:LevelingTick(elapsed) end
        if self.ProfitTick then self:ProfitTick(elapsed) end
        if self.DiscoveryTick then self:DiscoveryTick(elapsed) end
        if self.queuePanel and self.queuePanel:IsShown() and (self.queueRevision~=ns.Queue.revision or self.queuePriceRevision~=ns.Pricing.revision) then self:RefreshQueue() end
    end)
    local function mapHook()
        if self.mapHooked or not WorldMapFrame or not WorldMapFrame.HookScript then return end
        self.mapHooked=true
        WorldMapFrame:HookScript("OnShow",function() if self.frame:IsShown() then self.mapHidden=true;self.frame:Hide() end end)
        WorldMapFrame:HookScript("OnHide",function() if self.mapHidden then self.mapHidden=false;if not self.suppress then self:Show() end end end)
    end
    mapHook()
    table.insert(A.listeners,function(event)
        mapHook()
        if event=="PLAYER_LOGIN" or event=="SKILL_LINES_CHANGED" or event=="TRADE_SKILL_SHOW" then self:RefreshProfessionNav() end
        if event=="PLAYER_LOGIN" and self.StartMinimap then self:StartMinimap() end
        if event=="PLAYER_REGEN_DISABLED" then
            if self.frame:IsShown() then self.combatHidden=true;self.frame:Hide() end
            return
        elseif event=="PLAYER_REGEN_ENABLED" then
            if self.nativeRestorePending then self:RestoreNative() end
            if self.combatHidden then self.combatHidden=false;if not self.suppress then if WorldMapFrame and WorldMapFrame:IsShown() then self.mapHidden=true else self:Show() end end end
            return
        end
        if event=="PLAYER_LOGOUT" then self:RestoreNative();return end
        if event=="TRADE_SKILL_SHOW" then
            self.session=true;self.suppress=false;self.emptyRetries=0
            self:CancelScan();self.filter="Learned";self.filterButton:SetText(self.filter);self.search:SetText("")
            if self.HideDiscovery then self:HideDiscovery() end
            if self.HideProfit then self:HideProfit() end
            if self.HideQueue then self:HideQueue() end
            if self.HideLeveling then self:HideLeveling() end
            if self.HideMarket then self:HideMarket() end
            if self.HideMaterials then self:HideMaterials() end
            if settings().autoOpen~=false then self:Show() else self:RestoreNative() end
            if not self.scan and self.frame:IsShown() then self.delay=.25 end
        elseif event=="TRADE_SKILL_CLOSE" then
            self.session=false;self.bookBypass=nil;self.delay=nil;self:RestoreNative();self:CancelScan();self.intentionalHide=true;self.frame:Hide();self.intentionalHide=nil;self.mapHidden=false;self.combatHidden=false
        elseif event=="TRADE_SKILL_DATA_SOURCE_CHANGING" then
            self:CancelScan();if self.frame:IsShown() then self:RefreshList() end
        elseif event=="TRADE_SKILL_LIST_UPDATE" or event=="TRADE_SKILL_DATA_SOURCE_CHANGED" or event=="NEW_RECIPE_LEARNED" or event=="SKILL_LINES_CHANGED" or event=="BAG_UPDATE_DELAYED" then
            if self.session and self.frame:IsShown() then
                if not self.scan and not self.delay then self.delay=.25 end
                self.craft:SetEnabled(false);self.craftAll:SetEnabled(false)
            end
        elseif event=="ITEM_DATA_LOAD_RESULT" and self.frame:IsShown() and not self.scan then self.detailDirty=true end
    end)
end
