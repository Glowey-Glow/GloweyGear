-- Advisor.lua, the Gear Advisor: the explanation builder (stat deltas, each stat's weight and worth,
-- empty slots, a two-hander against a pair, one hand and the other kept, rings and trinkets, the
-- order of the lines and of the picks, the hit cap's share, the sentences), and its wiring: a tab
-- in a stand-in of Daylight UI's character window, a side tab and a docked window beside a stand-in
-- of the game's CharacterFrame, the Upgrades for Sale window's Gear Advisor button and right-click,
-- the option that hides the tab, and the list scored while only the advisor shows it.
-- luacheck: read globals UISpecialFrames UIParent CreateFrame ToggleCharacter C_Timer

local w = T.world()
w.load("Market.lua")
w.load("Sweep.lua")
local screen = w.widget()
screen.width = 1920
rawset(_G, "UIParent", screen)
local tip = w.widget()
tip.shown = false
rawset(_G, "GameTooltip", tip)
rawset(_G, "C_Item", {})
rawset(_G, "ITEM_QUALITY_COLORS", {})
rawset(_G, "GetMoneyString", function(copper) return copper .. "c" end)
rawset(_G, "UISpecialFrames", {})
rawset(_G, "DaylightUIAuctionHouse", false)
rawset(_G, "CharacterFrame", false)
rawset(_G, "ToggleCharacter", false)
rawset(_G, "InputUtil", false)
rawset(_G, "EQUIPPED", "Equipped")
-- (Daylight UI's version, from its .toc.)
w.duiVersion = "2.4.3"
rawget(_G, "C_AddOns").GetAddOnMetadata = function(addon, field)
	if addon == "DaylightUI" and field == "Version" then return w.duiVersion end
end

-- The widgets Window.lua and Advisor.lua are built from (Daylight UI's API), on stand-in frames.
local A = w.DUI.API
A.Skin = function() end
A.Text = function(parent)
	local t = w.widget(parent)
	t.GetStringWidth = function(self) return #(self.words or "") * 6 end
	t.GetStringHeight = function() return 13 end
	return t
end
A.Button = function(parent, text)
	local b = w.widget(parent)
	b.text = w.widget(b)
	b.text:SetText(text)
	b.FitWidth = function(min) b:SetWidth(math.max(min or 90, #(b.text.words or "") * 6 + 16)) end
	return b
end
A.Input = function(parent, opts)
	local e = w.widget(parent)
	e.HasFocus = function() return false end
	e.hint = A.Text(e)
	e.hint:SetText(opts and opts.hint or "")
	return e
end
A.Close = function(parent, onClick)
	local b = w.widget(parent)
	b:SetScript("OnClick", onClick)
	return b
end
A.Colors = function() return { TITLE = { 1, 1, 1 }, VALUE = { 1, 1, 1 }, TEXT = { 1, 1, 1 }, LABEL = { 1, 1, 1 },
	GOOD = { 0, 1, 0 }, BAD = { 1, 0, 0 }, OFF = { 0.5, 0.5, 0.5 } } end
A.Accent = function() return 0.3, 0.8, 0.5 end
A.Media = function(file) return "media/" .. file end

-- Frames that keep HookScript and a parent chain for IsVisible.
local function frame(parent)
	local f = w.widget(parent)
	f.hooks = {}
	function f:HookScript(name, fn)
		local old = self.scripts[name]
		self.scripts[name] = function(...)
			if old then old(...) end
			fn(...)
		end
	end
	function f:SetParent(p) self.parent = p end
	function f:IsVisible()
		local at = self
		while at do
			if at.shown == false then return false end
			at = at.parent
		end
		return true
	end
	return f
end

w.load("CompareTip.lua")
w.load("Window.lua")
w.load("MyWeights.lua")
w.load("Advisor.lua")
local Window, Advisor, Stats, Compare, Market = NS.Window, NS.Advisor, NS.Stats, NS.Compare, NS.Market
local ah = w.ah

-- The view's frames: IsVisible follows the parent chain.
local makeFrame = CreateFrame
rawset(_G, "CreateFrame", function(kind, name, parent, template)
	local f = makeFrame(kind, name, parent, template)
	local real = frame(parent)
	for k, v in pairs(real) do if f[k] == nil or k == "IsVisible" or k == "SetParent" or k == "HookScript" then f[k] = v end end
	f.template = template
	return f
end)
w.dui("Login")

local function gear(def)
	def.equipLoc = def.equipLoc or "INVTYPE_CHEST"
	def.subclassID = def.subclassID or 4
	return T.item(def)
end
local function str(n) return { ITEM_MOD_STRENGTH_SHORT = n } end

-- =============================================================================================
-- The explanation, on the engine's own numbers
-- =============================================================================================
local W = { STR = 1, STA = 0.5, AGI = 0.8, MH_DPS = 2, OH_DPS = 1, ARMOR = 0.01 }
local function ctx(worn, carried, class, weights)
	return Compare.Context({ class = class or "WARRIOR", level = 60, weights = weights or W }, worn, carried, {})
end
local function explain(link, c, opts, price)
	local rec = Stats.Of(link)
	local v = Compare.Evaluate(rec, c, opts, {})
	local ins, outs = Compare.Pieces(rec, c, v, opts)
	return Advisor.Explain({ rec = rec, v = v, ins = ins, outs = outs, weights = c.weights, level = 60,
		typical = c.typical, price = price, kind = price and "sale" or "bags", ctx = c }), v
end
local function lineOf(ex, stat)
	for _, l in ipairs(ex.lines) do if l.stat == stat then return l end end
	return nil
end
local function total(ex)
	local s = 0
	for _, l in ipairs(ex.lines) do s = s + l.value end
	return s
end

T.case("stat deltas: what changes, each stat's weight and worth, biggest worth first", function()
	T.reset()
	local worn = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 8, ITEM_MOD_AGILITY_SHORT = 2 } })
	local cand = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 14, ITEM_MOD_STAMINA_SHORT = 4, ITEM_MOD_INTELLECT_SHORT = 6,
		ITEM_MOD_AGILITY_SHORT = 2 } })
	local c = ctx({ [5] = worn }, {})
	local ex, v = explain(cand, c, nil, 30000)
	T.eq(#ex.lines, 3, "three stats change (Agility is the same on both)")
	local s, sta, int = lineOf(ex, "STR"), lineOf(ex, "STA"), lineOf(ex, "INT")
	T.eq(s.now, 10, "yours"); T.eq(s.new, 14, "new"); T.eq(s.delta, 4, "change"); T.eq(s.weight, 1, "weight"); T.near(s.value, 4, "worth")
	T.eq(sta.delta, -4, "a loss"); T.near(sta.value, -2, "worth less")
	T.eq(int.weight, 0, "Intellect has no weight for this spec"); T.eq(int.value, 0, "and is worth nothing")
	T.eq(ex.lines[1].stat, "STR", "the biggest gain first"); T.eq(ex.lines[2].stat, "STA", "then the loss")
	T.eq(ex.lines[3].stat, "INT", "what is worth nothing last")
	T.near(ex.sum, v.gain, "the lines add up to the gain"); T.eq(ex.cap, 0, "no hit cap in play")
	T.eq(#ex.top, 1, "one stat adds"); T.eq(ex.top[1].stat, "STR", "Strength")
	T.eq(#ex.lost, 1, "one takes away"); T.eq(ex.lost[1].stat, "STA", "Stamina")
	T.eq(#ex.gone, 1, "it replaces the worn piece"); T.eq(ex.gone[1].slot, 5, "worn in the chest")
	T.eq(#ex.added, 1, "the candidate goes on"); T.eq(ex.added[1].new, true, "and is the new piece")
	T.near(ex.perGold, v.gain / 3, "points per gold: the gain over 3 gold")
	T.eq(ex.empty, false, "not an empty slot")
end)

T.case("an empty slot: everything is new, nothing comes off", function()
	T.reset()
	local helm = gear({ name = "Azure Silk Hood", equipLoc = "INVTYPE_HEAD", raw = { ITEM_MOD_STRENGTH_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 6 } })
	local ex, v = explain(helm, ctx({ [5] = gear({ raw = str(10) }) }, {}))
	T.eq(ex.empty, true, "empty"); T.eq(#ex.gone, 0, "nothing replaced")
	T.eq(lineOf(ex, "STR").now, 0, "nothing worn"); T.near(total(ex), v.gain, "the whole score is the gain")
	local words = Advisor.Words(ex, { spec = "Arms", slot = "Head", pct = "40" })
	local ids, order = {}, {}
	for _, s in ipairs(words) do ids[s.id] = s.text; order[#order + 1] = s.id end
	T.eq(ids.why, "Highest contributor: +5 Strength, 5 points.", "the highest contributor, with no percent")
	T.eq(ids.score, "Total points: 8. Empty slot: no percent.", "the total, and why no percent")
	T.eq(ids.replace, "Filling the empty Head slot with Azure Silk Hood gives +5 Strength and +6 Stamina.", "what filling it gives")
	T.eq(table.concat(order, ",", 1, 4), "why,score,replace,how", "in that order")
	for _, s in ipairs(words) do T.check(not s.text:find("%%"), "no percent anywhere: " .. s.text) end
	T.eq(ids.percent, nil, "no percent for an empty slot"); T.eq(ids.source, "In bags: equip it.", "from the bags")
end)

T.case("weapons: a two-hander against a pair, and a one-hander with the other hand kept", function()
	T.reset()
	local function arm(loc, dps, more)
		local def = { equipLoc = loc, classID = 2, subclassID = loc == "INVTYPE_2HWEAPON" and 8 or 7,
			raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps } }
		for k, x in pairs(more or {}) do def[k] = x end
		return T.item(def)
	end
	local main, shield = arm("INVTYPE_WEAPON", 20), gear({ equipLoc = "INVTYPE_SHIELD", subclassID = 6, raw = str(6) })
	local c = ctx({ [16] = main, [17] = shield }, {}, "PALADIN")
	local two = arm("INVTYPE_2HWEAPON", 25, { raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 25, ITEM_MOD_STRENGTH_SHORT = 4 } })
	local ex, v = explain(two, c)
	T.eq(#ex.gone, 2, "both hands come off"); T.eq(ex.gone[2].off, true, "the shield is the off hand")
	T.eq(lineOf(ex, "MH_DPS").delta, 5, "25 against 20 damage per second"); T.near(lineOf(ex, "MH_DPS").value, 10, "times 2")
	T.eq(lineOf(ex, "STR").delta, -2, "4 Strength against the shield's 6")
	T.near(ex.sum, v.gain, "adds up to the gain")
	-- a rogue's one-hander in the off hand: its damage counts with the off-hand weight
	local m, o = arm("INVTYPE_WEAPON", 28), arm("INVTYPE_WEAPON", 18)
	c = ctx({ [16] = m, [17] = o }, {}, "ROGUE")
	ex, v = explain(arm("INVTYPE_WEAPON", 26), c)
	T.eq(v.offHand, true, "an off-hand upgrade")
	T.eq(#ex.kept, 1, "the main hand stays on"); T.eq(ex.kept[1].rec.key, Stats.Key(m), "the worn main hand")
	T.eq(#ex.gone, 1, "only the off hand comes off"); T.eq(lineOf(ex, "MH_DPS"), nil, "no main-hand damage changes")
	T.eq(lineOf(ex, "OH_DPS").delta, 8, "off-hand damage: 26 against 18"); T.eq(lineOf(ex, "OH_DPS").weight, 1, "the off-hand weight")
	T.near(ex.sum, v.gain, "adds up")
	-- a bigger one goes in the main hand, the old main hand moves to the off hand
	ex, v = explain(arm("INVTYPE_WEAPON", 40), c)
	T.eq(v.offHand, false, "in the main hand"); T.eq(#ex.kept, 0, "nothing stays where it was")
	T.eq(#ex.added, 2, "the new sword and the old main hand in the off hand go on"); T.near(ex.sum, v.gain, "adds up")
end)

T.case("the off-hand talent: one plain line, only when an off-hand weapon is weighed", function()
	T.reset()
	local function arm(loc, dps)
		return T.item({ equipLoc = loc, classID = 2, subclassID = loc == "INVTYPE_2HWEAPON" and 8 or 7,
			raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps } })
	end
	local talent = { rank = 3, max = 5, bonus = 0.15, name = "Dual Wield Specialization", factor = 0.92 }
	local function said(ex, oh)
		for _, s in ipairs(Advisor.Words(ex, { spec = "Fury", offHand = oh })) do
			if s.id == "offhand" then return s.text end
		end
		return nil
	end
	local m, o = arm("INVTYPE_WEAPON", 28), arm("INVTYPE_WEAPON", 18)
	local c = ctx({ [16] = m, [17] = o }, {}, "WARRIOR")
	-- a two-hander in place of two weapons: the off hand comes off
	local ex = explain(arm("INVTYPE_2HWEAPON", 40), c)
	T.eq(said(ex, talent), "Dual Wield Specialization (3 of 5): off-hand damage counts for 15% more.", "said for a two-hander")
	-- a new off hand
	ex = explain(arm("INVTYPE_WEAPON", 26), c)
	T.check(said(ex, talent) ~= nil, "said for a new off hand")
	-- the game gave no name: our words
	T.eq(said(ex, { rank = 2, max = 2, bonus = 0.5 }), "Off-hand talent (2 of 2): off-hand damage counts for 50% more.", "no name")
	-- not said: no rank, no talent, nothing off-hand in the comparison
	T.eq(said(ex, { rank = 0, max = 5, bonus = 0, name = "X" }), nil, "rank 0: nothing to say")
	T.eq(said(ex, nil), nil, "no talent: nothing")
	local chest = explain(gear({ raw = str(9) }), ctx({ [5] = gear({ raw = str(5) }) }, {}, "WARRIOR"))
	T.eq(said(chest, talent), nil, "a chest piece: nothing")
	c = ctx({ [16] = arm("INVTYPE_2HWEAPON", 30) }, {}, "WARRIOR")
	T.eq(said(explain(arm("INVTYPE_2HWEAPON", 33), c), talent), nil, "a two-hander for a two-hander: nothing")
	T.eq(Advisor.OffHandWeighed({ added = {}, gone = {}, kept = {} }), false, "nothing weighed")
	-- the panel's words come from the character: ns.Who().offHand
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.trees = { { name = "Arms", spent = 0 }, { name = "Fury", spent = 31 }, { name = "Protection", spent = 0 } }
	WORLD.talents = { [23584] = { 3, 5, "Dual Wield Specialization" } }
	w.fire("PLAYER_TALENT_UPDATE"); w.advance(1)
	T.eq(NS.Who().offHand.rank, 3, "read for the character")
	c = ctx({ [16] = m, [17] = o }, {}, "WARRIOR")
	local ids = {}
	for _, s in ipairs(Advisor.WordsFor(explain(arm("INVTYPE_2HWEAPON", 40), c))) do ids[s.id] = s.text end
	T.eq(ids.offhand, "Dual Wield Specialization (3 of 5): off-hand damage counts for 15% more.", "WordsFor says it")
	WORLD.talents = nil
	w.fire("PLAYER_TALENT_UPDATE"); w.advance(1)
end)

T.case("rings and trinkets: the weaker of the two comes off", function()
	T.reset()
	local r1, r2 = gear({ equipLoc = "INVTYPE_FINGER", raw = str(10) }), gear({ equipLoc = "INVTYPE_FINGER", raw = str(4) })
	local c = ctx({ [11] = r1, [12] = r2 }, {})
	local ex, v = explain(gear({ equipLoc = "INVTYPE_FINGER", raw = str(9) }), c)
	T.eq(ex.gone[1].rec.key, Stats.Key(r2), "the weaker ring"); T.eq(lineOf(ex, "STR").delta, 5, "9 against 4")
	T.near(ex.sum, v.gain, "adds up")
	local t1, t2 = gear({ equipLoc = "INVTYPE_TRINKET", raw = str(7) }), gear({ equipLoc = "INVTYPE_TRINKET", raw = str(3) })
	ex = explain(gear({ equipLoc = "INVTYPE_TRINKET", raw = str(5) }), ctx({ [13] = t1, [14] = t2 }, {}))
	T.eq(ex.gone[1].rec.key, Stats.Key(t2), "the weaker trinket")
end)

T.case("the hit cap's share is its own line, so the table adds up to the gain", function()
	T.reset()
	local HW = { STR = 1, HIT = 10 }
	local worn = gear({ raw = { ITEM_MOD_HIT_RATING_SHORT = 40 } })   -- 4% hit
	local c = Compare.Context({ class = "WARRIOR", level = 60, weights = HW, hitMod = { melee = 3, spell = 0 } },
		{ [5] = worn }, {}, {})
	local cand = gear({ raw = { ITEM_MOD_HIT_RATING_SHORT = 80, ITEM_MOD_STRENGTH_SHORT = 5 } })   -- 8%: past the 8% cap
	local ex, v = explain(cand, c)
	T.near(lineOf(ex, "HIT").delta, 4, "4% more hit"); T.near(lineOf(ex, "HIT").value, 40, "worth 40 by its weight")
	T.check(ex.cap < 0, "past the cap, part of it counts for nothing (" .. ex.cap .. ")")
	T.near(ex.sum + ex.cap, v.gain, "the lines and the cap add up to the gain")
	local ids = {}
	for _, s in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Chest", pct = "10" })) do ids[s.id] = s.text end
	T.check(ids.cap and ids.cap:find("Hit already capped", 1, true), "the sentence for it: " .. tostring(ids.cap))
	-- (The highest contributor is the hit: what it adds up to the cap, and that share of the percent.)
	T.eq(ex.top[1].stat, "HIT", "the hit adds the most by its weight")
	local upTo = Advisor.Points(40 + ex.cap)
	ex.pct = 10
	ids = {}
	for _, s in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Chest", pct = "10" })) do ids[s.id] = s.text end
	T.eq(ids.why, ("Highest contributor: +4%% Hit, %s points up to the hit cap, for a %d%% increase."):format(upTo,
		math.floor(10 * (40 + ex.cap) / ex.gain + 0.5)), "up to the hit cap")
	-- (The stat table: Total differs from Gain here, so it shows, with the cap's line between.)
	local _, tail = Advisor.StatRows(ex, "Arms", {})
	local names = {}
	for _, r in ipairs(tail) do names[#names + 1] = r[1] end
	T.eq(table.concat(names, ","), "Total,Too Much Hit,Gain", "the total, the cap's share, the gain")
	T.eq(tail[1][6], Advisor.Points(ex.sum, true), "the stats' total"); T.eq(tail[3][6], Advisor.Points(ex.gain, true), "the gain")
end)

T.case("taking up two weapons: the hit already worn is worth more, said as that and not as the cap", function()
	T.reset()
	local function arm(loc, dps, more)
		local def = { equipLoc = loc, classID = 2, subclassID = loc == "INVTYPE_2HWEAPON" and 8 or 7,
			raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps } }
		for k, x in pairs(more or {}) do def[k] = x end
		return T.item(def)
	end
	local HW = { STR = 1, HIT = 10, MH_DPS = 2, OH_DPS = 1 }
	local helm = gear({ equipLoc = "INVTYPE_HEAD", raw = { ITEM_MOD_HIT_RATING_SHORT = 60 } })   -- 6% hit, 11% with talents
	local two = arm("INVTYPE_2HWEAPON", 30)
	local off = arm("INVTYPE_WEAPON", 15)
	local c = Compare.Context({ class = "WARRIOR", level = 60, weights = HW, hitMod = { melee = 5, spell = 0 } },
		{ [1] = helm, [16] = two }, { off }, {})
	local ex, v = explain(arm("INVTYPE_WEAPON", 40), c, nil, 50000)
	T.eq(lineOf(ex, "HIT"), nil, "no hit on the pieces that change")
	T.near(ex.dual, 15, "11% hit, 3% of it past the 8% cap: counted at half its weight with two weapons")
	T.eq(ex.dualOn, true, "two weapons after")
	T.eq(ex.cap, 0, "nothing of it is the cap")
	T.near(ex.sum + ex.cap + ex.dual, v.gain, "the lines, the cap and the two-weapons share add up to the gain")
	local ids = {}
	for _, s in ipairs(Advisor.Words(ex, { spec = "Fury", slot = "Main Hand", pct = "10" })) do ids[s.id] = s.text end
	T.eq(ids.cap, nil, "no cap sentence")
	T.eq(ids.dual, "Two weapons change Hit's worth: +15 points.", "the two weapons, plainly")
	-- and back to a two-hander from two weapons: the other way round
	c = Compare.Context({ class = "WARRIOR", level = 60, weights = HW, hitMod = { melee = 5, spell = 0 } },
		{ [1] = helm, [16] = arm("INVTYPE_WEAPON", 20), [17] = arm("INVTYPE_WEAPON", 15) }, {}, {})
	ex, v = explain(arm("INVTYPE_2HWEAPON", 60), c, nil, 50000)
	T.near(ex.dual, -15, "the hit past the cap stops counting")
	T.eq(ex.dualOn, false, "one weapon after"); T.eq(ex.cap, 0, "still not the cap")
	T.near(ex.sum + ex.cap + ex.dual, v.gain, "adds up")
	ids = {}
	for _, s in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Two-Hand" })) do ids[s.id] = s.text end
	T.eq(ids.dual, "One weapon instead of two changes Hit's worth: -15 points.", "said the other way")
	-- hit on the new piece past the cap with no switch: the cap, as before
	local HC = Compare.Context({ class = "WARRIOR", level = 60, weights = HW, hitMod = { melee = 5, spell = 0 } },
		{ [1] = helm, [16] = arm("INVTYPE_WEAPON", 20), [17] = arm("INVTYPE_WEAPON", 15) }, {}, {})
	ex = explain(arm("INVTYPE_WEAPON", 25, { raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 25, ITEM_MOD_HIT_RATING_SHORT = 20 } }), HC)
	T.eq(ex.dual, 0, "no switch: no two-weapons share")
end)

T.case("the sentences: highest contributor, total, replacing, how, price, level, bind", function()
	T.reset()
	local worn = gear({ name = "Old Vest", raw = { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 8 } })
	local cand = gear({ name = "New Vest", raw = { ITEM_MOD_STRENGTH_SHORT = 16, ITEM_MOD_AGILITY_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 6 } })
	local ex = explain(cand, ctx({ [5] = worn }, {}), nil, 25000)
	ex.pct = 57   -- (as the list has it: the shares below are of this)
	local words = Advisor.Words(ex, { spec = "Arms", slot = "Chest", pct = "57", money = function(c) return c .. "c" end,
		level = 24, oldLevel = 20, bind = "Binds when equipped" })
	local ids, order = {}, {}
	for _, s in ipairs(words) do ids[s.id] = s.text; order[#order + 1] = s.id end
	T.eq(table.concat(order, ","), "why,score,replace,how,price,level,bind", "highest contributor, total, replacing, how, then the facts")
	-- (Strength adds 6 of the 9 points: 6/9 of the 57%.)
	T.eq(ids.why, "Highest contributor: +6 Strength, 6 points for a 38% increase.", "the stat that adds the most, its points and its share")
	-- (It used to say "That's what helps Arms the most", naming the stat that adds the most on one item, which
	-- read as the spec's best stat: Stamina on one item, Strength on the next.)
	T.check(not ids.why:find("Arms", 1, true), "it makes no claim about the spec")
	T.eq(ids.score, "Total points: 9 for a 57% increase.", "the total and the percent")
	T.eq(ids.replace, "Replacing Old Vest with New Vest gives +6 Strength and +5 Agility, and takes 2 Stamina: 57% better in all.",
		"what replacing gives and takes, in one sentence")
	T.eq(ids.how, "Each stat earns points by its worth to Arms; they add up.", "how a score is made, for the spec")
	T.eq(ids.summary, nil, "no summary line above any more"); T.eq(ids.lost, nil, "nor a give-up line")
	T.eq(ids.percent, nil, "no separate percent line (not the floor)")
	-- (Every line's share, the same pct x points / gain, adds up to the percent.)
	local shares = 0
	for _, l in ipairs(ex.lines) do shares = shares + ex.pct * l.value / ex.gain end
	T.near(shares + ex.pct * (ex.cap + ex.dual) / ex.gain, 57, "the shares add up to the item's percent")
	T.check(ids.price:find("25000c", 1, true) and ids.price:find("points per gold.", 1, true), "the price and points per gold")
	T.eq(ids.level, "Item level 24, against 20 now.", "item levels"); T.eq(ids.bind, "Binds when equipped", "the bind")
	T.eq(ids.source, nil, "for sale: the price says where")
	T.eq(ids.outdated, nil, "a fresh list: no word about the price's age")
	-- (The share is written as the list writes a percent: the percent function it's given.)
	local tenths = function(n) return ("%.1f"):format(n) end
	for _, s in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Chest", pct = "57.0", percent = tenths })) do
		if s.id == "why" then T.eq(s.text, "Highest contributor: +6 Strength, 6 points for a 38.0% increase.", "the list's rounding") end
	end
	-- (The Auction House list 24 hours old or more: the price is said to be old, as Upgrades for
	-- Sale's "Prices Outdated" does; the Advisor said nothing of it, 2026-11-28.)
	local stale = {}
	for _, s2 in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Chest", money = function(c) return c .. "c" end, outdated = true })) do
		stale[s2.id] = s2.text
	end
	T.check(stale.outdated and stale.outdated:find("old scan", 1, true), "an old list: the price may have changed")
	-- far better: no percent to share; the replacing line says so
	ex.far = true
	local far = {}
	for _, s in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Chest", pct = "57" })) do far[s.id] = s.text end
	T.eq(far.why, "Highest contributor: +6 Strength, 6 points.", "far better: the points alone")
	T.eq(far.score, "Total points: 9.", "the total alone")
	T.check(far.replace:find(": far better in all.", 1, true), "far better in words: " .. far.replace)
	-- a near-worthless piece replaced (the percent's floor): the existing explanation stays
	ex.far, ex.floored = false, true
	local floored = {}
	for _, s in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Chest", pct = "57" })) do floored[s.id] = s.text end
	T.check(floored.percent and floored.percent:find("a typical item", 1, true), "the floor is said: " .. tostring(floored.percent))
	T.eq(floored.score, "Total points: 9 for a 57% increase.", "and the total still has its percent")
	ex.floored = false
	-- no spec known: "helps you"
	for _, s in ipairs(Advisor.Words(ex, {})) do
		if s.id == "how" then T.eq(s.text, "Each stat earns points by its worth to the spec; they add up.", "no spec: you") end
	end
	ex.kind = "quest"
	local quest
	for _, s in ipairs(Advisor.Words(ex, {})) do if s.id == "source" then quest = s.text end end
	T.eq(quest, "Quest reward: choose it.", "a quest reward")
	for _, s in ipairs(words) do T.check(s.text:match("[%.!]$") or s.id == "bind", "a whole sentence: " .. s.text) end
end)

T.case("no upgrade: no highest contributor, and the replacing line says so", function()
	T.reset()
	local worn = gear({ name = "Old Vest", raw = { ITEM_MOD_STRENGTH_SHORT = 12, ITEM_MOD_STAMINA_SHORT = 8 } })
	local cand = gear({ name = "Worse Vest", raw = { ITEM_MOD_STRENGTH_SHORT = 6, ITEM_MOD_STAMINA_SHORT = 10 } })
	local ex = explain(cand, ctx({ [5] = worn }, {}))
	T.check(ex.gain < 0, "worse (" .. ex.gain .. ")")
	local ids = {}
	for _, s in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Chest", pct = "-20" })) do ids[s.id] = s.text end
	T.eq(ids.why, nil, "no highest contributor")
	T.eq(ids.score, "Total points: " .. Advisor.Points(ex.gain, true) .. ".", "the total, with its sign, no percent")
	T.eq(ids.replace, "Replacing Old Vest with Worse Vest gives +2 Stamina, and takes 6 Strength: not an upgrade.", "gives, takes, not an upgrade")
	-- every stat goes down
	local only = gear({ name = "Bare Vest", raw = { ITEM_MOD_STRENGTH_SHORT = 4 } })
	ex = explain(only, ctx({ [5] = worn }, {}))
	ids = {}
	for _, s in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Chest" })) do ids[s.id] = s.text end
	T.eq(ids.why, nil, "no highest contributor")
	T.eq(ids.replace, "Replacing Old Vest with Bare Vest takes 8 Strength and 8 Stamina: not an upgrade.", "only takes")
end)

T.case("the stat table: values to two figures, a stat of no use dim, Total only when it differs from Gain", function()
	T.reset()
	T.eq(Advisor.Figures(0.6338), "0.63", "two figures"); T.eq(Advisor.Figures(2.0923), "2.1", "two figures above 1")
	T.eq(Advisor.Figures(0.5054), "0.51", "rounded"); T.eq(Advisor.Figures(12.34), "12", "whole above 10")
	T.eq(Advisor.Figures(150.4), "150", "never fewer whole digits"); T.eq(Advisor.Figures(0.004567), "0.0046", "small")
	T.eq(Advisor.Figures(1), "1", "a whole one"); T.eq(Advisor.Figures(0), "0", "nothing"); T.eq(Advisor.Figures(-0.6338), "-0.63", "signed")
	T.eq(Advisor.Weight("ARMOR", 0.020923), "2.1 per 100", "armor per 100, two figures")
	T.eq(Advisor.Weight("AGI", 0.6338), "0.63", "per point, two figures")
	local worn = gear({ name = "Old Vest", raw = { ITEM_MOD_STRENGTH_SHORT = 10 } })
	local cand = gear({ name = "New Vest", raw = { ITEM_MOD_STRENGTH_SHORT = 14, ITEM_MOD_INTELLECT_SHORT = 6 } })
	local ex = explain(cand, ctx({ [5] = worn }, {}))
	local C = { GOOD = { 0, 1, 0 }, BAD = { 1, 0, 0 }, OFF = { 0.5, 0.5, 0.5 }, VALUE = { 1, 1, 1 } }
	local cells, tail = Advisor.StatRows(ex, "Arms", C)
	local int
	for _, r in ipairs(cells) do if r[1] == Advisor.StatName("INT") then int = r end end
	T.check(int and int.dim == true, "Intellect, of no use to Arms, is dim")
	T.eq(int and int[5], "No use to Arms", "Value Each says so")
	T.eq(int and int[6], "0", "and it adds nothing")
	T.eq(cells[1].dim, false, "Strength is not dim"); T.eq(cells[1][5], "1", "its weight")
	T.eq(#tail, 1, "Total is the same as Gain: Gain alone"); T.eq(tail[1][1], "Gain", "the gain")
end)

T.case("points per gold use the real price, even under the pocket floor", function()
	T.reset()
	local worn, cand = gear({ raw = str(10) }), gear({ raw = str(14) })
	local c = ctx({ [5] = worn }, {})
	for _, price in ipairs({ 100, 5000, 18000, 30000 }) do
		local ex, v = explain(cand, c, nil, price)
		T.near(ex.perGold, v.gain / (price / 10000), "the gain over the price in gold at " .. price .. "c")
		local said
		for _, s in ipairs(Advisor.Words(ex, { spec = "Arms", slot = "Chest", pct = "40", money = function(cp) return cp .. "c" end })) do
			if s.id == "price" then said = s.text end
		end
		T.check(said and said:find(Advisor.Points(v.gain / (price / 10000)) .. " points per gold", 1, true),
			"the sentence says it: " .. tostring(said))
	end
end)

-- (Pilot, Gear-1: per gold only reads for cheap items; a dear one said "0 points for every gold".)
T.case("the price sentence picks the scale that reads", function()
	local m = "3600g"
	T.eq(Advisor.PriceText(m, 10), "Costs 3600g: 10 points per gold.", "a cheap item: per gold")
	T.eq(Advisor.PriceText(m, 0.1), "Costs 3600g: 0.1 points per gold.", "0.1 still reads per gold")
	T.eq(Advisor.PriceText(m, 0.0013), "Costs 3600g: 0.13 points per 100 gold.", "a dear one: per 100 gold")
	T.eq(Advisor.PriceText(m, 0.00001), "Costs 3600g.", "too small for either: the cost alone")
	T.eq(Advisor.PriceText(m, 0), "Costs 3600g.", "nothing gained: the cost alone")
	for _, pg in ipairs({ 10, 0.0013, 0.00001 }) do
		T.check(not Advisor.PriceText(m, pg):find(" 0 points", 1, true), "never says 0 points: " .. pg)
	end
end)

T.case("a pair's item levels: both hands, against what they replace", function()
	local ex = { kind = "set", gain = 5, score = 9, base = 4, pct = 50, top = {}, lost = {}, lines = {}, cap = 0, dual = 0,
		added = {}, gone = {}, kept = {} }
	local function level(words)
		for _, s in ipairs(Advisor.Words(ex, words)) do if s.id == "level" then return s.text end end
	end
	T.eq(level({ levels = { 60, 58 }, oldLevels = { 55 } }), "Item levels 60 and 58, against 55 now.", "one replaced")
	T.eq(level({ levels = { 60, 58 }, oldLevels = { 55, 50 } }), "Item levels 60 and 58, against 55 and 50 now.", "two replaced")
	T.eq(level({ levels = { 60, 58 }, oldLevels = {} }), "Item levels 60 and 58.", "nothing in the hands")
	T.eq(level({ level = 60, oldLevel = 55 }), "Item level 60, against 55 now.", "one item as before")
end)

T.case("amounts, points and weights as they are written", function()
	T.eq(Advisor.Amount("STR", 8, true), "+8", "a whole number"); T.eq(Advisor.Amount("STR", -3, true), "-3", "a loss")
	T.eq(Advisor.Amount("HIT", 1.4, true), "+1.4%", "a percent stat"); T.eq(Advisor.Amount("CRIT", 2, false), "2%", "unsigned")
	T.eq(Advisor.Amount("MH_DPS", 12.55, true), "+12.6", "damage per second, one decimal")
	T.eq(Advisor.Points(4.44), "4.4", "points"); T.eq(Advisor.Points(0.354), "0.35", "under one: two decimals")
	T.eq(Advisor.Points(2, true), "+2", "signed"); T.eq(Advisor.Points(0), "0", "nothing")
	T.eq(Advisor.Weight("ARMOR", 0.005), "0.5 per 100", "armor per 100"); T.eq(Advisor.Weight("STR", 1), "1", "per point")
	T.eq(Advisor.StatName("STR"), "Strength", "the Stat Weights page's names"); T.eq(Advisor.StatName("XYZ"), "XYZ", "else the key")
	T.eq(Advisor.StatName("MH_DPS"), "Main Hand Weapon DPS", "a main hand's DPS")
	T.eq(Advisor.StatName("MH_DPS", { twoHand = true }), "Weapon DPS", "a two-hander's: Weapon DPS, not Main Hand")
	T.eq(Advisor.StatName("MH_DPS", { against = "TWOHAND" }), "Weapon DPS", "and against a worn two-hander")
	T.eq(Advisor.StatName("OH_DPS", { twoHand = true }), "Off Hand Weapon DPS", "the off hand keeps its name")
end)

T.case("the picks' order: slot by slot, owned before for sale, then the bigger gain", function()
	local list = Advisor.Sort({
		{ kind = "sale", group = "FEET", key = "f", gain = 2 },
		{ kind = "sale", group = "HEAD", key = "h1", gain = 3 },
		{ kind = "bags", group = "HEAD", key = "h2", gain = 1 },
		{ kind = "set", group = "WEAPONS", key = "w", gain = 9 },
		{ kind = "sale", group = "OFFHAND", key = "o", gain = 1 },
		{ kind = "sale", group = "RANGED", key = "r", gain = 1 },
		{ kind = "quest", group = "HEAD", key = "h3", gain = 5 },
	})
	local keys = {}
	for _, e in ipairs(list) do keys[#keys + 1] = e.key end
	T.eq(table.concat(keys, ","), "h2,h3,h1,f,o,w,r", "head: bags, quest, sale; the pair after the off hand")
	T.eq(Advisor.Id(list[1]), "bags:h2", "a pick's id")
	local lines = { { stat = "STA", value = -2 }, { stat = "STR", value = 2 }, { stat = "AGI", value = 5 }, { stat = "INT", value = 0 } }
	table.sort(lines, Advisor.ByWorth)
	T.eq(lines[1].stat, "AGI", "the biggest"); T.eq(lines[2].stat, "STR", "a gain before a loss of the same size")
	T.eq(lines[3].stat, "STA", "then the loss"); T.eq(lines[4].stat, "INT", "nothing last")
end)

T.case("a footer gold box is as wide as its whole hint", function()
	T.eq(Window.BoxWidth(20), 88, "room for 150g 25s 10c at the least"); T.eq(Window.BoxWidth(80.2), 105, "the hint and the insets")
	T.eq(Window.BoxWidth(nil), 88, "nothing measured")
end)

-- =============================================================================================
-- What It Does for You: the character sheet, now and with the item on (stand-in stat calls)
-- =============================================================================================
-- A level 30 warrior: 1,180 health, 312 attack power; Strength 100, Agility 60, Stamina 80.
-- Strength gives 2 attack power, Agility 1 ranged attack power and 1% crit per 20; 1.2% dodge from
-- today's 60 Agility.
local G = NS.Game
local SAVED = { Sheet = G.Sheet, PlayerStat = G.PlayerStat, SheetFor = G.SheetFor }
local function sheet(over)
	local values = { health = 1180, mana = 0, ap = 312, rap = 100, crit = 6.2, spellCrit = 1, armor = 1050, dodge = 5.1,
		regen = 3, hpPerStamina = 10, healthMod = 1, dodgeFromAgility = 0.012, regenFromSpirit = 2 }
	local stats = { [1] = 100, [2] = 60, [3] = 80, [4] = 30, [5] = 40 }
	for k, v in pairs(over or {}) do
		if k == "stats" then for i, x in pairs(v) do stats[i] = x end else values[k] = v end
	end
	if values.health == false then values.health = nil end
	G.Sheet = function(name) local v = values[name]; if v == false then return nil end return v end
	G.PlayerStat = function(i) return stats[i] end
	G.SheetFor = function(kind, i, value)
		if kind == "ap" then return i == 1 and value * 2 or 0 end
		if kind == "rap" then return i == 2 and value or 0 end
		if kind == "crit" then return i == 2 and value / 20 / 100 or 0 end
		if kind == "spellCrit" then return i == 4 and value / 60 / 100 or 0 end
	end
end
local function restore() for k, v in pairs(SAVED) do G[k] = v end end
local function lines(list)
	local out = {}
	for _, l in ipairs(list) do out[#out + 1] = { stat = l[1], delta = l[2], weight = l[3] == nil and 1 or l[3] } end
	return { lines = out }
end
local function byLabel(rows)
	local t, order = {}, {}
	for _, r in ipairs(rows or {}) do t[r.label] = r; order[#order + 1] = r.label end
	return t, table.concat(order, ",")
end
-- The shoulders: +4 Strength, -3 Agility, +10 Armor, +8 Stamina, and +10 Frost Damage Fury has no use for.
local SHOULDERS = lines({ { "STR", 4 }, { "AGI", -3, 0.63 }, { "ARMOR", 10, 0.02 }, { "STA", 8, 0.5 }, { "SPELL_DMG_FROST", 10, 0 } })

T.case("what it does for you: each row the character sheet's own sum, only rows that change", function()
	sheet()
	local rows = Advisor.Effects(SHOULDERS)
	local r, order = byLabel(rows)
	T.eq(order, "Health,Attack Power,Ranged Attack Power,Melee Crit Chance,Armor,Dodge Chance", "the sheet's order; no mana for a warrior")
	T.near(r.Health.change, 80, "8 Stamina past the first 20: 10 health each"); T.eq(r.Health.now, 1180, "now: the sheet's")
	T.near(r.Health.with, 1260, "with it")
	T.near(r["Attack Power"].change, 8, "4 Strength: 8 attack power, the Agility none")
	T.near(r["Ranged Attack Power"].change, -3, "3 Agility less: 3 ranged attack power less")
	T.near(r["Melee Crit Chance"].change, -0.15, "3 Agility: 0.15% crit"); T.eq(r["Melee Crit Chance"].pct, true, "a percent")
	T.near(r.Armor.change, 4, "+10 armor, -6 from 3 Agility at 2 each")
	T.near(r["Dodge Chance"].change, -0.06, "1.2% from 60 Agility: 0.02% each"); T.eq(r["Dodge Chance"].about, true, "about")
	T.eq(r.Armor.about, nil, "armor is exact")
	-- (As written.)
	rawset(_G, "BreakUpLargeNumbers", function(n)
		local s = tostring(n)
		while true do
			local k
			s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
			if k == 0 then return s end
		end
	end)
	T.eq(Advisor.SheetText(r.Health, r.Health.now), "1,180", "grouped as the game groups"); T.eq(Advisor.SheetText(r.Health, 80, true), "+80", "signed")
	T.eq(Advisor.SheetText(r["Melee Crit Chance"], 6.2), "6.20%", "two decimals")
	T.eq(Advisor.SheetText(r["Melee Crit Chance"], -0.15, true), "-0.15%", "a loss")
	T.eq(Advisor.SheetText(r["Dodge Chance"], r["Dodge Chance"].with, false, true), "about 5.04%", "about, with it")
	T.eq(Advisor.SheetText(r["Dodge Chance"], r["Dodge Chance"].change, true, true), "about -0.06%", "about, the change")
	rawset(_G, "BreakUpLargeNumbers", nil)
	-- the first 20 Stamina give 1 each
	sheet({ stats = { [3] = 15 } })
	r = byLabel(Advisor.Effects(lines({ { "STA", 10 } })))
	T.near(r.Health.change, 5 + 5 * 10, "5 up to 20 at 1 each, 5 past it at 10")
	-- times the health modifier
	sheet({ healthMod = 1.1 })
	r = byLabel(Advisor.Effects(lines({ { "STA", 8 } })))
	T.near(r.Health.change, 88, "80, 10% more")
	restore()
end)

T.case("what it does for you: a class with mana, spell crit and mana every 5 seconds", function()
	sheet({ mana = 1000 })
	local r, order = byLabel(Advisor.Effects(lines({ { "INT", 10 }, { "SPI", 5 }, { "MP5", 2 } })))
	T.eq(order, "Mana,Spell Crit Chance,Mana Every 5 Seconds", "mana, spell crit, regen")
	T.near(r.Mana.change, (20 + 20 * 15) - (20 + 10 * 15), "30 to 40 Intellect: 15 mana each past the first 20")
	T.near(r["Spell Crit Chance"].change, 10 / 60, "1% per 60 Intellect")
	T.near(r["Mana Every 5 Seconds"].now, 15, "3 a second, 15 every 5 seconds")
	T.near(r["Mana Every 5 Seconds"].change, 2 * 5 / 40 * 5 + 2, "10 every 5 seconds from 40 Spirit, scaled to 5 more; plus 2")
	T.eq(r["Mana Every 5 Seconds"].about, true, "about")
	-- only the item's own mana every 5 seconds: exact
	r = byLabel(Advisor.Effects(lines({ { "MP5", 4 } })))
	T.eq(r["Mana Every 5 Seconds"].about, false, "no Spirit: exact")
	restore()
end)

T.case("what it does for you: a missing or secret call drops its row, never a 0; no stats yet, no table", function()
	-- (No GetAttackPowerForStat & co: the rows that need them go, the others stay.)
	sheet()
	G.SheetFor = nil
	local _, order = byLabel(Advisor.Effects(SHOULDERS))
	T.eq(order, "Health,Armor,Dodge Chance", "attack power and crit left out")
	-- (One that raises.)
	sheet()
	G.SheetFor = function() error("boom") end
	_, order = byLabel(Advisor.Effects(SHOULDERS))
	T.eq(order, "Health,Armor,Dodge Chance", "a call that raises: left out")
	-- (A number the game keeps secret in a fight: Game.lua answers nil.)
	sheet({ healthMod = false, crit = false, dodgeFromAgility = false })
	_, order = byLabel(Advisor.Effects(SHOULDERS))
	T.eq(order, "Attack Power,Ranged Attack Power,Armor", "no health modifier, no crit now, no dodge share: those rows go")
	-- (The character's stats not known yet: nothing at all, not zeros.)
	sheet({ health = false })
	T.eq(Advisor.Effects(SHOULDERS), nil, "no table")
	sheet({ health = 0 })
	T.eq(Advisor.Effects(SHOULDERS), nil, "0 health: not known yet")
	-- (Nothing the spec uses changes: no rows.)
	sheet()
	T.eq(#Advisor.Effects(lines({ { "SPELL_DMG_FROST", 10, 0 }, { "STR", 5, 0 } })), 0, "stats of no use leave no row")
	-- (A change too small to read is no change.)
	T.eq(#Advisor.Effects(lines({ { "HEALTH", 0.2 } })), 0, "less than one health: no row")
	G.Sheet, G.PlayerStat, G.SheetFor = nil, nil, nil
	T.eq(Advisor.Effects(SHOULDERS), nil, "no Game.Sheet at all: no table")
	restore()
end)


-- =============================================================================================
-- The wiring
-- =============================================================================================
-- A stand-in of Daylight UI 2.4.3's character window (Character\Window.lua and Follow.lua): pages,
-- tabs, and opening on a page.
local function fakeDui()
	local C = { Window = {}, Follow = {}, Colors = { Tab = function() end } }
	local Wn = C.Window
	local seen = { laid = 0, alone = {} }
	C.seen = seen
	local function pagesList()
		return { { id = "character", label = "Character", frame = "PaperDollFrame" }, { id = "statistics", label = "Statistics",
			frame = "StatisticsFrame" } }
	end
	Wn.PAGES, Wn.pages = pagesList(), {}
	C.Reload = function() Wn.PAGES = pagesList() end
	function Wn.Register(id, def) Wn.pages[id] = def end
	function Wn.PageInfo(id) for _, p in ipairs(Wn.PAGES) do if p.id == id then return p end end end
	local f = frame(UIParent)
	f.shown = false
	f.host = frame(f)
	f.host.width, f.host.height = 1000, 524
	f.pages = {}
	local function tab(id)
		local b = frame(f)
		b.id = id
		function b.Pick() end
		return b
	end
	f.tabs = { tab("character"), tab("statistics") }
	C.window = f
	function Wn.LayoutTabs()
		seen.laid = seen.laid + 1
		for _, b in ipairs(f.tabs) do
			local def = Wn.pages[b.id]
			b.tabShown = not (def and def.Available) or def.Available() == true
		end
	end
	function Wn.PaintTabs() end
	function Wn.IsOpen() return f.shown end
	function Wn.ShowPage(id)
		if not Wn.pages[id] then id = "character" end
		local def = Wn.pages[id]
		local page = f.pages[id]
		if not page then
			page = frame(f.host)
			page.shown = false
			page.width, page.height = f.host.width, f.host.height
			f.pages[id] = page
			if def and def.Build then def.Build(page) end
		end
		for other, p in pairs(f.pages) do if other ~= id then p:Hide() end end
		f.current = id
		page:Show()
		if def and def.Open then def.Open(page) end
		if def and def.Refresh then def.Refresh(page) end
	end
	function C.Follow.Select(id)
		if not Wn.PageInfo(id) then return end
		Wn.ShowPage(id)
	end
	function C.Follow.Ready() return true end
	function C.Follow.Want() return f.shown end
	function C.Follow.OpenAlone(page)
		if WORLD.combat then return false end
		seen.alone[#seen.alone + 1] = page
		f:Show()
		Wn.ShowPage(page or "character")
		return true
	end
	function C.Follow.ToggleInFight()
		seen.inFight = true
		f:Show()
		return true
	end
	w.DUI.Char = C
	w.DUI.Widgets = { Tab = function(parent, text, opts)
		local b = frame(parent)
		b.text = text
		b.opts = opts
		function b.Pick() end
		return b
	end }
	w.DUI.Win = { TAB_SIZE = 13 }
	return C
end

local function setupList(rowsFor)
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.trees = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 20 }, { name = "Protection", spent = 0 } }
	w.settings.GloweyGear = {}
	w.dui("SettingChanged", "GloweyGear", "maxPrice")
	w.dui("Login")
	ah.rows = {}
	for _, r in ipairs(rowsFor) do
		ah.rows[#ah.rows + 1] = { itemID = Stats.ItemID(r[1]), link = r[1], buyout = r[2], count = 1 }
	end
	ah.open = true
	w.fire("AUCTION_HOUSE_SHOW")
	w.fire("REPLICATE_ITEM_LIST_UPDATE")
	for _ = 1, 60 do
		if not Market.Looking() then break end
		w.frames(1)
	end
	for _ = 1, 400 do
		w.frames(1)
		local list = Market.List()
		if Market.State() == "ready" and list and list.rows == #rowsFor then break end
	end
	ah.open = false
	w.fire("AUCTION_HOUSE_CLOSED")
	w.frames(2)
end
local function settle(n)
	for _ = 1, n or 200 do
		w.frames(1)
		if not Window.S.running and not Window.S.stale then break end
	end
	w.frames(2)
end

T.case("Daylight UI's character window: a Gear Advisor tab, its page, and the list scored for it", function()
	T.reset()
	local worn = gear({ raw = str(10) })
	local a = gear({ name = "Better Chest", raw = { ITEM_MOD_STRENGTH_SHORT = 14 } })
	local bagHelm = gear({ name = "Bag Helm", equipLoc = "INVTYPE_HEAD", raw = str(4) })
	setupList({ { a, 20000 } })
	WORLD.worn = { [5] = worn }
	WORLD.bags = { bagHelm }
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	local C = fakeDui()
	local f = C.window
	T.eq(Advisor.AttachDui(), true, "the tab goes in")
	T.eq(#f.tabs, 3, "a tab after Statistics"); T.eq(f.tabs[3].id, Advisor.PAGE, "with the page's id")
	T.eq(f.tabs[3].text, "Gear Advisor", "named Gear Advisor"); T.eq(f.tabs[3].opts.size, 13, "in the tab row's size")
	T.check(C.Window.pages[Advisor.PAGE] ~= nil, "the page is registered")
	T.check(C.Window.PageInfo(Advisor.PAGE) ~= nil, "and listed where Follow.Select looks")
	T.eq(f.tabs[3].tabShown, true, "laid out and shown")
	T.eq(Advisor.AttachDui(), true, "a second attach does nothing more"); T.eq(#f.tabs, 3, "still three tabs")
	T.eq(Advisor.Mode(), "dui", "the advisor lives in Daylight UI's window")

	-- opened from the Upgrades for Sale window's button: Daylight UI's window on the page, the game's left shut
	Window.failed = nil
	T.check(Window.frame ~= nil, "the Upgrades for Sale window was built")
	T.check(Window.frame.advisor ~= nil, "with a Gear Advisor button")
	Window.frame.advisor.scripts.OnEnter(Window.frame.advisor)
	T.check(tip.words and tip.words:find("on the character window", 1, true), "its tooltip: the character window")
	Window.frame.advisor:Click()
	T.eq(C.seen.alone[1], Advisor.PAGE, "opened alone on the Gear Advisor page")
	T.eq(f.current, Advisor.PAGE, "the page shows")
	T.eq(Advisor.Wants(), true, "the advisor is on screen"); T.eq(Window.Wanted(), true, "so the list is scored for it")
	settle()
	T.check(Window.S.job ~= nil, "a job ran with the Upgrades window closed"); T.eq(Window.IsShown(), false, "which stays closed")
	local list = Advisor.S.list
	local kinds = {}
	for _, e in ipairs(list) do kinds[#kinds + 1] = e.kind .. ":" .. tostring(e.name) end
	T.eq(table.concat(kinds, ","), "bags:Bag Helm,sale:Better Chest", "the bag upgrade and the one for sale, slot by slot")
	T.eq(Advisor.S.sel, Advisor.Id(list[1]), "the first is picked")
	local ex = Advisor.Detail(list[2])
	T.check(ex and ex.gain > 0 and #ex.lines == 1, "the detail of the one for sale works out")
	T.eq(ex.price, 20000, "with its price")

	-- a right-click on a row of the Upgrades window opens the advisor on that item
	Advisor.S.sel = nil
	T.eq(Window.Advise({ group = "CHEST", row = { key = Stats.Key(a) } }), true, "Advise opens it")
	w.frames(2)
	T.eq(Advisor.S.sel, "sale:" .. Stats.Key(a), "with that item picked")

	-- the option hides the tab; the page in view goes back to Character
	w.set("advisorTab", false)
	w.frames(2)
	T.eq(f.tabs[3].tabShown, false, "the tab is hidden"); T.eq(f.current, "character", "and the window goes back to Character")
	T.eq(Advisor.Mode(), "free", "the advisor opens in a window of its own")
	Window.frame.advisor.scripts.OnEnter(Window.frame.advisor)
	T.check(tip.words and tip.words:find("in its own window", 1, true), "the button's tooltip says so: " .. tostring(tip.words))
	T.eq(Advisor.Open(), true, "it still opens")
	T.check(Advisor.S.mode == "free" and NS.Advisor.S ~= nil, "on its own")
	-- Gear Advice off: the list says so, and only that
	w.set("enabled", false)
	w.frames(2)
	local view
	for _, fr in ipairs(w.frames_) do if fr.name == "GloweyGearAdvisorView" then view = fr end end
	T.eq(view.empty.words, "Gear advice is off in the options.", "no word about the bags when nothing is looked at")
	w.set("enabled", true)
	w.frames(2)
	Advisor.Close()
	w.set("advisorTab", true)
	w.frames(2)
	T.eq(f.tabs[3].tabShown, true, "back on")

	-- a language change makes Window.PAGES anew: the entry is put back
	C.Reload()
	T.eq(C.Window.PageInfo(Advisor.PAGE), nil, "gone from the list")
	f:Hide()
	Advisor.Open()
	T.check(C.Window.PageInfo(Advisor.PAGE) ~= nil, "and back as the advisor opens")
	T.eq(f.current, Advisor.PAGE, "on its page")

	-- in a fight Daylight UI's window opens through ToggleInFight, the page a moment later
	f:Hide()
	WORLD.combat = true
	Advisor.Open()
	T.eq(C.seen.inFight, true, "Daylight UI's own way in a fight")
	f.current = "character"
	w.advance(0.2)
	T.eq(f.current, Advisor.PAGE, "and our page a moment later")
	WORLD.combat = false
end)

T.case("a pair's detail is weighed afresh, and a hand that scores nothing is not an empty slot", function()
	T.reset()
	local function arm(loc, dps, more)
		local def = { equipLoc = loc, classID = 2, subclassID = loc == "INVTYPE_2HWEAPON" and 8 or 7,
			raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps } }
		for k, x in pairs(more or {}) do def[k] = x end
		return T.item(def)
	end
	setupList({})
	local plain = arm("INVTYPE_2HWEAPON", 0, { raw = {} })   -- (a white two-hander: it scores nothing)
	WORLD.worn = { [16] = plain }
	WORLD.bags = {}
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	local m, o = arm("INVTYPE_WEAPON", 20), arm("INVTYPE_WEAPON", 15)
	-- (The numbers the list kept are from before: the detail does not use them.)
	local e = { kind = "set", group = "WEAPONS", key = "m+o", link = m, price = 30000,
		set = { main = { link = m }, off = { link = o }, gain = 999, score = 999, base = 0, pct = 50, empty = true } }
	local ex = Advisor.Detail(e)
	T.check(ex ~= nil, "worked out")
	local now = NS.Context()
	local mr, orr = Stats.Of(m), Stats.Of(o)
	local mainValue = Compare.HandScores(mr, now)
	local _, offValue = Compare.HandScores(orr, now)
	local fresh = Compare.PairScore(now, mr, mainValue, orr, offValue) - Compare.SetValue(now)
	T.near(ex.gain, fresh, "the gain weighed now (" .. fresh .. "), not the kept 999")
	T.eq(ex.cap, 0, "no hit anywhere: no cap line"); T.near(ex.sum, ex.gain, "the lines add up to it")
	T.eq(#ex.gone, 1, "the white two-hander comes off"); T.eq(ex.empty, false, "so the hands are not empty")
	local ids = {}
	for _, s in ipairs(Advisor.WordsFor(ex)) do ids[s.id] = s.text end
	T.check(ids.score and ids.score:find("Total points: ", 1, true) and not ids.score:find("empty", 1, true),
		"the total against what is worn: " .. tostring(ids.score))
	WORLD.worn = {}
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	ex = Advisor.Detail(e)
	T.eq(ex.empty, true, "nothing in the hands: empty")
end)

T.case("an item still loading is waited for, and painted when it comes", function()
	T.reset()
	setupList({})
	WORLD.worn = { [5] = gear({ raw = str(10) }) }
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	local late = gear({ equipLoc = "INVTYPE_HEAD", loaded = false, raw = str(6) })
	local id = Stats.ItemID(late)
	local e = { kind = "sale", group = "HEAD", key = Stats.Key(late), link = late, price = 5000 }
	local ex, why = Advisor.Detail(e)
	T.eq(ex, nil, "not yet"); T.eq(why, "pending", "still loading")
	T.eq(NS.Items.Waiting(id, "GloweyGearAdvisor"), true, "its data is waited for")
	Advisor.S.stale = false
	T.load(late)
	w.fire("GET_ITEM_INFO_RECEIVED", id, true)
	T.eq(NS.Items.Waiting(id, "GloweyGearAdvisor"), false, "the wait is over")
	T.eq(Advisor.S.stale, true, "the advisor paints again (now, or when it shows)")
	ex = Advisor.Detail(e)
	T.check(ex and ex.gain > 0, "and the detail works out")
end)

T.case("a right-click on any row of Upgrades for Sale shows that item, or says it can't", function()
	T.reset()
	local worn = gear({ raw = str(10) })
	local a = gear({ name = "Best Chest", raw = str(20) })
	local b = gear({ name = "Second Chest", raw = str(14) })
	local helm = gear({ name = "Sale Helm", equipLoc = "INVTYPE_HEAD", raw = str(5) })
	setupList({ { a, 20000 }, { b, 9000 }, { helm, 5000 } })
	WORLD.worn = { [5] = worn }
	WORLD.bags = {}
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	fakeDui()
	Advisor.AttachDui()
	Window.Advise()
	settle()
	local view = Window.Picks()
	T.eq(#view.groups.CHEST, 2, "two chests in the Upgrades list")
	-- the second chest's row (an alternative: not the slot's pick)
	Advisor.S.sel = "sale:" .. Stats.Key(helm)
	T.eq(Window.Advise({ kind = "alt", group = "CHEST", row = view.groups.CHEST[2] }), true, "opens")
	w.frames(2)
	T.eq(Advisor.S.sel, "sale:" .. Stats.Key(b), "that item is picked (not the helm that was)")
	local listed
	for _, e in ipairs(Advisor.S.list) do if Advisor.Id(e) == Advisor.S.sel then listed = e end end
	T.check(listed and listed.price == 9000 and listed.name == "Second Chest", "and listed with its price")
	local ex = Advisor.Detail(listed)
	T.check(ex and ex.gain > 0 and ex.price == 9000, "its detail works out")
	-- it stays picked when the list paints again
	NS.Fire("UpgradesChanged")
	w.frames(2)
	T.eq(Advisor.S.sel, "sale:" .. Stats.Key(b), "still picked after a repaint")
	-- a row a search found gone: no hint, no X, nothing opens
	local gone = { key = "999", link = "item:999", gone = true }
	T.eq(Window.CanAdvise({ kind = "alt", group = "CHEST", row = gone }), false, "a gone row can't be shown")
	T.eq(Window.Advise({ kind = "alt", group = "CHEST", row = gone }), false, "and does not open")
	-- something asked for that is no longer listed: said so, no other item in its place
	Advisor.Open({ group = "CHEST", key = "12345", kind = "sale" })
	w.frames(2)
	T.eq(Advisor.S.sel, Advisor.MISSING, "nothing else picked")
	-- the pair's hand rows open on the pair
	T.eq(Window.CanAdvise({ kind = "alt", group = "WEAPONS", row = { key = "1" } }), false, "no pair: a hand row can't be shown")
	T.eq(Advisor.Wanted({ kind = "bags", key = "7" }, { key = "7", kind = "sale" }), false, "a bag copy is not the one for sale")
	T.eq(Advisor.Wanted({ kind = "set", key = "1+2" }, { set = true }), true, "the pair")
	Advisor.S.extra = nil
end)

T.case("Daylight UI's window is not used when it is older, given away, or changed", function()
	local C = fakeDui()
	w.duiVersion = "2.4.2"
	T.eq(Advisor.DuiChar(), nil, "older than 2.4.3: not used")
	w.duiVersion = "2.5.0"
	T.check(Advisor.DuiChar() ~= nil, "a newer one is")
	C.Follow.given = true
	T.eq(Advisor.DuiChar(), nil, "the game's own window picked with the swap icon")
	C.Follow.given = nil
	C.Window.LayoutTabs = nil
	T.eq(Advisor.DuiChar(), nil, "a piece missing")
	w.DUI.Char = nil
	T.eq(Advisor.DuiChar(), nil, "no character window")
	w.duiVersion = "2.4.3"
end)

T.case("Daylight UI's window: opened through the game's with a mouse, alone with the controller UI", function()
	T.reset()
	local C = fakeDui()
	local f = C.window
	-- (Follow.lua: the game's window parked out of sight; Daylight UI's opens a frame after it does.)
	local hidden = frame(UIParent)
	hidden.shown = false
	local cf = frame(hidden)
	cf.shown = false
	rawset(_G, "CharacterFrame", cf)
	C.Follow.parked = true
	function C.Window.Open(id)
		f:Show()
		C.Window.ShowPage(id)
	end
	local toggled = {}
	rawset(_G, "ToggleCharacter", function(name)
		toggled[#toggled + 1] = name
		if cf.shown ~= false then
			cf:Hide()
			C_Timer.After(0, function() f:Hide() end)
		else
			cf:Show()
			C_Timer.After(0, function() C.Window.Open("character") end)   -- Follow.Tick
		end
	end)
	T.eq(Advisor.AttachDui(), true, "the tab is in")
	T.eq(Advisor.Open(), true, "opens")
	T.eq(toggled[1], "PaperDollFrame", "through the game's own window, as Follow.Select does")
	T.eq(#C.seen.alone, 0, "not alone: Escape and the character key close it as always")
	w.frames(2)
	T.eq(f.current, Advisor.PAGE, "on the Gear Advisor page once Daylight UI's window opened")
	T.eq(Advisor.Wants(), true, "on screen")
	-- the character key later: Daylight UI's window on its own page, not ours again
	ToggleCharacter("PaperDollFrame")
	w.frames(2)
	w.advance(1)
	ToggleCharacter("PaperDollFrame")
	w.frames(2)
	T.eq(f.current, "character", "the next opening is the game's page (the one-shot is spent)")
	ToggleCharacter("PaperDollFrame")
	w.frames(2)
	-- the controller UI: alone, the game's window left shut
	rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return true end })
	local n = #toggled
	Advisor.Open()
	T.eq(#toggled, n, "no ToggleCharacter with the controller UI on"); T.eq(C.seen.alone[1], Advisor.PAGE, "opened alone")
	f:Hide()
	-- in a fight with the controller UI on: nothing queued for after it, our own window
	WORLD.combat = true
	Advisor.Open()
	T.eq(C.seen.inFight, nil, "Daylight UI's fight path not used (it calls ToggleCharacter after the fight)")
	T.eq(Advisor.S.mode, "free", "the advisor on its own"); T.eq(#toggled, n, "and no ToggleCharacter")
	Advisor.Close()
	-- in a fight with a mouse: Daylight UI's own way, our page as its window opens
	rawset(_G, "InputUtil", false)
	f:Hide()
	f.current = "character"
	C.Follow.ToggleInFight = function()
		C.seen.inFight = true
		C_Timer.After(0, function() C.Window.Open("character") end)
		return true
	end
	Advisor.Open()
	T.eq(C.seen.inFight, true, "Follow.ToggleInFight")
	w.frames(2)
	T.eq(f.current, Advisor.PAGE, "and our page")
	WORLD.combat = false
	f:Hide()
	cf.shown = false
	rawset(_G, "CharacterFrame", false); rawset(_G, "ToggleCharacter", false)
	w.DUI.Char = nil
end)

T.case("Daylight UI's header: one tab however the attach went, and a short label when the long one has no room", function()
	T.reset()
	local C = fakeDui()
	local f = C.window
	-- a try that fails partway (after the tab went in): still one tab, and it counts as there
	local paint = C.Window.PaintTabs
	C.Window.PaintTabs = function() error("boom") end
	T.eq(Advisor.AttachDui(), true, "the tab went in before the error")
	C.Window.PaintTabs = paint
	T.eq(#f.tabs, 3, "one tab of ours")
	T.eq(Advisor.AttachDui(), true, "attached"); T.eq(#f.tabs, 3, "still one")
	-- the window's tab list made again without ours: it goes back in, once
	table.remove(f.tabs, 3)
	T.eq(Advisor.AttachDui(), true, "back in"); T.eq(#f.tabs, 3, "one again"); T.eq(f.tabs[3].id, Advisor.PAGE, "ours")

	-- the room: tabs whose text is measured (6 px a letter), the name and level line, the X
	C = fakeDui()
	f = C.window
	local function tabOf(parent, text)
		local b = frame(parent)
		b.text = A.Text(b)
		b.text:SetText(text)
		function b.FitWidth(pad, min) b:SetWidth(math.max(min or 24, #(b.text.words or "") * 6 + (pad or 4))) end
		function b.Pick() end
		b.FitWidth(4, 30)
		return b
	end
	w.DUI.Widgets.Tab = function(parent, text) return tabOf(parent, text) end
	f.tabs = {}
	for _, name in ipairs({ "Character", "Reputation", "Skills", "PvP", "Currency", "Statistics" }) do
		local b = tabOf(f, name)
		b.id = name:lower()
		f.tabs[#f.tabs + 1] = b
	end
	f.title, f.sub = A.Text(f), A.Text(f)
	f.title:SetText("Glowey")
	f.sub:SetText("Level 60 Human Warrior")
	f.close = frame(f)
	f.close.width = 24
	C.Window.TAB_MIN = 30
	w.DUI.Win.TAB_GAP, w.DUI.Win.EDGE = 14, 16
	local width = 1000
	C.Window.Width = function() return width end
	C.Window.TabShown = function() return true end
	T.eq(Advisor.AttachDui(), true, "the tab goes in")
	local ours = f.tabs[#f.tabs]
	T.eq(ours.label, "Gear Advisor", "room for the whole name at 1000 wide")
	T.eq(ours.text.words, "Gear Advisor", "and it says so")
	-- 780 wide (the tabs' icons), with a long title and name
	width = 780
	f.title:SetText("Glowey, Champion of the Frozen Wastes of Northrend")
	C.Window.PaintHeader = C.Window.PaintHeader or function() end
	T.eq(Advisor.FitTab(C, w.DUI, ours), true, "the label changes")
	T.eq(ours.label, "Advisor", "the short one"); T.eq(ours.text.words, "Advisor", "said in full, nothing cut")
	width = 1000
	f.title:SetText("Glowey")
	Advisor.FitTab(C, w.DUI, ours)
	T.eq(ours.label, "Gear Advisor", "and back with room again")
	w.DUI.Char = nil
end)

T.case("an older Daylight UI keeps the game's window out of sight: the advisor opens on its own", function()
	T.reset()
	local C = fakeDui()
	w.duiVersion = "2.4.2"
	local hidden = frame(UIParent)
	hidden.shown = false   -- (Follow.hidden: the game's window is parked under it)
	local cf = frame(hidden)
	cf.shown, cf.height = false, 484
	cf.ModeTabs = frame(cf); cf.ModeTabs.width = 64; cf.ModeTabs.Tabs = {}
	cf.parent = hidden
	cf.GetParent = function(self) return self.parent end
	rawset(_G, "CharacterFrame", cf)
	local toggled = 0
	rawset(_G, "ToggleCharacter", function() toggled = toggled + 1; cf:Show(); C.window:Show() end)
	Advisor.S.mode = nil
	T.eq(Advisor.GameCovered(), true, "parked under a hidden frame")
	T.eq(Advisor.Mode(), "free", "not beside a window nobody sees")
	Advisor.Open()
	T.eq(toggled, 0, "the game's window is not opened (that would open Daylight UI's)")
	T.eq(Advisor.S.mode, "free", "on its own"); T.eq(Advisor.Wants(), true, "on screen")
	Advisor.Close()
	-- Daylight UI's own word for it, whatever the parent
	cf.parent = UIParent
	T.eq(Advisor.GameCovered(), false, "back on UIParent")
	C.Follow.parked = true
	T.eq(Advisor.GameCovered(), true, "Follow.parked")
	C.Follow.parked = nil
	C.Follow.Covers = function() return true end
	T.eq(Advisor.GameCovered(), true, "Follow.Covers")
	C.Follow.Covers = nil
	w.duiVersion = "2.4.3"
	w.DUI.Char = nil
	rawset(_G, "CharacterFrame", false); rawset(_G, "ToggleCharacter", false)
end)

T.case("the game's CharacterFrame: a side tab under its mode tabs, the advisor docked flush beside it", function()
	T.reset()
	w.DUI.Char = nil
	Advisor.S.mode = nil
	-- the game's window: plain frame, six mode tabs in a 64-wide column at its TOPRIGHT
	local cf = frame(UIParent)
	cf.shown = false
	cf.height = 484
	cf.ModeTabs = frame(cf)
	cf.ModeTabs.width = 64
	cf.ModeTabs.Tabs = {}
	for i = 1, 6 do cf.ModeTabs.Tabs[i] = frame(cf.ModeTabs) end
	cf.ModeTabs.Tabs[5].shown = false   -- (no currency: its tab is hidden)
	local layouts = 0
	cf.UpdateTabLayout = function() layouts = layouts + 1 end
	rawset(_G, "CharacterFrame", cf)
	local toggled = 0
	rawset(_G, "ToggleCharacter", function(frameName)
		toggled = toggled + 1
		T.eq(frameName, "PaperDollFrame", "opened on the paper doll")
		cf:Show()
	end)
	-- (The side tab: the game's template, its mouse-up handler kept.)
	local handler
	local make = CreateFrame
	rawset(_G, "CreateFrame", function(kind, name, parent, template)
		local f = make(kind, name, parent, template)
		if template == "LargeSideTabButtonTemplate" then
			f.Icon = w.widget(f)
			f.SetCustomOnMouseUpHandler = function(_, fn) handler = fn end
			f.SetChecked = function(self, on) self.checked = on end
		end
		return f
	end)
	T.eq(Advisor.AttachGame(), true, "the side tab is made")
	rawset(_G, "CreateFrame", make)
	T.eq(Advisor.Mode(), "game", "the advisor goes beside the game's window")
	cf:Show()
	local side
	for _, f in ipairs(w.frames_) do if f.name == "GloweyGearAdvisorSideTab" then side = f end end
	T.check(side ~= nil, "found the side tab")
	T.eq(side.template, "LargeSideTabButtonTemplate", "of the game's own side tab kind")
	T.eq(side:IsShown(), true, "shown with the window")
	T.eq(side.points[1][2], cf.ModeTabs.Tabs[6], "under the last shown mode tab"); T.eq(side.points[1][3], "BOTTOMLEFT", "below it")
	T.eq(side.tooltipText, "Gear Advisor", "its tooltip")
	cf.UpdateTabLayout()
	T.eq(layouts, 1, "the game's layout still runs (a secure hook only follows it)")
	T.check(handler ~= nil, "clicking it is heard")
	handler(side, "LeftButton", true)
	local panel
	for _, f in ipairs(w.frames_) do if f.name == "GloweyGearAdvisor" then panel = f end end
	T.check(panel ~= nil and panel:IsShown(), "the advisor opens")
	T.eq(panel.points[1][1], "TOPLEFT", "its top left"); T.eq(panel.points[1][2], cf, "against the character window")
	T.eq(panel.points[1][3], "TOPRIGHT", "at its top right"); T.eq(panel.points[1][4], 64, "past the 64-wide tab column")
	T.eq(panel.points[1][5], 0, "tops level"); T.eq(panel.height, 484, "as tall as the window")
	T.eq(side.checked, true, "the tab is lit"); T.eq(Advisor.Wants(), true, "on screen")
	-- the window closes: so does the advisor, and it comes back with it
	cf:Hide()
	T.eq(panel:IsShown(), false, "closed with the window"); T.eq(side:IsShown(), false, "the tab too")
	cf:Show()
	T.eq(panel:IsShown(), true, "back when the window opens again")
	handler(side, "LeftButton", true)
	T.eq(panel:IsShown(), false, "a second click closes it")
	-- opened from elsewhere with the window shut: the game's window first, out of a fight
	cf:Hide()
	T.eq(Advisor.Open(), true, "opens")
	T.eq(toggled, 1, "through ToggleCharacter"); T.eq(cf:IsShown(), true, "the game's window")
	T.eq(panel:IsShown(), true, "with the advisor beside it"); T.eq(Advisor.S.mode, "game", "docked")
	Advisor.Close()
	cf:Hide()
	-- in a fight, or with the controller UI on, the game's window is not opened from here
	WORLD.combat = true
	Advisor.Open()
	T.eq(toggled, 1, "not in a fight"); T.eq(Advisor.S.mode, "free", "the advisor on its own")
	Advisor.Close()
	WORLD.combat = false
	rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return true end })
	Advisor.Open()
	T.eq(toggled, 1, "not with the controller UI on"); T.eq(Advisor.S.mode, "free", "on its own")
	Advisor.Close()
	rawset(_G, "InputUtil", false)
	-- the option off: no side tab
	cf:Show()
	w.set("advisorTab", false)
	w.frames(2)
	T.eq(side:IsShown(), false, "no tab with the option off")
	w.set("advisorTab", true)
	w.frames(2)
	T.eq(side:IsShown(), true, "back on")
	cf:Hide()
end)

T.case("the windows traded in a fight: the tab follows once Daylight UI trades them after it", function()
	T.reset()
	Advisor.S.mode = nil
	local C = fakeDui()
	local cf = frame(UIParent)
	cf.shown, cf.height = true, 484
	cf.ModeTabs = frame(cf); cf.ModeTabs.width = 64; cf.ModeTabs.Tabs = {}
	rawset(_G, "CharacterFrame", cf)
	local side
	for _, fr in ipairs(w.frames_) do if fr.name == "GloweyGearAdvisorSideTab" then side = fr end end
	T.check(side ~= nil, "the side tab (made by the case before)")
	T.eq(Advisor.AttachDui(), true, "Daylight UI's window first")
	Advisor.PaintSideTab()
	T.eq(side:IsShown(), false, "no side tab while it is the one in use")
	-- the swap icon in a fight: the setting changes now, Daylight UI trades the windows after it
	WORLD.combat = true
	w.dui("SettingChanged", "Character", "enabled")
	w.frames(2)
	T.eq(side:IsShown(), false, "nothing traded yet")
	WORLD.combat = false
	C.Follow.given = true   -- (Follow.Release, after the fight)
	w.fire("PLAYER_REGEN_ENABLED")
	w.frames(2)
	T.eq(side:IsShown(), true, "the side tab on the game's window once the fight is over")
	-- and back through Follow.Reclaim (heard by its hook)
	C.Follow.Reclaim = function() C.Follow.given = false end
	C.Follow.Release = function() C.Follow.given = true end
	Advisor.S.followHooked = nil
	NS.Advisor.AttachDui()
	w.dui("Login")
	C.Follow.Reclaim()
	w.frames(2)
	T.eq(side:IsShown(), false, "Reclaim: the side tab goes, Daylight UI's tab is the one")
	C.Follow.Release()
	w.frames(2)
	T.eq(side:IsShown(), true, "Release: back on the game's window")
	cf:Hide()
	w.DUI.Char = nil
	rawset(_G, "CharacterFrame", false)
end)

T.case("docked beside the game's window only where it fits: on the screen, no panel of the game's there", function()
	T.reset()
	Advisor.S.mode = nil
	w.DUI.Char = nil
	local cf = frame(UIParent)
	cf.shown, cf.height = true, 484
	cf.ModeTabs = frame(cf); cf.ModeTabs.width = 64; cf.ModeTabs.Tabs = {}
	local right = 400
	cf.GetRight = function() return right end
	rawset(_G, "CharacterFrame", cf)
	local center
	rawset(_G, "GetUIPanel", function(key) if key == "center" then return center end end)
	T.eq(Advisor.Open(), true, "opens")
	T.eq(Advisor.S.mode, "game", "docked: 400 + 64 + 720 fits in 1920")
	Advisor.Close()
	right = 1300
	Advisor.Open()
	T.eq(Advisor.S.mode, "free", "its right edge past the screen's: a window of its own")
	local panel
	for _, fr in ipairs(w.frames_) do if fr.name == "GloweyGearAdvisor" then panel = fr end end
	T.eq(panel.points[1][1], "CENTER", "in the middle of the screen")
	Advisor.Close()
	right = 400
	center = frame(UIParent)   -- (a panel the game put beside its window: the spellbook, say)
	Advisor.Open()
	T.eq(Advisor.S.mode, "free", "not over a panel of the game's")
	Advisor.Close()
	-- docked, then the game puts a panel beside it: UpdateUIPanelPositions, checked a frame later
	center = nil
	Advisor.Open()
	T.eq(Advisor.S.mode, "game", "docked again")
	center = frame(UIParent)
	Advisor.Replaced()
	w.frames(2)
	T.eq(Advisor.S.mode, "free", "moved to a window of its own"); T.eq(panel.points[1][1], "CENTER", "out of the way")
	T.eq(panel:IsShown(), true, "still open")
	Advisor.Close()
	cf:Hide()
	rawset(_G, "GetUIPanel", nil)
	rawset(_G, "CharacterFrame", false)
end)

T.case("secret numbers and strata on the game's window (this client): no error, plain fallbacks", function()
	T.reset()
	Advisor.S.mode = nil
	w.DUI.Char = nil
	-- (A secret can't be compared or used in sums: a table stands in, so any of that errors.)
	local SECRET = {}
	rawset(_G, "issecretvalue", function(v) return v == SECRET end)
	local cf = frame(UIParent)
	cf.shown = true
	cf.ModeTabs = frame(cf); cf.ModeTabs.Tabs = {}
	cf.ModeTabs.GetWidth = function() return SECRET end
	for _, key in ipairs({ "GetRight", "GetHeight", "GetEffectiveScale", "GetFrameLevel", "GetFrameStrata" }) do
		cf[key] = function() return SECRET end
	end
	rawset(_G, "CharacterFrame", cf)
	T.eq(Advisor.Open(), true, "opens")
	T.eq(Advisor.S.mode, "game", "its edge unreadable: docked as when it has none (DockFits)")
	Advisor.Close()
	local side
	for _, f in ipairs(w.frames_) do if f.name == "GloweyGearAdvisorSideTab" then side = f end end
	T.check(side ~= nil, "(the side tab, made earlier)")
	rawset(side, "SetFrameStrata", function(self, strata) self.strata = strata end)
	rawset(side, "SetFrameLevel", function(self, level) self.level = level end)
	Advisor.PaintSideTab()
	T.eq(side.strata, "MEDIUM", "a secret strata: MEDIUM")
	T.eq(side.level, 10, "a secret level: from 0")
	T.eq(side.scale, 1, "a secret scale: 1")
	cf:Hide()
	Advisor.PaintSideTab()
	rawset(_G, "issecretvalue", nil)
	rawset(_G, "CharacterFrame", false)
end)

T.case("the stat table fits the detail's width, however long the headings and however narrow", function()
	T.reset()
	w.DUI.Char = nil
	rawset(_G, "CharacterFrame", false)
	WORLD.class, WORLD.level = "WARRIOR", 60
	local worn = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 10 } })
	local cand = gear({ name = "Breastplate", raw = { ITEM_MOD_STRENGTH_SHORT = 31, ITEM_MOD_STAMINA_SHORT = 25,
		ITEM_MOD_AGILITY_SHORT = 12, RESISTANCE0_NAME = 1650, ITEM_MOD_HIT_RATING_SHORT = 10, ITEM_MOD_CRIT_RATING_SHORT = 14,
		ITEM_MOD_HEALTH_SHORT = 120, ITEM_MOD_ATTACK_POWER_SHORT = 40 } })
	WORLD.trees = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 20 }, { name = "Protection", spent = 0 } }
	w.set("advisorTab", false)
	WORLD.worn = { [5] = worn }
	WORLD.bags = { cand }
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	-- (Headings as long as some languages make them.)
	rawset(_G, "EQUIPPED", "What You Have Now")
	local long = { New = "With the New One", Change = "How Much It Changes",
		["Value Each"] = "Points for Each One", Adds = "What It Is Worth" }
	for k, v in pairs(long) do rawset(NS.L, k, v) end
	local panel, view
	for _, fr in ipairs(w.frames_) do
		if fr.name == "GloweyGearAdvisor" then panel = fr end
		if fr.name == "GloweyGearAdvisorView" then view = fr end
	end
	local function check(label)
		local dw = view.detailChild.width
		local worst, wrapped = 0, false
		for _, list in pairs(Advisor.Texts) do
			for _, t in ipairs(list) do
				local p = t.points[1]
				if t.shown and p and p[2] == view.detailChild and type(p[4]) == "number" then
					local text = tostring(t.words or "")
					local right = p[4] + math.max(t.width or 0, t.wrap and 0 or #text * 6)
					if right > worst then worst = right end
					if long["Value Each"] == text and t.wrap then wrapped = true end
				end
			end
		end
		T.check(worst <= dw, label .. ": every text inside the " .. dw .. " px detail (furthest " .. worst .. ")")
		return wrapped
	end
	-- (The mock texts record SetWordWrap.)
	for _, list in pairs(Advisor.Texts) do
		for _, t in ipairs(list) do t.SetWordWrap = function(self, on) self.wrap = on end end
	end
	local make = A.Text
	A.Text = function(...)
		local t = make(...)
		t.SetWordWrap = function(self, on) self.wrap = on end
		return t
	end
	Advisor.Open({ key = Stats.Key(cand), kind = "bags" })
	w.frames(3)
	T.eq(Advisor.S.mode, "free", "on its own")
	T.eq(Advisor.S.sel, "bags:" .. Stats.Key(cand), "the breastplate shown")
	T.check(check("720 wide"), "the long headings wrap")
	-- (Narrower than any window it is put in, 720 wide its narrowest: still nothing cut.)
	local shapes = {}
	for _, pw in ipairs({ 640, 600, 560, 540 }) do
		panel.width = pw
		Advisor.Paint()
		check(pw .. " wide")
		shapes[#shapes + 1] = (Advisor.tableShape.stacked and "stacked" or Advisor.tableShape.gap)
	end
	T.eq(table.concat(shapes, ","), "12,6,stacked,stacked", "the gaps close up first, then the names go above their numbers")
	A.Text = make
	for k in pairs(long) do rawset(NS.L, k, nil) end
	Advisor.Close()
	panel.width = 720
	w.set("advisorTab", true)
	WORLD.bags = {}
end)

T.case("what it does for you: drawn between the stat table and how it's worked out, only with stats known", function()
	T.reset()
	w.DUI.Char = nil
	rawset(_G, "CharacterFrame", false)
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.trees = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 20 }, { name = "Protection", spent = 0 } }
	w.set("advisorTab", false)
	local worn = gear({ name = "Old Vest", raw = { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 8 } })
	local cand = gear({ name = "New Vest", raw = { ITEM_MOD_STRENGTH_SHORT = 16, ITEM_MOD_STAMINA_SHORT = 12 } })
	WORLD.worn = { [5] = worn }
	WORLD.bags = { cand }
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	local function shown()
		local list, at = {}, {}
		for _, pool in pairs(Advisor.Texts) do
			for _, t in ipairs(pool) do
				local p = t.points[1]
				if t.shown and p and type(p[5]) == "number" and p[4] == 0 then list[#list + 1] = { y = -p[5], text = t.words } end
			end
		end
		table.sort(list, function(a, b) return a.y < b.y end)
		for i, e in ipairs(list) do at[e.text] = at[e.text] or i end
		return at, list
	end
	sheet()
	Advisor.Open({ key = Stats.Key(cand), kind = "bags" })
	w.frames(3)
	local at = shown()
	T.check(at["Character Sheet"], "the heading shows")
	T.check(at["What It Changes"] < at["Character Sheet"] and at["Character Sheet"] < at["How It's Worked Out"],
		"between the stat table and how it's worked out")
	T.check(at["Health"] and at["Attack Power"], "its rows")
	-- (Its table sits under its heading as the stat table sits under What It Changes: no sentence
	-- between any more, so nothing pulled up into the heading's room.)
	local y = {}
	for _, pool in pairs(Advisor.Texts) do
		for _, t in ipairs(pool) do
			local p = t.points[1]
			if t.shown and p and type(p[5]) == "number" and t.words and not y[t.words] then y[t.words] = -p[5] end
		end
	end
	T.eq(y["Now"] - y["Character Sheet"], y["Stat"] - y["What It Changes"], "the same room under both headings")
	T.check(at["Total"] == nil, "no Total row: it is the same as Gain")
	-- (Stats not known yet: no heading, no zeros; it waits for UNIT_STATS and paints then.)
	sheet({ health = false })
	Advisor.Paint()
	at = shown()
	T.check(at["Character Sheet"] == nil and at["Health"] == nil, "nothing shows")
	T.check(at["How It's Worked Out"], "the rest does")
	local waiter
	for _, fr in ipairs(w.frames_) do if fr.events and fr.events.UNIT_STATS then waiter = fr end end
	T.check(waiter ~= nil, "waits for UNIT_STATS")
	sheet()
	waiter.scripts.OnEvent(waiter, "UNIT_STATS", "player")
	T.eq(waiter.events.UNIT_STATS, nil, "and stops listening once it has come")
	w.frames(2)
	at = shown()
	T.check(at["Character Sheet"], "painted again with the stats")
	-- (A fight that keeps the stats secret: it waits for the fight's end, not for every stat change.)
	WORLD.combat = true
	sheet({ health = false })
	Advisor.Paint()
	T.check(shown()["How It's Worked Out"], "the detail still shows in the fight")
	T.eq(waiter.events.UNIT_STATS, nil, "in a fight: not on every stat change")
	T.eq(waiter.events.PLAYER_REGEN_ENABLED, true, "but on the fight's end")
	sheet()
	waiter.scripts.OnEvent(waiter, "PLAYER_REGEN_ENABLED")
	T.eq(waiter.events.PLAYER_REGEN_ENABLED, nil, "then it stops listening")
	WORLD.combat = false
	restore()
	Advisor.Close()
	w.set("advisorTab", true)
	WORLD.bags = {}
end)

T.case("the option is registered and shown on Gear's first page", function()
	-- (Core.lua's pages, as Daylight UI and Host.lua draw them.)
	T.eq(NS.DEFAULTS.advisorTab, true, "on by default")
	local found
	for _, page in ipairs(NS.OptionsPages or {}) do
		for _, g in ipairs(page.groups or {}) do
			for _, item in ipairs(g.items or {}) do if item.key == "advisorTab" then found = item end end
		end
	end
	T.check(found and found.type == "toggle" and found.label == "Gear Advisor Tab", "a toggle named Gear Advisor Tab")
	T.check(found and found.hidden == nil, "never hidden")
	T.check(found and type(found.desc) == "string" and #found.desc > 20, "with a description")
end)

T.case("nothing runs while the advisor is not on screen", function()
	local before = Advisor.S.stale
	Advisor.S.stale = false
	NS.Fire("UpgradesChanged")
	T.eq(Advisor.Wants(), false, "not on screen")
	T.eq(Advisor.S.stale, true, "marked to paint when it shows")
	local timers = #w.timers
	NS.Fire("OwnedChanged")
	T.check(#w.timers <= timers + 2, "no paint is queued (" .. (#w.timers - timers) .. " timers, Core's own)")
	Advisor.S.stale = before
end)

return T.done()
