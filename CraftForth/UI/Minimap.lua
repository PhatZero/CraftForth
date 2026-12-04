local _, ns = ...
local U=ns.UI
local function config() return ns.db.settings.craftingUI end
function U:UpdateMinimap()
    local b=self.minimap
    if not b then return end
    local s=config()
    local a=type(s.minimapAngle)=="number" and s.minimapAngle or 215
    if a~=a or a==math.huge or a==-math.huge then a=215 end
    local theta=math.rad(a)
    local radius=math.max(1,math.min(Minimap:GetWidth(),Minimap:GetHeight())/2+3)
    b:ClearAllPoints();b:SetPoint("CENTER",Minimap,"CENTER",math.cos(theta)*radius,math.sin(theta)*radius)
    b:SetShown(s.hideMinimap~=true)
end
function U:StartMinimap()
    if self.minimap or not Minimap then return end
    local b=CreateFrame("Button","CraftForthMinimapButton",Minimap)
    self.minimap=b
    b:SetSize(30,30);b:SetFrameStrata("MEDIUM");b:SetFrameLevel(Minimap:GetFrameLevel()+8)
    local icon=b:CreateTexture(nil,"ARTWORK");icon:SetPoint("CENTER");icon:SetSize(20,20)
    icon:SetTexture("Interface\\AddOns\\CraftForth\\Media\\Icon");icon:SetTexCoord(0,1,0,1)
    local ring=b:CreateTexture(nil,"OVERLAY");ring:SetSize(52,52);ring:SetPoint("TOPLEFT");ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick",function(_,mouse)
        if mouse=="RightButton" then config().hideMinimap=true;self:UpdateMinimap();ns.Print("Minimap hidden. /cf minimap restores it.")
        else self:Toggle() end
    end)
    b:SetScript("OnDragStart",function(btn)
        btn:SetScript("OnUpdate",function()
            local scale=Minimap:GetEffectiveScale()
            local x,y=GetCursorPosition();local mx,my=Minimap:GetCenter()
            if not mx or not my or not scale or scale<=0 then return end
            local dx,dy=x/scale-mx,y/scale-my
            local angle
            if math.atan2 then angle=math.atan2(dy,dx)
            elseif dx==0 then angle=dy>=0 and math.pi/2 or -math.pi/2
            else angle=math.atan(dy/dx)+(dx<0 and math.pi or 0) end
            config().minimapAngle=math.deg(angle);self:UpdateMinimap()
        end)
    end)
    b:SetScript("OnDragStop",function(btn) btn:SetScript("OnUpdate",nil) end)
    b:SetScript("OnEnter",function(btn)
        if not GameTooltip then return end
        GameTooltip:SetOwner(btn,"ANCHOR_LEFT");GameTooltip:AddLine("CraftForth",1,.82,.4)
        GameTooltip:AddLine("Left-click: open / close",1,1,1)
        GameTooltip:AddLine("Drag: move around minimap",1,1,1)
        GameTooltip:AddLine("Right-click: hide",1,1,1);GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    if Minimap.HookScript then Minimap:HookScript("OnSizeChanged",function() if not (InCombatLockdown and InCombatLockdown()) then self:UpdateMinimap() end end) end
    self:UpdateMinimap()
end
function U:ToggleMinimap()
    config().hideMinimap=not config().hideMinimap
    self:StartMinimap();self:UpdateMinimap()
end
