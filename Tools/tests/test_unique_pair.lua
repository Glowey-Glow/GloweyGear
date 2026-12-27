-- Two copies of one unique-equipped item owned (audit 2026-12-26, ruling 10): the game wears only one of them, so they never
-- count as the pair a new ring, trinket or weapon has to beat. Two copies of an item that isn't unique still do.
-- Real: Stats, Spec, Score and Compare. The weights are made up: Strength 1, a main hand's damage 2, an off hand's 1.
local Compare, Stats = NS.Compare, NS.Stats
local W = { STR = 1, MH_DPS = 2, OH_DPS = 1 }

local function piece(loc, str, more)
	local def = { equipLoc = loc, classID = 4, subclassID = 0, raw = { ITEM_MOD_STRENGTH_SHORT = str } }
	for k, v in pairs(more or {}) do def[k] = v end
	return T.item(def)
end
local function sword(dps, more)
	local def = { equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 7, raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps } }
	for k, v in pairs(more or {}) do def[k] = v end
	return T.item(def)
end
local function ctx(worn, carried) return Compare.Context({ class = "ROGUE", level = 60, weights = W }, worn, carried) end
local function names(list)
	local out = {}
	for _, p in ipairs(list) do out[#out + 1] = p.rec.name end
	return table.concat(out, " + ")
end

for _, kind in ipairs({ { "ring", "INVTYPE_FINGER", 11 }, { "trinket", "INVTYPE_TRINKET", 13 } }) do
	local what, loc, slot = kind[1], kind[2], kind[3]

	-- Worn: a weak one; in the bags: two copies of a good one. A new one at 9.
	local function against(unique)
		T.reset()
		local weak, good = piece(loc, 4, { name = "Weak" }), piece(loc, 10, { name = "Good", unique = unique })
		local c = ctx({ [slot] = weak }, { good, good })
		local rec = Stats.Of(piece(loc, 9, { name = "New" }))
		local v = Compare.Evaluate(rec, c)
		local _, outs = Compare.Pieces(rec, c, v)
		return v, outs
	end

	T.case("a unique " .. what .. " owned twice: a new one goes beside it, over the weak one", function()
		local v, outs = against(true)
		T.near(v.gain, 5, "9 in place of the weak 4")
		T.eq(v.replaces and v.replaces.name, "Weak", "what the tooltip's verdict is measured against")
		T.eq(names(outs), "Weak", "what the Gear Advisor says comes off")
	end)

	T.case("a unique " .. what .. " worn, a better roll of it in the bags", function()
		T.reset()
		local worn = piece(loc, 8, { id = 4243, name = "Good", unique = true })
		local better = piece(loc, 10, { id = 4243, suffix = 77, name = "Good", unique = true })
		local c = ctx({ [slot] = worn, [slot + 1] = piece(loc, 4, { name = "Weak" }) }, { better })
		local v = Compare.Evaluate(Stats.Of(piece(loc, 9, { name = "New" })), c)
		T.near(v.gain, 5, "two rolls of one unique item are not a pair either")
		T.eq(v.replaces and v.replaces.name, "Weak", "measured against the weak one")
	end)

	T.case("a " .. what .. " that is not unique, owned twice: both count", function()
		local v, outs = against(nil)
		T.near(v.gain, -1, "9 in place of the second 10: no upgrade")
		T.eq(v.replaces and v.replaces.name, "Good", "measured against the second copy")
		T.eq(names(outs), "Good", "and that one would come off")
	end)
end

-- Held: The One and a weak sword; in the bags: another The One.
local function hands(unique)
	T.reset()
	local one, weak = sword(20, { name = "The One", unique = unique }), sword(5, { name = "Weak" })
	return ctx({ [16] = one, [17] = weak }, { one })
end

T.case("a unique weapon owned twice: never both hands", function()
	local c = hands(true)
	T.eq(c.dual, true, "(a rogue holds two)")
	T.near((Compare.SetValue(c)), 45, "The One in the main hand (40) and the weak sword in the other (5)")
	T.eq(names(Compare.HandPieces(c)), "The One + Weak", "what the hands hold today")
	local v = Compare.Evaluate(Stats.Of(sword(10, { name = "New" })), c)
	T.near(v.gain, 5, "a sword at 10 beside The One, over the weak one")
	T.eq(v.group, "OFFHAND", "in the off hand")
	T.eq(v.replaces and v.replaces.name, "Weak", "measured against the weak one")
end)

T.case("a weapon that is not unique, owned twice: both hands", function()
	local c = hands(nil)
	T.near((Compare.SetValue(c)), 60, "one in each hand: 40 and 20")
	T.eq(names(Compare.HandPieces(c)), "The One + The One", "what the hands can hold today")
	T.near(Compare.Evaluate(Stats.Of(sword(10, { name = "New" })), c).gain, -10, "a sword at 10 is no upgrade")
end)

return T.done()
