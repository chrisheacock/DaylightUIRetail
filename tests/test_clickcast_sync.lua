local stub = require("stub")

-- Click-cast Sync: frames must match this character's list (the one the options
-- page shows). On Forever, an early First-Realm entry can dress the frames
-- before the surname is known; CharKey then moves to First Last-Realm. Retail
-- has no surnames in CharKey (UnitFullName's second value is the realm), so
-- these tests cover Sync when the list is emptied or rewritten after login.

local SUFFIX = { LeftButton = "1", RightButton = "2" }
local function clickOn(f, button)
    local t = f:GetAttribute("", "type", SUFFIX[button])
    if t == "spell" then return "spell", f:GetAttribute("", "spell", SUFFIX[button]) end
    return t
end

local function spellWorld()
    _G.C_Spell.GetSpellName = function(id) return id == 118 and "Polymorph" or nil end
    _G.C_Spell.GetSpellInfo = function(q)
        if q == "Polymorph" or q == 118 then return { spellID = 118, name = "Polymorph" } end
    end
    _G.C_Spell.GetSpellTexture = function() return 136071 end
    _G.IsPlayerSpell = function(id) return id == 118 end
end

-- A mage whose character entry starts with a left-click Polymorph. After the
-- frames are dressed, clearing that list must Sync them back to target.
local function login()
    local realm = _G.GetRealmName
    local DUI, ns = stub.Load({ module = true, before = function()
        spellWorld()
        _G.GetRealmName = function() return "R" end
        stub.units.player = { name = "Hed", class = "MAGE", isPlayer = true }
        DaylightUIDB = { profileData = { ["DPS/Tank"] = { modules = { Book = { enabled = false } } } },
            characters = {
                ["Hed-R"] = { clickCast = { { { mods = "", button = "LeftButton", spell = 118, name = "Polymorph", byName = true } } } },
            } }
    end })
    spellWorld()
    return DUI, ns, ns.ClickCast, function() _G.GetRealmName = realm end
end

local function page(ns)
    local list = ns.ClickCastPage.groups[3].items[1]
    local row = CreateFrame("Frame", nil, UIParent)
    list.build(row)
    return list, row
end

T.test("Sync clears frame bindings once this character's list is emptied", function()
    local DUI, ns, CC, done = login()
    T.eq(DUI.DB.CharKey(), "Hed-R", "Retail CharKey stays First-Realm")
    T.eq(select(2, clickOn(ns.frames.player, "LeftButton")), "Polymorph", "dressed from the saved list at login")
    DUI.DB.Character().clickCast = {}
    T.eq(#CC.List(), 0, "this character has nothing bound")
    CC.Sync()
    local list, row = page(ns)
    list.update(row)
    T.eq(row.count, 0, "the page lists nothing")
    for _, f in ipairs({ ns.frames.player, ns.frames.target, ns.frames.focus }) do
        T.eq(clickOn(f, "LeftButton"), "target", (f:GetName() or "frame") .. ": left-click targets, as the empty page says")
    end
    done()
end)

T.test("entering the world Syncs the frames to this character's list", function()
    local DUI, ns, CC, done = login()
    T.eq(DUI.DB.CharKey(), "Hed-R")
    DUI.DB.Character().clickCast = {}
    stub.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    T.eq(clickOn(ns.frames.player, "LeftButton"), "target")
    T.eq(clickOn(ns.frames.player, "RightButton"), "togglemenu")
    done()
end)

T.test("in a fight the frames catch up with the list once it ends", function()
    local DUI, ns, _, done = login()
    DUI.DB.Character().clickCast = {}
    stub.secure = true
    stub.EnterCombat()
    T.noerror(function() stub.FireEvent("PLAYER_ENTERING_WORLD", false, true) end, "nothing protected written in the fight")
    T.eq(clickOn(ns.frames.player, "LeftButton"), "spell", "not yet")
    stub.LeaveCombat()
    stub.secure = false
    stub.RunTimers()
    T.eq(clickOn(ns.frames.player, "LeftButton"), "target")
    done()
end)

T.test("a stray left-click binding on this character's own list shows on the page and can be removed", function()
    local DUI, ns, CC, done = login()
    -- login already bound Polymorph; re-bind so the page row is fresh
    CC.Bind("", "LeftButton", 118, "Polymorph")
    stub.RunTimers()
    T.eq(select(2, clickOn(ns.frames.player, "LeftButton")), "Polymorph")
    local list, row = page(ns)
    list.update(row)
    T.eq(row.count, 1)
    T.eq(row.lines[1].click.text.__text, "Left click")
    row.lines[1].delete:Click()
    list.update(row)
    T.eq(row.count, 0)
    T.eq(clickOn(ns.frames.player, "LeftButton"), "target", "left-click targets again")
    done()
end)

T.test("two bindings saved on the same click: the frames settle once, on the later one", function()
    local DUI, ns, CC, done = login()
    stub.FireEvent("PLAYER_ENTERING_WORLD", false, true)
    -- Written by hand, as an old saved file might hold them.
    local c = DUI.DB.Character()
    c.clickCast[1] = { { mods = "", button = "RightButton", spell = 118, name = "Polymorph", byName = true },
                       { mods = "", button = "RightButton", spell = 118, name = "Polymorph", byName = true } }
    CC.Sync()
    T.truthy(CC.InSync(), "in step after one apply, so every later event leaves the frames alone")
    T.eq(clickOn(ns.frames.player, "RightButton"), "spell")
    done()
end)
