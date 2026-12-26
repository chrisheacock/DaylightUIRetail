-- Retail class reminders, added beside the lists this fork already shipped.
-- Group-buff families, weapon lists, food and flasks stay in ReminderData.lua.

local _, BL = ...
local DUI = DaylightUI
if not DUI.IS_RETAIL then return end

local L = DUI.L
local Data = BL.ReminderData

-- Fields only used here: needs / unless = a spell you must know, or must not;
-- alsoUnless = also stops counting once you know it; enchants = the weapon
-- enchants that count as the buff; shield = only with a shield in hand;
-- prefer = { spell, line }: the line to cast first while you know that spell;
-- twice = { spell, order }: while you know that spell, two lines are wanted, the
-- first ones in order that aren't up; yields = { spell, key }: gives way to that
-- buff while it's known and ticked.
-- kind: read by ReminderRetail.lua. "stance": forms = the one for each
-- specialization. "ally": a buff you keep on someone else; aura = its id when
-- that isn't the spell, onMe = the buff you wear while it's on someone,
-- me = yourself counts, solo = asked for alone too, instance = in a group's
-- instance only, role = who a click goes on, roleOnly = and nobody else,
-- glow = the game lights its button while it's missing. "demon": the wrong one out.
-- fight = seen in a fight (a stance: only there).
local RETAIL = {
    PALADIN = {
        { key = "paladinaura", label = L["Aura"], menu = L["Important auras"], on = true, own = true,
          lines = { { 32223 }, { 317920 }, { 465 } } },
        { key = "rite", on = true, lines = { { 433583 }, { 433568 } }, also = { { 433584 }, { 433550 } },
          enchants = { 7143, 7144 } },
        { key = "beacon", kind = "ally", on = true, unless = 200025, lines = { { 53563 } },
          me = true, instance = true, role = "TANK", glow = true, fight = true },
        { key = "beaconfaith", kind = "ally", on = true, lines = { { 156910 } },
          me = true, instance = true, glow = true, fight = true },
    },
    DRUID = {
        { key = "symbiotic", kind = "ally", on = true, lines = { { 474750 } }, onMe = 474754 },
        { key = "moonkin", kind = "stance", lines = { { 24858 } }, forms = { [102] = 24858 }, fight = true },
    },
    EVOKER = {
        { key = "sourcemagic", kind = "ally", on = true, lines = { { 369459 } },
          instance = true, role = "HEALER", roleOnly = true, fight = true },
        { key = "scales", kind = "ally", on = true, lines = { { 360827 } },
          instance = true, role = "TANK", cooldown = true, fight = true },
        { key = "timelessness", kind = "ally", on = true, lines = { { 412710 } }, instance = true },
        { key = "weyrnstone", kind = "ally", on = true, label = L["Weyrnstone"], lines = { { 408233 } }, aura = 410318,
          instance = true, cooldown = true },
    },
    PRIEST = {
        { key = "shadowform", on = true, lines = { { 232698 } }, also = { { 194249 } } },
    },
    ROGUE = {
        { key = "lethal", on = true, menu = L["Lethal poison"], lines = { { 381664 }, { 8679 }, { 315584 }, { 2823 } },
          twice = { 381801, { 4, 1, 3, 2 } } },
        { key = "nonlethal", on = true, menu = L["Non-lethal poison"], lines = { { 5761 }, { 381637 }, { 3408 } },
          twice = { 381801, { 3, 2, 1 } } },
    },
    SHAMAN = {
        { key = "shield", label = L["Shield"], on = true, own = true, lines = { { 52127 }, { 192106 } },
          also = { { 974 } }, alsoUnless = 383010, prefer = { 61295, 1 } },
        { key = "earthshield", on = true, own = true, needs = 383010, lines = { { 974 } }, also = { { 383648 } } },
        { key = "windfury", on = true, lines = { { 33757 } }, also = { { 319773 } }, enchants = { 5401 } },
        { key = "flametongue", on = true, unless = 382021, lines = { { 318038 } }, also = { { 319778 } }, enchants = { 5400 } },
        { key = "earthliving", on = true, lines = { { 382021 } }, also = { { 382022 } }, enchants = { 6498 } },
        { key = "tidecaller", on = true, shield = true, lines = { { 457481 } }, also = { { 457496 } }, enchants = { 7528 } },
        { key = "thunderstrike", on = true, shield = true, yields = { 457481, "tidecaller" }, lines = { { 462757 } }, also = { { 462742 } }, enchants = { 7587, 7528 } },
        { key = "earthally", kind = "ally", needs = 383010, label = L["Ally"], menu = L["Earth Shield on an ally"],
          lines = { { 974 } }, role = "TANK" },
    },
    WARLOCK = {
        { key = "sacrifice", on = true, lines = { { 108503 } }, also = { { 196099 } } },
        { key = "soulstone", kind = "ally", lines = { { 20707 } }, me = true, solo = true, role = "HEALER", cooldown = true },
        { key = "demon", kind = "demon", on = true, unmounted = true, label = L["Demon"], menu = L["Wrong demon out"], lines = {} },
    },
    WARRIOR = {
        { key = "stance", kind = "stance", on = true, unmounted = true, menu = L["Stance for your specialization"],
          lines = { { 386164 }, { 386196 }, { 386208 } }, forms = { [71] = 386164, [72] = 386196, [73] = 386208 } },
    },
}

for class, extra in pairs(RETAIL) do
    local cur = Data.CLASS_BUFFS[class]
    if not cur then
        cur = {}
        Data.CLASS_BUFFS[class] = cur
    end
    local have = {}
    for _, buff in ipairs(cur) do have[buff.key] = true end
    for _, buff in ipairs(extra) do
        if not have[buff.key] then cur[#cur + 1] = buff end
    end
end

Data.DEMONS = {
    { key = "felguard", summon = 30146, families = { [29] = true, [104] = true } },
    { key = "imp", summon = 688, families = { [23] = true, [100] = true } },
    { key = "voidwalker", summon = 697, families = { [16] = true, [101] = true } },
    { key = "sayaad", summon = 366222, families = { [17] = true, [102] = true, [302] = true } },
    { key = "felhunter", summon = 691, families = { [15] = true, [103] = true } },
}

local seen = {}
for _, buff in ipairs(Data.WEAPON_BUFFS) do seen[buff.key] = true end
for _, buff in ipairs({
    { key = "whetstone12", item = "Refulgent Whetstone", weapon = "BLADED", items = { 237370, 237371 } },
    { key = "weightstone12", item = "Refulgent Weightstone", weapon = "BLUNT", items = { 237367, 237369 } },
    { key = "phoenix", item = "Thalassian Phoenix Oil", items = { 243733, 243734 } },
    { key = "smuggler", item = "Smuggler's Enchanted Edge", items = { 243737, 243738 } },
    { key = "dawn", item = "Oil of Dawn", items = { 243735, 243736 } },
    { key = "zoomshots", item = "Laced Zoomshots", weapon = "RANGED", items = { 257749, 257750 } },
    { key = "boomshots", item = "Weighted Boomshots", weapon = "RANGED", items = { 257751, 257752 } },
    { key = "whetstone11", item = "Ironclaw Whetstone", weapon = "BLADED", items = { 222502, 222503, 222504 } },
    { key = "weightstone11", item = "Ironclaw Weightstone", weapon = "BLUNT", items = { 222508, 222509, 222510 } },
    { key = "algari", item = "Algari Mana Oil", items = { 224105, 224106, 224107 } },
    { key = "toxins", item = "Oil of Deep Toxins", items = { 224111, 224112, 224113 } },
    { key = "beledar", item = "Oil of Beledar's Grace", items = { 224108, 224109, 224110 } },
}) do
    if not seen[buff.key] then Data.WEAPON_BUFFS[#Data.WEAPON_BUFFS + 1] = buff end
end
