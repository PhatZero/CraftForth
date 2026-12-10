local addonName, ns = ...
ns = ns or {}
ns.version = "1.0a10"
ns.schemaVersion = 1

function ns.InitializeDB(existing)
    if type(existing) ~= "table" then existing = {} end
    local schema = tonumber(existing.schemaVersion) or 0
    if schema~=schema or schema<0 or schema%1~=0 then return nil,"Invalid saved-data schema; back up CraftForth.lua before resetting." end
    if schema > ns.schemaVersion then
        return nil, "Saved data belongs to a newer CraftForth version."
    end
    if type(existing.settings) ~= "table" then existing.settings = {} end
    if type(existing.characters) ~= "table" then existing.characters = {} end
    if type(existing.markets) ~= "table" then existing.markets = {} end
    if type(existing.inventory)~="table" then existing.inventory={} end
    for _,key in ipairs({"characters","shared"}) do
        if type(existing.inventory[key])~="table" then existing.inventory[key]={} end
        for k,v in pairs(existing.inventory[key]) do if type(v)~="table" then existing.inventory[key][k]=nil end end
    end
    for k,v in pairs(existing.markets) do if type(v)~="table" then existing.markets[k]=nil end end
    existing.schemaVersion = ns.schemaVersion
    return existing
end

function ns.Print(message)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFD9B267CraftForth:|r " .. tostring(message))
    end
end

ns.errors={}
function ns.RecordError(where,err)
    local msg=tostring(where)..": "..tostring(err)
    for _,row in ipairs(ns.errors) do if row.message==msg then row.count=row.count+1;return end end
    ns.errors[#ns.errors+1]={message=msg,count=1}
    if #ns.errors>20 then table.remove(ns.errors,1) end
    ns.Print("Internal error; /cf errors: "..msg)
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
    if ns.API and not ns.API.Build().supported then ns.Print("Unsupported client; CraftForth requires Forever interface 16001.");return end
    SLASH_CRAFTFORTH1 = "/craftforth"
    SLASH_CRAFTFORTH2 = "/cf"
    if ns.API then ns.API.Start() end
    if ns.Inventory then ns.Inventory.Start() end
    if ns.Pricing then ns.Pricing.Start() end
    if ns.Queue then ns.Queue.Start() end
    if ns.UI then ns.UI:Start() end
    SlashCmdList.CRAFTFORTH = function(message)
        message=string.lower((message or ""):match("^%s*(.-)%s*$"))
        if message=="errors" then
            if #ns.errors==0 then ns.Print("No captured event errors this session.") end
            for _,row in ipairs(ns.errors) do ns.Print(row.message.." (x"..row.count..")") end
            return
        end
        if message=="refresh" and ns.UI then ns.UI:RefreshProfession();return end
        if message=="replace off" and ns.UI then
            ns.db.settings.craftingUI.autoOpen=false;ns.UI:Native();ns.Print("Automatic replacement disabled.");return
        end
        if message=="native" and ns.UI then ns.UI:Native();return end
        if message=="version" then ns.Print(ns.version.." (local QA)");return end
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
