local _,ns=...
local U,E,I,P,A,Q,M=ns.UI,ns.Economy,ns.Inventory,ns.Pricing,ns.API,ns.Queue,ns.CraftingModel
local function label(p,t) local f=p:CreateFontString(nil,"OVERLAY",t or "GameFontHighlightSmall");f:SetJustifyH("LEFT");return f end
local function button(p,t,w,fn) local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate");b:SetSize(w,24);b:SetText(t);b:SetScript("OnClick",fn);return b end
local function edit(p,w,n) local e=CreateFrame("EditBox",nil,p,"InputBoxTemplate");e:SetSize(w,24);e:SetNumeric(true);e:SetMaxLetters(n);e:SetAutoFocus(false);e:SetScript("OnEscapePressed",function(b) b:ClearFocus() end);return e end
local function money(n) if n==nil then return "Unknown" end;local sign=n<0 and "-" or "";n=math.abs(math.floor(n));return sign..string.format("%dg %02ds %02dc",math.floor(n/10000),math.floor(n/100)%100,n%100) end
local function percent(n) return n and string.format("%.1f%%",n) or "Unknown" end
local function own(ctx) return ctx and ctx.linked~=true and ctx.guild~=true and ctx.npc~=true and ctx.guildMember~=true end
local function prefs()
    local s=ns.db.settings
    if type(s.profit)~="table" then s.profit={qty=1,failed=0,duration=1,sort="Profit",filter="Profitable",alts=false,cashFirst=false} end
    return s.profit
end
local sorts={"Profit","ROI","Margin","Cash gain","Cash cost"}
local filters={"Profitable","All priced","Use bags","Unknown"}
local function cycle(list,v) for i,x in ipairs(list) do if x==v then return list[i%#list+1] end end;return list[1] end
function U:BuildProfit()
    if self.profitPanel then return end
    local p=CreateFrame("Frame",nil,self.frame);self.profitPanel=p
    p:SetPoint("TOPLEFT",self.recipeListPanel,"TOPLEFT");p:SetPoint("BOTTOMRIGHT",self.recipeDetailPanel,"BOTTOMRIGHT")
    local bg=p:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.10,.12,.15,1)
    local title=label(p,"GameFontNormalLarge");title:SetPoint("TOPLEFT",12,-10);title:SetText("Recipe Profitability")
    local back=button(p,"Market",80,function() self:HideProfit();self:ShowMarket() end);back:SetPoint("TOPRIGHT",-10,-8)
    local s=prefs()
    local qty=edit(p,48,4);qty:SetPoint("TOPLEFT",12,-53);qty:SetText(tostring(s.qty or 1));self.profitQty=qty
    local ql=label(p);ql:SetPoint("BOTTOMLEFT",qty,"TOPLEFT",0,0);ql:SetText("Crafts")
    local failed=edit(p,48,3);failed:SetPoint("LEFT",qty,"RIGHT",8,0);failed:SetText(tostring(s.failed or 0));self.profitFailed=failed
    local fl=label(p);fl:SetPoint("BOTTOMLEFT",failed,"TOPLEFT",0,0);fl:SetText("Expiries")
    local dep=edit(p,85,10);dep:SetPoint("LEFT",failed,"RIGHT",8,0);dep:SetText(s.deposit and tostring(s.deposit) or "");self.profitDeposit=dep
    local dl=label(p);dl:SetPoint("BOTTOMLEFT",dep,"TOPLEFT",0,0);dl:SetText("Deposit copper")
    local durations={"2h","8h","24h"}
    local duration=button(p,"Duration "..(durations[s.duration or 1] or "?"),93,function(b) s.duration=(s.duration or 1)%3+1;b:SetText("Duration "..durations[s.duration]);self:ProfitGenerate() end);duration:SetPoint("LEFT",dep,"RIGHT",6,0)
    local gen=button(p,"Refresh",80,function() self:ProfitGenerate() end);gen:SetPoint("LEFT",duration,"RIGHT",6,0)
    local filter=button(p,s.filter or "Profitable",105,function(b) s.filter=cycle(filters,s.filter);b:SetText(s.filter);self.profitOffset=0;self:RenderProfit() end);filter:SetPoint("TOPLEFT",12,-84)
    local sort=button(p,s.sort or "Profit",90,function(b) s.sort=cycle(sorts,s.sort);b:SetText(s.sort);self:RenderProfit() end);sort:SetPoint("LEFT",filter,"RIGHT",5,0)
    local alts=button(p,s.alts and "Alts: ON" or "Alts: OFF",90,function(b) s.alts=not s.alts;b:SetText(s.alts and "Alts: ON" or "Alts: OFF");self:ProfitGenerate() end);alts:SetPoint("LEFT",sort,"RIGHT",5,0)
    local basis=button(p,s.cashFirst and "Cash first" or "Economic",100,function(b) s.cashFirst=not s.cashFirst;b:SetText(s.cashFirst and "Cash first" or "Economic");self:ProfitGenerate() end);basis:SetPoint("LEFT",alts,"RIGHT",5,0)
    self.profitStatus=label(p);self.profitStatus:SetPoint("TOPLEFT",12,-114);self.profitStatus:SetPoint("TOPRIGHT",-12,-114);self.profitStatus:SetWordWrap(true)
    self.profitList=CreateFrame("Frame",nil,p);self.profitList:SetPoint("TOPLEFT",12,-157);self.profitList:SetPoint("BOTTOMRIGHT",p,"RIGHT",-12,4);self.profitList:EnableMouseWheel(true)
    self.profitList:SetScript("OnMouseWheel",function(_,d) self.profitOffset=math.max(0,(self.profitOffset or 0)-d*3);self:RenderProfit() end)
    self.profitRows={}
    local prev=button(p,"<",28,function() self.profitOffset=math.max(0,(self.profitOffset or 0)-1);self:RenderProfit() end);prev:SetPoint("TOPRIGHT",p,"RIGHT",-46,-2)
    local nextb=button(p,">",28,function() self.profitOffset=(self.profitOffset or 0)+1;self:RenderProfit() end);nextb:SetPoint("LEFT",prev,"RIGHT",2,0)
    self.profitPage=label(p);self.profitPage:SetPoint("TOPLEFT",p,"LEFT",12,-8)
    local scroll=CreateFrame("ScrollFrame",nil,p,"UIPanelScrollFrameTemplate");scroll:SetPoint("TOPLEFT",p,"LEFT",12,-29);scroll:SetPoint("BOTTOMRIGHT",-30,42);self.profitScroll=scroll
    local child=CreateFrame("Frame",nil,scroll);child:SetSize(350,120);scroll:SetScrollChild(child);self.profitChild=child
    self.profitDetails=label(child);self.profitDetails:SetPoint("TOPLEFT");self.profitDetails:SetPoint("TOPRIGHT");self.profitDetails:SetJustifyV("TOP");self.profitDetails:SetWordWrap(true)
    self.profitQueue=button(p,"Queue selected plan",145,function() self:ProfitQueue() end);self.profitQueue:SetPoint("BOTTOMLEFT",12,10)
    local hint=label(p);hint:SetPoint("LEFT",self.profitQueue,"RIGHT",6,0);hint:SetPoint("RIGHT",-8,0);hint:SetText("No automatic buying or posting.");hint:SetWordWrap(false)
    p:SetScript("OnSizeChanged",function() if p:IsShown() then self:RenderProfit() end end)
    for _,e in ipairs({qty,failed,dep}) do
        e:SetScript("OnEnterPressed",function(b) b:ClearFocus();self:ProfitGenerate() end)
        e:SetScript("OnTextChanged",function(_,user) if user then self.profitJob=nil;self.profitResults={};self.profitSelected=nil;self.profitDirty=true;self.profitStatus:SetText("Inputs changed; refresh to calculate.");self:RenderProfit() end end)
    end
    p:Hide()
end
function U:ShowProfit()
    if self.HideDiscovery then self:HideDiscovery() end
    if not self.frame or not self.frame:IsShown() then return end
    if self.HideQueue then self:HideQueue() end;if self.HideLeveling then self:HideLeveling() end
    if self.HideMaterials then self:HideMaterials() end;if self.HideMarket then self:HideMarket() end
    self:BuildProfit();self.recipeListPanel:Hide();self.recipeDetailPanel:Hide();self.profitPanel:Show();self:ProfitGenerate()
end
function U:HideProfit()
    if self.profitPanel and self.profitPanel:IsShown() then self.profitPanel:Hide();self.profitJob=nil;self.recipeListPanel:Show();self.recipeDetailPanel:Show() end
end
function U:ProfitGenerate()
    if not self.profitPanel or not self.profitPanel:IsShown() then return end
    local s=prefs()
    local qty,failed=tonumber(self.profitQty:GetText()),tonumber(self.profitFailed:GetText())
    local deposit=tonumber(self.profitDeposit:GetText())
    if not qty or qty%1~=0 or qty<1 or qty>1000 or not failed or failed%1~=0 or failed<0 or failed>100 or (self.profitDeposit:GetText()~="" and (not deposit or deposit<0 or deposit%1~=0)) then self.profitJob=nil;self.profitResults={};self.profitSelected=nil;self.profitDirty=true;self.profitStatus:SetText("Enter crafts 1–1000, expiries 0–100 and nonnegative deposit.");self:RenderProfit();return end
    s.qty=qty;s.failed=failed;s.deposit=deposit
    self.profitJob=nil;self.profitResults={};self.profitSelected=nil;self.profitOffset=0;self.profitDirty=false
    local current,producers,candidates={}, {}, {}
    local ctx=A.ProfessionContext()
    if own(ctx) and self.session and not self.scan and not self.delay and self.context and self.context.id==ctx.id then
        for _,r in pairs(self.live or {}) do
            if r.professionID==ctx.id and A.Call(C_TradeSkillUI,"IsRecipeProfessionLearned",r.id)==true then
                local v=E.Recipe(r,false)
                if v then current[v.id]=v;candidates[#candidates+1]=v;producers[v.output]=producers[v.output] or {};table.insert(producers[v.output],v) end
            end
        end
    end
    for _,a in pairs(producers) do table.sort(a,function(x,y) return x.id<y.id end) end
    if s.alts and I.db and I.identity then
        for key,c in pairs(I.db.characters or {}) do
            local ident=c.identity
            if type(ident)=="table" and ident.region==I.identity.region and ident.realm==I.identity.realm and (P.house=="neutral" or ident.faction==I.identity.faction) then
                for _,prof in pairs(c.professions or {}) do
                    for id,ob in pairs(prof.recipes or {}) do
                        if ob.learned==true and ob.schematic and not (key==I.identity.key and current[id] and current[id].pid==ob.schematic.professionID) then
                            local raw=ob.schematic;local r=E.Recipe(raw,true)
                            if r then r.name=ob.name or r.name;r.owner=ident.name;r.observed=ob.schematicObservedAt;candidates[#candidates+1]=r end
                        end
                    end
                end
            end
        end
    end
    table.sort(candidates,function(a,b) if a.cached~=b.cached then return not a.cached end;if a.id~=b.id then return a.id<b.id end;return tostring(a.owner or "")<tostring(b.owner or "") end)
    local free=I.UnlockedCounts();free=free and I.AvailableCounts(free)
    local opts={allowAuctionator=ns.db.settings.auctionatorFallback==true,failed=failed,deposit=deposit,duration=s.duration or 1,cashFirst=s.cashFirst==true,bags=P.open and (A.Bags() or {items={}}) or nil}
    self.profitFingerprint=table.concat({I.revision,P.revision,self.liveRevision or 0,tostring(self.session),tostring(ctx and ctx.id)},":")
    self.profitJob={candidates=candidates,producers=producers,index=1,free=free,opts=opts,qty=qty}
    self.profitStatus:SetText("Calculating "..#candidates.." estimates. Deposit override applies per batch. Sales are not guaranteed.")
    self:RenderProfit()
end
function U:ProfitTick(elapsed)
    if not self.profitPanel or not self.profitPanel:IsShown() then return end
    if self.profitDirty then return end
    self.profitCheck=(self.profitCheck or 0)-(elapsed or 0)
    if self.profitCheck<=0 then
        self.profitCheck=.5
        local ctx=A.ProfessionContext()
        local fp=table.concat({I.revision,P.revision,self.liveRevision or 0,tostring(self.session),tostring(ctx and ctx.id)},":")
        if fp~=self.profitFingerprint and not self.scan and not self.delay then self:ProfitGenerate() end
    end
    local j=self.profitJob
    if not j then return end
    for i=j.index,math.min(j.index+2,#j.candidates) do
        local r=j.candidates[i]
        local opts=j.opts
        if r.cached then opts={};for k,v in pairs(j.opts) do opts[k]=v end;opts.bags={items={}} end
        local row=E.Evaluate(r,j.qty,r.cached and {} or j.free or {},r.cached and {} or j.producers,opts)
        if row then row.stockUnknown=not r.cached and j.free==nil;if row.stockUnknown then row.conditional=true end;self.profitResults[#self.profitResults+1]=row end
    end
    j.index=j.index+3
    if j.index>#j.candidates then
        self.profitJob=nil
        self.profitStatus:SetText(#self.profitResults.." estimates | Asking prices only; verify tradability, deposits and actual sales.")
        self:RenderProfit()
    end
end
function U:RenderProfit()
    if not self.profitDetails then return end
    local s=prefs();local rows={}
    for _,r in ipairs(self.profitResults or {}) do
        if (s.filter=="Profitable" and r.profit and r.profit>0) or (s.filter=="All priced" and r.profit~=nil) or (s.filter=="Use bags" and not r.recipe.cached and not r.stockUnknown and r.plan.cash==0) or (s.filter=="Unknown" and r.profit==nil) then rows[#rows+1]=r end
    end
    E.Sort(rows,s.sort)
    local selected=self.profitSelected;local exists=false
    for _,r in ipairs(rows) do if r==selected then exists=true;break end end
    if not exists then selected=rows[1];self.profitSelected=selected end
    local n=math.max(1,math.floor(self.profitList:GetHeight()/22))
    self.profitOffset=math.max(0,math.min(self.profitOffset or 0,math.max(0,#rows-n)))
    for i=1,n do
        local b=self.profitRows[i]
        if not b then
            b=CreateFrame("Button",nil,self.profitList);b:SetHeight(21)
            b.name=label(b);b.name:SetPoint("LEFT",3,0);b.name:SetPoint("RIGHT",-125,0);b.name:SetWordWrap(false)
            b.value=label(b);b.value:SetPoint("RIGHT",-3,0)
            b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints();b.bg:SetColorTexture(.28,.23,.14,1)
            b:SetScript("OnClick",function(btn) self.profitSelected=btn.row;self:RenderProfit() end);self.profitRows[i]=b
        end
        b:ClearAllPoints();b:SetPoint("TOPLEFT",0,-(i-1)*22);b:SetPoint("TOPRIGHT",0,-(i-1)*22)
        local r=rows[self.profitOffset+i];b.row=r
        if r then
            b.name:SetText(r.recipe.name..(r.recipe.cached and (" ["..tostring(r.recipe.owner or "cached").."]") or "")..(r.conditional and " *" or ""))
            local metric=s.sort=="ROI" and percent(r.roi) or s.sort=="Margin" and percent(r.margin) or s.sort=="Cash gain" and money(r.cashGain) or s.sort=="Cash cost" and money(r.plan.cash) or money(r.profit)
            b.value:SetText(metric)
            if s.sort=="Cash cost" then b.value:SetTextColor(.8,.8,.8) elseif r.profit and r.profit>0 then b.value:SetTextColor(.5,.85,.55) elseif r.profit and r.profit<0 then b.value:SetTextColor(1,.45,.45) else b.value:SetTextColor(.8,.8,.8) end
        end
        b.bg:SetShown(r~=nil and r==selected);b:SetShown(r~=nil)
    end
    for i=n+1,#self.profitRows do self.profitRows[i]:Hide() end
    self.profitPage:SetText(#rows.." results | "..s.sort.." | * conditional")
    local lines={}
    self.profitQueue:SetEnabled(selected~=nil and not selected.recipe.cached and not self.profitJob and not self.profitDirty)
    if selected then
        local r=selected;local sale=r.sale;local plan=r.plan
        lines[#lines+1]=r.recipe.name.." x "..r.qty.." | Minimum output "..r.output
        if r.recipe.cached then lines[#lines+1]="Cached observation ("..tostring(r.recipe.owner or "?").."): "..I.Freshness({observedAt=r.recipe.observed},false,A.Call(_G,"GetServerTime")).."; verify on character. No alt stock assumed." end
        if r.stockUnknown then lines[#lines+1]="Bag inventory unavailable; cash estimate assumes buying all inputs." end
        lines[#lines+1]="Cash cost: "..money(plan.cash).." | Economic cost: "..money(plan.value).." | Buy-only cost: "..money(r.direct.value)
        lines[#lines+1]="Vendor proceeds: "..money(sale.vendor).." ("..tostring(sale.vendorSource or "unknown")..") | AH net: "..money(sale.auction)
        lines[#lines+1]="Gross AH: "..money(sale.gross).." | Cut: "..sale.cut.."% | Posting deposit: "..money(sale.deposit).." ("..tostring(sale.depositSource or "unknown")..") | Lost deposit scenario: "..money(sale.loss)
        lines[#lines+1]="Preferred priced sale: "..tostring(sale.preferred or "Unknown").." | Profit: "..money(r.profit).." | Cash gain: "..money(r.cashGain)
        lines[#lines+1]="ROI: "..percent(r.roi).." | Margin: "..percent(r.margin).." | Break-even ask/unit: "..money(r.breakEven)
        lines[#lines+1]= "Initial capital (chosen sale channel): "..money(r.upfront)
        if sale.ask then lines[#lines+1]="Ask source: "..sale.ask.source.." / "..sale.ask.freshness.." | Listed units: "..tostring(sale.ask.quantity or "?").." | Listings: "..tostring(sale.ask.listings or "?") end
        local supply=E.Supply(r.recipe.output)
        if supply then lines[#lines+1]="Supply change: "..supply.change.." units since prior scan (not sales volume)." end
        if sale.trade~=true then lines[#lines+1]="Tradability "..(sale.trade==false and "not supported by binding type" or "unknown").."; verify in game." end
        if sale.deposit==nil then lines[#lines+1]="Deposit unknown; enter observed deposit for expiry scenarios." end
        if r.conditional then lines[#lines+1]="Conditional estimate; verify prices and sale eligibility." end
        if plan.unknown>0 then lines[#lines+1]="Unpriced material units: "..plan.unknown end
        lines[#lines+1]="Craft sequence (make vs buy):"
        for _,step in ipairs(plan.steps) do lines[#lines+1]="  "..step.name.." x "..step.crafts end
        for id,q in pairs(plan.bought) do lines[#lines+1]="  Buy "..M.ItemName(id).." x "..q.units.." | "..money(q.cost).." ("..q.source..")" end
        for id,n in pairs(plan.missing) do lines[#lines+1]="  Missing quote: "..M.ItemName(id).." x "..n end
    else lines[1]=self.profitJob and "Calculating..." or "No matching results. Open a learned profession, scan prices or enable cached recipes; try All priced or Unknown." end
    self.profitDetails:SetText(table.concat(lines,"\n"));self.profitChild:SetWidth(math.max(100,self.profitScroll:GetWidth()));self.profitChild:SetHeight(math.max(120,self.profitDetails:GetStringHeight()+8))
end
function U:ProfitQueue()
    local row=self.profitSelected
    if not row or row.recipe.cached or self.profitJob or self.profitDirty or self.scan or self.delay then return end
    local ctx=A.ProfessionContext()
    local fp=table.concat({I.revision,P.revision,self.liveRevision or 0,tostring(self.session),tostring(ctx and ctx.id)},":")
    if fp~=self.profitFingerprint then self:Message("Prices or stock changed; refresh estimates.");self:ProfitGenerate();return end
    if not own(ctx) or not self.session or ctx.id~=row.recipe.pid then self:Message("Open the current recipe profession.");return end
    local fp=table.concat({I.revision,P.revision,self.liveRevision or 0,tostring(self.session),tostring(ctx.id)},":")
    if fp~=self.profitFingerprint then self:ProfitGenerate();self:Message("Market or inventory changed. Review refreshed estimates.");return end
    local entries={}
    for _,step in ipairs(row.plan.steps) do
        local r=A.Recipe(step.id)
        if r and not r.professionID and A.Call(C_TradeSkillUI,"IsRecipeInSkillLine",step.id,step.pid)==true then r.professionID=step.pid end
        local normalized=r and E.Recipe(r,false)
        if not normalized or r.professionID~=ctx.id or A.Call(C_TradeSkillUI,"IsRecipeProfessionLearned",step.id)~=true or normalized.output~=step.output or normalized.amount~=step.amount then self:Message("Recipe changed; refresh estimates.");return end
        for id,n in pairs(step.req or {}) do if normalized.req[id]~=n then self:Message("Reagents changed; refresh estimates.");return end end
        for id,n in pairs(normalized.req) do if not step.req or step.req[id]~=n then self:Message("Reagents changed; refresh estimates.");return end end
        entries[#entries+1]={recipe=r,qty=step.crafts}
    end
    local ok,why=Q.AddBatch(entries)
    self:Message(ok and "Profit craft plan added to queue." or tostring(why))
    if ok then self:HideProfit();self:ShowQueue("Queue") end
end
