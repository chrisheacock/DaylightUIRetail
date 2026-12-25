-- Translations: the shared table DUI.L (English text is the key and the
-- fallback), the language files in Locales/, and the pseudo-language sweep
-- that finds English drawn without going through L or Options.Text.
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

T.test("L falls back to the English text and stores nothing on a miss", function()
    local DUI = stub.Load{ login = false }
    T.eq(DUI.L["no such text"], "no such text")
    T.eq(rawget(DUI.L, "no such text"), nil, "nothing written on a miss")
    T.eq(DUI.LOCALE, "enUS", "no client locale in the fake game: English")
    T.eq(DaylightUI.L, DUI.L, "modules read it as DaylightUI.L")
end)

T.test("the client's locale is read before Core.lua", function()
    withLocale("deDE", function()
        local DUI = stub.Load{ login = false }
        T.eq(DUI.LOCALE, "deDE")
    end)
end)

-- Forever's own dungeon names stay translated for the shared locale table, but
-- Retail empties Pins.ENTRANCES so those pins never draw. Only check the strings.
T.test("Forever dungeon names stay translated even though Retail draws none", function()
    local es = K.LoadLanguage(K.LanguageFiles().esES, "esES")
    for _, english in ipairs({ "Alcaz Prison", "Blackmaw Hold", "Shaper's Terrace", "Krol'dok Stronghold", "Drowned City" }) do
        T.truthy(es[english] and es[english] ~= "" and es[english] ~= english, english .. " is translated")
    end
end)

-- The language picked on Appearance, saved account-wide, is put on as the saved
-- settings load: before any module file runs, so their text reads it too.
T.test("a picked language shows on Daylight UI's text, the client keeps its own", function()
    local de = K.LoadLanguage(K.LanguageFiles().deDE, "deDE")
    local DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = "deDE" } end }
    T.eq(DUI.LOCALE, "deDE", "the picked language")
    T.eq(DUI.CLIENT_LOCALE, "enUS", "the game's own language stays")
    T.eq(DUI.L["Width"], de["Width"], "German text on an English client")

    withLocale("deDE", function()
        DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = "enUS" } end }
    end)
    T.eq(DUI.LOCALE, "enUS")
    T.eq(DUI.CLIENT_LOCALE, "deDE")
    T.eq(DUI.L["Width"], "Width", "English on a German client")
    T.eq(next(DUI.L), nil, "none of the client's lines left behind")

    withLocale("deDE", function()
        DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = "auto" } end }
    end)
    T.eq(DUI.L["Width"], de["Width"], "Automatic is the client's language")
    withLocale("esMX", function()
        DUI = stub.Load{ login = false }
    end)
    T.truthy(next(DUI.L) ~= nil, "Mexican Spanish players get the Spanish lines")
    DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = "xxXX" } end }
    T.eq(DUI.LOCALE, "enUS", "a language that isn't there falls back to the client's")
end)

-- Each language file is about a megabyte of Lua. The client compiles only its
-- own language's (DaylightUI.toc), the rest wait in DaylightUI_Languages,
-- loaded only for a player who picked another language.
local function localeFilesCompiled(locale, saved)
    local seen, real = {}, _G.loadfile
    _G.loadfile = function(path, ...)
        if type(path) == "string" and path:find("Locales/") then seen[#seen + 1] = path:match("[^/]+$") end
        return real(path, ...)
    end
    stub.ForgetCompiled()
    local DUI
    local ok, err = pcall(withLocale, locale, function()
        DUI = stub.Load{ login = false, before = function() DaylightUIDB = saved end }
    end)
    _G.loadfile = real
    stub.ForgetCompiled()
    if not ok then error(err, 0) end
    table.sort(seen)
    return table.concat(seen, " "), DUI
end

T.test("only the client's own language file is compiled", function()
    T.eq((localeFilesCompiled("enUS")), "Locales.lua", "English: no language file")
    T.eq((localeFilesCompiled("deDE")), "Locales.lua deDE.lua")
    T.eq((localeFilesCompiled("esMX")), "Locales.lua esES.lua", "Mexican Spanish reads the Spanish file")
    T.eq((localeFilesCompiled("zhTW", { language = "auto" })), "Locales.lua zhTW.lua")
    T.eq((localeFilesCompiled("ptBR")), "Locales.lua ptBR.lua", "Brazilian Portuguese reads its own file")
    local files, DUI = localeFilesCompiled("deDE", { language = "deDE" })
    T.eq(files, "Locales.lua deDE.lua", "picking the client's own language loads nothing more")
    T.falsy(C_AddOns.IsAddOnLoaded("DaylightUI_Languages"))
    T.eq(DUI.LOCALE, "deDE")
end)

-- A player who picked a language other than the game's keeps seeing it after
-- a reload: the other languages come from DaylightUI_Languages.
T.test("a picked language other than the client's loads the language addon", function()
    local de = K.LoadLanguage(K.LanguageFiles().deDE, "deDE")
    local fr = K.LoadLanguage(K.LanguageFiles().frFR, "frFR")
    local files, DUI = localeFilesCompiled("enUS", { language = "deDE" })
    T.eq(DUI.LOCALE, "deDE")
    T.eq(DUI.L["Width"], de["Width"], "German on an English client")
    T.truthy(C_AddOns.IsAddOnLoaded("DaylightUI_Languages"), "the language addon loaded")
    T.truthy(files:find("deDE.lua", 1, true), "its files are the core's own")

    withLocale("frFR", function()
        DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = "deDE" } end }
    end)
    T.eq(DUI.L["Width"], de["Width"], "German on a French client")
    T.eq(DUI.L["Lifetime"], de["Lifetime"] or "Lifetime", "no French line left behind")

    -- esMX is the Spanish file's: picked on an English client it loads it.
    DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = "esMX" } end }
    T.eq(DUI.LOCALE, "esMX")
    T.truthy(next(DUI.L) ~= nil, "Spanish lines on")

    -- Nothing extra for Automatic, English or a language there's no file for.
    for _, pick in ipairs({ "auto", "enUS", "xxXX" }) do
        withLocale("frFR", function()
            DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = pick } end }
        end)
        T.falsy(C_AddOns.IsAddOnLoaded("DaylightUI_Languages"), pick .. ": the language addon stays unloaded")
    end
    T.eq(DUI.L["Width"], fr["Width"], "an unknown pick keeps the client's language")
end)

-- Switched off in the AddOns list, the language addon can't load: the picked
-- language falls back to the client's, the way a pick with no file does.
T.test("with the language addon switched off, a pick keeps the client's language", function()
    local fr = K.LoadLanguage(K.LanguageFiles().frFR, "frFR")
    local DUI
    withLocale("frFR", function()
        DUI = stub.Load{ login = false, before = function()
            DaylightUIDB = { language = "deDE" }
            C_AddOns.DisableAddOn("DaylightUI_Languages")
        end }
    end)
    T.eq(DUI.LOCALE, "frFR")
    T.eq(DUI.L["Width"], fr["Width"], "French, the client's")
    DUI = stub.Load{ login = false, before = function()
        DaylightUIDB = { language = "zhTW" }
        C_AddOns.DisableAddOn("DaylightUI_Languages", UnitGUID("player"))
    end }
    T.eq(DUI.LOCALE, "enUS")
    T.eq(DUI.L["Width"], "Width", "English, the client's")
end)

T.test("the language row on Appearance saves account-wide and asks for a reload", function()
    local DUI = stub.Load{ module = true }
    local O = DUI.Options
    local page, row
    for _, p in O.Pages() do
        for _, g in ipairs(p.groups or {}) do
            for _, it in ipairs(g.items or {}) do
                if it.label == "Daylight UI's language" then page, row = p, it end
            end
        end
    end
    T.truthy(row, "a Language row")
    T.eq(page.id, "appearance")
    T.eq(O.Get(page, row), "auto", "Automatic until picked")
    local values = row.choices()
    T.eq(values.deDE, "Deutsch", "each language in its own words")
    T.eq(values.zhCN, "简体中文")
    T.eq(values.zhTW, "傳統中文")
    stub.Dismiss()
    O.Set(page, row, "frFR")
    T.eq(DaylightUIDB.language, "frFR", "saved for the account, not the profile")
    T.truthy(stub.Asked(), "a reload is asked")
    T.eq(DUI.LOCALE, "enUS", "nothing changes until the reload")
    T.eq(row.fetch("koKR"), DUI.Style.ALPHABET_FONTS.korean, "a name in another alphabet drawn in a font that has it")
    T.eq(row.fetch("zhTW"), DUI.Style.ALPHABET_FONTS.traditionalchinese)
end)

-- Players in Taiwan had Daylight UI in English before it had Traditional Chinese:
-- on Automatic they keep English until they have picked Chinese once.
T.test("Traditional Chinese on Automatic waits for an earlier install to pick it", function()
    local tw = K.LoadLanguage(K.LanguageFiles().zhTW, "zhTW")
    local DUI
    local function login(client, saved)
        withLocale(client, function()
            DUI = stub.Load{ login = false, before = function() DaylightUIDB = saved end }
        end)
        return DaylightUIDB
    end
    -- Saved by an earlier version, with and without a DB version, or set back to Automatic.
    for name, old in pairs({
        plain = { version = 5, lastVersion = "3.0.5", profiles = { Default = {} } },
        early = { profiles = { Default = {} } },
        auto = { version = 5, lastVersion = "3.0.5", language = "auto", profiles = { Default = {} } },
    }) do
        local was = old.language
        for _ = 1, 2 do
            login("zhTW", old)
            T.eq(DaylightUIDB.language, was, name .. ": nothing picked for them")
            T.eq(DUI.L["Width"], "Width", name .. ": still English")
            T.eq(next(DUI.L), nil, "no lines put on")
            T.eq((DUI.Options.LanguageChoices()).auto, "Automatic (English)")
        end
    end
    -- Another language picked and dropped again isn't Chinese picked.
    local saved = login("zhTW", { version = 5, language = "enUS", profiles = { Default = {} } })
    saved.language = nil
    login("zhTW", saved)
    T.eq(DUI.L["Width"], "Width", "English picked, then Automatic: English")
    -- Picked, and then Automatic again.
    saved.language = "zhTW"
    login("zhTW", saved)
    T.eq(DUI.L["Width"], tw["Width"], "picked on a Taiwan client")
    T.eq(DUI.LOCALE, "zhTW")
    saved.language = nil
    login("zhTW", saved)
    T.eq(DUI.L["Width"], tw["Width"], "Automatic follows the game from then on")
    T.eq(DUI.LOCALE, "zhTW")
    T.truthy((DUI.Options.LanguageChoices()).auto:find("傳統中文", 1, true), "and the menu says so")
    login("enUS", saved)
    T.eq(DUI.L["Width"], "Width", "in an English game it's English")
    login("enUS", { language = "zhTW" })
    T.eq(DUI.L["Width"], tw["Width"], "picked in an English game")
end)

T.test("picking Traditional Chinese counts at once, before the reload", function()
    local tw = K.LoadLanguage(K.LanguageFiles().zhTW, "zhTW")
    local DUI
    local saved = { version = 5, profiles = { Default = {} } }
    withLocale("zhTW", function()
        DUI = stub.Load{ module = true, before = function() DaylightUIDB = saved end }
    end)
    local O = DUI.Options
    local page, row
    for _, p in O.Pages() do
        for _, g in ipairs(p.groups or {}) do
            for _, it in ipairs(g.items or {}) do
                if it.label == "Daylight UI's language" then page, row = p, it end
            end
        end
    end
    O.Set(page, row, "deDE")
    O.Set(page, row, "auto")
    T.eq(row.choices().auto, "Automatic (English)", "German isn't Chinese")
    O.Set(page, row, "zhTW")
    O.Set(page, row, "auto")
    T.eq(row.choices().auto, "Automatic (傳統中文)")
    withLocale("zhTW", function()
        DUI = stub.Load{ login = false, before = function() DaylightUIDB = saved end }
    end)
    T.isnil(DaylightUIDB.language)
    T.eq(DUI.L["Width"], tw["Width"])
end)

-- A first install follows the game from the start.
T.test("a brand new install on a Taiwan client is in Traditional Chinese on Automatic", function()
    local tw = K.LoadLanguage(K.LanguageFiles().zhTW, "zhTW")
    local DUI
    for _, first in ipairs({ "zhTW", "enUS", "deDE", "ptBR" }) do
        withLocale(first, function()
            DUI = stub.Load{ login = false, before = function() DaylightUIDB = nil end }
        end)
        T.isnil(DaylightUIDB.language, first .. ": on Automatic")
        if first == "zhTW" then T.eq(DUI.L["Width"], tw["Width"], "Chinese from the first login") end
        if first == "ptBR" then T.eq(DUI.L["Width"], "Width", "Brazilian Portuguese still waits for a pick") end
        -- The next login, with what the first one saved.
        local saved = DaylightUIDB
        withLocale("zhTW", function()
            DUI = stub.Load{ login = false, before = function() DaylightUIDB = saved end }
        end)
        T.eq(DUI.L["Width"], tw["Width"], first .. ": Chinese in a Taiwan game after")
    end
end)

-- Brazilian Portuguese is a draft too: a Brazilian client on Automatic
-- keeps English until the player picks it on Home.
T.test("Brazilian Portuguese shows only once it's picked", function()
    local br = K.LoadLanguage(K.LanguageFiles().ptBR, "ptBR")
    local DUI
    for _, pick in ipairs({ "none", "auto" }) do
        withLocale("ptBR", function()
            DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = pick ~= "none" and pick or nil } end }
        end)
        T.eq(DUI.L["Width"], "Width", pick .. ": English")
        T.eq(next(DUI.L), nil, "no lines put on")
        T.eq((DUI.Options.LanguageChoices()).auto, "Automatic (English)")
    end
    withLocale("ptBR", function()
        DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = "ptBR" } end }
    end)
    T.eq(DUI.L["Width"], br["Width"], "picked on a Brazilian client")
    T.eq(DUI.LOCALE, "ptBR")
    DUI = stub.Load{ login = false, before = function() DaylightUIDB = { language = "ptBR" } end }
    T.eq(DUI.L["Width"], br["Width"], "and on an English one")
end)

T.test("every language file loads alone, and only for its own language", function()
    for locale, path in pairs(K.LanguageFiles()) do
        local lines, err = K.LoadLanguage(path, locale)
        T.truthy(lines, path .. ": " .. tostring(err))
        T.truthy(next(lines) ~= nil, path .. " has lines")
        local other = K.LoadLanguage(path, locale, locale == "enUS" and "deDE" or "enUS")
        T.eq(next(other), nil, path .. " stores nothing on another client")
    end
end)

-- Every key in a language file must still be shown text. Every translation
-- keeps the key's % holes (a wrong hole errors in string.format in game)
-- and its color and texture codes.
T.test("language files: keys exist, translations keep the holes and codes", function()
    local files = K.LanguageFiles()
    if next(files) == nil then return end
    local DUI = stub.Load(ALL)
    local keys = K.Walk(DUI, K.Scan())
    local bad = {}
    for locale, path in pairs(files) do
        for key, text in pairs(K.LoadLanguage(path, locale) or {}) do
            if not keys[key] then
                bad[#bad + 1] = path .. ": no longer shown: " .. key
            elseif type(text) ~= "string" or text == "" then
                bad[#bad + 1] = path .. ": empty: " .. key
            elseif K.Holes(text) ~= K.Holes(key) then
                bad[#bad + 1] = path .. ": holes differ: " .. key
            elseif K.Codes(text) ~= K.Codes(key) then
                bad[#bad + 1] = path .. ": color codes differ: " .. key
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "")
end)

-- Opens a page and, on a page with tabs, each tab in turn (a tab's cards are
-- only made the first time it shows), calling fn(where) at each.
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

-- Each language's real lines drawn on every options page, the setup guide
-- and test mode without errors. A translation is only ever text, but this
-- is where one used as more than text would show up.
T.test("every language draws the options, the setup guide and test mode", function()
    for locale, path in pairs(K.LanguageFiles()) do
        local lines = K.LoadLanguage(path, locale)
        local DUI = stub.Load{ module = true, actionbars = true, buffs = true, bags = true, nameplates = true,
            tooltip = true, procs = true, qol = true, auctionhouse = true, chat = true, infopanel = true, skins = true, quests = true,
            locale = function(L) for k, v in pairs(lines) do L[k] = v end end }
        T.eq(DUI.L["Width"], lines["Width"] or "Width", locale .. " is in")
        for id in DUI.Options.Pages() do everyTab(DUI, id) end
        DUI.OptionsPanel.Search("sha")
        local I = DUI.Installer
        I.Show()
        I.Start("tour")
        for _, s in ipairs(I.Steps()) do I.Go(s.id) end
        DUI.SetTestMode(true)
        stub.RunTimers()
        DUI.SetTestMode(false)
    end
end)

T.test("the key scan joins split literals and reads escapes", function()
    local lits = K.Literals('x = L["a " .. "b"]\ny = L[\'it\\\'s\'] z = L[name] w = L["%d of %d"]')
    T.eq(#lits, 3)
    T.eq(lits[1].text, "a b"); T.eq(lits[2].text, "it's"); T.eq(lits[2].line, 2); T.eq(lits[3].text, "%d of %d")
    T.eq(K.Holes("%d of %s, %.1f%%"), "%d %s %.1f %%")
    T.eq(K.Holes("at 100% it turns, 5% of a level"), "", "a plain percent sign is no hole")
end)

T.test("the key set holds the options' and the guide's own text", function()
    local DUI = stub.Load(ALL)
    local keys = K.Walk(DUI, K.Scan())
    T.truthy(keys["Appearance"], "a core page")
    T.truthy(keys["Snap to grid"], "an item label")
    T.truthy(keys["Thin"], "a dropdown value")
    T.truthy(keys["What's included"], "a guide page")
    T.truthy(keys["Reset page"], "an L literal")
    T.truthy(keys["Shows a sample of just this frame while you edit it, and every change "
        .. "as you make it. Stays on across pages until you switch it off; combat ends it."], "a split literal")
    T.truthy(keys["Drop it on a line"], "a tooltip design hint lead")
    T.truthy(keys[" move the picked piece."], "the tooltip design keys hint")
    T.truthy(keys["Robe of the Evening Star"], "the tooltip sample item name")
    T.truthy(keys["Daylight UI's own card, laid out in rows."], "a tooltip looks sample line")
    T.truthy(keys["Cast, cost and range"], "a tooltip layout piece label")
    -- The pair previews' names and lines are drawn through L too, so the key
    -- set must hold them.
    T.truthy(keys["Borders light up, with a soft light around them."], "a border glow look's line")
    T.truthy(keys["Icons only"], "a spell cost look's name")
    T.truthy(keys["No reminders."], "a missing buffs look's line")
    T.truthy(keys["The border runs around both."], "a portrait look's line from the module's own Sample.lua")
    -- Forever map pin fallbacks (Blackmaw Hold, Powderfuse Port) stay out:
    -- Retail empties Pins.TRAVEL / Pins.ENTRANCES.
end)

T.test("search finds a setting by its shown text and by its English", function()
    local DUI = stub.Load{ module = true, locale = function(L) L["Snap to grid"] = "Am Raster einrasten" end }
    local O = DUI.Options
    local function found(q)
        for _, hit in ipairs(O.Search(q)) do
            if hit.item.key == "gridSnap" then return true end
        end
    end
    T.truthy(found("raster"), "the shown text")
    T.truthy(found("snap to"), "the English")
end)

-- Sweeps moved to test_locale_sweep.lua so this file stays under the CPU budget.
