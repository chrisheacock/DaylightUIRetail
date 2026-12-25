-- Pseudo-language sweeps. Split from test_locale.lua so each file stays under the CPU budget.
local stub = require("stub")
local K = require("locale_keys")

local ALL = { module = true, actionbars = true, buffs = true, bags = true, nameplates = true, tooltip = true, procs = true,
              qol = true, auctionhouse = true, chat = true, infopanel = true, skins = true, quests = true }

local function withLocale(locale, fn)
    local before = _G.GetLocale
    _G.GetLocale = function() return locale end
    local ok, err = pcall(fn)
    _G.GetLocale = before
    if not ok then error(err, 0) end
end

-- ---------------------------------------------------------------------
-- The pseudo sweep: every string looked up through L comes back «wrapped».
-- Text drawn on an options page or a guide page with two letters in a row
-- outside the wraps was drawn without L or Options.Text.
-- ---------------------------------------------------------------------

local function everyTab(DUI, id, fn)
    local P = DUI.OptionsPanel
    P.Show(id)
    local pf = P.PageFrame()
    if not (pf and pf.tabs) then return fn and fn("page " .. id) end
    for _, tab in ipairs(pf.tabs) do
        P.SetTab(tab)
        if fn then fn("page " .. id .. " (" .. tab .. ")") end
    end
end

local function pseudo(L)
    setmetatable(L, { __index = function(_, k) return "«" .. tostring(k) .. "»" end })
end

-- Texts that are right in English everywhere, with the reason.
local ALLOW = {
    ["DaylightUI"] = "the name",
    ["Daylight 123"] = "the font sample on the guide's font cards",
    ["Discord"] = "the name, beside the version",
    ["vtest"] = "the version (the fake game's DUI.VERSION)",
    ["Tester"] = "the fake player's name on the guide's sample frames",
    ["Torol Sadeas"] = "a sample target's name (names aren't translated)",
    ["Navani"] = "the unit frames' sample focus (names aren't translated)",
    ["Dalinar"] = "the PvP frames' sample flag carrier (names aren't translated)",
    ["Vivenna"] = "the PvP frames' second sample flag carrier (names aren't translated)",
    ["Odium"] = "a boss frame sample name (names aren't translated)",
    ["Moash"] = "a boss frame sample name (names aren't translated)",
    ["Lezian"] = "a boss frame sample name (names aren't translated)",
    ["Syl"] = "the unit frames' sample pet (names aren't translated)",
    ["Kaladin"] = "a sample party/raid member (names aren't translated)",
    ["Jasnah"] = "a sample friendly player in the welcome's class icons preview (names aren't translated)",
    ["Lift"] = "a sample party member (names aren't translated)",
    ["Bridge Four"] = "the nameplate preview's sample guild (names aren't translated)",
    ["Band of Accuria"] = "the loot roll sample's item (the game's own name in game, its English one in the tests)",
    ["Robe of Volatile Power"] = "the loot roll sample's other item (as above)",
    ["Bram"] = "a loot roll sample player (names aren't translated)",
    ["Kaelith"] = "a loot roll sample player (names aren't translated)",
    ["Mira"] = "a loot roll sample player (names aren't translated)",
    ["Tomas"] = "a loot roll sample player (names aren't translated)",
    ["Sera"] = "a loot roll sample player (names aren't translated)",
    ["Ilyra"] = "a loot roll sample player (names aren't translated)",
    ["Doran"] = "a loot roll sample player (names aren't translated)",
}

local function leftover(text)
    local s = text
    -- Innermost pair first. Found by whole characters, not a byte class: «
    -- and » share their first byte with · and other marks a text may hold.
    repeat
        local before = s
        local open, from = nil, 1
        while true do
            local at = s:find("«", from, true)
            if not at then break end
            open, from = at, at + 1
        end
        local close = open and s:find("»", open, true)
        if close then s = s:sub(1, open - 1) .. s:sub(close + #"»") end
    until s == before
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    if not s:find("%a%a") or ALLOW[s] then return nil end
    for allowed in pairs(ALLOW) do
        -- A name too wide for its frame loses letters off its end.
        if #s >= 3 and allowed:sub(1, #s) == s then return nil end
    end
    for allowed in pairs(ALLOW) do
        s = s:gsub(allowed:gsub("%p", "%%%0"), "")
    end
    if s:find("%a%a") then return s end
end

local function walk(frame, where, bad, seen)
    seen = seen or {}
    if seen[frame] then return end
    seen[frame] = true
    for _, child in ipairs(stub.Children(frame)) do
        if child.__type == "FontString" then
            local text = child:GetText()
            -- child.english: text that stays English on purpose (the patch notes).
            if type(text) == "string" and child:IsVisible() and not child.english then
                local rest = leftover(text)
                if rest then bad[#bad + 1] = where .. ": " .. text end
            end
        elseif child.IsVisible and child:IsVisible() then
            walk(child, where, bad, seen)
        end
    end
end

T.test("pseudo sweep: every options page outside NOT_YET draws only translated text", function()
    local DUI = stub.Load{ module = true, actionbars = true, buffs = true, bags = true, nameplates = true,
        tooltip = true, procs = true, qol = true, auctionhouse = true, chat = true, infopanel = true, skins = true, quests = true, locale = pseudo }
    local bad = {}
    for id, page in DUI.Options.Pages() do
        if not K.NOT_YET[page.scope] then
            everyTab(DUI, id, function(where) walk(DUI.OptionsPanel.Frame(), where, bad) end)
        end
    end
    DUI.OptionsPanel.Search("sha")
    walk(DUI.OptionsPanel.Frame(), "search", bad)
    T.eq(table.concat(bad, "\n"), "")
end)

-- A picked language goes on after the core's files ran: any of the core's
-- text read while loading (a table of labels made at file load) would stay in
-- the client's language. A pseudo language picked this way finds them.
T.test("a picked language reaches text the core reads while loading", function()
    -- A German client: text kept from load time is German, and the pseudo
    -- language can't turn it back.
    local DUI
    withLocale("deDE", function()
        DUI = stub.Load{ module = true, actionbars = true, buffs = true, bags = true, nameplates = true,
            tooltip = true, procs = true, qol = true, auctionhouse = true, chat = true, infopanel = true, skins = true, quests = true,
            before = function() DaylightUIDB = { language = "xxXX" } end,
            locale = function(_, D) D.AddLanguage("xxXX", pseudo) end }
    end)
    T.eq(DUI.LOCALE, "xxXX")
    local bad = {}
    for id, page in DUI.Options.Pages() do
        if not K.NOT_YET[page.scope] then
            everyTab(DUI, id, function(where) walk(DUI.OptionsPanel.Frame(), where, bad) end)
        end
    end
    DUI.OptionsPanel.Search("sha")
    walk(DUI.OptionsPanel.Frame(), "search", bad)
    local I = DUI.Installer
    I.Show()
    walk(DUI.InstallerUI.Frame(), "guide welcome", bad)
    I.Start("tour")
    for _, s in ipairs(I.Steps()) do
        I.Go(s.id)
        walk(DUI.InstallerUI.Frame(), "guide " .. s.id, bad)
    end
    T.eq(table.concat(bad, "\n"), "")
end)

T.test("pseudo sweep: every setup guide page draws only translated text", function()
    local DUI = stub.Load{ module = true, actionbars = true, buffs = true, bags = true, nameplates = true,
        tooltip = true, procs = true, qol = true, auctionhouse = true, chat = true, infopanel = true, skins = true, quests = true, locale = pseudo }
    local I = DUI.Installer
    local bad = {}
    I.Show()
    walk(DUI.InstallerUI.Frame(), "guide welcome", bad)
    I.Start("tour")
    for _, s in ipairs(I.Steps()) do
        I.Go(s.id)
        walk(DUI.InstallerUI.Frame(), "guide " .. s.id, bad)
    end
    T.eq(table.concat(bad, "\n"), "")
end)

-- The addon's frames in the world with test mode's samples up: the info
-- panel (meter, data texts, threat meter), the flight timer, the quest
-- tracker, the chat's copy window, the AFK screen and the zone title.
local WORLD_ALLOW = {
    "Kaladin", "Shallan", "Jasnah", "Adolin", "Lift", "Navani", "Dalinar", "Szeth", "Renarin", "Teft", "Rock",
    "Sigzil", "Lopen", "Moash", "Venli", "Rlain", "Taravangian", "Hoid", "Wit", "Syl",   -- sample players
    "fps", "ms",                                                                          -- units
    "Human",                                     -- the game's own word, UnitRace's localized name (the AFK card)
}

T.test("pseudo sweep: our frames in the world draw only translated text", function()
    local DUI = stub.Load{ module = true, actionbars = true, buffs = true, bags = true, nameplates = true,
        tooltip = true, procs = true, qol = true, auctionhouse = true, chat = true, infopanel = true, skins = true, quests = true, locale = pseudo }
    local before = {}
    for _, name in ipairs(WORLD_ALLOW) do before[name] = ALLOW[name]; ALLOW[name] = ALLOW[name] or "world sample" end
    DUI.SetTestMode(true)
    stub.RunTimers()
    local M = stub.infopanel.Meter
    M.Draw()
    if M.strip then M.UpdateStrip(); M.strip:Show() end   -- its buttons show on hover
    stub.chatModule.Copy.Show(ChatFrame1)
    stub.qol.Afk.Preview()
    stub.qol.ZoneTitle.Preview()
    stub.qol.Campfire.Preview()
    stub.qol.Campfire.Rested()
    local bad, wrapped = {}, {}
    local function count(frame)
        for _, child in ipairs(stub.Children(frame)) do
            if child.__type == "FontString" then
                local text = child:GetText()
                if child:IsVisible() and type(text) == "string" and text:find("«", 1, true) then
                    wrapped[#wrapped + 1] = text
                end
            elseif child.IsVisible and child:IsVisible() then
                count(child)
            end
        end
    end
    for _, name in ipairs({ "DaylightUIInfoPanel", "DaylightUIDamageMeter", "DaylightUIThreatMeter",
                            "DaylightUIFlightTimer", "DaylightUIQuestTracker", "DaylightUIChatCopy",
                            "DaylightUIChatPanel", "DaylightUIAfkScreen", "DaylightUIZoneTitle", "DaylightUICampfire" }) do
        local f = _G[name]
        if f then walk(f, name, bad); count(f) end
    end
    for _, name in ipairs(WORLD_ALLOW) do ALLOW[name] = before[name] end
    T.eq(table.concat(bad, "\n"), "")
    -- The sweep really saw the samples (the meter's mode, the AFK card...).
    T.truthy(#wrapped >= 5, "translated texts seen: " .. table.concat(wrapped, " | "))
end)

T.test("pseudo sweep: test mode (bars, buffs)", function()
    local DUI = stub.Load{ actionbars = true, buffs = true, bags = true, locale = pseudo }
    local bad = {}
    DUI.SetTestMode(true)
    walk(UIParent, "test mode", bad)
    DUI.SetTestMode(false)
    T.eq(table.concat(bad, "\n"), "")
end)

-- The spellbook and talents window (Book/), both pages. Spell, talent, school
-- and tree names come from the game (already in the player's language).
T.test("pseudo sweep: the spellbook and talents window", function()
    local BW = require("bookworld")
    local DUI = stub.Load{ locale = pseudo, before = function()
        BW.world()()
        DaylightUIDB = { profileData = { ["DPS/Tank"] = { modules = { Book = { enabled = true } } } } }
    end }
    local B = DUI.Book.Window
    -- Every string the fake game hands over, plus its upper case for section titles.
    local added, seen = {}, {}
    local function allow(t)
        if seen[t] then return end
        seen[t] = true
        for _, v in pairs(t) do
            if type(v) == "string" then
                for _, w in ipairs({ v, v:upper() }) do
                    if not ALLOW[w] then ALLOW[w] = "the game's text"; added[#added + 1] = w end
                end
            elseif type(v) == "table" then allow(v) end
        end
    end
    allow(BW.book); allow(BW.tree)
    local bad = {}
    BW.Open(BW.SPELLBOOK)
    DUI.Win.Followers.Tick()
    stub.RunTimers()
    walk(B.frame, "spellbook", bad)
    B.Show("talents")
    stub.RunTimers()
    walk(B.frame, "talents", bad)
    for _, w in ipairs(added) do ALLOW[w] = nil end
    T.eq(table.concat(bad, "\n"), "")
end)

-- The profession window (Craft/): a profession, a recipe, a slot picked,
-- crafting under way. Profession, recipe, item and slot names come from
-- the game.
T.test("pseudo sweep: the profession window", function()
    local PW = require("craftworld")
    local DUI = stub.Load{ locale = pseudo, before = PW.world({}) }
    local C = DUI.Craft.Window
    local added = {}
    local function allow(w)
        for _, v in ipairs({ w, w:upper() }) do
            if not ALLOW[v] then ALLOW[v] = "the game's text"; added[#added + 1] = v end
        end
    end
    for _, p in ipairs(PW.state.profs) do
        allow(p.name)
        for _, r in ipairs(p.recipes) do allow(r.name) end
        for _, s in ipairs(p.slots or {}) do allow(s) end
    end
    for _, n in pairs(PW.ITEMS) do allow(n) end
    for _, c in pairs(PW.CATEGORIES) do allow(c.name) end
    allow("Cooking Fire")
    local bad = {}
    PW.Open(197)
    stub.RunTimers()
    DUI.Win.Followers.Tick()
    T.truthy(DUI.Win.IsOpen(C.frame), "the profession window opened")
    walk(C.frame, "professions", bad)
    DUI.Craft.List.PickSlot(2)
    walk(C.frame, "professions, a slot", bad)
    DUI.Craft.Make.Create()
    walk(C.frame, "professions, making", bad)
    PW.Cast()
    stub.RunTimers()
    for _, w in ipairs(added) do ALLOW[w] = nil end
    T.eq(table.concat(bad, "\n"), "")
end)

-- The group finder window (Lfg/): Find a group with a group opened, List
-- yourself, Who. Activity, category, people, guild, zone, race and class
-- names and the notes come from the game.
T.test("pseudo sweep: the group finder window", function()
    local LW = require("lfgworld")
    local DUI = stub.Load{ locale = pseudo, before = LW.world({}) }
    local G = DUI.Lfg.Window
    local added = {}
    local function allow(w)
        if type(w) ~= "string" or w == "" then return end
        for _, v in ipairs({ w, w:upper() }) do
            if not ALLOW[v] then ALLOW[v] = "the game's text"; added[#added + 1] = v end
        end
    end
    for _, a in pairs(LW.ACTIVITIES) do allow(a.fullName) end
    for _, c in pairs(LW.CATEGORIES) do allow(c.name) end
    for _, g in pairs(LW.GROUPS) do allow(g[1]) end
    for _, r in ipairs(LW.Sample()) do
        allow(r.comment)
        for _, m in ipairs(r.members) do allow(m.name); allow(m.areaName) end
    end
    for _, w in ipairs(LW.WHO) do
        for _, k in ipairs({ "fullName", "fullGuildName", "raceStr", "classStr", "area" }) do allow(w[k]) end
    end
    for i = 1, 4 do allow(_G["GROUP_FINDER_GENERAL_PLAYSTYLE" .. i]) end   -- the game's playstyle words
    -- The note box's hint is the game's own words, set as its page sets them.
    for _, k in ipairs({ "DESCRIPTION_OF_YOUR_GROUP", "DESCRIPTION_OF_YOUR_GROUP_MANDATORY", "LFG_AUTHENTICATOR_DESCRIPTION_BOX" }) do allow(_G[k]) end
    -- A member's level and class (the game's class word).
    for _, r in ipairs(LW.Sample()) do
        for _, m in ipairs(r.members) do
            local what = m.level .. " " .. DUI.Lfg.Rows.ClassWord(m.classFilename)
            allow(what)
            if m.areaName then allow(what .. "  ·  " .. m.areaName) end
        end
    end
    -- The card's header: the leader's class word, with how long ago it was listed.
    for _, r in ipairs(LW.Sample()) do
        local lead = r.members[1]
        if lead then allow(DUI.Lfg.Rows.ClassWord(lead.classFilename)) end
    end
    local bad = {}
    LW.Toggle(1)
    stub.RunTimers()
    DUI.Win.Followers.Tick()
    T.truthy(DUI.Win.IsOpen(G.frame), "the group finder opened")
    stub.Key(G.ShowTab, "find", true)
    stub.RunTimers()
    DUI.Lfg.Browse.Toggle(17)
    walk(G.frame, "group finder, find", bad)
    stub.Key(G.ShowTab, "list", true)
    walk(G.frame, "group finder, list", bad)
    stub.Key(G.ShowTab, "who", true)
    stub.RunTimers()
    walk(G.frame, "group finder, who", bad)
    for _, w in ipairs(added) do ALLOW[w] = nil end
    T.eq(table.concat(bad, "\n"), "")
end)

-- The social window (Social/): Friends, Recent allies, Requests, Raid.
-- Friends' and allies' names, their characters, zones, races, games and
-- notes, the raid's names and saved raids come from the game.
T.test("pseudo sweep: the social window", function()
    local SW = require("socialworld")
    local DUI = stub.Load{ locale = pseudo, before = SW.world({ raid = SW.Roster() }) }
    local G = DUI.Social.Window
    local added = {}
    local function allow(w)
        if type(w) ~= "string" or w == "" then return end
        for _, v in ipairs({ w, w:upper() }) do
            if not ALLOW[v] then ALLOW[v] = "the game's text"; added[#added + 1] = v end
        end
    end
    for _, f in ipairs(SW.Friends()) do
        allow(f.accountName)
        local g = f.gameAccountInfo
        allow(g.characterName); allow(g.areaName); allow(g.raceName); allow(g.richPresence)
        if g.characterName then allow(f.accountName .. "  " .. g.characterName) end
        allow(f.note); allow(f.customMessage)
    end
    for _, a in ipairs(SW.Allies()) do allow(a.characterData.name) end
    allow("Bramblefoot#2231"); allow("Nyx#9810")
    for _, m in ipairs(SW.Roster()) do allow(m[1]); allow(m[1]:match("^(%S+)")) end
    allow("Molten Core"); allow("Onyxia's Lair"); allow("40 Player")
    local bad = {}
    SW.Toggle()
    stub.RunTimers()
    DUI.Win.Followers.Tick()
    T.truthy(DUI.Win.IsOpen(G.frame), "the social window opened")
    walk(G.frame, "social, friends", bad)
    for _, id in ipairs({ "allies", "requests", "raid" }) do
        stub.Key(G.ShowTab, id, true)
        stub.RunTimers()
        walk(G.frame, "social, " .. id, bad)
    end
    for _, w in ipairs(added) do ALLOW[w] = nil end
    T.eq(table.concat(bad, "\n"), "")
end)

-- The mailbox window (Mail/): the Inbox with a letter open, Send, Ledger.
-- Senders, subjects and letters' words come from the game.
T.test("pseudo sweep: the mailbox window", function()
    local MW = require("mailworld")
    local LETTERS = { { sender = "Brannoc Ironhide", subject = "Ore money", money = 15000, body = "For the ore." },
                      { sender = "Thaxton Ashby", subject = "Hello" } }
    local DUI = stub.Load{ locale = pseudo, before = MW.world({ letters = LETTERS }) }
    local M = DUI.Mail.Window
    local added = {}
    local function allow(w)
        if type(w) ~= "string" or w == "" then return end
        for _, v in ipairs({ w, w:upper() }) do
            if not ALLOW[v] then ALLOW[v] = "the game's text"; added[#added + 1] = v end
        end
    end
    for _, l in ipairs(LETTERS) do allow(l.sender); allow(l.subject); allow(l.body) end
    local bad = {}
    MW.Open()
    stub.RunTimers()
    DUI.Win.Followers.Tick()
    T.truthy(DUI.Win.IsOpen(M.frame), "the mailbox window opened")
    walk(M.frame, "mailbox, inbox", bad)
    DUI.Mail.Inbox.Pick(1)
    stub.RunTimers()
    walk(M.frame, "mailbox, a letter", bad)
    for _, id in ipairs({ "send", "ledger" }) do
        M.ShowTab(id)
        stub.RunTimers()
        walk(M.frame, "mailbox, " .. id, bad)
    end
    for _, w in ipairs(added) do ALLOW[w] = nil end
    T.eq(table.concat(bad, "\n"), "")
end)

-- The Legacy window (Legacy/): Progress, Challenges, Legacy trees. Reward,
-- category, challenge, step and talent names come from the game.
T.test("pseudo sweep: the Legacy window", function()
    local LGW = require("legacyworld")
    local DUI = stub.Load{ locale = pseudo, before = LGW.world({}) }
    local G = DUI.Legacy.Window
    local added = {}
    local function allow(w)
        if type(w) ~= "string" or w == "" then return end
        for _, v in ipairs({ w, w:upper() }) do
            if not ALLOW[v] then ALLOW[v] = "the game's text"; added[#added + 1] = v end
        end
    end
    for _, lv in ipairs(LGW.Levels()) do for _, r in ipairs(lv.rewards) do allow(r.name) end end
    for _, c in ipairs(LGW.Categories()) do allow(c.name) end
    for _, a in ipairs(LGW.Achievements()) do
        allow(a.name); allow(a.desc)
        for _, st in ipairs(a.steps or {}) do allow(st.text) end
    end
    allow("Toy"); allow("Pet"); allow("Tabard"); allow("Mount")
    for _, t in pairs(LGW.Trees()) do
        for _, n in ipairs(t.nodes) do for _, e in ipairs(n.choices or { n.id * 10 }) do allow("Perk " .. e) end end
    end
    local bad = {}
    LGW.Toggle()
    stub.RunTimers()
    DUI.Win.Followers.Tick()
    T.truthy(DUI.Win.IsOpen(G.frame), "the Legacy window opened")
    walk(G.frame, "legacy, progress", bad)
    for _, id in ipairs({ "challenges", "trees" }) do
        stub.Key(G.ShowTab, id)
        stub.RunTimers()
        walk(G.frame, "legacy, " .. id, bad)
    end
    for _, w in ipairs(added) do ALLOW[w] = nil end
    T.eq(table.concat(bad, "\n"), "")
end)

-- The inspect window (Inspect/), both pages, empty and filled. Their name,
-- guild, item, enchant and talent names come from the game.
T.test("pseudo sweep: the inspect window", function()
    local CW, IW, BW = require("charworld"), require("inspectworld"), require("bookworld")
    local gear = { target = {
        [1] = CW.item("Lionheart Helm", { quality = 4, level = 65, enchantId = 2583, enchant = "+10 Defense" }),
        [16] = CW.item("Ashkandi", { quality = 4, level = 77 }),
    } }
    local DUI = stub.Load{ locale = pseudo, before = IW.world({ gear = gear, itemLevel = { target = 63.4 }, late = true }) }
    local I = DUI.Inspect.Window
    local added, seen = {}, {}
    local function allow(t)
        if seen[t] then return end
        seen[t] = true
        for _, v in pairs(t) do
            if type(v) == "string" then
                for _, w in ipairs({ v, v:upper() }) do
                    if not ALLOW[w] then ALLOW[w] = "the game's text"; added[#added + 1] = w end
                end
            elseif type(v) == "table" then allow(v) end
        end
    end
    allow(BW.trees[IW.CONFIG]); allow(gear)
    allow({ "Garrick", "Garrick Stone", "+10 Defense" })
    local bad = {}
    IW.Inspect("target")
    stub.RunTimers()
    DUI.Win.Followers.Tick()
    T.truthy(DUI.Win.IsOpen(I.frame), "the inspect window opened")
    walk(I.frame, "inspect, no gear yet", bad)
    IW.Arrive("target")
    stub.RunTimers()
    walk(I.frame, "inspect gear", bad)
    I.Show("talents")
    stub.RunTimers()
    walk(I.frame, "inspect talents", bad)
    for _, w in ipairs(added) do ALLOW[w] = nil end
    T.eq(table.concat(bad, "\n"), "")
end)

