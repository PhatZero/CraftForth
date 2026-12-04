-- Manifest-wide synthetic frame smoke test. Not a live game client.
local frames={}
local Methods={}
local function new(parent)
    local f=setmetatable({parent=parent,shown=true,width=400,height=300,scale=1,scripts={},text="",enabled=true},{__index=Methods})
    frames[#frames+1]=f;return f
end
function CreateFrame(_,name,parent) local f=new(parent);if name then _G[name]=f end;return f end
function Methods:CreateFontString() return new(self) end
function Methods:CreateTexture() return new(self) end
function Methods:SetScript(k,fn) self.scripts[k]=fn end
function Methods:HookScript(k,fn) local prev=self.scripts[k];self.scripts[k]=function(...) if prev then prev(...) end;fn(...) end end
function Methods:SetSize(w,h) self.width=w;self.height=h end
function Methods:SetWidth(w) self.width=w end
function Methods:SetHeight(h) self.height=h end
function Methods:GetWidth() return self.width end
function Methods:GetHeight() return self.height end
function Methods:GetStringHeight() return 100 end
function Methods:SetScale(s) self.scale=s end
function Methods:GetEffectiveScale() return self.scale end
function Methods:GetFrameLevel() return 1 end
function Methods:GetCenter() return 500,400 end
function Methods:IsShown() return self.shown end
function Methods:Show() local changed=not self.shown;self.shown=true;if changed and self.scripts.OnShow then self.scripts.OnShow(self) end end
function Methods:Hide() local changed=self.shown;self.shown=false;if changed and self.scripts.OnHide then self.scripts.OnHide(self) end end
function Methods:SetShown(v) if v then self:Show() else self:Hide() end end
function Methods:SetText(v) assert(type(v)=="string" or type(v)=="number","bad text");local changed=self.text~=tostring(v);self.text=tostring(v);if changed and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false) end end
function Methods:GetText() return self.text end
function Methods:SetEnabled(v) self.enabled=not not v end
function Methods:SetTexture() return true end
for _,name in ipairs({"RegisterEvent","UnregisterEvent","SetPoint","ClearAllPoints","SetAllPoints","SetJustifyH","SetJustifyV","SetWordWrap","SetTextColor","SetColorTexture","SetBackdrop","SetBackdropBorderColor","SetClampedToScreen","SetMovable","SetResizable","SetResizeBounds","SetMinResize","SetFrameStrata","EnableMouse","EnableMouseWheel","RegisterForDrag","RegisterForClicks","SetFrameLevel","SetTexCoord","SetAutoFocus","SetMaxLetters","SetNumeric","ClearFocus","SetMinMaxValues","SetValue","SetStatusBarTexture","SetStatusBarColor","SetScrollChild","StartMoving","StartSizing","StopMovingOrSizing"}) do Methods[name]=function() end end
UIParent=new();Minimap=new(UIParent);WorldMapFrame=new(UIParent);WorldMapFrame:Hide()
SlashCmdList={};UISpecialFrames={};CraftForthDB=nil
GetBuildInfo=function() return "1.60.1","70888","",16001 end
GetServerTime=function() return 1000 end
GetTime=function() return 100 end
UnitGUID=function() return "Player-1" end
UnitFullName=function() return "Tester","Realm" end
GetCurrentRegion=function() return 1 end
UnitFactionGroup=function() return "Alliance" end
local combat=false
InCombatLockdown=function() return combat end
IsLoggedIn=function() return true end
NUM_BAG_SLOTS=0
C_Container={GetContainerNumSlots=function() return 0 end,GetContainerItemInfo=function() end}
C_SkillInfo={GetSkillLineInfoByID=function(id) return {skillID=id,name="Profession",rank=50,maxRank=75} end,GetNumSkillLines=function() return 0 end}
local ns={}
for line in io.lines("CraftForth/CraftForth.toc") do
    if line:match("%.lua$") then assert(loadfile("CraftForth/"..line))("CraftForth",ns) end
end
local boot=frames[#frames];boot.scripts.OnEvent(boot,"ADDON_LOADED","CraftForth")
assert(ns.version=="1.0a2" and ns.db and ns.UI.frame and ns.Inventory.character)
local U=ns.UI
local command=SlashCmdList.CRAFTFORTH
command("  CF  ") -- unknown falls back to toggle
assert(U.frame:IsShown())
U.filter="All";U:RefreshList();assert(#U.rows>0 and U.row)
local paths={{"materials","materials"},{"market","marketPanel"},{"leveling","levelPanel"},{"queue","queuePanel"},{"shopping","queuePanel"},{"profit","profitPanel"},{"collection","discoveryPanel"},{"gathering","discoveryPanel"},{"camping","discoveryPanel"},{"perks","discoveryPanel"}}
for _,p in ipairs(paths) do
    command(p[1]);assert(U[p[2]] and U[p[2]]:IsShown(),p[1].." did not open")
    assert(not U.recipeListPanel:IsShown() and not U.recipeDetailPanel:IsShown(),p[1].." overlaps Crafting")
    for _,k in ipairs({"materials","marketPanel","levelPanel","queuePanel","profitPanel","discoveryPanel"}) do if k~=p[2] and U[k] then assert(not U[k]:IsShown(),p[1].." overlaps "..k) end end
end
U:HideDiscovery();assert(U.recipeListPanel:IsShown())
WorldMapFrame:Show();assert(not U.frame:IsShown());WorldMapFrame:Hide();assert(U.frame:IsShown())
combat=true;ns.API.frame.scripts.OnEvent(ns.API.frame,"PLAYER_REGEN_DISABLED");assert(not U.frame:IsShown())
combat=false;ns.API.frame.scripts.OnEvent(ns.API.frame,"PLAYER_REGEN_ENABLED");assert(U.frame:IsShown())
local before=#ns.errors
table.insert(ns.API.listeners,function() error("synthetic diagnostic") end)
ns.API.frame.scripts.OnEvent(ns.API.frame,"PLAYER_LOGIN");assert(#ns.errors==before+1)
command("errors");command("version")
assert(ns.Queue.State() and ns.Pricing.Market())
print("Manifest-wide UI smoke tests passed")
