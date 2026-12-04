local _,ns=...
local U,P=ns.UI,ns.Pricing
local function label(p,t) local f=p:CreateFontString(nil,"OVERLAY",t or "GameFontHighlightSmall");f:SetJustifyH("LEFT");return f end
local function button(p,t,w,fn) local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate");b:SetSize(w,24);b:SetText(t);b:SetScript("OnClick",fn);return b end
local function edit(p,w) local e=CreateFrame("EditBox",nil,p,"InputBoxTemplate");e:SetSize(w,24);e:SetAutoFocus(false);e:SetNumeric(true);e:SetMaxLetters(10);e:SetScript("OnEscapePressed",function(b) b:ClearFocus() end);return e end
local function money(n) if n==nil then return "Unknown" end;local sign=n<0 and "-" or "";n=math.abs(n);return sign..string.format("%dg %02ds %02dc",math.floor(n/10000),math.floor(n/100)%100,n%100) end
function U:BuildMarket()
    if self.marketPanel then return end
    local p=CreateFrame("Frame",nil,self.frame);self.marketPanel=p
    p:SetPoint("TOPLEFT",self.recipeListPanel,"TOPLEFT");p:SetPoint("BOTTOMRIGHT",self.recipeDetailPanel,"BOTTOMRIGHT")
    local bg=p:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.10,.12,.15,1)
    local title=label(p,"GameFontNormalLarge");title:SetPoint("TOPLEFT",12,-10);title:SetText("Market & Prices")
    local back=button(p,"Crafting",90,function() self:HideMarket() end);back:SetPoint("TOPRIGHT",-10,-8)
    local house=button(p,P.house=="faction" and "Faction house" or "Neutral house",120,function(b) if P.SetHouse(P.house=="faction" and "neutral" or "faction") then b:SetText(P.house=="faction" and "Faction house" or "Neutral house");self:RefreshMarket() end end);house:SetPoint("TOPLEFT",12,-43)
    local scan=button(p,"Scan selected AH",145,function() local ok,err=P.BeginScan(P.house);if not ok then self:Message(err) end;self:RefreshMarket() end);scan:SetPoint("LEFT",house,"RIGHT",6,0)
    local cancel=button(p,"Cancel",70,function() P.Cancel();self:RefreshMarket() end);cancel:SetPoint("LEFT",scan,"RIGHT",6,0)
    local profit=button(p,"Profitability",105,function() self:ShowProfit() end);profit:SetPoint("LEFT",cancel,"RIGHT",6,0)
    local help=label(p);help:SetPoint("TOPLEFT",12,-75);help:SetPoint("TOPRIGHT",-12,-75);help:SetText("Select the actual auction house you are visiting before scanning.");help:SetWordWrap(true)
    self.marketStatus=label(p);self.marketStatus:SetPoint("TOPLEFT",12,-101);self.marketStatus:SetPoint("TOPRIGHT",-12,-101);self.marketStatus:SetWordWrap(true)
    local l=label(p);l:SetPoint("TOPLEFT",12,-143);l:SetText("Item ID")
    local item=edit(p,85);item:SetPoint("TOPLEFT",12,-163);self.marketItem=item
    local ql=label(p);ql:SetPoint("TOPLEFT",107,-143);ql:SetText("Quantity")
    local qty=edit(p,65);qty:SetPoint("LEFT",item,"RIGHT",10,0);qty:SetText("1");self.marketQty=qty
    local pl=label(p);pl:SetPoint("TOPLEFT",182,-143);pl:SetText("Override (copper/unit)")
    local price=edit(p,110);price:SetPoint("LEFT",qty,"RIGHT",10,0)
    local save=button(p,"Set",50,function() if not P.Manual(tonumber(item:GetText()),tonumber(price:GetText()) or 0) then self:Message("Enter a valid ID and positive copper price.") end;self:RefreshMarket() end);save:SetPoint("LEFT",price,"RIGHT",5,0)
    local clear=button(p,"Clear",55,function() P.Manual(tonumber(item:GetText()),nil);self:RefreshMarket() end);clear:SetPoint("LEFT",save,"RIGHT",3,0)
    local picked=button(p,"Selected recipe",120,function() local r=self.row;local id=r and (r.live and r.live.outputItemID or r.static and r.static.outputItemID);if id then item:SetText(tostring(id)) end end);picked:SetPoint("TOPLEFT",12,-196)
    local provider=button(p,"Auctionator: OFF",140,function(b) ns.db.settings.auctionatorFallback=not ns.db.settings.auctionatorFallback;b:SetText(ns.db.settings.auctionatorFallback and "Auctionator: ON" or "Auctionator: OFF");P.revision=P.revision+1;self:RefreshMarket() end);provider:SetPoint("LEFT",picked,"RIGHT",8,0)
    provider:SetText(ns.db.settings.auctionatorFallback and "Auctionator: ON" or "Auctionator: OFF")
    local scroll=CreateFrame("ScrollFrame",nil,p,"UIPanelScrollFrameTemplate");scroll:SetPoint("TOPLEFT",12,-230);scroll:SetPoint("BOTTOMRIGHT",-30,10)
    local child=CreateFrame("Frame",nil,scroll);child:SetSize(300,200);scroll:SetScrollChild(child)
    local result=label(child);result:SetPoint("TOPLEFT");result:SetPoint("TOPRIGHT");result:SetJustifyV("TOP");result:SetWordWrap(true);self.marketResult=result;self.marketChild=child
    p:SetScript("OnSizeChanged",function() child:SetWidth(math.max(100,scroll:GetWidth()));if p:IsShown() then self:RefreshMarket() end end)
    item:SetScript("OnTextChanged",function() self:RefreshMarket() end);qty:SetScript("OnTextChanged",function() self:RefreshMarket() end)
    p:Hide()
end
function U:ShowMarket()
    if self.HideDiscovery then self:HideDiscovery() end
    if self.HideProfit then self:HideProfit() end
    if self.HideQueue then self:HideQueue() end
    if self.HideLeveling then self:HideLeveling() end
    if not self.frame or not self.frame:IsShown() then return end
    if self.HideMaterials then self:HideMaterials() end
    self:BuildMarket();self.recipeListPanel:Hide();self.recipeDetailPanel:Hide();self.marketPanel:Show();self:RefreshMarket()
end
function U:HideMarket()
    if self.marketPanel then self.marketPanel:Hide() end
    if self.recipeListPanel then self.recipeListPanel:Show();self.recipeDetailPanel:Show() end
end
function U:RefreshMarket()
    if not self.marketPanel or not self.marketPanel:IsShown() then return end
    self.marketRevision=P.revision
    local m,key=P.Market()
    self.marketStatus:SetText((key or "Market unknown").." | "..P.Status().."\nScan estimates; not executable quotes.")
    local id=tonumber(self.marketItem:GetText());local qty=tonumber(self.marketQty:GetText()) or 1
    local lines={}
    if id and id>0 and qty>0 then
        local q,err=P.Quote(id,qty,{allowAuctionator=ns.db.settings.auctionatorFallback==true})
        local v=P.Vendor(id,qty);local sell,src=P.VendorSell(id)
        lines[#lines+1]=ns.CraftingModel.ItemName(id).." x "..qty
        lines[#lines+1]="Auction cost: "..(q and money(q.cost).." ("..q.source..", "..q.freshness..", "..q.units.." units)" or tostring(err))
        if q and q.median then lines[#lines+1]="Lowest: "..money(q.unitCopper).." | weighted median: "..money(q.median).." | listed units: "..q.quantity end
        if q and q.outlier then lines[#lines+1]="Warning: lowest ask is less than one third of weighted median." end
        if q and not q.depthKnown then lines[#lines+1]="Depth unknown; estimate only." end
        lines[#lines+1]="Observed vendor purchase: "..(v and money(v.cost).." ("..v.merchant..")" or "Unknown")
        lines[#lines+1]="Vendor resale: "..money(sell and sell*qty).." ("..tostring(src or "unknown")..")"
        lines[#lines+1]="Estimated auction net at lowest ask: "..money(q and P.Net(q.unitCopper*qty,P.Cut())).." (before lost deposits)"
        lines[#lines+1]="\nRecent scan history (min / median / listed):"
        local h=m and m.history[id] or {}
        for i=#h,math.max(1,#h-5),-1 do local r=h[i];lines[#lines+1]=tostring(date and date("%m/%d %H:%M",r.at) or r.at).."  "..money(r.minimum).." / "..money(r.median).." / "..r.quantity end
        if #h==0 then lines[#lines+1]="No scan history." end
    else lines[1]="Enter an item ID or select a recipe output." end
    self.marketResult:SetText(table.concat(lines,"\n"));self.marketChild:SetHeight(math.max(200,self.marketResult:GetStringHeight()+8))
end
