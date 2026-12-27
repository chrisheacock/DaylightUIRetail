-- This Retail fork already shipped Legacy, campfire, flight and battleground timers.
-- The group finder is Retail's own. Forever map pins stay off. Forever Overpower stays off.
local stub = require("stub")

local function clean(where)
    T.eq(#stub.errors, 0, where .. ": " .. tostring(stub.errors[1]))
end

T.test("retail: the Legacy window still builds", function()
    local LW = require("legacyworld")
    stub.Load({ game = "retail", before = LW.world() })
    T.truthy(stub.legacy.Window.frame, "the window")
    clean("legacy")
end)

local function expectRow(what, hidden)
    local O = DaylightUI.Options
    local page = O.GetPage("windows")
    for _, g in ipairs(page.groups) do
        for _, item in ipairs(g.items) do
            if item.key == what or item.label == what then return T.eq(O.IsHidden(page, item), hidden, what) end
        end
    end
    T.truthy(false, "no row " .. what)
end

T.test("retail off: Forever's group finder window is never made, retail has its own", function()
    local LW = require("lfgworld")
    stub.Load({ game = "retail", before = LW.world() })
    local ns = stub.lfg
    T.isnil(ns.Window.frame, "Forever's window")
    T.isnil(ns.Window.swap, "Forever's switch between the two windows")
    T.truthy(ns.Retail.frame, "Retail's window")
    T.truthy(ns.Data and ns.Rows, "the pieces other windows use are there")
    stub.FireEvent("CHAT_MSG_WHISPER", "need a tank?", "Mira Dawnsong", "", "", "Mira Dawnsong", "", 0, 0, "", 0, 7, "")
    T.eq(#ns.Whispers.Log(), 1, "whispers kept")
    stub.FireEvent("WHO_LIST_UPDATE")
    T.isnil(ns.Window.whoAt, "Forever's window hears no /who answer")
    stub.RunTimers()
    expectRow("Sort activities by", true)
    expectRow("Sort solo players by", true)
    expectRow("Daylight UI style group finder window", false)
    expectRow("Whispers kept", false)
    expectRow("Ask to Join message", false)
    for _, c in ipairs({ { "scale", 1.1 }, { "whisperLog", 50 }, { "enabled", false }, { "enabled", true } }) do
        DaylightUI:Set("GroupFinder", c[1], c[2])
        stub.RunTimers()
    end
    T.isnil(ns.Window.frame, "Forever's window after its settings changed")
    T.truthy(ns.Retail.Ours(), "Retail's window is on again")
    clean("lfg")
end)

T.test("retail off: the group role is never set by Daylight UI", function()
    local LW = require("lfgworld")
    stub.Load({ game = "retail", before = LW.world() })
    LW.state.roles = { tank = true, healer = false, dps = false }
    LW.state.entry = { activityIDs = { 1 } }
    stub.FireEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    LW.Group(2, true)
    LW.ClientRole("DAMAGER")
    stub.FireEvent("LFG_LIST_ROLE_UPDATE")
    stub.RunTimers()
    T.eq(#LW.Calls("UnitSetRole"), 0, "UnitSetRole never called")
    T.eq(LW.state.role, "DAMAGER", "the role the game gave stays")
    -- Started by hand it still does nothing.
    stub.lfg.Listing.WatchRole()
    LW.Group(1, true)
    stub.FireEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    LW.Group(2, true)
    LW.ClientRole("HEALER")
    T.eq(#LW.Calls("UnitSetRole"), 0, "nor after asking it to watch")
    clean("lfg role")
end)

T.test("retail: the campfire and flight timer still start", function()
    stub.Load({ game = "retail", qol = true, before = function() stub.SetAuras("player", "HELPFUL", {}) end })
    T.truthy(stub.qol.Campfire, "campfire")
    T.truthy(stub.qol.Flight, "flight")
    T.truthy(DaylightUI.Options.GetPage("QoL.flight"), "flight page")
    clean("qol")
end)

T.test("retail: Forever map pins stay off the map", function()
    stub.Load({ game = "retail", skins = true })
    T.eq(#stub.skins.MapPins.TRAVEL, 0)
    T.eq(#stub.skins.MapPins.ENTRANCES, 0)
    clean("map")
end)
