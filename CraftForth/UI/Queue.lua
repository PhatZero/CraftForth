local _,ns=...
local U,Q,I,A,M=ns.UI,ns.Queue,ns.Inventory,ns.API,ns.CraftingModel
local function label(p,t) local f=p:CreateFontString(nil,"OVERLAY",t or "GameFontHighlightSmall");f:SetJustifyH("LEFT");return f end
local function button(p,t,w,fn) local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate");b:SetSize(w,24);b:SetText(t);b:SetScript("OnClick",fn);return b end
local function edit(p,w,n) local e=CreateFrame("EditBox",nil,p,"InputBoxTemplate");e:SetSize(w,24);e:SetNumeric(true);e:SetMaxLetters(n or 8);e:SetAutoFocus(false);e:SetScript("OnEscapePressed",function(b) b:ClearFocus() end);return e end
local function money(n) if n==nil then return "Unknown" end;return string.format("%dg %02ds %02dc",math.floor(n/10000),math.floor(n/100)%100,n%100) end
local function result(self,ok,why) self:Message(ok and "Queue updated." or tostring(why or "Action unavailable."));self:RefreshQueue() end
function U:QueueAddSelected()
    local row=self.row
    if not row or not row.live or self.scan or self.delay or not self.session then self:Message("Select a live learned recipe first.");return end
    local ctx=A.ProfessionContext()
    if not ctx or ctx.id~=self.pid or ctx.linked==true or ctx.guild==true or ctx.npc==true or ctx.guildMember==true or A.Call(C_TradeSkillUI,"IsRecipeProfessionLearned",row.id)~=true then self:Message("Open your own learned profession.");return end
    local qty=tonumber(self.queueQty:GetText()) or 0
    local ok,why=Q.Add(row.live,qty)
    self:Message(ok and ("Queued "..qty.." × "..row.name) or tostring(why))
    if ok then self:ShowQueue("Queue") end
end
function U:QueueImport()
    local plan=self.levelPlan
    if not plan or self.levelJob or self.scan or self.delay then self:Message("Generate a current leveling plan first.");return end
    local ctx=A.ProfessionContext()
    if not ctx or ctx.id~=self.pid or ctx.skill~=plan.start then self:Message("Refresh your leveling plan.");return end
    local state=Q.State()
    if state and (Q.run or Q.pending or state.inflight) then self:Message("Resolve the pending craft before importing.");return end
    if state and #state.steps>0 then
        if self.queueReplacePlan~=plan then self.queueReplacePlan=plan;self:Message("Click Queue route again to replace the existing queue.");return end
    end
    local ok,why=Q.Import(plan,self.pid,true)
    self.queueReplacePlan=nil;self:Message(ok and "Leveling route saved to queue." or tostring(why))
    if ok then self:ShowQueue("Queue") end
end
function U:BuildQueue()
    if self.queuePanel then return end
    local p=CreateFrame("Frame",nil,self.frame);self.queuePanel=p
    p:SetPoint("TOPLEFT",self.recipeListPanel,"TOPLEFT");p:SetPoint("BOTTOMRIGHT",self.recipeDetailPanel,"BOTTOMRIGHT")
    local bg=p:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.10,.12,.15,1)
    self.queueTitle=label(p,"GameFontNormalLarge");self.queueTitle:SetPoint("TOPLEFT",12,-10);self.queueTitle:SetText("Crafting Queue")
    local back=button(p,"Crafting",80,function() self:HideQueue() end);back:SetPoint("TOPRIGHT",-10,-8)
    local mode=button(p,"Shopping list",115,function() self.queueView=self.queueView=="Queue" and "Shopping" or "Queue";self.queueOffset=0;self:RefreshQueue() end);mode:SetPoint("TOPLEFT",12,-42);self.queueModeButton=mode
    local function craft(batch)
        local s=ns.db.settings.craftingUI or {}
        local ok,n
        if batch then
            if Q.run then Q.Stop();self:RefreshQueue();return end
            ok,n=Q.StartRun(s.customCraft~=false)
        else ok,n=Q.CraftNext(s.customCraft~=false,false) end
        if ok then self:Message("Crafting requested: "..n.." craft(s).")
        else Q.message=tostring(n or "Craft unavailable");self:Message(Q.message) end
        self:RefreshQueue()
    end
    self.queueCraft=button(p,"Start queue",135,function() craft(true) end);self.queueCraft:SetPoint("LEFT",mode,"RIGHT",5,0)
    self.queueSingle=button(p,"Craft 1",70,function() craft(false) end);self.queueSingle:SetPoint("LEFT",self.queueCraft,"RIGHT",5,0)
    self.queueOpen=button(p,"Open recipe",95,function() self:QueueOpenRecipe() end);self.queueOpen:SetPoint("LEFT",self.queueSingle,"RIGHT",5,0)
    self.queueConfirm=button(p,"Confirm 1 craft",110,function(b)
        if not self.queueConfirmArmed then self.queueConfirmArmed=true;b:SetText("Confirm done");self:Message("Only confirm one successful craft not already counted by cast tracking.");return end
        self.queueConfirmArmed=false;b:SetText("Confirm 1 craft");result(self,Q.NativeConfirm(),"Only manual/preparation crafts can be confirmed; verify one untracked cast first.")
    end);self.queueConfirm:SetPoint("LEFT",self.queueOpen,"RIGHT",5,0)
    self.queueClear=button(p,"Clear queue",90,function(b)
        if not self.queueClearArmed then self.queueClearArmed=true;b:SetText("Confirm clear");return end
        self.queueClearArmed=false;b:SetText("Clear queue");result(self,Q.Clear())
    end);self.queueClear:SetPoint("TOPLEFT",12,-72)
    self.queueUp=button(p,"Up",45,function() if Q.Move(self.queueSelected or 1,-1) then self.queueSelected=self.queueSelected-1 end;self:RefreshQueue() end);self.queueUp:SetPoint("LEFT",self.queueClear,"RIGHT",5,0)
    self.queueDown=button(p,"Down",55,function() if Q.Move(self.queueSelected or 1,1) then self.queueSelected=self.queueSelected+1 end;self:RefreshQueue() end);self.queueDown:SetPoint("LEFT",self.queueUp,"RIGHT",5,0)
    self.queueRemove=button(p,"Remove",68,function() result(self,Q.Remove(self.queueSelected or 1)) end);self.queueRemove:SetPoint("LEFT",self.queueDown,"RIGHT",5,0)
    self.queueResume=button(p,"Review / resume",120,function(b)
        if not self.queueResumeArmed then self.queueResumeArmed=true;b:SetText("Confirm resume");self:Message("Verify whether the previous cast completed before resuming.");return end
        self.queueResumeArmed=false;b:SetText("Review / resume");result(self,Q.Resume(),"Resolve the current skill/recipe checkpoint first.")
    end);self.queueResume:SetPoint("LEFT",self.queueRemove,"RIGHT",5,0)
    self.queueStatus=label(p);self.queueStatus:SetPoint("TOPLEFT",12,-104);self.queueStatus:SetPoint("TOPRIGHT",-12,-104);self.queueStatus:SetWordWrap(true)
    self.queueExtras=CreateFrame("Frame",nil,p);self.queueExtras:SetPoint("TOPLEFT",12,-155);self.queueExtras:SetPoint("TOPRIGHT",-12,-155);self.queueExtras:SetHeight(28)
    local id=edit(self.queueExtras,75);id:SetPoint("LEFT",0,0)
    local idl=label(self.queueExtras);idl:SetPoint("BOTTOMLEFT",id,"TOPLEFT",0,0);idl:SetText("Item ID")
    local qty=edit(self.queueExtras,55,6);qty:SetPoint("LEFT",id,"RIGHT",8,0)
    local ql=label(self.queueExtras);ql:SetPoint("BOTTOMLEFT",qty,"TOPLEFT",0,0);ql:SetText("Extra qty")
    local add=button(self.queueExtras,"Set extra",82,function() result(self,Q.Extra(tonumber(id:GetText()),tonumber(qty:GetText()) or -1)) end);add:SetPoint("LEFT",qty,"RIGHT",5,0)
    local spend=edit(self.queueExtras,90,10);spend:SetPoint("LEFT",add,"RIGHT",10,0)
    local sl=label(self.queueExtras);sl:SetPoint("BOTTOMLEFT",spend,"TOPLEFT",0,0);sl:SetText("Paid (copper)")
    local record=button(self.queueExtras,"Record paid",90,function() local ok=Q.RecordSpend(tonumber(spend:GetText()));if ok then spend:SetText("") end;result(self,ok) end);record:SetPoint("LEFT",spend,"RIGHT",5,0)
    self.queueBody=CreateFrame("Frame",nil,p);self.queueBody:SetPoint("TOPLEFT",12,-170);self.queueBody:SetPoint("BOTTOMRIGHT",-12,40);self.queueBody:EnableMouseWheel(true)
    self.queueBody:SetScript("OnMouseWheel",function(_,d) self.queueOffset=math.max(0,(self.queueOffset or 0)-d*3);self:RefreshQueue() end)
    self.queueRows={}
    local prev=button(p,"<",30,function() self.queueOffset=math.max(0,(self.queueOffset or 0)-(self.queueVisible or 1));self:RefreshQueue() end);prev:SetPoint("BOTTOMRIGHT",-50,8)
    local nextb=button(p,">",30,function() self.queueOffset=(self.queueOffset or 0)+(self.queueVisible or 1);self:RefreshQueue() end);nextb:SetPoint("BOTTOMRIGHT",-12,8)
    self.queuePage=label(p);self.queuePage:SetPoint("BOTTOMLEFT",12,15)
    p:SetScript("OnSizeChanged",function() if p:IsShown() then self:RefreshQueue() end end)
    p:Hide()
end
function U:ShowQueue(view)
    if self.HideDiscovery then self:HideDiscovery() end
    if self.HideProfit then self:HideProfit() end
    if not self.frame or not self.frame:IsShown() then return end
    if self.HideLeveling then self:HideLeveling() end
    if self.HideMarket then self:HideMarket() end
    if self.HideMaterials then self:HideMaterials() end
    self:BuildQueue();self.recipeListPanel:Hide();self.recipeDetailPanel:Hide()
    self.queueView=view or "Queue";self.queueOffset=0;self.queueSelected=1;self.queuePanel:Show();self:RefreshQueue()
end
function U:HideQueue()
    if self.queuePanel and self.queuePanel:IsShown() then self.queuePanel:Hide();self.queueClearArmed=false;self.queueClear:SetText("Clear queue");self.queueResumeArmed=false;self.queueResume:SetText("Review / resume");self.queueConfirmArmed=false;self.queueConfirm:SetText("Confirm 1 craft");self.recipeListPanel:Show();self.recipeDetailPanel:Show() end
end
function U:QueueOpenRecipe()
    local q=Q.State();local s=q and q.steps[1]
    if not s then return end
    local ctx=A.ProfessionContext()
    if not ctx or ctx.id~=s.professionID then self:OpenProfession(s.professionID);self:Message("Open profession, then return to Queue.");return end
    if self.scan or self.delay then self:Message("Wait for live recipe scan.");return end
    self:HideQueue();self.filter="All";if self.filterButton then self.filterButton:SetText("All") end
    self.search:SetText("");self.selected=s.id;self.offset=0;self.qty=1;self:RefreshList()
    for i,r in ipairs(self.rows or {}) do if r.id==s.id then self.offset=i-1;break end end
    self:RefreshList()
    self:Message("Queued recipe: "..s.name.."; use Queue Craft next or native UI.")
end
function U:RefreshQueue()
    if not self.queuePanel or not self.queuePanel:IsShown() then return end
    if self.queueRevision~=Q.revision then self.queueConfirmArmed=false;self.queueConfirm:SetText("Confirm 1 craft");self.queueResumeArmed=false;self.queueResume:SetText("Review / resume") end
    self.queueRevision=Q.revision;self.queuePriceRevision=ns.Pricing.revision
    local q=Q.State();local lines={}
    local shop=self.queueView=="Shopping"
    self.queueTitle:SetText(shop and "Shopping List" or "Crafting Queue")
    self.queueModeButton:SetText(shop and "Crafting queue" or "Shopping list")
    self.queueExtras:SetShown(shop);self.queueBody:ClearAllPoints();self.queueBody:SetPoint("TOPLEFT",12,shop and -192 or -170);self.queueBody:SetPoint("BOTTOMRIGHT",-12,40)
    local s=q and q.steps[1];local editable=q and q.mode=="manual" and not Q.run and not Q.pending and not q.inflight and not shop
    local canRequest=not shop and s~=nil and not s.nativeOnly and not Q.run and not Q.pending and not q.block and not q.inflight and s.remaining>0
    local limit,reason=0,nil
    if canRequest then
        local r,ctx=Q.CheckRecipe(s)
        if r then limit,reason=Q.BatchLimit(s,r,ctx,q) else reason=ctx end
    end
    self.queueCraft:SetText(Q.run and (Q.pending and "Stop after batch" or "Pause queue") or Q.pending and "Crafting..." or "Start queue")
    self.queueCraft:SetEnabled(not shop and (Q.run~=nil or (canRequest and limit>0)))
    self.queueSingle:SetEnabled(canRequest and limit>0)
    self.queueOpen:SetEnabled(not shop and s~=nil and not Q.run and not Q.pending)
    self.queueConfirm:SetEnabled(not shop and s~=nil and not Q.run and not Q.pending and (q.mode=="manual" or s.preparation==true) and s.remaining>0)
    self.queueClear:SetEnabled(q~=nil and not Q.run and not Q.pending)
    self.queueUp:SetEnabled(editable and (self.queueSelected or 1)>1 or false)
    self.queueDown:SetEnabled(editable and (self.queueSelected or 1)<#q.steps or false)
    self.queueRemove:SetEnabled(editable and q.steps[self.queueSelected or 1]~=nil or false)
    self.queueResume:SetEnabled(q and q.inflight==true and not Q.pending or false)
    if not q then self.queueStatus:SetText("Inventory not ready.")
    elseif shop then
        local data=Q.Shopping()
        self.queueStatus:SetText(data and ("Remaining estimate: "..money(data.cost).." | Known: "..money(data.known).." | Recorded spend: "..money(q.spend or 0).."\nReceived = net bag additions, not confirmed AH purchases. Extra qty 0 removes item.") or "Shopping list unavailable.")
        for _,r in ipairs(data and data.rows or {}) do
            local src=r.quote and (money(r.quote.cost).." ("..tostring(r.quote.source)..", "..tostring(r.quote.freshness)..")") or r.missing==0 and "Ready" or tostring(r.reason or "Unknown")
            local sources=I.Sources(r.id);local elsewhere=0
            for _,x in ipairs(sources) do if x.kind~="bags" then elsewhere=elsewhere+(x.count or 0) end end
            lines[#lines+1]={id=r.id,text=M.ItemName(r.id).."  "..tostring(r.held or "?").."/"..r.required.." | Need "..tostring(r.missing or "?").." | "..src}
            lines[#lines+1]={id=r.id,text="   Received +"..r.received.." | Recorded elsewhere: "..elsewhere..(r.quote and r.quote.units>r.missing and (" | Buy stack qty "..r.quote.units) or "")}
        end
    else
        local remaining=0;for _,r in ipairs(q.steps) do remaining=remaining+r.remaining end
        local status
        if Q.pending then local b=Q.pending;status="CRAFTING  "..b.done.." / "..b.requested.." confirmed in this batch"..(not Q.run and b.automatic and " | Stop after batch" or "")
        elseif Q.run then status="Batch complete; checking next recipe..."
        elseif q.inflight then status=Q.message or "Review unconfirmed cast before continuing."
        elseif q.block then status=q.block
        elseif s and s.nativeOnly then status="Use Default UI for this recipe."
        elseif s and limit==0 then status=Q.message or reason or "No crafts available. Check reagents, tools and reservations."
        elseif s then status=Q.message or ("Ready: "..limit.." craft(s) available. Start queue continues in order.")
        else status=Q.message or "Queue is empty." end
        self.queueStatus:SetText((q.mode=="leveling" and ("Target "..tostring(q.target).." | projected to "..tostring(q.reached).." | ") or "")..#q.steps.." steps | "..remaining.." crafts remaining\n"..(s and ("Next: "..s.name.." | "..(s.crafts-s.remaining).." / "..s.crafts.." completed\n") or "")..status)
        for i,r in ipairs(q.steps) do
            local prefix=i==1 and (Q.pending and "CRAFTING  " or "NEXT  ") or tostring(i)..". "
            local skill=r.from and (r.preparation and (" | Prep at "..r.from) or (" | Skill "..r.from.."–"..r.to)) or ""
            lines[#lines+1]={index=i,text=prefix..r.name.." | "..r.remaining.." remaining / "..r.crafts.." total"..skill..(r.conditional and " | Verify trainer/recipe" or r.nativeOnly and " | Native UI" or "")}
        end
        if #q.steps==0 and #q.history>0 then
            lines[#lines+1]={text=q.mode=="leveling" and q.reached<q.target and "Saved route exhausted; generate remaining leveling plan." or "Queue complete."}
        end
        for i=#q.history,math.max(1,#q.history-5),-1 do local h=q.history[i];lines[#lines+1]={text="Done: "..h.name.." ("..h.reason..")"} end
    end
    local n=math.max(1,math.floor(self.queueBody:GetHeight()/23));self.queueVisible=n
    self.queueOffset=math.max(0,math.min(self.queueOffset or 0,math.max(0,#lines-n)))
    for i=1,n do
        local b=self.queueRows[i]
        if not b then
            b=CreateFrame("Button",nil,self.queueBody);b:SetHeight(22);b.text=label(b);b.text:SetPoint("LEFT",4,0);b.text:SetPoint("RIGHT",-4,0);b.text:SetWordWrap(false)
            b.highlight=b:CreateTexture(nil,"BACKGROUND");b.highlight:SetAllPoints();b.highlight:SetColorTexture(.28,.23,.14,1)
            b:SetScript("OnClick",function(btn) if btn.row and btn.row.index then self.queueSelected=btn.row.index;self:RefreshQueue() end end)
            b:SetScript("OnEnter",function(btn) if btn.row and btn.row.id and GameTooltip then GameTooltip:SetOwner(btn,"ANCHOR_RIGHT");pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..btn.row.id);for _,v in ipairs(I.Sources(btn.row.id)) do GameTooltip:AddLine(v.label..": "..tostring(v.count or "?").." ("..v.state..")") end;GameTooltip:Show() end end)
            b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end);self.queueRows[i]=b
        end
        b:ClearAllPoints();b:SetPoint("TOPLEFT",0,-(i-1)*23);b:SetPoint("TOPRIGHT",0,-(i-1)*23)
        local r=lines[self.queueOffset+i];b.row=r;b.text:SetText(r and r.text or "");b.highlight:SetShown(r~=nil and r.index~=nil and r.index==self.queueSelected);b:SetShown(r~=nil)
    end
    for i=n+1,#self.queueRows do self.queueRows[i]:Hide() end
    self.queuePage:SetText(#lines==0 and "No entries" or ((self.queueOffset+1).."–"..math.min(#lines,self.queueOffset+n).." of "..#lines))
end
