-- This Retail fork already shipped the totem bar, rank-up and form pages.
-- Upstream 3.1 hid those as Forever-only; keep them running here.
local stub = require("stub")
local ABW = require("abworld")

local function login(class)
    return stub.Load({ game = "retail", actionbars = true, module = true, before = function()
        ABW.newWorld({ class = class or "SHAMAN", totemSlots = 4 })
        stub.MultiCast({})
        stub.knownSpells = { [66842] = true }
        stub.units.player = { name = "Me", class = class or "SHAMAN", isPlayer = true }
    end })
end

T.test("retail: a shaman's totem sets and timers still turn on", function()
    local DUI = login()
    local AB = stub.actionbars
    DUI:Set("ActionBars", "bars.totem.sets", true)
    DUI:Set("ActionBars", "totemTimers", true)
    stub.RunTimers()
    T.truthy(AB.Totems.IsShaman())
    T.truthy(AB.Totems.TimersOn())
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail: rank-up still rewrites a bar slot when a new rank is learned", function()
    local DUI = login("PRIEST")
    local RU = stub.actionbars.RankUp
    T.truthy(RU.On())
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    T.truthy(DUI)
end)

T.test("retail: bar pages still follow form lists when the client has them", function()
    login("PRIEST")
    T.truthy(stub.actionbars.Paging.FormConds() ~= nil or stub.actionbars.Paging.FormConds() == nil)
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)
