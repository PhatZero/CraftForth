local _,ns=...
local U,I,M=ns.UI,ns.Inventory,ns.CraftingModel
local function label(parent,template)
    local f=parent:CreateFontString(nil,"OVERLAY",template or "GameFontHighlightSmall");f:SetJustifyH("LEFT");return f
end
local function button(parent,title,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate");b:SetSize(w,24);b:SetText(title);b:SetScript("OnClick",fn);return b
end
local function sortedKeys(t)
    local keys={};for k in pairs(t or {}) do keys[#keys+1]=k end
    table.sort(keys);return keys
end
function U:BuildMaterials()
    if self.materials then return end
    local p=CreateFrame("Frame",nil,self.frame);self.materials=p
    p:SetPoint("TOPLEFT",self.recipeListPanel,"TOPLEFT");p:SetPoint("BOTTOMRIGHT",self.recipeDetailPanel,"BOTTOMRIGHT")
    local bg=p:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.10,.12,.15,1)
    local title=label(p,"GameFontNormalLarge");title:SetPoint("TOPLEFT",12,-10);title:SetText("Materials & Inventory")
    local back=button(p,"Crafting",90,function() self:HideMaterials() end);back:SetPoint("TOPRIGHT",-10,-8)
    self.matSearch=CreateFrame("EditBox",nil,p,"InputBoxTemplate");self.matSearch:SetAutoFocus(false);self.matSearch:SetHeight(24);self.matSearch:SetPoint("TOPLEFT",12,-42);self.matSearch:SetPoint("TOPRIGHT",-12,-42);self.matSearch:SetMaxLetters(100)
    self.matSearch:SetScript("OnTextChanged",function() if self.matBody then self.matOffset=0;self:RefreshMaterials() end end)
    self.matSearch:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    self.matMode="Inventory";self.matOffset=0
    local mode=button(p,"Inventory",115,function(b) self.matMode=self.matMode=="Inventory" and "Recipe" or self.matMode=="Recipe" and "Characters" or self.matMode=="Characters" and "Reservations" or "Inventory";b:SetText(self.matMode);self.matOffset=0;self:RefreshMaterials() end);mode:SetPoint("TOPLEFT",12,-74);self.matModeButton=mode
    local qty=CreateFrame("EditBox",nil,p,"InputBoxTemplate");qty:SetAutoFocus(false);qty:SetNumeric(true);qty:SetMaxLetters(4);qty:SetSize(45,24);qty:SetPoint("LEFT",mode,"RIGHT",8,0);qty:SetText("1");self.matQty=qty
    qty:SetScript("OnTextChanged",function() if self.matBody then self:RefreshMaterials() end end)
    local reserve=button(p,"Reserve recipe",110,function()
        local row=self.row
        if not row or not row.live or row.live.learned~=true or row.live.schematicComplete~=true then self:Message("Select a live learned recipe first.");return end
        local req,err=I.Requirements(row.live.slots,tonumber(qty:GetText()) or 0)
        if not req then self:Message(err);return end
        if I.Reserve("recipe:"..M.Key(self.pid,row.id),req) then self:Message("Recipe materials reserved (planning only).");self:RefreshMaterials() end
    end);reserve:SetPoint("LEFT",qty,"RIGHT",6,0)
    local release=button(p,"Clear recipe",90,function()
        if self.row then I.Release("recipe:"..M.Key(self.pid,self.row.id));self:RefreshMaterials() end
    end);release:SetPoint("LEFT",reserve,"RIGHT",5,0)
    self.matStatus=label(p);self.matStatus:SetPoint("TOPLEFT",12,-105);self.matStatus:SetPoint("TOPRIGHT",-12,-105);self.matStatus:SetWordWrap(false)
    self.matBody=CreateFrame("Frame",nil,p);self.matBody:SetPoint("TOPLEFT",12,-129);self.matBody:SetPoint("BOTTOMRIGHT",-12,40);self.matBody:EnableMouseWheel(true)
    self.matBody:SetScript("OnMouseWheel",function(_,d) self.matOffset=math.max(0,self.matOffset-d*3);self:RefreshMaterials() end)
    self.matLines={}
    local prev=button(p,"<",30,function() self.matOffset=math.max(0,self.matOffset-(self.matVisible or 1));self:RefreshMaterials() end);prev:SetPoint("BOTTOMRIGHT",-50,8)
    local nextb=button(p,">",30,function() self.matOffset=self.matOffset+(self.matVisible or 1);self:RefreshMaterials() end);nextb:SetPoint("BOTTOMRIGHT",-12,8)
    self.matPage=label(p);self.matPage:SetPoint("BOTTOMLEFT",12,15)
    p:SetScript("OnSizeChanged",function() if p:IsShown() then self:RefreshMaterials() end end)
    p:Hide()
end
function U:HideMaterials()
    if self.materials then self.materials:Hide() end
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
    self.materials:Show();self:RefreshMaterials()
end
function U:RefreshMaterials()
    if not self.matBody or not self.materials:IsShown() then return end
    self.materialRevision=I.revision
    local lines={}
    local query=string.lower(self.matSearch:GetText() or "")
    local function add(text,id,force)
        if force or query=="" or string.find(string.lower(text),query,1,true) or tostring(id)==query then lines[#lines+1]={text=text,id=id} end
    end
    local function sourceLines(id)
        for _,s in ipairs(I.Sources(id)) do add("    "..s.label..": "..tostring(s.count==nil and "?" or s.count).."  ["..s.state.."]",id,true) end
    end
    local char=I.character
    if not char then add("Inventory not ready. Enter the world first.",nil,true)
    elseif self.matMode=="Inventory" then
        local union={}
        for _,c in pairs(I.db.characters) do if c.identity and c.identity.region==I.identity.region then
            for _,scope in ipairs({"bags","bank"}) do for id in pairs(c[scope] and c[scope].counts or {}) do union[id]=true end end
        end end
        local shared=I.db.shared[tostring(I.identity.region)]
        for id in pairs(shared and shared.bank and shared.bank.counts or {}) do union[id]=true end
        for _,id in ipairs(sortedKeys(union)) do
            local name=M.ItemName(id);local match=query=="" or tostring(id)==query or string.find(string.lower(name),query,1,true)
            if match then
                local bag=I.BagCounts()
                add(name.."  | Bags: "..tostring(bag and (bag[id] or 0) or "?").."  | Reserved: "..I.Reserved(id),id,true)
                sourceLines(id)
            end
        end
    elseif self.matMode=="Recipe" then
        local row=self.row;local qty=tonumber(self.matQty:GetText()) or 0
        if not row then add("Select a recipe in Crafting.",nil,true)
        else
            add(row.name.." × "..qty,nil,true)
            local slots,source=M.Reagents(row)
            local req,err=I.Requirements(slots,qty)
            add(source=="live" and "Live schematic" or "Reference only - not verified",nil,true)
            if req then
                local missing=I.Missing(req,"recipe:"..M.Key(self.pid,row.id))
                for _,id in ipairs(sortedKeys(req)) do
                    local m=missing[id]
                    add(M.ItemName(id).."  | Need "..m.required.."  | Free "..tostring(m.available==nil and "?" or m.available).." | Missing "..tostring(m.missing==nil and "?" or m.missing),id,true)
                    sourceLines(id)
                    local producers=ns.Catalog.Output(id)
                    if #producers>0 then add("    "..#producers.." catalog producer(s); learning status must be verified",id,true) end
                end
            else add("Cannot calculate: "..tostring(err),nil,true) end
        end
    elseif self.matMode=="Characters" then
        for _,key in ipairs(sortedKeys(I.db.characters)) do
            local c=I.db.characters[key]
            if c.identity and c.identity.region==I.identity.region then
                add((c.identity.name or "?").." - "..(c.identity.realm or "?"),nil,true)
                for _,pid in ipairs(sortedKeys(c.professions)) do
                    local p=c.professions[pid];local known=0;for _,r in pairs(p.recipes or {}) do if r.learned then known=known+1 end end
                    add("    "..tostring(p.name or pid).." "..tostring(p.rank or "?").."/"..tostring(p.maxRank or "?").." | "..known.." observed learned recipes",nil,true)
                end
            end
        end
    else
        for _,key in ipairs(sortedKeys(char.reservations)) do
            add(key,nil,true)
            for _,id in ipairs(sortedKeys(char.reservations[key])) do add("    "..M.ItemName(id).." × "..char.reservations[key][id],id,true) end
        end
        add("Reservations protect CraftForth craft requests; native crafting can still consume items.",nil,true)
    end
    self.matStatus:SetText("Free = unlocked bags minus other reservations. Bank/alt stock may be cached.")
    local count=math.max(1,math.floor(self.matBody:GetHeight()/19))
    self.matVisible=count
    self.matOffset=math.min(math.max(0,self.matOffset),math.max(0,#lines-count))
    for i=1,count do
        local fs=self.matLines[i]
        if not fs then fs=label(self.matBody);fs:SetWordWrap(false);self.matLines[i]=fs end
        fs:ClearAllPoints();fs:SetPoint("TOPLEFT",0,-(i-1)*19);fs:SetPoint("TOPRIGHT",0,-(i-1)*19)
        local r=lines[self.matOffset+i];fs:SetText(r and r.text or "");fs:SetShown(r~=nil)
    end
    for i=count+1,#self.matLines do self.matLines[i]:Hide() end
    self.matPage:SetText(#lines==0 and "No results" or (self.matOffset+1).."–"..math.min(#lines,self.matOffset+count).." of "..#lines)
end
