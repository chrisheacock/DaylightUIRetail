-- Retail talent loadouts: the game's named configs for the current spec
-- (C_ClassTalents.GetConfigIDsBySpecID), plus the starter build. Loading a
-- loadout stages into the active config; Apply still commits. Forever dual
-- talent sets are not used here.

local _, DUI = ...
DUI.Book = DUI.Book or {}
local ns = DUI.Book
local L = DUI.L
local Style = DUI.Style

local Loadouts = {}
ns.Loadouts = Loadouts

Loadouts.SAY = 4

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

local function CT() return type(C_ClassTalents) == "table" and C_ClassTalents or nil end

function Loadouts.SpecID()
    if type(PlayerUtil) == "table" and type(PlayerUtil.GetCurrentSpecID) == "function" then
        local id = call(PlayerUtil.GetCurrentSpecID)
        if type(id) == "number" then return id end
    end
    local idx = type(GetSpecialization) == "function" and call(GetSpecialization)
    if type(idx) ~= "number" then return nil end
    local id = call(GetSpecializationInfo, idx)
    return type(id) == "number" and id or nil
end

function Loadouts.ActiveConfig()
    local c = CT()
    local id = c and call(c.GetActiveConfigID)
    return type(id) == "number" and id or nil
end

-- The saved loadout currently selected in the game's dropdown (may differ
-- from GetActiveConfigID, which is the live edit config).
function Loadouts.SelectedID(specID)
    local c = CT()
    specID = specID or Loadouts.SpecID()
    if not (c and specID) then return nil end
    local id = call(c.GetLastSelectedSavedConfigID, specID)
    return type(id) == "number" and id or nil
end

function Loadouts.StarterOn()
    local c = CT()
    return c and call(c.GetStarterBuildActive) == true or false
end

function Loadouts.HasStarter()
    local c = CT()
    return c and call(c.GetHasStarterBuild) == true or false
end

-- { { id, name, selected, starter } , ... }
function Loadouts.List()
    local c = CT()
    local specID = Loadouts.SpecID()
    local out = {}
    if not (c and specID) then return out end
    local selected = Loadouts.SelectedID(specID)
    if Loadouts.HasStarter() then
        out[#out + 1] = {
            id = "starter",
            name = TALENT_FRAME_DROP_DOWN_STARTER_BUILD or L["Starter build"],
            selected = Loadouts.StarterOn(),
            starter = true,
        }
    end
    local ids = call(c.GetConfigIDsBySpecID, specID) or {}
    local Traits = type(C_Traits) == "table" and C_Traits or nil
    for _, id in ipairs(ids) do
        local info = Traits and call(Traits.GetConfigInfo, id)
        out[#out + 1] = {
            id = id,
            name = (type(info) == "table" and type(info.name) == "string" and info.name ~= "" and info.name)
                or string.format(L["Loadout %d"], id),
            selected = id == selected and not Loadouts.StarterOn(),
        }
    end
    return out
end

function Loadouts.CurrentName()
    for _, row in ipairs(Loadouts.List()) do
        if row.selected then return row.name end
    end
    return TALENT_FRAME_DROP_DOWN_DEFAULT or L["Active loadout"]
end

function Loadouts.Say(text, bad)
    local page = Loadouts.page
    if not page then return end
    local fs = page.loadoutSay or page.buildSay
    if not fs then return end
    fs:SetText(text or "")
    local c = bad and DUI.Tips.WARN or DUI.Tips.TEXT
    fs:SetTextColor(c[1], c[2], c[3], 1)
    fs:SetShown(text ~= nil)
    local token = {}
    Loadouts.sayToken = token
    C_Timer.After(Loadouts.SAY, function() if Loadouts.sayToken == token then fs:Hide() end end)
end

-- Load a saved loadout into the active config (autoApply false: stage only).
-- Hold the game's push-to-action-bar off across the load, the same way Forever's
-- dual-spec Activate does: relearned talent spells must not land over macros.
function Loadouts.Load(id)
    local c = CT()
    if not c then return false, L["Talents aren't available yet."] end
    if InCombatLockdown() then return false, ERR_NOT_IN_COMBAT or L["Not in combat."] end
    if ns.Spend and ns.Spend.committing then return false, L["Wait for the talents being applied."] end
    if id == "starter" then
        if call(c.SetStarterBuildActive, true) then
            Loadouts.Say(L["Starter build ready."])
            if ns.Talents then ns.Talents.Soon() end
            return true
        end
        return false, L["Couldn't load that loadout."]
    end
    if type(id) ~= "number" then return false end
    if ns.Spend and ns.Spend.HoldPush then ns.Spend.HoldPush() end
    local result, err = call(c.LoadConfig, id, false)
    local R = Enum and Enum.LoadConfigResult
    local ok = result == true
        or (R and (result == R.Ready or result == R.NoChangesNecessary or result == R.LoadInProgress))
        or result == 1 or result == 2 or result == 3
    if ok then
        call(c.UpdateLastSelectedSavedConfigID, Loadouts.SpecID(), id)
        if ns.Spend and ns.Spend.PushLanded then ns.Spend.PushLanded() end
        if ns.Talents then ns.Talents.Soon() end
        Loadouts.Paint()
        if result == (R and R.NoChangesNecessary) or result == 1 then
            Loadouts.Say(L["Already using that loadout."])
        else
            Loadouts.Say(string.format(L["Loaded %s."], Loadouts.NameOf(id) or L["loadout"]))
        end
        return true
    end
    if ns.Spend and ns.Spend.ReleasePush then ns.Spend.ReleasePush() end
    return false, type(err) == "string" and err ~= "" and err or L["Couldn't load that loadout."]
end

function Loadouts.NameOf(id)
    for _, row in ipairs(Loadouts.List()) do
        if row.id == id then return row.name end
    end
end

function Loadouts.Save()
    local c = CT()
    local id = Loadouts.SelectedID()
    if not (c and type(id) == "number") then return false, L["Pick a saved loadout first."] end
    if call(c.SaveConfig, id) then
        Loadouts.Say(string.format(L["Saved %s."], Loadouts.NameOf(id) or L["loadout"]))
        return true
    end
    return false, L["Couldn't save that loadout."]
end

function Loadouts.New(name)
    local c = CT()
    name = type(name) == "string" and string.match(name, "^%s*(.-)%s*$") or ""
    if name == "" or not c then return false end
    if call(c.RequestNewConfig, name) then
        Loadouts.Say(string.format(L["Created %s."], name))
        if ns.Talents then ns.Talents.Soon() end
        return true
    end
    return false
end

function Loadouts.Rename(id, name)
    local c = CT()
    name = type(name) == "string" and string.match(name, "^%s*(.-)%s*$") or ""
    if not (c and type(id) == "number" and name ~= "") then return false end
    if call(c.RenameConfig, id, name) then
        Loadouts.Paint()
        Loadouts.Say(string.format(L["Renamed to %s."], name))
        return true
    end
    return false
end

function Loadouts.Delete(id)
    local c = CT()
    if not (c and type(id) == "number") then return false end
    local name = Loadouts.NameOf(id)
    if call(c.DeleteConfig, id) then
        Loadouts.Paint()
        Loadouts.Say(string.format(L["Deleted %s."], name or L["loadout"]))
        return true
    end
    return false
end

-- ---------------------------------------------------------------------
-- UI
-- ---------------------------------------------------------------------

function Loadouts.Paint()
    local page = Loadouts.page
    if not (page and page.loadouts) then return end
    local b = page.loadouts
    local name = Loadouts.CurrentName()
    if b.SetLabel then b.SetLabel(name, 130) else b.text:SetText(name) end
end

local function openBox(page, mode, id)
    local W = DUI.Widgets
    page.loadoutBox = page.loadoutBox or (function()
        local box = CreateFrame("Frame", nil, page)
        box:SetSize(360, 112)
        box:SetPoint("TOP", page, "TOP", 0, -40)
        box:SetFrameLevel(page:GetFrameLevel() + 40)
        box:EnableMouse(true)
        Style.Shell(box, {})
        box.title = Style.Text(box, Style.SIZE.head, "LEFT")
        box.title:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -10)
        local edit = W.Input(box, { height = 24 })
        edit:SetWidth(336)
        edit:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -32)
        edit:SetScript("OnEscapePressed", function() Loadouts.CloseBox() end)
        edit:SetScript("OnEnterPressed", function() Loadouts.Confirm() end)
        box.edit = edit
        box.note = Style.Text(box, Style.SIZE.small, "LEFT")
        box.note:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", 0, -6)
        box.note:SetWidth(336)
        box.ok = W.Button(box, OKAY or L["OK"], 22)
        box.ok:SetWidth(80)
        box.ok:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -10, 10)
        box.ok:SetScript("OnClick", function() Loadouts.Confirm() end)
        box.cancel = W.Button(box, CANCEL or L["Cancel"], 22)
        box.cancel:SetWidth(80)
        box.cancel:SetPoint("RIGHT", box.ok, "LEFT", -6, 0)
        box.cancel:SetScript("OnClick", function() Loadouts.CloseBox() end)
        box:Hide()
        return box
    end)()
    local box = page.loadoutBox
    box.mode, box.id = mode, id
    box.note:SetText("")
    if mode == "new" then
        box.title:SetText(L["New loadout name"])
        box.edit:SetText(string.format(L["Loadout %d"], #Loadouts.List() + 1))
    else
        box.title:SetText(L["Rename loadout"])
        box.edit:SetText(Loadouts.NameOf(id) or "")
    end
    local opening = not DUI.Motion.Shown(box)
    box:Show()
    if opening then DUI.Motion.Appear(box, 6) end
    box.edit:SetFocus()
    box.edit:HighlightText()
end

function Loadouts.CloseBox()
    local box = Loadouts.page and Loadouts.page.loadoutBox
    if box then box.edit:ClearFocus(); DUI.Motion.Vanish(box) end
end

function Loadouts.Confirm()
    local box = Loadouts.page and Loadouts.page.loadoutBox
    if not (box and DUI.Motion.Shown(box)) then return end
    local text = box.edit:GetText() or ""
    local ok = box.mode == "new" and Loadouts.New(text) or Loadouts.Rename(box.id, text)
    if ok then Loadouts.CloseBox()
    else
        box.note:SetText(L["Give it a name."])
        local warn = DUI.Tips.WARN
        box.note:SetTextColor(warn[1], warn[2], warn[3], 1)
    end
end

function Loadouts.Menu(owner)
    local W = DUI.Widgets
    local list = Loadouts.List()
    local keys, values, current = {}, {}, nil
    for i, row in ipairs(list) do
        keys[#keys + 1] = row.id
        values[row.id] = row.selected and string.format(L["%s (in use)"], row.name) or row.name
        if row.selected then current = row.id end
    end
    local function add(k, text) keys[#keys + 1] = k; values[k] = text end
    add("sep1", "")
    add("save", L["Save loadout"])
    add("new", L["New loadout..."])
    if type(current) == "number" then
        add("rename", L["Rename loadout..."])
        add("delete", L["Delete loadout..."])
    end
    add("sep2", "")
    add("copy", L["Copy talent string"])
    add("paste", L["Paste talent string..."])
    W.OpenMenu(owner, keys, values, current, function(k)
        if k == "sep1" or k == "sep2" or k == "" then return end
        if k == "save" then
            local ok, why = Loadouts.Save()
            if not ok then Loadouts.Say(why, true) end
        elseif k == "new" then
            openBox(Loadouts.page, "new")
        elseif k == "rename" and type(current) == "number" then
            openBox(Loadouts.page, "rename", current)
        elseif k == "delete" and type(current) == "number" then
            local dk, dv = { current }, { [current] = string.format(L["Delete %s"], Loadouts.NameOf(current) or "") }
            W.OpenMenu(owner, dk, dv, nil, function(id) Loadouts.Delete(id) end, 200)
        elseif k == "copy" or k == "paste" then
            if ns.Builds then ns.Builds.OpenBox(k) end
        else
            local ok, why = Loadouts.Load(k)
            if not ok then Loadouts.Say(why, true) end
        end
    end, 220)
end

function Loadouts.Build(page)
    Loadouts.page = page
    local W = DUI.Widgets
    local b = W.MenuButton(page, Loadouts.CurrentName(), 24)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", ns.Talents.EDGE - 2, -8)
    b:SetScript("OnClick", function(self) Loadouts.Menu(self) end)
    b:HookScript("OnEnter", function(self)
        W.Tooltip(self, L["Loadouts"], L["Switch talent loadouts for this specialization, or copy and paste a talent string."])
    end)
    b:HookScript("OnLeave", function() W.HideTooltip() end)
    page.loadouts = b
    page.loadoutSay = Style.Text(page, Style.SIZE.small, "CENTER")
    page.loadoutSay:SetPoint("BOTTOM", page, "BOTTOM", 0, 46)
    page.loadoutSay:Hide()
    page:HookScript("OnHide", function() Loadouts.CloseBox() end)
    DUI.RegisterEvent("TRAIT_CONFIG_LIST_UPDATED", function() Loadouts.Paint(); if ns.Talents then ns.Talents.Soon() end end)
    DUI.RegisterEvent("SELECTED_LOADOUT_CHANGED", function() Loadouts.Paint() end)
    DUI.RegisterEvent("TRAIT_CONFIG_UPDATED", function() Loadouts.Paint() end)
    Loadouts.Paint()
end

-- Controller LB/RB: step through named loadouts.
function Loadouts.PadTabs()
    local page = Loadouts.page
    local out, at = {}, nil
    if not (page and page.loadouts) then return out end
    local list = Loadouts.List()
    for i, row in ipairs(list) do
        out[#out + 1] = { id = row.id, name = row.name, Click = function() Loadouts.Load(row.id) end }
        if row.selected then at = #out end
    end
    return out, at
end
