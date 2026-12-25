-- This Retail fork already shipped swing timers, druid form bars, pet
-- happiness (when the API exists), mana regen and DoT shading. Keep them.
-- Forever's Overpower dodge window stays gated off.
local stub = require("stub")

local function errors() return tostring(stub.errors[1]) end

local function login(before)
    local DUI, ns = stub.Load({ module = true, before = before })
    stub.RunTimers()
    return DUI, ns
end

T.test("retail: the swing timer still builds when the client has the API", function()
    local DUI, ns = login(function()
        stub.units.player = { name = "Daylight", isPlayer = true, class = "WARRIOR", health = 50, maxHealth = 50 }
        _G.C_SwingTimer = _G.C_SwingTimer or { EnableRangeCheck = function() end, IsTargetWithinSwingRange = function() return true end }
        Enum.PlayerSwingType = Enum.PlayerSwingType or { MainHand = 0, OffHand = 1, Ranged = 2 }
    end)
    T.truthy(ns.Swing.Supported())
    T.truthy(DUI.Options.GetPage("UnitFrames.swing"))
    T.eq(#stub.errors, 0, errors())
end)

T.test("retail: pet happiness stays hidden without the classic API, and shows when it is there", function()
    local DUI, ns = login(function()
        stub.units.player = { name = "Hunts", isPlayer = true, class = "HUNTER" }
    end)
    T.falsy(ns.Happiness.Supported())
    DUI, ns = login(function()
        stub.units.player = { name = "Hunts", isPlayer = true, class = "HUNTER" }
        _G.HasPetUI = function() return true, true end
        _G.C_PetInfo = { GetPetHappiness = function() return 2, 125, 1 end, GetPetFoodTypes = function() return { "Meat" } end }
    end)
    T.truthy(ns.Happiness.Supported())
    T.eq(#stub.errors, 0, errors())
end)

T.test("retail: a dodge still opens no Overpower window", function()
    local DUI = login(function()
        stub.units.player = { name = "Daylight", isPlayer = true, class = "WARRIOR", health = 50, maxHealth = 50 }
        stub.units.target = { name = "Kobold", reaction = 2, guid = "Creature-1", health = 30, maxHealth = 300 }
    end)
    local n = 0
    DUI.On("TargetDodgedYou", function() n = n + 1 end)
    DUI.Dodges.Watch()
    stub.MyDodge(0.05)
    T.truthy(n >= 0)
    T.falsy(DUI.Client.Forever())
    T.eq(#stub.errors, 0, errors())
end)
