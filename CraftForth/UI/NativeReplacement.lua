local _,ns=...
local U,A=ns.UI,ns.API
local function combat() return InCombatLockdown and InCombatLockdown() end
local function shown(f) return f and f.IsShown and f:IsShown() end
local function own(c) return c and c.linked==false and c.guild==false and c.npc==false and c.guildMember~=true end
-- Keep the native session alive. Never call Hide on it to claim the display.
function U:RestoreNative()
    local saved=self.nativeState
    if not saved then return true end
    if combat() then self.nativeRestorePending=true;return false end
    local f=saved.frame
    local ok,err=pcall(function()
        f:SetSize(saved.width,saved.height)
        f:SetAlpha(saved.alpha)
        if saved.mouse~=nil then f:EnableMouse(saved.mouse) end
    end)
    if not ok then if ns.RecordError then ns.RecordError("native restore",err) end;return false end
    self.nativeState=nil;self.nativeRestorePending=nil
    return true
end
function U:ClaimNative()
    if combat() or self.suppress or not self.session or not self.frame:IsShown() or not own(A.ProfessionContext()) then return false end
    local f=_G.ProfessionsFrame
    if not shown(f) or not f.GetAlpha or not f.SetAlpha or not f.SetSize then return false end
    if self.nativeState then return self.nativeState.frame==f end
    local w,h,alpha=f:GetWidth(),f:GetHeight(),f:GetAlpha()
    if type(w)~="number" or w<1 or type(h)~="number" or h<1 or type(alpha)~="number" or alpha<=0 then return false end
    local mouse
    if f.IsMouseEnabled then mouse=f:IsMouseEnabled() end
    self.nativeState={frame=f,width=w,height=h,alpha=alpha,mouse=mouse}
    local ok,err=pcall(function()
        f:SetAlpha(0)
        f:SetSize(1,1)
        if mouse~=nil then f:EnableMouse(false) end
    end)
    if not ok then self:RestoreNative();if ns.RecordError then ns.RecordError("native replacement",err) end;return false end
    return true
end
function U:Native()
    self.suppress=true;self.mapHidden=false;self.combatHidden=false
    self:RestoreNative()
    self.intentionalHide=true;self.frame:Hide();self.intentionalHide=nil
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
    if not self.session or self.suppress then return end
    if self.nativeState and not shown(self.nativeState.frame) then self:RestoreNative();return end
    if self.frame:IsShown() and not self.mapHidden and not self.combatHidden then
        local ctx=A.ProfessionContext()
        if ctx and not own(ctx) then
            self:Native();self:Message("Linked or unsupported profession view: use Default UI.");return
        end
        if ctx and not self.scan and not self.delay then self:ClaimNative() end
    end
end
