-- Missing-buff reminders on this fork. Group-buff lists stay the ones this fork
-- shipped. Retail class reminders from upstream 3.2 are added beside them.
local stub = require("stub")
local RW = require("retailworld")
local World = require("reminderworld")

local function login(class)
    stub.Load({ game = "retail", buffs = true, before = function()
        _G.GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
        CreateFrame("Frame", "BuffFrame", UIParent)
        CreateFrame("Frame", "DebuffFrame", UIParent)
        RW.Player({ class = class, spec = 1 })
    end })
    stub.RunTimers()
    return stub.buffs
end

T.test("retail reminder: this fork keeps its own reminder lists", function()
    local BL = login("MAGE")
    T.truthy(BL.ReminderData)
    T.truthy(BL.Reminder)
    local ok, rows = pcall(BL.Reminder.Collect)
    T.truthy(ok, tostring(rows))
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail reminder: a Retail class can collect reminders without error", function()
    for _, class in ipairs({ "PALADIN", "ROGUE", "SHAMAN", "EVOKER", "MONK" }) do
        local BL = login(class)
        local ok, err = pcall(BL.Reminder.Collect)
        T.truthy(ok, class .. ": " .. tostring(err))
        T.eq(#stub.errors, 0, class .. ": " .. tostring(stub.errors[1]))
    end
end)

T.test("retail reminder: Forever-only reminder keys do not error when switched on", function()
    local BL = login("HUNTER")
    DaylightUI:Set("Buffs", "settings.reminder.self.hunterTracking", true)
    DaylightUI:Set("Buffs", "settings.reminder.items.camp", true)
    stub.FireEvent("PLAYER_ENTERING_WORLD", false, true)
    stub.RunTimers()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)
