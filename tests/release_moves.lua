-- Changes since the last release that move a returning player's setup on
-- purpose, each with why. Changing a default moves everyone who never touched
-- it, so first try an upgrade step that keeps existing profiles on the old value
-- (tests/test_release_moves.lua then passes without an entry here).
-- values: "Module.path" (or "general.path") -> why.
-- frames: a movable frame's key ("unitframes.player") -> why.
-- plates: a case ("defaults", or "<piece>@<spot>"), "<case>|<piece>", or
-- "*|<piece>" for one piece in every case -> why.
-- retail = the same three lists for a retail player; the ones above are WoW: Forever's.
-- Emptied at each release, when tests/release_snapshot.lua writes the new snapshot.
return {
    values = {
        ["UnitFrames.portraits.icons"] = "Daylight UI's class icons become its spec icons on retail, wanted for everyone wearing them",
        ["general.damage.spread"] = "retail's own damage numbers burst out sideways, and Daylight UI flattened them",
        ["Bags.showLevel"] = "item levels in the bags are on for every retail player; one turned off stays off",
        ["Bags.bank.showLevel"] = "item levels in the bags are on for every retail player; one turned off stays off",
        ["Bags.viewer.showLevel"] = "item levels in the bags are on for every retail player; one turned off stays off",
    },
    frames = {},
    plates = {},
    retail = { values = {
        ["general.damage.spread"] = "retail's own damage numbers burst out sideways, and Daylight UI flattened them",
        ["Bags.showLevel"] = "item levels in the bags are on for every retail player; one turned off stays off",
        ["Bags.bank.showLevel"] = "item levels in the bags are on for every retail player; one turned off stays off",
        ["Bags.viewer.showLevel"] = "item levels in the bags are on for every retail player; one turned off stays off",
    }, frames = {}, plates = {} },
}
