local frame = {}
function frame:RegisterEvent(event) self.event = event end
function frame:UnregisterEvent(event) assert(self.event == event); self.event = nil end
function frame:SetScript(_, callback) self.callback = callback end
function CreateFrame() return frame end
SlashCmdList = {}
local ns = {}
assert(loadfile("CraftForth/Core/Bootstrap.lua"))("CraftForth", ns)
assert(frame.event == "ADDON_LOADED")
frame.callback(frame, "ADDON_LOADED", "OtherAddon")
assert(ns.db == nil)
frame.callback(frame, "ADDON_LOADED", "CraftForth")
assert(CraftForthDB.schemaVersion == 1 and ns.db == CraftForthDB)
assert(SLASH_CRAFTFORTH1 == "/craftforth" and SLASH_CRAFTFORTH2 == "/cf")
assert(type(SlashCmdList.CRAFTFORTH) == "function")
local old = {settings = {scale = 1.25}, characters = {A = {}}, markets = {}}
assert(ns.InitializeDB(old) == old and old.settings.scale == 1.25)
assert(ns.InitializeDB({schemaVersion=99}) == nil)
assert(type(ns.InitializeDB(false).settings) == "table")
print("Bootstrap tests passed")
