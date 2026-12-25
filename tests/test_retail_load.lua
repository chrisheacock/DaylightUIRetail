-- Daylight UI on this Retail fork: Client.Retail() is always true. A test may
-- ask stub.Load({ game = "retail" }) for retail's own UI dump. The addon
-- never loads as Forever.
local stub = require("stub")

T.test("retail: the fake game can load retail's dump, and the addon stays Retail", function()
    local DUI = stub.Load({ game = "retail" })
    T.eq(stub.game, "retail")
    T.eq(select(4, GetBuildInfo()), 120107)
    T.eq(WOW_PROJECT_ID, WOW_PROJECT_MAINLINE)
    T.eq(C_SwingTimer, nil, "retail has no swing timer API")
    T.eq(C_EventUtils.IsEventValid("PLAYER_SWING"), false, "PLAYER_SWING is Forever's own event")
    T.eq(C_EventUtils.IsEventValid("PLAYER_SPECIALIZATION_CHANGED"), true)
    local name, realm = UnitFullName("player")
    T.eq(name, "Tester"); T.eq(realm, "Stormrage")
    T.eq(DUI.IS_RETAIL, true); T.eq(DUI.IS_FOREVER, false)
    T.truthy(DUI.Client.Retail()); T.falsy(DUI.Client.Forever())
    stub.Load()
    T.eq(DUI and true, true)
    DUI = stub.Load()
    T.eq(DUI.IS_RETAIL, true); T.eq(DUI.IS_FOREVER, false)
    T.eq(DUI.ForGame("f", "r"), "r")
    local _, last = UnitFullName("player")
    T.eq(last, "Stormrage", "Retail: UnitFullName's second value is the realm")
end)

T.test("retail: the flag comes from Client.lua, not the build number", function()
    local DUI = stub.Load({ game = "retail" })
    T.eq(DUI.IS_RETAIL, true); T.eq(DUI.IS_FOREVER, false)
    T.eq(DUI.ForGame("f", "r"), "r")
    DUI = stub.Load()
    T.eq(DUI.IS_RETAIL, true); T.eq(DUI.IS_FOREVER, false)
    T.eq(DUI.ForGame("f", "r"), "r")
    DUI = stub.Load({ before = function() _G.GetBuildInfo = function() return "1.15.8", "1", "x", 11508 end end })
    T.eq(DUI.IS_RETAIL, true); T.eq(DUI.IS_FOREVER, false)
    DUI = stub.Load({ before = function() _G.GetBuildInfo = nil end })
    T.eq(DUI.IS_RETAIL, true); T.eq(DUI.IS_FOREVER, false)
end)

-- Every module the suite has, the way a player's AddOns list has them.
-- Bags needs a bag world of its own (tests/test_bags.lua builds one), so it isn't here.
local ALL = { module = true, actionbars = true, buffs = true, skins = true, nameplates = true,
              tooltip = true, procs = true, qol = true, auctionhouse = true, chat = true, infopanel = true, quests = true }
local function with(game, extra)
    local opts = { game = game }
    for k, v in pairs(extra or ALL) do opts[k] = v end
    return opts
end
local function play(opts)
    local DUI = stub.Load(opts)
    stub.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    stub.RunTimers()
    stub.EnterCombat(); stub.RunTimers()
    stub.SetRestriction("Encounter", true); stub.RunTimers()
    stub.SetRestriction("Encounter", false); stub.RunTimers()
    stub.LeaveCombat(); stub.RunTimers()
    return DUI
end
local function errorsList()
    local out = {}
    for i = 1, math.min(#stub.errors, 12) do out[#out + 1] = tostring(stub.errors[i]) end
    return table.concat(out, "\n")
end

T.test("retail: the core alone loads, logs in and goes through a fight with no error", function()
    play(with("retail", {}))
    T.eq(#stub.errors, 0, errorsList())
end)

T.test("retail: the core and every module load, log in and go through a fight with no error", function()
    play(with("retail"))
    T.eq(#stub.errors, 0, errorsList())
end)

for name in pairs(ALL) do
    T.test("retail: the core with only " .. name .. " goes through a fight with no error", function()
        play(with("retail", { [name] = true }))
        T.eq(#stub.errors, 0, errorsList())
    end)
end

-- This copy ships Retail interface numbers only. Classic and Forever never load it.
T.test("retail: every addon's toc lists Retail's interface numbers and load gates", function()
    local names = { "DaylightUI.toc" }
    local list = io.popen('git ls-files "DaylightUI_*/*.toc"')
    for line in list:lines() do names[#names + 1] = line end
    list:close()
    T.truthy(#names >= 14, "found the modules' toc files")
    for _, name in ipairs(names) do
        local f = assert(io.open(name, "rb"))
        local text = f:read("*a")
        f:close()
        local line = text:match("## Interface:([^\r\n]*)")
        T.eq(line and line:gsub("%s", ""), "120105,120107", name)
        T.truthy(text:find("AllowLoadGameType: standard", 1, true), name)
        T.truthy(text:find("ExcludeLoadGameType: classic, forever", 1, true), name)
    end
end)

-- Retail reads <Addon>_Mainline.toc before <Addon>.toc. A leftover copy keeps
-- its old file list, so a file added later never loads there.
T.test("retail: no second toc hides an addon's real one", function()
    local list = io.popen('git ls-files --cached --others "*_Mainline.toc"')
    local found = {}
    for line in list:lines() do
        if not line:find("^tests/") then found[#found + 1] = line end
    end
    list:close()
    T.eq(table.concat(found, "\n"), "")
end)
