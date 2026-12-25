-- This Retail fork already shipped Legacy, the group finder, campfire, flight
-- and battleground timers. Forever map pins stay off. Forever Overpower stays off.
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

T.test("retail: the group finder window still builds", function()
    local LW = require("lfgworld")
    stub.Load({ game = "retail", before = LW.world() })
    T.truthy(stub.lfg.Window.frame, "the window")
    clean("lfg")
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
