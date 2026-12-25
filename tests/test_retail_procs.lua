-- Proc alerts on this fork. Upstream 3.1's Retail overlay list stays beside the
-- existing procs only for classes that had none. The engine keeps polling.
local stub = require("stub")
local RW = require("retailworld")

local function login(class, spec)
    stub.Load({ game = "retail", procs = true, before = function()
        stub.SpellReads()
        RW.Player({ class = class, spec = spec or 1 })
    end })
    stub.RunTimers()
    return stub.procs
end

T.test("retail procs: every class still has a proc list", function()
    for class in pairs(RW.CLASSES) do
        local ns = login(class)
        T.truthy(#ns.Data.Mine() >= 1, class)
        T.eq(#stub.errors, 0, class .. ": " .. tostring(stub.errors[1]))
    end
end)

T.test("retail procs: this fork keeps its own warrior and paladin procs", function()
    local ns = login("WARRIOR")
    T.truthy(ns.Data.BY.overpower or ns.Data.BY.revenge)
    ns = login("PALADIN")
    T.truthy(ns.Data.BY.hammer or ns.Data.BY.infusion)
end)

T.test("retail procs: death knight, monk, demon hunter and evoker gained Retail procs", function()
    for _, class in ipairs({ "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER" }) do
        local ns = login(class)
        local retail = false
        for _, p in ipairs(ns.Data.Mine()) do
            if type(p.key) == "string" and p.key:sub(1, 1) == "r" then retail = true end
        end
        T.truthy(retail, class)
        T.eq(#stub.errors, 0, class .. ": " .. tostring(stub.errors[1]))
    end
end)

T.test("retail procs: the engine still starts for a Retail class", function()
    local ns = login("MONK")
    T.truthy(ns.Engine)
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("retail procs: turning alerts off leaves no error", function()
    login("MAGE")
    DaylightUI:Set("Procs", "enabled", false)
    stub.RunTimers()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)
