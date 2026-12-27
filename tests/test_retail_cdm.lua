-- The Cooldown Manager on retail. This fork keeps two talent-set layouts,
-- the same as 0.3.4. Per-spec layouts from upstream 3.1 stay out so saved picks
-- stay keyed by talent set.
local stub = require("stub")
local CW = require("cdmworld")
local RW = require("retailworld")

local BLADE, WAKE, WINGS, HOJ, SHOCK, SHIELD = 184575, 255937, 31884, 853, 20473, 642
local ESSENTIAL, UTILITY, BUFFS = 0, 1, 2
local HOLY = 1

local function world(opts)
    opts = opts or {}
    stub.neverSecretAuras = {}
    local DUI = stub.Load({ game = "retail", actionbars = true, before = function()
        RW.Player({ class = "PALADIN", spec = opts.spec or 3 })
        stub.SetUnits({ player = stub.units.player, target = { name = "Boar", reaction = 2 },
                        focus = { name = "Anduin", isPlayer = true, friend = true, reaction = 5 } })
        CW.Install({ with = opts.spec == HOLY and SHOCK or BLADE, known = opts.known or { BLADE, WAKE, WINGS, HOJ, SHOCK, SHIELD }, showAll = true })
    end })
    stub.RunTimers()
    DUI.DB.General().motion = false
    local AB = stub.actionbars
    return DUI, AB, AB.CdmData, AB.CdmRows
end
local function pass(AB) AB.CdmData.Changed(); AB.CdmRows.Refresh(); stub.RunTimers() end
local function pieceFrame(g, id) return _G["DaylightUICdmPiece" .. g .. "_" .. id] end

T.test("retail cdm: two talent-set layouts, the same as this fork already used", function()
    local _, AB, D = world()
    T.eq(D.Count(), 2)
    T.eq(D.Active(), 1)
    T.eq(D.SetName(2), "Talent set 2")
    local id = CW.ID(BLADE, ESSENTIAL)
    T.truthy(CW.Item(id), "the game made Blade of Justice's item")
    local set = D.Ensure(D.CurrentIndex())
    D.AddPiece(set, id, "icon", 0, 0)
    pass(AB)
    T.truthy(D.Use(1), "the layout is saved under talent set 1")
    local item = CW.Item(id)
    local _, rel = item:GetPoint(1)
    T.eq(rel, pieceFrame(1, id), "the game's item sits in talent set 1's piece")
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail cdm: in a fight, Holy Shock out of charges stops its usable glow until one is back", function()
    local _, AB, D = world({ spec = HOLY })
    local id = CW.ID(SHOCK, ESSENTIAL)
    local set = D.Ensure(D.CurrentIndex())
    D.AddPiece(set, id, "icon", 0, 0)
    set.pieces[id].usableGlow = true
    local oldCharges, oldCooldown, oldUsable = C_Spell.GetSpellCharges, C_Spell.GetSpellCooldown, C_Spell.IsSpellUsable
    local cur, active = 2, false
    local function hide(v) return stub.combat and stub.inGame == 0 and stub.Secret(v) or v end
    C_Spell.IsSpellUsable = function() return true, false end
    C_Spell.GetSpellCharges = function(sid)
        if sid ~= SHOCK then return nil end
        return { currentCharges = hide(cur), maxCharges = 2, cooldownStartTime = hide(cur < 2 and 1 or 0),
                 cooldownDuration = hide(8), chargeModRate = 1, isActive = cur < 2 }
    end
    C_Spell.GetSpellCooldown = function(sid)
        local on = sid == SHOCK and active
        return { startTime = hide(on and GetTime() or 0), duration = hide(on and 8 or 0), modRate = 1,
                 isEnabled = true, isActive = on, isOnGCD = false }
    end
    local function now(c, a)
        cur, active = c, a
        stub.FireEvent("SPELL_UPDATE_CHARGES")
        stub.FireEvent("SPELL_UPDATE_COOLDOWN", SHOCK, SHOCK); stub.RunTimers()
    end
    pass(AB)
    local item, Fx = CW.Item(id), AB.CdmEffects
    T.truthy(Fx.GlowShown(item), "both charges: glows")
    stub.combat = true
    stub.FireEvent("PLAYER_REGEN_DISABLED"); stub.RunTimers()
    now(1, false)
    T.truthy(Fx.GlowShown(item), "one left: still glows")
    now(0, true)
    T.falsy(Fx.GlowShown(item), "none left: no glow")
    now(1, false)
    T.truthy(Fx.GlowShown(item), "a charge is back: glows")
    stub.combat = false
    C_Spell.GetSpellCharges, C_Spell.GetSpellCooldown, C_Spell.IsSpellUsable = oldCharges, oldCooldown, oldUsable
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail cdm: a spec swap does not rekey the talent-set layout", function()
    local _, AB, D = world()
    local id = CW.ID(BLADE, ESSENTIAL)
    D.AddPiece(D.Ensure(1), id, "icon", 0, 0)
    pass(AB)
    local kept = D.Use(1)
    RW.SetSpec(1)
    T.eq(D.Active(), 1)
    T.eq(D.Use(1), kept)
    T.truthy(pieceFrame(1, id):IsVisible())
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail cdm: this fork keeps its spell-list tray", function()
    local _, AB = world()
    T.truthy(AB.CdmCustom.Tray)
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail cdm: the game's layout string is never written", function()
    local writes = 0
    local _, AB = world()
    local CV = C_CooldownViewer
    local was = CV.SetLayoutData
    CV.SetLayoutData = function(...) writes = writes + 1; if was then return was(...) end end
    T.eq(type(AB.CdmSwitch.Wanted()), "boolean")
    stub.FireEvent("PLAYER_ENTERING_WORLD", true, false); stub.RunTimers()
    RW.SetSpec(1); RW.SetSpec(3)
    stub.FireEvent("PLAYER_LOGOUT"); stub.RunTimers()
    T.eq(writes, 0)
end)

T.test("retail cdm: a buff on a friendly target read with the retail filter lights its piece", function()
    local _, AB, D, R = world()
    local id = CW.ID(SHIELD, BUFFS)
    T.truthy(id, "Divine Shield's buff row")
    D.AddPiece(D.Ensure(1), id, "icon", 0, 0)
    D.Current().pieces[id].track = "buff"
    pass(AB)
    local item = CW.Item(id)
    T.truthy(item, "the game's buff item")
    T.falsy(item.isActive)
    CW.Aura("player", SHIELD); stub.RunTimers()
    T.truthy(item.isActive, "the buff lands: active")
    T.eq(R.DrawnBy(id), "game")
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail cdm: both talent sets still pick from the class's layouts, and may share one", function()
    local _, _, D = world()
    local a = D.NewProfile("Ret")
    D.Assign(1, a); D.Assign(2, a); D.Store()
    T.eq(D.Use(1), a); T.eq(D.Use(2), a)
    T.isnil(D.Profile(a).spec)
end)
