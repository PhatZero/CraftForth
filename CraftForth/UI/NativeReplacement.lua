local _,ns=...
local U,A=ns.UI,ns.API
local function combat() return InCombatLockdown and InCombatLockdown() end
local function shown(f) return f and f.IsShown and f:IsShown() end
local function own(c)
    if not c or c.linked==true or c.guild==true or c.npc==true or c.guildMember==true then return false end
    local skill=A.KnownProfessions()[c.id]
    return skill and skill.rank>0 or type(c.skill)=="number" and c.skill>0
end
-- Preserve native geometry, anchors, strata and the trade-skill session.
-- Never shrink/reparent the frame: third-party panels can be anchored to it.
local function replacementEnabled()
    local config=ns.db and ns.db.settings and ns.db.settings.craftingUI
    return not config or config.autoOpen~=false
end
local function protected(f)
    return f.IsProtected and f:IsProtected()
end
local function mute(saved,f)
    if f.IsMouseEnabled and f.EnableMouse and f:IsMouseEnabled() then
        if protected(f) then error("Protected native mouse region") end
        if saved.mouse[f]==nil then saved.mouse[f]=true end
        f:EnableMouse(false)
    end
    if f.GetChildren then
        for _,child in ipairs({f:GetChildren()}) do
            if shown(child) then mute(saved,child) end
        end
    end
end
function U:RestoreNative()
    local saved=self.nativeState
    if not saved then self.nativeRestorePending=nil;return true end
    if combat() then self.nativeRestorePending=true;return false end
    local f=saved.frame
    local success=true
    -- Each restoration is independent: one failed child must not strand the root.
    local ok,err=pcall(f.SetAlpha,f,saved.alpha)
    if not ok then success=false;if ns.RecordError then ns.RecordError("native alpha restore",err) end end
    for child,value in pairs(saved.mouse) do
        local restored,why=pcall(child.EnableMouse,child,value)
        if restored then saved.mouse[child]=nil
        else success=false;if ns.RecordError then ns.RecordError("native mouse restore",why) end end
    end
    if not success then self.nativeRestorePending=true;return false end
    self.nativeState=nil;self.nativeRestorePending=nil
    return true
end
function U:ClaimNative()
    if not replacementEnabled() or self.nativeRestorePending or combat() or self.suppress or not self.session or not self.frame:IsShown() or not own(A.ProfessionContext()) then return false end
    local f=_G.ProfessionsFrame
    if not shown(f) or not f.GetAlpha or not f.SetAlpha then return false end
    if self.nativeState and self.nativeState.frame~=f then
        if not self:RestoreNative() then return false end
    end
    if not self.nativeState then
        local alpha=f:GetAlpha()
        if type(alpha)~="number" or alpha<=0 or protected(f) then return false end
        self.nativeState={frame=f,alpha=alpha,mouse={}}
    end
    local saved=self.nativeState
    local ok,err=pcall(function()
        -- Do not touch native size, scale, strata, points or secure controls.
        mute(saved,f)
        if f:GetAlpha()~=0 then f:SetAlpha(0) end
    end)
    if not ok then
        self:RestoreNative()
        self.suppress=true
        self.intentionalHide=true;self.frame:Hide();self.intentionalHide=nil
        self:Message("Native replacement unavailable; Default UI retained.")
        if ns.RecordError then ns.RecordError("native replacement",err) end
        return false
    end
    return true
end
function U:Native()
    self.suppress=true;self.mapHidden=false;self.combatHidden=false
    local restored=self:RestoreNative()
    self.intentionalHide=true;self.frame:Hide();self.intentionalHide=nil
    -- A deliberate handoff should not be immediately reclaimed by polling.
    self.bookBypass=true
    if restored and self.session and not combat() then
        local page=_G.ProfessionsFrame and _G.ProfessionsFrame.CraftingPage
        if page and type(page.ValidateControls)=="function" then
            local ok,err=pcall(page.ValidateControls,page)
            if not ok and ns.RecordError then ns.RecordError("native controls",err) end
        end
    end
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
    local restored=self:RestoreNative()
    self.intentionalHide=true;self.frame:Hide();self.intentionalHide=nil
    if restored and self.session and shown(f) and not combat() then
        -- Close via the normal panel mechanism; do not replace its event handlers.
        if type(HideUIPanel)=="function" then pcall(HideUIPanel,f) else pcall(f.Hide,f) end
    end
end
function U:NativeTick()
    if self.nativeRestorePending and not combat() then self:RestoreNative() end
    if not replacementEnabled() then
        if self.nativeState then self:RestoreNative() end
        return
    end
    if combat() or (WorldMapFrame and WorldMapFrame:IsShown()) then return end
    local book=_G.ProfessionsBookFrame
    if not shown(book) and not self.suppress then self.bookBypass=nil end
    if shown(book) and (not self.bookBypass or not self.suppress) then
        if type(HideUIPanel)=="function" then pcall(HideUIPanel,book) else pcall(book.Hide,book) end
        if not shown(book) then self:Show();self:RefreshProfessionNav() end
    end
    local native=_G.ProfessionsFrame
    if shown(native) and not self.session and not self.suppress then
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
