-- Skins Zygor Guides Viewer's main guide window. Options built on Ace3 are
-- already covered by Packs/Addons/Ace3.lua. This dresses the guide frame's
-- chrome (shell, scroll bar, obvious buttons) when Zygor is installed.
-- Frame names vary by Zygor version; apply returns false until a known frame
-- exists, then retries on ADDON_LOADED. Zygor's ApplySkin redraw is hooked
-- through Engine.Safe so a theme refresh doesn't wipe the Daylight look.

local _, ns = ...
local DUI = DaylightUI
local Engine = ns.Engine

local ADDON = "ZygorGuidesViewer"

Engine.AddonSwitch({ key = "zygor", addon = ADDON, label = "Zygor Guides",
    desc = "Its guide window chrome. Options windows of Ace3 builds are already covered by the Ace3 skin." })

local ZygorSkin = {}
ns.ZygorSkin = ZygorSkin

local function isTable(x) return type(x) == "table" end

local function mainFrame()
    local f = _G.ZygorGuidesViewerFrame or (_G.ZGV and _G.ZGV.Frame)
    if isTable(f) then return f end
    return nil
end

local function dress(Kit, f)
    if not isTable(f) then return end
    if Kit.Shell then Kit.Shell(f, "window") end
    if Kit.Backdrop then Kit.Backdrop(f) end
    -- Title / border children and common chrome buttons.
    if f.GetChildren then
        for _, c in ipairs({ f:GetChildren() }) do
            if isTable(c) and c.GetObjectType then
                local t = c:GetObjectType()
                if t == "Button" and isTable(c.Left) and isTable(c.Right) and Kit.Button then
                    Kit.Button(c)
                elseif t == "Slider" and Kit.ScrollBar then
                    Kit.ScrollBar(c)
                end
            end
        end
    end
    local scroll = f.Scroll or f.ScrollFrame or _G.ZygorGuidesViewerFrameScroll
    if isTable(scroll) and Kit.ScrollBar and scroll.ScrollBar then Kit.ScrollBar(scroll.ScrollBar) end
end

Engine.Register({ key = "zygor", pack = "addons", addon = ADDON, switch = "zygor", label = "Zygor Guides",
    thirdParty = true, apply = function(Kit, def)
        local f = mainFrame()
        if not f then return false end
        dress(Kit, f)
        local again = Engine.Safe(def, function() dress(Kit, mainFrame()) end)
        if f.HookScript then f:HookScript("OnShow", again) end
        -- Zygor theme refresh (when present).
        local Z = _G.ZGV
        if isTable(Z) and type(Z.SetSkin) == "function" then
            hooksecurefunc(Z, "SetSkin", again)
        elseif isTable(Z) and type(Z.ApplySkin) == "function" then
            hooksecurefunc(Z, "ApplySkin", again)
        end
    end })
