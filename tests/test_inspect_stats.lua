local stub = require("stub")
local CW = require("charworld")
local IW = require("inspectworld")

-- The stats beside the inspect window: what their gear gives
-- (Inspect/Stats.lua, Inspect/StatsPanel.lua, Windows/Side.lua).

local function load(spec)
    spec = spec or {}
    if spec.stats == nil then spec.stats = true end
    stub.Load({ before = IW.world(spec) })
    return stub.inspect
end

local function frame(n)
    for _ = 1, n or 1 do
        stub.RunTimers()
        DaylightUI.Win.Followers.Tick()
        local d = DaylightUI.Win.Feel.Driver()
        if d then stub.RunOnUpdate(d, 1 / 30) end
        local m = DaylightUI.Motion.Driver()
        if m then stub.RunOnUpdate(m, 1 / 30) end
    end
end

-- A rogue in hit and crit gear, an enchanted helm, two pieces of one set.
local function rogue()
    return { target = {
        [1] = CW.item("Nightslayer Cover", { quality = 4, level = 71, enchantId = 2543, enchant = "+8 Agility",
            stats = { ITEM_MOD_AGILITY_SHORT = 20, ITEM_MOD_HIT_RATING_SHORT = 10, ITEM_MOD_CRIT_RATING_SHORT = 14 } }),
        [11] = CW.item("Blackstone Ring", { stats = { ITEM_MOD_HIT_RATING_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 6 } }),
        [10] = CW.item("Devilsaur Gauntlets", { set = 143,
            stats = { ITEM_MOD_ATTACK_POWER_SHORT = 28, ITEM_MOD_CRIT_RATING_SHORT = 14, ITEM_MOD_STAMINA_SHORT = 9 } }),
        [7] = CW.item("Devilsaur Leggings", { set = 143, stats = { ITEM_MOD_AGILITY_SHORT = 10 } }),
        [16] = CW.item("Core Hound Tooth", { stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 50, ITEM_MOD_ATTACK_POWER_SHORT = 10 } }),
    } }
end
local SETS = { [143] = { name = "Devilsaur Armor", items = { 1, 2 } } }
local function mine()
    return { items = { Head = CW.item("Lionheart Helm", { stats = { ITEM_MOD_HIT_RATING_SHORT = 5, ITEM_MOD_STRENGTH_SHORT = 20,
        ITEM_MOD_STAMINA_SHORT = 30 } }) } }
end

local function opened(spec)
    local ns = load(spec)
    IW.Inspect("target")
    frame(40)
    T.eq(#stub.errors, 0, stub.errors[1])
    return ns, ns.Window.frame, ns.StatsPanel.side
end

-- The drawn row for a stat key, or nil.
local function row(side, key)
    for _, r in ipairs(side.panel.drawn or {}) do if r.key == key then return r end end
end

T.test("stats: hit and crit from every slot add up, enchants too", function()
    local ns = load({ gear = rogue(), sets = SETS })
    IW.Inspect("target")
    frame(40)
    local s = ns.Stats.Read("target")
    T.eq(s.totals.ITEM_MOD_HIT_RATING_SHORT, 20, "helm and ring")
    T.eq(s.totals.ITEM_MOD_CRIT_RATING_SHORT, 28)
    T.eq(s.totals.ITEM_MOD_AGILITY_SHORT, 38, "the helm's enchant counts")
    T.eq(s.totals.ITEM_MOD_ATTACK_POWER_SHORT, 38)
    T.isnil(s.totals.ITEM_MOD_DAMAGE_PER_SECOND_SHORT, "a weapon's damage per second doesn't add up")
    T.eq(#s.from.ITEM_MOD_CRIT_RATING_SHORT, 2, "which items give it")
    T.eq(#s.sets, 1)
    T.eq(s.sets[1].name, "Devilsaur Armor"); T.eq(s.sets[1].worn, 2); T.eq(s.sets[1].total, 2)
end)

T.test("stats: every stat the game reports gets a row, an unknown key lands under Other", function()
    _G.ITEM_MOD_NEW_THING_SHORT = "Mystery"
    local gear = rogue()
    gear.target[2] = CW.item("Odd Choker", { stats = { ITEM_MOD_NEW_THING_SHORT = 3, EMPTY_SOCKET_RED = 1 } })
    local _, _, side = opened({ gear = gear, sets = SETS })
    for _, key in ipairs({ "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_AGILITY_SHORT",
        "ITEM_MOD_STAMINA_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT" }) do
        T.truthy(row(side, key), key .. " has a row")
    end
    local odd = row(side, "ITEM_MOD_NEW_THING_SHORT")
    T.truthy(odd, "the unknown stat shows")
    T.eq(odd and odd.group, "other")
    T.eq(odd and odd.name:GetText(), "Mystery", "in the game's own word")
    T.isnil(row(side, "EMPTY_SOCKET_RED"), "an empty socket is no stat")
    T.isnil(row(side, "ITEM_MOD_SPELL_POWER_SHORT"), "a stat nobody has stays out")
    _G.ITEM_MOD_NEW_THING_SHORT = nil
end)

T.test("stats: only their gear, no comparison with yours", function()
    local _, _, side = opened({ gear = rogue(), sets = SETS, char = mine() })
    local hit = row(side, "ITEM_MOD_HIT_RATING_SHORT")
    T.eq(hit.them:GetText(), "20")
    T.rgb({ hit.them:GetTextColor() }, { DaylightUI.Style.Pop() }, "their number pops")
    T.isnil(hit.diff, "no vs you column")
    T.isnil(side.panel.diffHead, "no vs you heading")
    T.isnil(row(side, "ITEM_MOD_STRENGTH_SHORT"), "a stat only you have gets no row")
end)

-- The game's stat list can name one resistance twice, under its old and new name.
T.test("stats: a resistance named twice on one item counts once, under one row", function()
    local gear = rogue()
    gear.target[15] = CW.item("Fireproof Cloak", { stats = { RESISTANCE2_NAME = 13, ITEM_MOD_FIRE_RESISTANCE_SHORT = 13 } })
    local _, _, side = opened({ gear = gear, sets = SETS })
    T.eq(row(side, "RESISTANCE2_NAME").them:GetText(), "13")
    T.isnil(row(side, "ITEM_MOD_FIRE_RESISTANCE_SHORT"), "no second fire resistance row under Other")
end)

-- Retail gear shows the stats it lists. Attributes do not turn into attack power,
-- health, or percent crit the way Forever's sheet does.
local function attrs(class, level, offhand)
    local gear = { target = {
        [1] = CW.item("Helm of Might", { stats = { ITEM_MOD_STRENGTH_SHORT = 50, ITEM_MOD_STAMINA_SHORT = 30 } }),
        [7] = CW.item("Legplates", { stats = { ITEM_MOD_AGILITY_SHORT = 40, ITEM_MOD_INTELLECT_SHORT = 20 } }),
        [17] = offhand,
    } }
    local units = {
        player = { name = "Me", class = "MAGE", level = 60, isPlayer = true, guid = "Player-1" },
        target = { name = "Garrick", class = class, level = level or 60, isPlayer = true, guid = "Player-2" },
    }
    return opened({ gear = gear, units = units })
end
local function num(side, key) local r = row(side, key); return r and r.them:GetText() end

T.test("stats: a warrior's listed attributes stay themselves, nothing converted", function()
    local ns, _, side = attrs("WARRIOR", 60, CW.item("Aegis", { loc = "INVTYPE_SHIELD" }))
    T.eq(num(side, "ITEM_MOD_STRENGTH_SHORT"), "50")
    T.eq(num(side, "ITEM_MOD_STAMINA_SHORT"), "30")
    T.isnil(row(side, "ITEM_MOD_ATTACK_POWER_SHORT"), "strength does not become attack power")
    T.isnil(row(side, "HEALTH"), "stamina does not become health")
    T.isnil(row(side, "CRIT_PCT"), "agility does not become crit percent")
    T.isnil(row(side, "MANA"), "a warrior has no mana")
    T.eq(ns.Stats.GroupOf("ITEM_MOD_MASTERY_RATING_SHORT"), "enhancements")
    T.eq(row(side, "ITEM_MOD_STRENGTH_SHORT").group, "attributes")
end)

T.test("stats: a rogue and a mage keep their listed attributes, nothing converted", function()
    local _, _, side = attrs("ROGUE", 60)
    T.eq(num(side, "ITEM_MOD_AGILITY_SHORT"), "40")
    T.isnil(row(side, "ITEM_MOD_ATTACK_POWER_SHORT"))
    T.isnil(row(side, "CRIT_PCT"))
    local _, _, mage = attrs("MAGE", 60)
    T.eq(num(mage, "ITEM_MOD_INTELLECT_SHORT"), "20")
    T.isnil(row(mage, "MANA"))
    T.isnil(row(mage, "SPELL_CRIT_PCT"))
end)

T.test("stats: level does not convert attributes", function()
    local _, _, side = attrs("WARRIOR", 40)
    T.isnil(row(side, "CRIT_PCT"))
    T.isnil(row(side, "ITEM_MOD_ATTACK_POWER_SHORT"))
    T.eq(num(side, "ITEM_MOD_STRENGTH_SHORT"), "50")
end)

T.test("stats: hovering a listed stat names the items that give it", function()
    local _, _, side = attrs("WARRIOR", 60)
    local str = row(side, "ITEM_MOD_STRENGTH_SHORT")
    T.eq(str.piece.data.from[1].name, "Helm of Might")
    T.eq(str.piece.data.from[1].n, 50)
end)

T.test("stats: a key the game has no word for reads like one, a zero stat stays out", function()
    local gear = rogue()
    gear.target[2] = CW.item("Odd Choker", { stats = { ITEM_MOD_STRANGE_THING_SHORT = 3, ITEM_MOD_SPIRIT_SHORT = 0 } })
    local _, _, side = opened({ gear = gear, sets = SETS })
    T.eq(row(side, "ITEM_MOD_STRANGE_THING_SHORT").name:GetText(), "Strange Thing")
    T.isnil(row(side, "ITEM_MOD_SPIRIT_SHORT"), "0 spirit is no stat")
end)

T.test("stats: late links add once", function()
    local ns = load({ gear = rogue(), sets = SETS, late = true })
    IW.Inspect("target")
    frame(5)
    IW.Arrive("target")
    frame(5)
    stub.FireEvent("UNIT_INVENTORY_CHANGED", "target")
    frame(40)
    local side = ns.StatsPanel.side
    T.eq(row(side, "ITEM_MOD_HIT_RATING_SHORT").them:GetText(), "20", "counted once")
end)

T.test("stats: a new player replaces the sums", function()
    local gear = rogue()
    local ns = load({ gear = gear, sets = SETS })
    IW.Inspect("target")
    frame(40)
    stub.units.target = { name = "Mira", class = "PALADIN", level = 60, isPlayer = true, guid = "Player-3" }
    IW.state.gear.target = { [1] = CW.item("Judgement Crown", { stats = { ITEM_MOD_INTELLECT_SHORT = 23 } }) }
    IW.Inspect("target")
    frame(40)
    local side = ns.StatsPanel.side
    T.isnil(row(side, "ITEM_MOD_HIT_RATING_SHORT"), "the rogue's hit is gone")
    T.eq(row(side, "ITEM_MOD_INTELLECT_SHORT").them:GetText(), "23")
end)

T.test("stats: the panel opens beside the inspect window and moves with it", function()
    local _, f, side = opened({ gear = rogue(), sets = SETS })
    local p = side.panel
    T.truthy(p:IsVisible(), "shown with the window")
    local point, rel, relPoint, x = p:GetPoint(1)
    T.eq(point, "TOPLEFT"); T.eq(rel, f); T.eq(relPoint, "TOPRIGHT")
    T.eq(x, DaylightUI.Win.SIDE_GAP)
    T.eq(p:GetWidth(), side.w)
    f.close:Click()
    frame(40)
    T.falsy(p:IsVisible(), "closes with it")
end)

T.test("stats: the header button hides it and shows it again, saved", function()
    local ns, f, side = opened({ gear = rogue(), sets = SETS })
    T.truthy(side.Shown())
    side.button:Click()
    frame(40)
    T.eq(DaylightUI:Get("Inspect", "stats"), false)
    T.falsy(side.panel:IsShown(), "slid away")
    T.falsy(side.Shown())
    side.button:Click()
    frame(40)
    T.eq(DaylightUI:Get("Inspect", "stats"), true)
    T.truthy(side.panel:IsVisible())
    T.eq(row(side, "ITEM_MOD_HIT_RATING_SHORT").them:GetText(), "20", "filled when it comes back")
    T.truthy(ns.Window.frame == f)
end)

T.test("stats: Room counts the panel", function()
    local _, f, side = opened({ gear = rogue(), sets = SETS })
    T.eq(f.sideW, side.w + DaylightUI.Win.SIDE_GAP, "the window takes the panel's room")
    side.button:Click()
    frame(40)
    T.eq(f.sideW, 0, "none while hidden")
end)

T.test("stats: hovering a stat lists the items that give it", function()
    local _, _, side = opened({ gear = rogue(), sets = SETS, char = mine() })
    local lines = {}
    local Tips = DaylightUI.Tips
    local was = Tips.Line
    Tips.Line = function(left, right, ...) lines[#lines + 1] = tostring(left) .. "=" .. tostring(right); return was(left, right, ...) end
    local r = row(side, "ITEM_MOD_CRIT_RATING_SHORT")
    r.piece:GetScript("OnEnter")(r.piece)
    Tips.Line = was
    local all = table.concat(lines, "|")
    T.truthy(all:find("Nightslayer Cover", 1, true), all)
    T.truthy(all:find("Devilsaur Gauntlets", 1, true), all)
    T.falsy(all:find("You=", 1, true), "nothing of yours: " .. all)
end)

T.test("stats: off with the game's window", function()
    local ns = load({ gear = rogue(), sets = SETS, enabled = false })
    IW.Inspect("target")
    frame(40)
    T.isnil(ns.StatsPanel.side, "no panel without Daylight UI's window")
end)

T.test("stats: setting off, the window opens without it", function()
    local _, f, side = opened({ gear = rogue(), sets = SETS, stats = false })
    T.truthy(DaylightUI.Win.IsOpen(f))
    T.falsy(side.panel:IsShown())
    T.eq(f.sideW, 0)
end)

-- On Retail, Equip sentences are effects. The game's stat list is what counts.
local function percents()
    return { target = {
        [2] = CW.item("Mark of Fordring", { stats = { ITEM_MOD_ATTACK_POWER_SHORT = 26, ITEM_MOD_CRIT_RATING_SHORT = 14 },
            equip = { "Improves your chance to get a critical strike by 1.0%." } }),
        [11] = CW.item("Blackstone Ring", { stats = { ITEM_MOD_STAMINA_SHORT = 6, ITEM_MOD_HIT_RATING_SHORT = 10 },
            equip = { "Improves your chance to hit by 1%.", "Increases attack power by 20." } }),
        [12] = CW.item("Band of Accuria", { stats = { ITEM_MOD_HIT_RATING_SHORT = 26 },
            equip = { "Improves your chance to hit with spells by 1.0%." } }),
        [3] = CW.item("Mantle of Prophecy", { stats = { ITEM_MOD_SPELL_POWER_SHORT = 33 },
            equip = { "Increases damage and healing done by magical spells and effects by up to 33.",
                "Improves your chance to get a critical strike with spells by 1%." } }),
        [13] = CW.item("Odd Charm", { stats = { ITEM_MOD_HIT_RATING_SHORT = 7 } }),
    } }
end

T.test("stats: Equip sentences stay effects; the game's stat list is what counts", function()
    local _, _, side = opened({ gear = percents(), char = { items = { Head = CW.item("Lionheart Helm",
        { equip = { "Improves your chance to get a critical strike by 2%." } }) } } })
    T.isnil(row(side, "CRIT_PCT"), "an Equip crit sentence is not a stat")
    T.isnil(row(side, "HIT_PCT"))
    T.isnil(row(side, "SPELL_CRIT_PCT"))
    T.eq(row(side, "ITEM_MOD_ATTACK_POWER_SHORT").them:GetText(), "26", "the listed attack power, not the Equip sentence")
    T.eq(row(side, "ITEM_MOD_SPELL_POWER_SHORT").them:GetText(), "33")
    T.eq(row(side, "ITEM_MOD_CRIT_RATING_SHORT").them:GetText(), "14")
    T.eq(row(side, "ITEM_MOD_HIT_RATING_SHORT").them:GetText(), "43", "hit ratings from every item add up")
end)

T.test("stats: an item still loading is read again once it has loaded", function()
    local gear = percents()
    gear.target[2].loading = true
    local ns, _, side = opened({ gear = gear })
    T.isnil(row(side, "ITEM_MOD_ATTACK_POWER_SHORT"), "nothing to read yet")
    gear.target[2].loading = nil
    ns.Window.Refill()
    frame(40)
    T.eq(row(side, "ITEM_MOD_ATTACK_POWER_SHORT").them:GetText(), "26")
end)

-- Existing players: the panel is new, so a profile from before keeps the window as it was.
T.test("stats: an old profile keeps the window as it was, a new one has the panel", function()
    -- A profile from before the panel: the last release's saved data with the
    -- step not done yet (the snapshot is from the release that brought it).
    local Check = require("release_check")
    local saved = require("release_data").saved
    local was = {}
    for name, p in pairs(saved.profileData or {}) do
        if type(p) == "table" then was[name] = p.inspectStats1; p.inspectStats1 = nil end
    end
    local DUI = Check.Load(saved)   -- loads a copy
    for name, v in pairs(was) do saved.profileData[name].inspectStats1 = v end
    T.eq(DUI:Get("Inspect", "stats"), false, "a profile from before the panel starts with it off")
    local pd = DaylightUIDB.profileData
    local name = DUI.DB.activeName
    T.eq(pd[name].inspectStats1, true)
    pd[name].modules.Inspect.stats = true
    DUI.DB.Init()
    T.eq(DUI:Get("Inspect", "stats"), true, "only once: turned on, it stays on")
    DUI.Profiles.Create("Fresh")
    T.eq(pd.Fresh.inspectStats1, true, "a copied profile is marked")
    DUI.Profiles.Create("Blank", { general = {}, modules = {}, positions = {} })
    T.eq(pd.Blank.inspectStats1, true, "a blank profile is marked")
    local blank = pd.Blank.modules.Inspect and pd.Blank.modules.Inspect.stats
    T.truthy(blank == nil or blank == true, "and has the default (on)")

    DUI = stub.Load({})
    T.eq(DaylightUIDB.profileData[DUI.DB.DEFAULT].inspectStats1, true)
    T.eq(DUI:Get("Inspect", "stats"), true, "a fresh install has it on")
end)

T.test("stats on a controller: the D-pad stops on a stat, whichever came first, the panel or the controller", function()
    local pad = require("padhand")
    local ns, _, side = opened({ gear = rogue(), sets = SETS, char = mine() })
    local r = row(side, "ITEM_MOD_CRIT_RATING_SHORT")
    T.falsy(r.piece.smartNavigationCanFocus, "no controller yet")
    pad.On()
    DaylightUI.Fire("PadChanged")
    stub.RunTimers()
    T.truthy(r.piece.smartNavigationCanFocus, "a stop once the controller is on")
    T.truthy(ns.StatsPanel, "the panel stays")
end)
