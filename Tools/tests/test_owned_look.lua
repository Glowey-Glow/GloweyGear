-- The end of a fight, and the widths the tooltip row keeps (audit 2026-12-26, rulings 21 and 22).
--   21 Bag events in a fight that brought no gear (loot, reagents) made every verdict be worked out again at the fight's end:
--      the look at what is owned was skipped there. Out of a fight it was done all along.
--   22 The width of every text the tooltip row ever measured was kept for the session: past 500 they are let go.
-- Real: the engine, Core.lua, Marks.lua; the game's events. (Glowey's Recipes has a cache like it in its Tips.lua: not here.)
local w = T.world()
w.load("Marks.lua")

local function helm(str, more)
	local def = { equipLoc = "INVTYPE_HEAD", subclassID = 4, raw = { ITEM_MOD_STRENGTH_SHORT = str } }
	for k, v in pairs(more or {}) do def[k] = v end
	return T.item(def)
end

local told = 0
NS.On("OwnedChanged", function() told = told + 1 end)
-- A warrior with a helm on and another in the bags, its verdicts worked out.
local function Start()
	T.reset()
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.trees = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 20 }, { name = "Protection", spent = 0 } }
	WORLD.worn, WORLD.bags = { [1] = helm(10) }, { helm(8) }
	w.settings.GloweyGear = {}
	w.dui("SettingChanged", "GloweyGear", "enabled")
	w.dui("Login")
	w.advance(30)   -- (the looks after login run out)
	T.check(NS.Context() ~= nil, "(what is owned is read)")
	told = 0
	return NS.Context()
end
-- A fight, with `during` in it, and 1 s after its end.
local function Fight(during)
	WORLD.combat = true
	w.fire("PLAYER_REGEN_DISABLED")
	during()
	w.advance(1)
	T.eq(told, 0, "(nothing in the fight)")
	WORLD.combat = false
	w.fire("PLAYER_REGEN_ENABLED")
	w.advance(1)
end

T.case("21: loot in a fight that is no gear: nothing is worked out again at its end", function()
	local before = Start()
	Fight(function() w.fire("BAG_UPDATE_DELAYED") end)
	T.eq(told, 0, "the window, the marks and the rest are not told")
	T.eq(NS.Context(), before, "what was worked out stands")
end)

T.case("21: a better helm looted in a fight: counted at its end", function()
	Start()
	local better, candidate = helm(20), helm(15)
	T.check(NS.Verdict(candidate).gain > 0, "(before: better than the worn 10)")
	Fight(function()
		WORLD.bags[#WORLD.bags + 1] = better
		w.fire("BAG_UPDATE_DELAYED")
	end)
	T.eq(told, 1, "told once")
	T.check(NS.Verdict(candidate).gain < 0, "the looted 20 is the one to beat")
end)

T.case("21: a weapon skill learned in a fight: worked out again at its end, the same gear or not", function()
	local before = Start()
	Fight(function() w.fire("SKILL_LINES_CHANGED") end)
	T.eq(told, 1, "told once")
	T.check(NS.Context() ~= before, "and worked out anew")
end)

T.case("21: an owned item whose data came in the fight: counted at its end", function()
	Start()
	local late = helm(20, { loaded = false })
	WORLD.bags[#WORLD.bags + 1] = late
	w.fire("BAG_UPDATE_DELAYED")
	w.advance(1)
	T.eq(NS.Context().pending, 1, "(one item without its data)")
	told = 0
	Fight(function()
		T.load(late)
		w.fire("BAG_UPDATE_DELAYED")
	end)
	T.eq(told, 1, "told once")
	T.eq(NS.Context().pending, 0, "and it is counted")
end)

-- ---- 22 ---------------------------------------------------------------------------------------------------------------------
T.case("22: the widths of texts: kept while few, let go past 500", function()
	local asked = {}
	w.DUI.API.Text = function(parent)
		local fs = w.widget(parent)
		fs.GetStringWidth = function(self)
			asked[self.words] = (asked[self.words] or 0) + 1
			return #self.words * 6
		end
		return fs
	end
	local Width = NS.Marks.Width
	local FIRST = "12% better than Equipped"
	T.eq(Width(FIRST), #FIRST * 6, "measured with Daylight UI's text")
	for i = 2, 500 do Width("text " .. i) end
	T.eq(Width(FIRST), #FIRST * 6, "500 texts: the same width")
	T.eq(asked[FIRST], 1, "and not measured again")
	Width("text 501")
	T.eq(Width(FIRST), #FIRST * 6, "one more: the same width")
	T.eq(asked[FIRST], 2, "measured again: the 500 were let go")
	Width("text 501")
	T.eq(asked["text 501"], 1, "the new ones are kept")
end)

return T.done()
