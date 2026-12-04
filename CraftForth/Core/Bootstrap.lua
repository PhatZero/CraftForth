local addonName, ns = ...
ns = ns or {}
ns.version = "0.1.0-dev"
ns.schemaVersion = 1

function ns.InitializeDB(existing)
    if type(existing) ~= "table" then existing = {} end
    local schema = tonumber(existing.schemaVersion) or 0
    if schema > ns.schemaVersion then
        return nil, "Saved data belongs to a newer CraftForth version."
    end
    if type(existing.settings) ~= "table" then existing.settings = {} end
    if type(existing.characters) ~= "table" then existing.characters = {} end
    if type(existing.markets) ~= "table" then existing.markets = {} end
    existing.schemaVersion = ns.schemaVersion
    return existing
end

function ns.Print(message)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFD9B267CraftForth:|r " .. tostring(message))
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
    if event ~= "ADDON_LOADED" or name ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    local db, err = ns.InitializeDB(CraftForthDB)
    if not db then
        ns.Print(err)
        return
    end
    CraftForthDB = db
    ns.db = db
    SLASH_CRAFTFORTH1 = "/craftforth"
    SLASH_CRAFTFORTH2 = "/cf"
    if ns.API then ns.API.Start() end
    if ns.Inventory then ns.Inventory.Start() end
    if ns.Pricing then ns.Pricing.Start() end
    if ns.Queue then ns.Queue.Start() end
    if ns.UI then ns.UI:Start() end
    SlashCmdList.CRAFTFORTH = function(message)
        local discoveryModes={collection="Collection",gathering="Gathering",camping="Camping",perks="Perks"}
        if discoveryModes[message] and ns.UI then ns.UI:Show();ns.UI:ShowDiscovery(discoveryModes[message]);return end
        if message == "profit" and ns.UI then ns.UI:Show();ns.UI:ShowProfit();return end
        if message == "queue" and ns.UI then ns.UI:Show();ns.UI:ShowQueue("Queue");return end
        if message == "shopping" and ns.UI then ns.UI:Show();ns.UI:ShowQueue("Shopping");return end
        if message == "leveling" and ns.UI then ns.UI:Show();ns.UI:ShowLeveling();return end
        if message == "prices" and ns.Pricing then ns.Pricing.Diagnostics();return end
        if message == "market" and ns.UI then ns.UI:Show();ns.UI:ShowMarket();return end
        if message == "inventory" and ns.Inventory then ns.Inventory.Diagnostics();return end
        if message == "materials" and ns.UI then ns.UI:Show();ns.UI:ShowMaterials();return end
        if message == "minimap" and ns.UI then ns.UI:ToggleMinimap();return end
        if message == "data" and ns.Catalog then ns.Catalog.Diagnostics(); return end
        if message == "api" and ns.API then ns.API.Diagnostics(); return end
        if ns.UI then ns.UI:Toggle();return end
        ns.Print("Development build " .. ns.version)
    end
end)
