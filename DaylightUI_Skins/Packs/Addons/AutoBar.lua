-- Skins AutoBar's bar chrome. Its config dialog is Ace3 and is already covered
-- by Packs/Addons/Ace3.lua. This dresses each bar's driver frame backdrop when
-- AutoBar is installed. Action buttons themselves are left alone when Masque is
-- handling them; the skin only restyles the bar holder.

local _, ns = ...
local DUI = DaylightUI
local Engine = ns.Engine

local ADDON = "AutoBar"

Engine.AddonSwitch({ key = "autobar", addon = ADDON, label = "AutoBar",
    desc = "Its bar holders. Options are already covered by the Ace3 skin; button icons stay with Masque when you use it." })

local AutoBarSkin = {}
ns.AutoBarSkin = AutoBarSkin

local function isTable(x) return type(x) == "table" end

local function eachBar(fn)
    local AB = _G.AutoBar
    if not isTable(AB) then return false end
    local list = AB.barList or AB.bars
    if type(list) ~= "table" then return false end
    local n = 0
    for _, bar in pairs(list) do
        local f = isTable(bar) and (bar.frame or bar)
        if isTable(f) then fn(f); n = n + 1 end
    end
    return n > 0
end

local function dressBar(Kit, f)
    if Kit.Shell then Kit.Shell(f, "row") end
    if Kit.Backdrop then Kit.Backdrop(f) end
end

Engine.Register({ key = "autobar", pack = "addons", addon = ADDON, switch = "autobar", label = "AutoBar",
    thirdParty = true, apply = function(Kit, def)
        local ok = eachBar(function(f) dressBar(Kit, f) end)
        if not ok then return false end
        local again = Engine.Safe(def, function()
            eachBar(function(f) dressBar(Kit, f) end)
        end)
        -- Rebuilds often go through Initialize or UpdateCategories.
        local AB = _G.AutoBar
        if isTable(AB) then
            if type(AB.Initialize) == "function" then hooksecurefunc(AB, "Initialize", again) end
            if type(AB.UpdateCategories) == "function" then hooksecurefunc(AB, "UpdateCategories", again) end
        end
    end })
