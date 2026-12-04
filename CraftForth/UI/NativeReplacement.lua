local _,ns=...
local U,A=ns.UI,ns.API
local function combat() return InCombatLockdown and InCombatLockdown() end
local function shown(f) return f and f.IsShown and f:IsShown() end
local function own(c)
    if not c or c.linked==true or c.guild==true or c.npc==true or c.guildMember==true then return false end
    local skill=A.KnownProfessions()[c.id]
    return skill and skill.rank>0 or type(c.skill)=="number" and c.skill>0
end
-- Keep the native session alive. Never call Hide on it to claim the display.
function U:RestoreNative()
    local saved=self.nativeState
    if not saved then return true end
    if combat() then self.nativeRestorePending=true;return false end
    local f=saved.frame
    local ok,err=pcall(function()
        f:SetScale(saved.scale)
        f:SetAlpha(saved.alpha)
        if saved.strata then f:SetFrameStrata(saved.strata) end
        if saved.mouse~=nil then f:EnableMouse(saved.mouse) end
    end)
    if not ok then if ns.RecordError then ns.RecordError("native restore",err) end;return false end
    self.nativeState=nil;self.nativeRestorePending=nil
    if shown(f) and type(UpdateUIPanelPositions)=="function" then pcall(UpdateUIPanelPositions,f) end
    return true
end
function U:ClaimNative()
    if combat() or self.suppress or not self.session or not self.frame:IsShown() or not own(A.ProfessionContext()) then return false end
    local f=_G.ProfessionsFrame
    if not shown(f) or not f.GetAlpha or not f.SetAlpha or not f.SetScale or not f.GetScale then return false end
    if self.nativeState then
        if self.nativeState.frame~=f then return false end
        if f:GetAlpha()==0 and f:GetScale()==.001 then return true end
        local ok=pcall(function() f:SetAlpha(0);f:SetScale(.001) end)
        return ok
    end
    local scale,alpha=f:GetScale(),f:GetAlpha()
    if type(scale)~="number" or scale<=0 or type(alpha)~="number" or alpha<=0 then return false end
    local mouse
    if f.IsMouseEnabled then mouse=f:IsMouseEnabled() end
    self.nativeState={frame=f,scale=scale,alpha=alpha,mouse=mouse,strata=f.GetFrameStrata and f:GetFrameStrata()}
    local ok,err=pcall(function()
        f:SetAlpha(0)
        f:SetScale(.001)
        if f.SetFrameStrata then f:SetFrameStrata("BACKGROUND") end
        if mouse~=nil then f:EnableMouse(false) end
    end)
    if not ok then self:RestoreNative();if ns.RecordError then ns.RecordError("native replacement",err) end;return false end
    return true
end
function U:Native()
    self.suppress=true;self.mapHidden=false;self.combatHidden=false
    self:RestoreNative()
    self.intentionalHide=true;self.frame:Hide();self.intentionalHide=nil
    if not self.session and not combat() then
        self.bookBypass=true
        if type(ProfessionsBookFrame_LoadUI)=="function" then pcall(ProfessionsBookFrame_LoadUI) end
        local book=_G.ProfessionsBookFrame
        if book and type(ShowUIPanel)=="function" then pcall(ShowUIPanel,book) elseif book then book:Show() end
        self.bookBypass=shown(book) or nil
    end
end
function U:Close()
    self.suppress=true;self.mapHidden=false;self.combatHidden=false
    local f=self.nativeState and self.nativeState.frame
    self:RestoreNative()
    self.intentionalHide=true;self.frame:Hide();self.intentionalHide=nil
    if self.session and shown(f) and not combat() then
        -- Close via the normal panel mechanism; do not replace its event handlers.
        if type(HideUIPanel)=="function" then pcall(HideUIPanel,f) else pcall(f.Hide,f) end
    end
end
function U:NativeTick()
    if self.nativeRestorePending and not combat() then self:RestoreNative() end
    if combat() or (WorldMapFrame and WorldMapFrame:IsShown()) then return end
    local book=_G.ProfessionsBookFrame
    if not shown(book) then self.bookBypass=nil end
    if shown(book) and not self.bookBypass then
        if type(HideUIPanel)=="function" then pcall(HideUIPanel,book) else pcall(book.Hide,book) end
        if not shown(book) then self:Show();self:RefreshProfessionNav() end
    end
    local native=_G.ProfessionsFrame
    if shown(native) and not self.session then
        self.suppress=false;self.session=true;self:Show()
    end
    if not self.session or self.suppress then return end
    if self.nativeState and not shown(self.nativeState.frame) then self:RestoreNative();return end
    if self.frame:IsShown() and not self.mapHidden and not self.combatHidden then
        local ctx=A.ProfessionContext()
        if ctx and (ctx.linked==true or ctx.guild==true or ctx.npc==true or ctx.guildMember==true) then
            self:Native();self:Message("Linked or unsupported profession view: use Default UI.");return
        end
        if ctx then self:ClaimNative() end
    elseif shown(native) and not self.suppress and not self.mapHidden and not self.combatHidden then
        self:Show()
    end
end
