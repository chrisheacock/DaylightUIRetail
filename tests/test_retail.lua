-- WoW Retail (Midnight). Daylight UI loads only on this client.

local stub = require("stub")

T.test("client: this addon is Retail-only", function()
    local DUI = stub.Load()
    T.truthy(DUI.Client.Retail())
    T.falsy(DUI.Client.Forever())
    T.truthy(DUI.Client.Modern())
    stub.units.party1 = { name = "Bone", lastName = "Stormrage", isPlayer = true }
    T.eq(DUI.UnitName("party1"), "Bone", "UnitFullName's second value is a realm, never joined")
end)

T.test("quests: Wowhead links use Retail's path", function()
    stub.Load({ quests = true })
    T.eq(stub.quests.Clicks.WowheadBase(), "https://www.wowhead.com/quest=")
end)

T.test("cooldown card: proc glow rows are offered", function()
    local function row(AB, key)
        for _, r in ipairs(AB.CdmCard.ROWS.show) do
            if r.item and r.item.key == key then return r end
        end
    end
    stub.Load({ actionbars = true })
    T.truthy(row(stub.actionbars, "cdm.card.glow"), "Glow on proc")
    T.truthy(row(stub.actionbars, "cdm.card.glowColor"))
end)

T.test("damage numbers: a client that only has the older CVar names writes those", function()
    local cvars = {
        WorldTextScale = "1",
        floatingCombatTextCombatDamageDirectionalScale = "0",
        floatingCombatTextCombatDamageDirectionalOffset = "1",
    }
    _G.GetCVar = function(k) return cvars[k] end
    _G.SetCVar = function(k, v) cvars[k] = tostring(v) end
    _G.C_CVar = _G.C_CVar or {}
    _G.C_CVar.GetCVarDefault = function(k) return cvars[k] end
    local DUI = stub.Load()
    local DT = DUI.DamageText
    T.eq(DT.CVar("size"), "WorldTextScale")
    T.eq(DT.Has("size"), true)
    DUI:Set("general", "damage.size", 1.4)
    stub.RunTimers()
    T.near(tonumber(cvars.WorldTextScale), 1.4, 0.001)
    T.isnil(cvars.WorldTextScale_v2, "the _v2 name is not invented when only the older one exists")
    _G.GetCVar, _G.SetCVar = nil, nil
    if _G.C_CVar then _G.C_CVar.GetCVarDefault = nil end
end)

T.test("talents: the tree's own spacing is measured instead of a fixed classic grid", function()
    local DUI = stub.Load()
    _G.C_ClassTalents = { GetActiveConfigID = function() return 5 end }
    _G.C_Spell = { GetSpellName = function() return "Fireball" end, GetSpellTexture = function() return 1, 1 end }
    _G.C_Traits = {
        GetConfigInfo = function() return { treeIDs = { 9 } } end,
        GetStagedChanges = function() return {}, {}, {} end,
        GetTreeNodes = function() return { 1, 2 } end,
        GetNodeInfo = function(_, id)
            local far = id == 2
            return { posX = far and 6000 or 0, posY = far and 6000 or 0, isVisible = true, entryIDs = { 100 + id },
                ranksPurchased = 0, maxRanks = 1, activeRank = 0, canPurchaseRank = true,
                meetsEdgeRequirements = true, visibleEdges = {}, conditionIDs = {}, groupIDs = {} }
        end,
        GetEntryInfo = function() return { definitionID = 1 } end,
        GetDefinitionInfo = function() return { spellID = 1 } end,
        GetTreeCurrencyInfo = function() return { { quantity = 1, traitCurrencyID = 1 } } end,
    }
    local ok, err = pcall(function()
        local d = DUI.Book.TalentData.Read()
        T.eq(#d.trees, 1, "one board when there's no clear class/spec gap")
        T.eq(#d.trees[1].nodes, 2, "a node far off a classic tile still fits")
        T.eq(d.trees[1].nodes[1].col, 0)
        T.eq(d.trees[1].nodes[2].col, 1)
    end)
    _G.C_Traits, _G.C_ClassTalents, _G.C_Spell = nil, nil, nil
    if not ok then error(err, 0) end
end)

T.test("talents: Midnight class and spec boards split on the largest X gap", function()
    local DUI = stub.Load()
    _G.GetSpecialization = function() return 2 end
    _G.GetSpecializationInfo = function() return 72, "Fury", "", 132347 end
    _G.C_ClassTalents = { GetActiveConfigID = function() return 5 end }
    _G.C_Spell = { GetSpellName = function(id) return "Talent " .. id end, GetSpellTexture = function() return 1, 1 end }
    -- Four class columns at 0..3000, then a wide gap, then four spec columns at 10000..
    local nodes = {
        { id = 1, x = 0, y = 0 }, { id = 2, x = 1000, y = 0 }, { id = 3, x = 2000, y = 0 }, { id = 4, x = 3000, y = 0 },
        { id = 5, x = 10000, y = 0 }, { id = 6, x = 11000, y = 0 }, { id = 7, x = 12000, y = 0 }, { id = 8, x = 13000, y = 0 },
        { id = 9, x = 2000, y = 5000, subTreeID = 60, subTreeActive = true }, -- hero
        { id = 10, x = 3000, y = 5000, subTreeID = 60, subTreeActive = true },
    }
    _G.C_Traits = {
        GetConfigInfo = function() return { treeIDs = { 9 } } end,
        GetStagedChanges = function() return {}, {}, {} end,
        GetTreeNodes = function()
            local ids = {}
            for _, n in ipairs(nodes) do ids[#ids + 1] = n.id end
            return ids
        end,
        GetNodeInfo = function(_, id)
            for _, n in ipairs(nodes) do
                if n.id == id then
                    return { posX = n.x, posY = n.y, isVisible = true, entryIDs = { 100 + id },
                        ranksPurchased = 0, maxRanks = 1, activeRank = 0, canPurchaseRank = true,
                        meetsEdgeRequirements = true, visibleEdges = {}, conditionIDs = {}, groupIDs = {},
                        subTreeID = n.subTreeID, subTreeActive = n.subTreeActive }
                end
            end
        end,
        GetEntryInfo = function() return { definitionID = 1 } end,
        GetDefinitionInfo = function() return { spellID = 1 } end,
        GetSubTreeInfo = function(_, id) return { ID = id, name = "Slayer", isActive = true, subTreeSelectionNodeIDs = {}, posX = 2500, posY = 5000 } end,
        GetTreeCurrencyInfo = function() return { { quantity = 2, traitCurrencyID = 1 } } end,
    }
    local ok, err = pcall(function()
        local d = DUI.Book.TalentData.Read()
        T.eq(#d.trees, 3, "class, hero, spec")
        T.eq(d.trees[1].kind, "class")
        T.eq(#d.trees[1].nodes, 4)
        T.eq(d.trees[2].kind, "hero")
        T.eq(d.trees[2].name, "Slayer")
        T.eq(#d.trees[2].nodes, 2)
        T.eq(d.trees[2].originX, 2500, "hero board keeps SubTree origin for normalize")
        T.eq(d.trees[3].kind, "spec")
        T.eq(d.trees[3].name, "Fury")
        T.eq(#d.trees[3].nodes, 4)
        local widths = DUI.Book.Talents.ColumnWidths(d.trees, 900)
        T.eq(#widths, 3)
        T.truthy(widths[2] < widths[1] and widths[2] < widths[3], "hero column is narrower")
        T.truthy(widths[3] >= widths[1], "spec column at least as wide as class")
        T.eq(DUI.Book.TalentData.ClassSpecCut({ 0, 1000, 2000, 3000, 10000, 11000, 12000, 13000 }) > 3000, true)
    end)
    _G.C_Traits, _G.C_ClassTalents, _G.C_Spell = nil, nil, nil
    _G.GetSpecialization, _G.GetSpecializationInfo = nil, nil
    if not ok then error(err, 0) end
end)

T.test("version: Retail fork is 0.3.11, lined up with Forever 3", function()
    local DUI = stub.Load()
    T.eq(DUI.Notes.Latest(), "0.3.11")
    local p = assert(io.popen("git ls-files -- '*.toc'"))
    local n = 0
    for line in p:lines() do
        local name = line:gsub("\r", "")
        if not name:find("^examples/") then
            local f = assert(io.open(name, "r"))
            local toc = f:read("*a"); f:close()
            n = n + 1
            T.eq(string.match(toc, "## Version:%s*(%S+)"), "0.3.11", name)
            T.truthy(toc:find("AllowLoadGameType: standard", 1, true), name)
            T.truthy(toc:find("ExcludeLoadGameType: classic, forever", 1, true), name)
            T.truthy(toc:find("## Interface: 120105, 120107", 1, true), name)
        end
    end
    p:close()
    T.truthy(n >= 15, "shipped toc files")
end)

T.test("talents: entry type drives square / circle / octagon shapes", function()
    local DUI = stub.Load()
    _G.C_ClassTalents = { GetActiveConfigID = function() return 5 end }
    _G.C_Spell = { GetSpellName = function(id) return "Talent " .. id end, GetSpellTexture = function() return 1, 1 end }
    local nodes = {
        { id = 1, x = 0, y = 0, entryType = 1 },   -- square
        { id = 2, x = 1000, y = 0, entryType = 2 }, -- circle
        { id = 3, x = 2000, y = 0, entryType = 0 }, -- octagon (SpendHex)
        { id = 4, x = 10000, y = 0, entryType = 1 },
        { id = 5, x = 11000, y = 0, entryType = 2 },
        { id = 6, x = 12000, y = 0, entryType = 1 },
        { id = 7, x = 13000, y = 0, entryType = 13 }, -- capstone circle
    }
    _G.C_Traits = {
        GetConfigInfo = function() return { treeIDs = { 9 } } end,
        GetStagedChanges = function() return {}, {}, {} end,
        GetTreeNodes = function()
            local ids = {}
            for _, n in ipairs(nodes) do ids[#ids + 1] = n.id end
            return ids
        end,
        GetNodeInfo = function(_, id)
            for _, n in ipairs(nodes) do
                if n.id == id then
                    return { posX = n.x, posY = n.y, isVisible = true, entryIDs = { 100 + id },
                        ranksPurchased = 0, maxRanks = 1, activeRank = 0, canPurchaseRank = true,
                        meetsEdgeRequirements = true, visibleEdges = {}, conditionIDs = {}, groupIDs = {} }
                end
            end
        end,
        GetEntryInfo = function(_, entryID)
            for _, n in ipairs(nodes) do
                if 100 + n.id == entryID then return { definitionID = 1, type = n.entryType } end
            end
            return { definitionID = 1, type = 1 }
        end,
        GetDefinitionInfo = function() return { spellID = 1 } end,
        GetTreeCurrencyInfo = function() return { { quantity = 2, traitCurrencyID = 1 } } end,
    }
    local ok, err = pcall(function()
        local d = DUI.Book.TalentData.Read()
        local by = d.byID
        T.eq(by[1].shape, "square")
        T.eq(by[2].shape, "circle")
        T.eq(by[3].shape, "octagon")
        T.eq(by[7].shape, "circle")
        T.eq(by[7].big, true, "capstone entries grow")
        T.eq(#d.trees, 2, "class and spec with no hero subtree")
        local widths = DUI.Book.Talents.ColumnWidths(d.trees, 900)
        T.eq(widths[1], widths[2], "equal shares when neither board is a hero column")
    end)
    _G.C_Traits, _G.C_ClassTalents, _G.C_Spell = nil, nil, nil
    if not ok then error(err, 0) end
end)

T.test("talents: Retail places continuously so a diamond silhouette survives", function()
    local DUI = stub.Load()
    _G.GetSpecialization = function() return 1 end
    _G.GetSpecializationInfo = function() return 250, "Blood", "", 1 end
    _G.C_ClassTalents = { GetActiveConfigID = function() return 5 end }
    _G.C_Spell = { GetSpellName = function(id) return "T" .. id end, GetSpellTexture = function() return 1, 1 end }
    -- Spec diamond on the right: single top, wider mid (half-steps), single bottom.
    -- Class on the left with its own columns. Hero 1-4-1 keystone around origin.
    local nodes = {
        { id = 1, x = 0, y = 0 }, { id = 2, x = 1000, y = 0 }, { id = 3, x = 2000, y = 1000 },
        { id = 4, x = 0, y = 1000 }, { id = 5, x = 1000, y = 2000 },
        { id = 10, x = 10000, y = 0 },                          -- spec top
        { id = 11, x = 9500, y = 1000 }, { id = 12, x = 10500, y = 1000 },  -- mid (half offset)
        { id = 13, x = 10000, y = 2000 },                       -- bottom
        { id = 20, x = 2500, y = 5000, subTreeID = 7, subTreeActive = true },           -- hero keystone
        { id = 21, x = 1000, y = 6000, subTreeID = 7, subTreeActive = true },
        { id = 22, x = 2000, y = 6000, subTreeID = 7, subTreeActive = true },
        { id = 23, x = 3000, y = 6000, subTreeID = 7, subTreeActive = true },
        { id = 24, x = 4000, y = 6000, subTreeID = 7, subTreeActive = true },
        { id = 25, x = 2500, y = 7000, subTreeID = 7, subTreeActive = true },           -- capstone
        { id = 30, x = 5000, y = 0, heroPick = true, type = 3 }, -- picker stays off the hero grid
    }
    _G.C_Traits = {
        GetConfigInfo = function() return { treeIDs = { 9 } } end,
        GetStagedChanges = function() return {}, {}, {} end,
        GetTreeNodes = function()
            local ids = {}
            for _, n in ipairs(nodes) do ids[#ids + 1] = n.id end
            return ids
        end,
        GetNodeInfo = function(_, id)
            for _, n in ipairs(nodes) do
                if n.id == id then
                    return { posX = n.x, posY = n.y, isVisible = true, entryIDs = { 100 + id },
                        ranksPurchased = 0, maxRanks = 1, activeRank = 0, canPurchaseRank = true,
                        meetsEdgeRequirements = true, visibleEdges = {}, conditionIDs = {}, groupIDs = {},
                        subTreeID = n.subTreeID, subTreeActive = n.subTreeActive,
                        type = n.type }
                end
            end
        end,
        GetEntryInfo = function() return { definitionID = 1, type = 1 } end,
        GetDefinitionInfo = function() return { spellID = 1 } end,
        GetSubTreeInfo = function(_, id) return { ID = id, name = "Deathbringer", isActive = true, subTreeSelectionNodeIDs = { 30 }, posX = 2500, posY = 5000 } end,
        GetTreeCurrencyInfo = function() return { { quantity = 2, traitCurrencyID = 1 } } end,
    }
    local ok, err = pcall(function()
        local d = DUI.Book.TalentData.Read()
        T.eq(#d.trees, 3)
        local spec = d.trees[3]
        T.eq(spec.kind, "spec")
        -- Half-step mid nodes must not snap onto the same column as the tip.
        local midL, midR = d.byID[11], d.byID[12]
        T.truthy(math.abs(midL.col - midR.col) > 0.5, "diamond mid nodes keep separate columns")
        T.near(d.byID[10].col, (midL.col + midR.col) / 2, 0.05, "spec tip centered on the diamond")
        local hero = d.trees[2]
        T.eq(#hero.nodes, 6, "hero grid without the SubTreeSelection pick")
        T.eq(#(hero.picks or {}), 1, "picker kept for the portrait menu")
        T.near(d.byID[20].col, (d.byID[21].col + d.byID[24].col) / 2, 0.05, "hero keystone centered")
        T.near(d.byID[25].col, d.byID[20].col, 0.05, "hero capstone under the keystone")
    end)
    _G.C_Traits, _G.C_ClassTalents, _G.C_Spell = nil, nil, nil
    _G.GetSpecialization, _G.GetSpecializationInfo = nil, nil
    if not ok then error(err, 0) end
end)

T.test("pet happiness: options stay hidden without the classic happiness API", function()
    local DUI = stub.Load({ module = true })
    local page = DUI.Options.GetPage("UnitFrames.pet")
    local seen = false
    for _, g in ipairs(page.groups) do
        for _, item in ipairs(g.items) do
            if item.key == "pet.happiness" then
                seen = true
                local hide = item.hidden
                T.truthy(type(hide) == "function" and hide(), "hidden while C_PetInfo.GetPetHappiness is missing")
            end
        end
    end
    T.truthy(seen, "the row is still in the page so a classic API can show it")
end)

T.test("pet happiness: no widget and no UNIT_HAPPINESS without the classic API", function()
    local _, ns = stub.Load({ module = true })
    T.falsy(ns.Happiness.Supported())
    T.isnil(ns.happiness, "the pet frame never creates one")
    T.isnil(ns.Happiness.Create(CreateFrame("Button")), "Create refuses without the API")
    T.eq(#stub.errors, 0, "no RegisterEvent of an unknown name")
end)

T.test("stable: Retail's StableFrame is the skinned window", function()
    stub.Load({ skins = true })
    local found
    for _, name in ipairs(stub.skins.Engine.WINDOWS) do
        if name == "StableFrame" then found = true end
        T.falsy(name == "PetStableFrame", "no Camelot stable frame")
    end
    T.truthy(found, "StableFrame is registered")
end)

T.test("map: Forever-only zones and docks are not shipped", function()
    stub.Load({ skins = true })
    local L, P = stub.skins.MapLevels, stub.skins.MapPins
    T.isnil(L.ZONES[2521], "no Zephras")
    T.isnil(L.ZONES[2548], "no Riverglades")
    T.isnil(L.ZONES[2482], "no Forever Hyjal")
    T.eq(#P.TRAVEL, 0, "no Forever docks")
    T.eq(#P.ENTRANCES, 0, "no Forever dungeon entrances")
end)

T.test("map: C_Map.GetMapLevels wins over the classic table when it answers", function()
    stub.Load({ skins = true })
    _G.C_Map = _G.C_Map or {}
    C_Map.GetMapLevels = function(id)
        if id == 1437 then return 22, 28 end
    end
    local r = stub.skins.MapLevels.LiveRange(1437)
    T.deq(r, { 22, 28 })
    C_Map.GetMapLevels = nil
end)

T.test("character pet page: no UNIT_HAPPINESS without the happiness API", function()
    local DUI = stub.Load()
    local Pet = DUI.Char.PetPage
    for _, e in ipairs(Pet.petEvents) do
        T.falsy(e == "UNIT_HAPPINESS", e)
    end
    for _, e in ipairs(Pet.events) do
        T.falsy(e == "UNIT_PET_EXPERIENCE", e)
    end
end)

T.test("info panel: Soul Shards prefer the warlock power type", function()
    _G.Enum = _G.Enum or {}
    _G.Enum.PowerType = { SoulShards = 7 }
    local was = _G.UnitPower
    _G.UnitPower = function(u, pt)
        if u == "player" and pt == 7 then return 3 end
        if was then return was(u, pt) end
        return 0
    end
    stub.Load({ infopanel = true })
    T.eq(stub.infopanel.DataTexts.ReadShards(), 3)
    _G.UnitPower = was
    _G.Enum.PowerType = nil
end)

T.test("version: Retail fork stayed on 0.x through 0.2.3", function()
    local DUI = stub.Load()
    T.truthy(DUI.Notes.Latest():find("^0%."))
end)

T.test("skins: Zygor Guides and AutoBar switches are registered", function()
    stub.Load({ skins = true })
    local keys = {}
    for _, s in ipairs(stub.skins.Engine.ADDON_SWITCHES) do keys[s.key] = s.addon end
    T.eq(keys.zygor, "ZygorGuidesViewer")
    T.eq(keys.autobar, "AutoBar")
end)

T.test("character stats: Retail sheet drops Forever hit/expertise and offers mastery", function()
    stub.Load({ character = true })
    local S = stub.character.Stats
    local defs = {}
    for _, g in ipairs({ "attributes", "attack", "spell", "enhancements" }) do
        for _, d in ipairs(S.ROWS[g] or {}) do defs[d.id] = d end
    end
    T.truthy(defs.mastery and (not defs.mastery.skip or not defs.mastery.skip()), "mastery on Retail")
    T.truthy(defs.versatility)
    T.truthy(defs.expertise and defs.expertise.skip and defs.expertise.skip(), "expertise gated off")
    T.truthy(defs.hit and defs.hit.skip and defs.hit.skip(), "hit gated off")
    T.truthy(defs.spi and defs.spi.skip and defs.spi.skip(), "Spirit gated off")
end)
