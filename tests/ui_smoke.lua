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
function Methods:GetScale() return self.scale end
function Methods:GetChildren() return unpack(self.children or {}) end
function Methods:GetAlpha() return self.alpha or 1 end
function Methods:SetAlpha(v) self.alpha=v end
function Methods:IsMouseEnabled() return self.mouse~=false end
function Methods:EnableMouse(v) self.mouse=v end
function Methods:GetFrameStrata() return self.strata or "HIGH" end
function Methods:SetFrameStrata(v) self.strata=v end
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
for _,name in ipairs({"RegisterEvent","UnregisterEvent","SetPoint","ClearAllPoints","SetAllPoints","SetJustifyH","SetJustifyV","SetWordWrap","SetTextColor","SetColorTexture","SetBackdrop","SetBackdropBorderColor","SetClampedToScreen","SetMovable","SetResizable","SetResizeBounds","SetMinResize","EnableMouseWheel","RegisterForDrag","RegisterForClicks","SetFrameLevel","SetTexCoord","SetAutoFocus","SetMaxLetters","SetNumeric","ClearFocus","SetMinMaxValues","SetValue","SetStatusBarTexture","SetStatusBarColor","SetScrollChild","SetNormalFontObject","SetDisabledFontObject","StartMoving","StartSizing","StopMovingOrSizing"}) do Methods[name]=function() end end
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
C_SkillInfo={GetSkillLineInfoByID=function(id) if id==171 or id==197 then return {skillID=id,name="Profession",rank=50,maxRank=75} end end,GetNumSkillLines=function() return 0 end}
local ns={}
for line in io.lines("CraftForth/CraftForth.toc") do
    if line:match("%.lua$") then assert(loadfile("CraftForth/"..line))("CraftForth",ns) end
end
local boot=frames[#frames];boot.scripts.OnEvent(boot,"ADDON_LOADED","CraftForth")
assert(ns.version=="1.0a11" and ns.db and ns.UI.frame and ns.Inventory.character)
local U=ns.UI
local command=SlashCmdList.CRAFTFORTH
command("  CF  ") -- unknown falls back to toggle
assert(U.frame:IsShown())
assert(U.profButtons[171]:IsShown() and U.profButtons[197]:IsShown() and not U.profButtons[164]:IsShown())
U.filter="All";U:RefreshList();assert(#U.rows>0 and U.row)
-- Premium recipe details: live schematic, grouped prices, reagent counts, empty-state cleanup.
local oldBags,oldPrice=ns.API.Bags,ns.CraftingModel.Price
ns.API.Bags=function() return {counts={[4234]=7,[2321]=4},items={{itemID=4234,count=7,locked=false},{itemID=2321,count=4,locked=false}}} end
ns.CraftingModel.Price=function() return 1200,2500,900 end
local demo={id=999001,name="Barbaric Shoulders",static={id=999001,yellow=170,green=180,gray=190,learnSkillHint=150,sourceHints={"trainer"},tools={}},live={id=999001,learned=true,schematicComplete=true,outputItemID=5964,quantityMin=1,quantityMax=1,slots={{required=true,quantity=8,options={{itemID=4234}}},{required=true,quantity=2,options={{itemID=2321}}}}}}
U:Details(demo)
assert(U.title:GetText()=="Barbaric Shoulders" and U.recipeMeta:GetText()=="Learned recipe")
assert(U.recipeFacts:IsShown() and U.marketFacts:IsShown() and U.reagentCard:IsShown() and not U.emptyDetail:IsShown())
assert(U.reagents[1].count:GetText()=="7 / 8" and U.reagents[2].count:GetText()=="4 / 2")
assert(U.marketFacts.rows[1].value:GetText()=="0g 12s 00c")
assert(U.marketFacts.rows[2].value:GetText()=="0g 09s 00c")
local outputFound=false
for _,r in ipairs(U.recipeFacts.rows) do if r.key:GetText()=="Output per craft" then assert(r.value:GetText()=="1");outputFound=true end end
assert(outputFound and U.queueAdd.enabled)
ns.CraftingModel.Price=function() return nil,nil,nil end
U:Details(demo);assert(U.marketFacts.rows[1].key:GetText()=="No price estimates" and not U.marketFacts.rows[2]:IsShown())
U:Details(nil);assert(U.emptyDetail:IsShown() and not U.recipeFacts:IsShown() and not U.reagentCard:IsShown() and not U.marketFacts:IsShown() and not U.reagents[1]:IsShown() and not U.queueAdd.enabled)
ns.API.Bags=oldBags;ns.CraftingModel.Price=oldPrice;U:RefreshList()
-- Material card rendering: live counts, reservations, source freshness and empty search.
command("materials")
local I=ns.Inventory
local originalBags,originalUnlocked,originalSources=I.BagCounts,I.UnlockedCounts,I.Sources
local saved=I.character.bags
I.character.bags={counts={[4234]=7}}
I.BagCounts=function() return {[4234]=7} end
I.UnlockedCounts=function() return {[4234]=5} end
I.Sources=function(id) return {{kind="bags",label="Bags",count=7,state="live"},{kind="bank",label="Personal bank",count=8,state="cached 1d"},{kind="shared",label="Shared bank",state="unknown"},{kind="alt",label="Alt bank",count=3,state="cached 10h"}} end
assert(I.Reserve("ui-smoke",{[4234]=2}))
U.matSearch:SetText("4234");U:RefreshMaterials()
assert(#U.matRecords==1 and U.matCards[1]:IsShown())
assert(U.matCards[1].metrics[1].value:GetText()=="7" and U.matCards[1].metrics[2].value:GetText()=="2" and U.matCards[1].metrics[3].value:GetText()=="3")
assert(U.matCards[1].line1:GetText():find("Personal bank: 8",1,true) and U.matCards[1].line2:GetText():find("Alt bank: 3",1,true))
I.UnlockedCounts=function() return nil end;U:RefreshMaterials();assert(U.matCards[1].metrics[3].value:GetText()=="?")
U.matTabs.Reservations.scripts.OnClick();assert(#U.matRecords==1 and U.matCards[1].metrics[1].value:GetText()=="2")
U.matTabs.Inventory.scripts.OnClick();U.matSearch:SetText("not a real item");assert(U.matEmpty:IsShown() and not U.matCards[1]:IsShown())
I.Release("ui-smoke");I.character.bags=saved;I.BagCounts=originalBags;I.UnlockedCounts=originalUnlocked;I.Sources=originalSources
U.matSearch:SetText("");U:HideMaterials()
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
-- Simulated native profession panel retains its session while concealed.
ProfessionsFrame=new(UIParent);ProfessionsFrame:SetSize(700,600);ProfessionsFrame:SetScale(.85);ProfessionsFrame:SetAlpha(.9)
local child=new(ProfessionsFrame);local disabledChild=new(ProfessionsFrame);disabledChild:EnableMouse(false)
ProfessionsFrame.children={child,disabledChild}
local controlsValidated=0;ProfessionsFrame.CraftingPage={ValidateControls=function() controlsValidated=controlsValidated+1 end}
local originalContext=ns.API.ProfessionContext
ns.API.ProfessionContext=function() return {id=171,skill=50,maxSkill=75,linked=false,guild=false,npc=false} end
ns.API.frame.scripts.OnEvent(ns.API.frame,"TRADE_SKILL_SHOW")
assert(U.session and U.frame:IsShown() and ProfessionsFrame:IsShown())
assert(ProfessionsFrame:GetAlpha()==0 and ProfessionsFrame:GetScale()==.85 and not ProfessionsFrame:IsMouseEnabled() and not child:IsMouseEnabled())
assert(ProfessionsFrame:GetWidth()==700 and ProfessionsFrame:GetHeight()==600 and ProfessionsFrame:GetFrameStrata()=="HIGH")
ProfessionsFrame:SetAlpha(.9);child:EnableMouse(true);U:NativeTick();assert(ProfessionsFrame:GetAlpha()==0 and ProfessionsFrame:GetScale()==.85 and not child:IsMouseEnabled())
command("native");assert(not U.frame:IsShown() and ProfessionsFrame:IsShown() and U.session)
assert(ProfessionsFrame:GetScale()==.85 and ProfessionsFrame:GetAlpha()==.9 and ProfessionsFrame:IsMouseEnabled() and child:IsMouseEnabled() and not disabledChild:IsMouseEnabled())
assert(controlsValidated==1)
U:NativeTick();assert(not U.frame:IsShown() and ProfessionsFrame:GetAlpha()==.9)
command("");assert(U.frame:IsShown() and ProfessionsFrame:GetAlpha()==0)
command("replace off");U:NativeTick();assert(not U.frame:IsShown() and child:IsMouseEnabled() and ProfessionsFrame:GetAlpha()==.9)
ns.API.frame.scripts.OnEvent(ns.API.frame,"TRADE_SKILL_SHOW");U:NativeTick();assert(not U.frame:IsShown() and ProfessionsFrame:GetAlpha()==.9)
ns.db.settings.craftingUI.autoOpen=true
command("");assert(U.frame:IsShown() and ProfessionsFrame:GetAlpha()==0)
WorldMapFrame:Show();assert(not U.frame:IsShown() and U.session and ProfessionsFrame:GetAlpha()==0)
WorldMapFrame:Hide();assert(U.frame:IsShown() and ProfessionsFrame:GetAlpha()==0)
HideUIPanel=function(f) f:Hide();ns.API.frame.scripts.OnEvent(ns.API.frame,"TRADE_SKILL_CLOSE") end
U:Close();assert(not U.frame:IsShown() and not ProfessionsFrame:IsShown() and not U.session and ProfessionsFrame:GetScale()==.85)
ProfessionsFrame:Show();ns.API.frame.scripts.OnEvent(ns.API.frame,"TRADE_SKILL_SHOW");assert(U.frame:IsShown() and ProfessionsFrame:GetAlpha()==0)
U.frame:Hide();assert(not U.session and not ProfessionsFrame:IsShown() and ProfessionsFrame:GetAlpha()==.9)
ProfessionsFrame:Show();ns.API.ProfessionContext=function() return {id=171,skill=50,maxSkill=75,linked=true} end
ns.API.frame.scripts.OnEvent(ns.API.frame,"TRADE_SKILL_SHOW");U:NativeTick();assert(not U.frame:IsShown() and ProfessionsFrame:GetAlpha()==.9)
ns.API.ProfessionContext=originalContext
-- Reproduce 0/0 child rank and a valid learned recipe on a child skill line.
local owner=197
C_TradeSkillUI={GetBaseProfessionInfo=function() return {professionID=owner,skillLevel=150,maxSkillLevel=225} end,
GetChildProfessionInfo=function() return {professionID=owner+10000,skillLevel=0,maxSkillLevel=0} end,
IsTradeSkillLinked=function() return false end,IsTradeSkillGuild=function() return false end,IsNPCCrafting=function() return false end,
GetAllRecipeIDs=function() local t={};for i=1,60 do t[i]=990000+i end;return t end,
GetFilteredRecipeIDs=function() return {990001,990002} end,
GetRecipeInfo=function(id) return {name="Test "..id,learned=id<=990002,categoryID=id==990001 and 11 or 12} end,
GetCategoryInfo=function(id) return {name=id==11 and "Materials" or "Armor"} end,
GetProfessionInfoByRecipeID=function(id) if id==990001 then return {professionID=owner+10000,parentProfessionID=owner} elseif id==990002 then return nil else return {professionID=333} end end,
IsRecipeProfessionLearned=function() return true end}
for _,pid in ipairs({197,171,164,185}) do
    owner=pid;ProfessionsFrame:Show();ns.API.frame.scripts.OnEvent(ns.API.frame,"TRADE_SKILL_SHOW")
    assert(U.filter=="Learned" and U.scan and U.context.skill==150)
    local scan=U.scan;U:ScanTick();ns.API.frame.scripts.OnEvent(ns.API.frame,"TRADE_SKILL_LIST_UPDATE");U:BeginScan();assert(U.scan==scan)
    while U.scan do U:ScanTick() end
    assert(#U.rows==2 and U.live[990001].learned and U.live[990002].professionID==pid and not U.live[990003])
    assert(U.rank==150 and U.scanReport:find("2 learned",1,true))
    assert(ns.db.settings.craftingUI.recipeListMode=="native")
    assert(#U.displayRows==4 and U.displayRows[1].header and U.displayRows[1].name=="Armor")
    assert(U.buttons[1]:GetHeight()==27 and not U.buttons[2].difficulty:IsShown())
    ns.db.settings.craftingUI.recipeListMode="status";U:Layout()
    assert(#U.displayRows==3 and U.displayRows[1].header and U.displayRows[1].state=="unknown")
    assert(U.buttons[1]:GetHeight()==41)
    ns.db.settings.craftingUI.recipeListMode="native";U:Layout()
    U.collapsed[U.displayRows[1].key]=true;U:RefreshList();assert(#U.displayRows==3 and #U.rows==2)
    ns.db.settings.craftingUI.recipeListMode="native";U:Close()
end
C_TradeSkillUI=nil
ProfessionsBookFrame=new(UIParent);ProfessionsBookFrame:Show();U:NativeTick();assert(not ProfessionsBookFrame:IsShown() and U.frame:IsShown())
-- Refuse to conceal protected interactive children; restore everything already changed.
U.session=true;U.suppress=false;ProfessionsFrame:Show();U.frame:Show()
ns.API.ProfessionContext=function() return {id=171,skill=50,maxSkill=75,linked=false} end
child.IsProtected=function() return true end
assert(not U:ClaimNative() and child:IsMouseEnabled() and ProfessionsFrame:IsMouseEnabled() and ProfessionsFrame:GetAlpha()==.9)
child.IsProtected=nil;ns.API.ProfessionContext=originalContext
local before=#ns.errors
table.insert(ns.API.listeners,function() error("synthetic diagnostic") end)
ns.API.frame.scripts.OnEvent(ns.API.frame,"PLAYER_LOGIN");assert(#ns.errors==before+1)
command("errors");command("version")
assert(ns.Queue.State() and ns.Pricing.Market())
print("Manifest-wide UI smoke tests passed")
