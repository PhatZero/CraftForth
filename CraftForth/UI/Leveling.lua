local _,ns=...
local U,L,I,P,A,M=ns.UI,ns.Leveling,ns.Inventory,ns.Pricing,ns.API,ns.CraftingModel
local function label(p,t) local f=p:CreateFontString(nil,"OVERLAY",t or "GameFontHighlightSmall");f:SetJustifyH("LEFT");return f end
local function button(p,t,w,fn) local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate");b:SetSize(w,24);b:SetText(t);b:SetScript("OnClick",fn);return b end
local function money(n) if n==nil then return "Unknown" end;local sign=n<0 and "-" or "";n=math.abs(math.floor(n));return sign..string.format("%dg %02ds %02dc",math.floor(n/10000),math.floor(n/100)%100,n%100) end
local function sorted(t) local ids={};for k in pairs(t or {}) do ids[#ids+1]=k end;table.sort(ids);return ids end
local function own(ctx) return ctx and ctx.linked~=true and ctx.guild~=true and ctx.npc~=true and ctx.guildMember~=true end
local function prefs(pid)
    local c=I.character
    if not c then return nil end
    if type(c.leveling)~="table" then c.leveling={} end
    if type(c.leveling[pid])~="table" then c.leveling[pid]={target=300,mode="Cheapest",buffer=10,future=true,orangeOnly=false} end
    return c.leveling[pid]
end
function U:BuildLeveling()
    if self.levelPanel then return end
    local p=CreateFrame("Frame",nil,self.frame);self.levelPanel=p
    p:SetPoint("TOPLEFT",self.recipeListPanel,"TOPLEFT");p:SetPoint("BOTTOMRIGHT",self.recipeDetailPanel,"BOTTOMRIGHT")
    local bg=p:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.10,.12,.15,1)
    self.levelTitle=label(p,"GameFontNormalLarge");self.levelTitle:SetPoint("TOPLEFT",12,-10);self.levelTitle:SetText("Dynamic Leveling")
    local back=button(p,"Crafting",80,function() self:HideLeveling() end);back:SetPoint("TOPRIGHT",-10,-8)
    local targetLabel=label(p);targetLabel:SetPoint("TOPLEFT",12,-41);targetLabel:SetText("Target")
    local target=CreateFrame("EditBox",nil,p,"InputBoxTemplate");target:SetSize(54,24);target:SetPoint("TOPLEFT",12,-57);target:SetNumeric(true);target:SetMaxLetters(3);target:SetAutoFocus(false);self.levelTarget=target
    local strategy=button(p,"Cheapest",105,function(b)
        local i=1;for k,v in ipairs(L.Strategies) do if v==self.levelMode then i=k end end
        self.levelMode=L.Strategies[i%#L.Strategies+1];b:SetText(self.levelMode);self:LevelingChanged()
    end);strategy:SetPoint("LEFT",target,"RIGHT",8,0);self.levelStrategy=strategy
    local orange=button(p,"Orange only: OFF",120,function(b) self.levelOrange=not self.levelOrange;b:SetText(self.levelOrange and "Orange only: ON" or "Orange only: OFF");self:LevelingChanged() end);orange:SetPoint("LEFT",strategy,"RIGHT",6,0);self.levelOrangeButton=orange
    local future=button(p,"Trainer hints: ON",124,function(b) self.levelFuture=not self.levelFuture;b:SetText(self.levelFuture and "Trainer hints: ON" or "Trainer hints: OFF");self:LevelingChanged() end);future:SetPoint("LEFT",orange,"RIGHT",6,0);self.levelFutureButton=future
    local bufferLabel=label(p);bufferLabel:SetPoint("TOPLEFT",12,-94);bufferLabel:SetText("Extra yellow/green %")
    local buffer=CreateFrame("EditBox",nil,p,"InputBoxTemplate");buffer:SetSize(45,24);buffer:SetPoint("TOPLEFT",12,-111);buffer:SetNumeric(true);buffer:SetMaxLetters(3);buffer:SetAutoFocus(false);self.levelBuffer=buffer
    local generate=button(p,"Generate / Refresh",130,function() self:LevelingChanged(true) end);generate:SetPoint("LEFT",buffer,"RIGHT",8,0)
    self.levelNext=button(p,"Next recipe",94,function() self:LevelingNext() end);self.levelNext:SetPoint("LEFT",generate,"RIGHT",6,0)
    local view=button(p,"Route",95,function(b) self.levelView=self.levelView=="Route" and "Materials" or "Route";b:SetText(self.levelView);self:RenderLeveling() end);view:SetPoint("LEFT",self.levelNext,"RIGHT",6,0)
    self.levelQueue=button(p,"Queue route",100,function() self:QueueImport() end);self.levelQueue:SetPoint("LEFT",view,"RIGHT",6,0)
    self.levelView="Route"
    self.levelStatus=label(p);self.levelStatus:SetPoint("TOPLEFT",12,-145);self.levelStatus:SetPoint("TOPRIGHT",-12,-145);self.levelStatus:SetWordWrap(true)
    local scroll=CreateFrame("ScrollFrame",nil,p,"UIPanelScrollFrameTemplate");scroll:SetPoint("TOPLEFT",12,-188);scroll:SetPoint("BOTTOMRIGHT",-30,12);self.levelScroll=scroll
    local child=CreateFrame("Frame",nil,scroll);child:SetSize(350,100);scroll:SetScrollChild(child);self.levelChild=child
    local result=label(child,"GameFontHighlight");result:SetPoint("TOPLEFT");result:SetPoint("TOPRIGHT");result:SetJustifyV("TOP");result:SetWordWrap(true);self.levelResult=result
    p:SetScript("OnSizeChanged",function() child:SetWidth(math.max(100,scroll:GetWidth()));if p:IsShown() then self:RenderLeveling() end end)
    target:SetScript("OnEnterPressed",function(b) b:ClearFocus();self:LevelingChanged(true) end)
    buffer:SetScript("OnEnterPressed",function(b) b:ClearFocus();self:LevelingChanged(true) end)
    for _,b in ipairs({target,buffer}) do
        b:SetScript("OnEscapePressed",function(e) e:ClearFocus() end)
        b:SetScript("OnTextChanged",function(_,user) if user and not self.levelLoading then self.levelJob=nil;self.levelPlan=nil;self.levelActive=false;self.levelStatus:SetText("Settings changed. Generate a new route.");self:RenderLeveling() end end)
    end
    p:Hide()
end
function U:LoadLevelingPrefs()
    if self.levelPID==self.pid and self.levelMode then return end
    local p=prefs(self.pid)
    self.levelLoading=true;self.levelPID=self.pid
    self.levelMode=p and p.mode or "Cheapest";self.levelFuture=not p or p.future~=false;self.levelOrange=p and p.orangeOnly==true
    self.levelTarget:SetText(tostring(p and p.target or 300));self.levelBuffer:SetText(tostring(p and p.buffer or 10))
    self.levelStrategy:SetText(self.levelMode);self.levelOrangeButton:SetText(self.levelOrange and "Orange only: ON" or "Orange only: OFF")
    self.levelFutureButton:SetText(self.levelFuture and "Trainer hints: ON" or "Trainer hints: OFF")
    self.levelLoading=false;self.levelPlan=nil;self.levelJob=nil;self.levelActive=p and p.active==true or false;self.levelFingerprint=nil
end
function U:ShowLeveling()
    if self.HideDiscovery then self:HideDiscovery() end
    if self.HideProfit then self:HideProfit() end
    if self.HideQueue then self:HideQueue() end
    if not self.frame or not self.frame:IsShown() then return end
    if self.HideMarket then self:HideMarket() end;if self.HideMaterials then self:HideMaterials() end
    self:BuildLeveling();self.recipeListPanel:Hide();self.recipeDetailPanel:Hide();self.levelPanel:Show()
    self:LoadLevelingPrefs();self:RenderLeveling()
    if self.levelActive then self.levelFingerprint=nil;self.levelPlan=nil;self.levelJob=nil;self:RenderLeveling() end
end
function U:HideLeveling()
    if self.levelPanel and self.levelPanel:IsShown() then
        self.levelPanel:Hide();self.levelJob=nil;self.levelFingerprint=nil
        self.recipeListPanel:Show();self.recipeDetailPanel:Show()
    end
end
function U:LevelingChanged(reset)
    local p=prefs(self.pid)
    if not p then self.levelStatus:SetText("Inventory not initialized.");return end
    local target,buffer=tonumber(self.levelTarget:GetText()),tonumber(self.levelBuffer:GetText())
    if not target or target<1 or target>300 or not buffer or buffer<0 or buffer>100 then self.levelStatus:SetText("Enter target 1–300 and buffer 0–100.");return end
    p.target=target;p.buffer=buffer;p.mode=self.levelMode;p.future=self.levelFuture;p.orangeOnly=self.levelOrange;p.active=true
    if reset then p.origin=nil end
    self.levelActive=true;self.levelFingerprint=nil;self.levelPlan=nil;self.levelJob=nil;self.levelCheck=0;self:RenderLeveling()
end
function U:LevelingStart(ctx,fp)
    local p=prefs(self.pid)
    if not p or not own(ctx) or not ctx.skill or not ctx.maxSkill or not self.session then self.levelStatus:SetText("Open your own learned profession to generate a route.");return end
    if p.target<ctx.skill then p.target=ctx.skill;self.levelLoading=true;self.levelTarget:SetText(tostring(ctx.skill));self.levelLoading=false end
    local unlocked=I.UnlockedCounts()
    local stock=unlocked and I.AvailableCounts(unlocked,ns.Queue and ns.Queue.key or ("leveling:"..self.pid))
    if not stock then self.levelStatus:SetText("Waiting for a valid unlocked bag inventory scan.");return end
    local live={}
    for id,r in pairs(self.live or {}) do if r.learned~=true or A.Call(C_TradeSkillUI,"IsRecipeProfessionLearned",id)==true then live[id]=r end end
    local recipes,omitted=L.Prepare(self.pid,live,ctx.skill,p.future)
    local opts={allowAuctionator=ns.db.settings.auctionatorFallback==true}
    if not p.origin or p.origin>ctx.skill then p.origin=ctx.skill end
    self.levelFingerprint=fp;self.levelPlan=nil;self.levelOmitted=omitted
    local function resale(id,mode)
        local v,source=P.VendorSell(id);local value=source=="live_item" and v or 0
        if mode=="Profitable" then
            local q=P.Quote(id,1,opts)
            if q then value=math.max(value,P.Net(q.unitCopper,P.Cut()) or 0) end
        end
        return value
    end
    local input={start=ctx.skill,target=p.target,cap=ctx.maxSkill,mode=p.mode,buffer=p.buffer,future=p.future,orangeOnly=p.orangeOnly,
        stock=stock,recipes=recipes,buy=function(id,n) return P.Buy(id,n,opts) end,resale=resale}
    self.levelJob=coroutine.create(function() return L.Solve(input,function(skill,work) coroutine.yield(skill,work) end) end)
    self.levelStatus:SetText("Optimizing "..ctx.skill.." to "..p.target.." with "..#recipes.." eligible or conditional recipes...")
    self:RenderLeveling()
end
function U:LevelingTick(elapsed)
    if not self.levelPanel or not self.levelPanel:IsShown() then return end
    self.levelCheck=(self.levelCheck or 0)-(elapsed or 0)
    if not self.levelJob and self.levelCheck>0 then return end
    self.levelCheck=.25
    if self.levelPID~=self.pid then self:LoadLevelingPrefs();self:RenderLeveling() end
    if not self.levelActive then return end
    if self.scan or self.delay then
        if self.levelJob or self.levelPlan then self.levelJob=nil;self.levelPlan=nil;self:RenderLeveling() end
        self.levelFingerprint=nil;self.levelStatus:SetText("Refreshing profession data...");return
    end
    local ctx=A.ProfessionContext()
    if not own(ctx) or ctx.id~=self.pid or not self.session or not self.context or self.context.id~=ctx.id then
        if self.levelJob or self.levelPlan then self.levelJob=nil;self.levelPlan=nil;self:RenderLeveling() end
        self.levelFingerprint=nil;self.levelStatus:SetText("Open your own learned profession and wait for recipe data.");return
    end
    local fp=table.concat({tostring(ctx.id),tostring(ctx.skill),tostring(ctx.maxSkill),tostring(I.revision),tostring(P.revision),tostring(self.liveRevision or 0)},":")
    if fp~=self.levelFingerprint then self:LevelingStart(ctx,fp) end
    if self.levelJob then
        local ok,a,b=coroutine.resume(self.levelJob)
        if not ok then self.levelJob=nil;self.levelStatus:SetText("Planning failed: "..tostring(a));self:RenderLeveling()
        elseif coroutine.status(self.levelJob)=="dead" then
            self.levelJob=nil;self.levelPlan=a
            self.levelStatus:SetText(a and ("Plan: "..a.status.." | "..a.start.." → "..a.reached.." / "..a.target.." | "..a.crafts.." estimated crafts") or tostring(b))
            self:RenderLeveling()
        else self.levelStatus:SetText("Optimizing skill "..tostring(a).." • "..tostring(b).." candidate routes checked") end
    end
end
function U:RenderLeveling()
    if not self.levelResult then return end
    local plan=self.levelPlan;local lines={}
    local p=prefs(self.pid)
    self.levelTitle:SetText("Dynamic Leveling | "..(self.heading and self.heading:GetText() or tostring(self.pid)))
    self.levelQueue:SetEnabled(plan~=nil and #plan.steps>0)
    self.levelNext:SetEnabled(plan~=nil and #plan.steps>0 and plan.steps[1].from<plan.cap and not plan.steps[1].conditional)
    if not plan then lines[1]="Generate a plan after opening your own profession. Prices use the selected market; only unlocked bag stock is automatically included."
    else
        lines[#lines+1]="Material cash estimate: "..money(plan.cash).."  |  Known subtotal: "..money(plan.knownCash)
        lines[#lines+1]="Owned material value: "..money(plan.ownedValue).."  |  Resale estimate: "..money(plan.estimatedResale)
        lines[#lines+1]="Net economic estimate: "..money(plan.net).." (training fees and deposits excluded)"
        if p and p.origin then lines[#lines+1]="Confirmed skill gained since plan start: "..math.max(0,plan.start-p.origin) end
        if plan.reason then lines[#lines+1]="Stopped: "..plan.reason end
        if plan.trainingRequired then lines[#lines+1]="Conditional training required; confirm rank, recipe, character level and fees at trainer." end
        if plan.unknownUnits>0 then lines[#lines+1]="Unpriced or unavailable material units: "..plan.unknownUnits.."; refresh AH or set prices." end
        if plan.lowConfidence>0 then lines[#lines+1]="Some purchase estimates lack verified market depth." end
        if plan.estimatedPoints>0 then lines[#lines+1]="Yellow/green crafts are estimates; stop at skill target, then replan." end
        if self.levelOmitted and self.levelOmitted>0 then lines[#lines+1]=self.levelOmitted.." learned recipes excluded (unsupported or incomplete)." end
        if self.levelView=="Materials" then
            lines[#lines+1]="\nCONSOLIDATED ACQUISITION"
            for _,id in ipairs(sorted(plan.purchases)) do local q=plan.purchases[id];lines[#lines+1]=M.ItemName(id).." × "..q.units.." | "..money(q.cost).." | "..tostring(q.source).." / "..tostring(q.freshness) end
            for _,id in ipairs(sorted(plan.unpriced)) do lines[#lines+1]=M.ItemName(id).." × "..plan.unpriced[id].." | unpriced / insufficient depth" end
            lines[#lines+1]="\nOWNED MATERIALS USED"
            for _,id in ipairs(sorted(plan.ownedUsed)) do lines[#lines+1]=M.ItemName(id).." × "..plan.ownedUsed[id] end
            lines[#lines+1]="\nEXPECTED LEFTOVER INTERMEDIATES / OUTPUT"
            for _,id in ipairs(sorted(plan.intermediateSurplus)) do lines[#lines+1]=M.ItemName(id).." × "..plan.intermediateSurplus[id] end
            for _,id in ipairs(sorted(plan.purchasedSurplus)) do lines[#lines+1]=M.ItemName(id).." × "..plan.purchasedSurplus[id].." (purchase surplus)" end
        else
            lines[#lines+1]="\nLEVELING ROUTE"
            local rankShown={}
            for _,s in ipairs(plan.steps) do
                if s.from>=plan.cap and (s.from==plan.cap or s.from==75 or s.from==150 or s.from==225) and not rankShown[s.from] then lines[#lines+1]="TRAIN NEXT RANK before crafting beyond "..s.from;rankShown[s.from]=true end
                if s.learn then lines[#lines+1]="LEARN: "..s.name.." (trainer hint; verify in game)" end
                lines[#lines+1]=(s.preparation and ("PREP at "..s.from) or (s.from.."–"..s.to)).."  "..s.name.." × "..s.crafts.."  ["..s.color.."]"..(s.conditional and " conditional" or s.nativeOnly and " native UI" or "")
                if s.station then lines[#lines+1]="  Station: "..s.station end
                if s.tools and #s.tools>0 then lines[#lines+1]="  Tools: "..table.concat(s.tools,", ") end
            end
            if plan.reached<plan.target and plan.reached==plan.cap then lines[#lines+1]="Visit a trainer to raise the cap, then generate the remaining route." end
        end
    end
    self.levelResult:SetText(table.concat(lines,"\n"))
    self.levelChild:SetWidth(math.max(100,self.levelScroll:GetWidth()));self.levelChild:SetHeight(math.max(100,self.levelResult:GetStringHeight()+8))
end
function U:LevelingNext()
    local plan=self.levelPlan;local step=plan and plan.steps[1]
    if not step or self.levelJob or self.scan or self.delay or step.from>=plan.cap then return end
    local ctx=A.ProfessionContext()
    if not own(ctx) or ctx.id~=step.professionID or ctx.skill~=step.from then self.levelFingerprint=nil;return end
    if step.conditional then self:Message("Learn and verify this recipe at your trainer before crafting.");return end
    local r=self.live[step.id]
    if not r or r.learned~=true then self:Message("Recipe is no longer verified; refresh profession.");self.levelFingerprint=nil;return end
    self:HideLeveling();self.filter="All";if self.filterButton then self.filterButton:SetText("All") end
    self.search:SetText("");self.selected=step.id;self.offset=0;self.qty=1;self:RefreshList()
    for i,row in ipairs(self.rows or {}) do if row.id==step.id then self.offset=math.max(0,i-1);break end end
    self:RefreshList()
    if step.nativeOnly then self:Message("Use Default UI for this recipe; progress is tracked from actual skill.") elseif step.preparation then self:Message("Prepare "..step.crafts.." × "..step.name..", then reopen Leveling.") else self:Message("Next: "..step.name.."; craft to skill "..step.to..", then reopen Leveling.") end
end
