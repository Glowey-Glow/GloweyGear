-- Looks.lua, the Gear Advisor's looks (Trading Cards, Stat Chips, Classic RPG): what each shows (the
-- stats, their order, their colors, the winner, the words), on stand-ins of the three cases the
-- mockups show (shoulders against shoulders, a two-hander against a pair, an empty slot), drawn in
-- the Advisor's own window; Stats for Nerds and the way back; the Advisor Look setting; the
-- controller's keys; nothing wider than the detail, however narrow.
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
rawset(_G, "INVTYPE_HEAD", "Head")
rawget(_G, "C_AddOns").GetAddOnMetadata = function() return nil end

-- Daylight UI's widgets, on stand-in frames: the calls of API 1.18 too (Chip, ProgressBar,
-- PaintAccent, Rule), each counting its uses.
local A = w.DUI.API
local used = { Chip = 0, ProgressBar = 0, PaintAccent = 0, Rule = 0, Skin = 0, MainButton = 0 }
A.Skin = function() used.Skin = used.Skin + 1 end
A.Text = function(parent)
	local t = w.widget(parent)
	t.GetStringWidth = function(self) return #(self.words or "") * 6 end
	t.GetStringHeight = function() return 13 end
	t.SetWordWrap = function(self, on) self.wrap = on end
	t.SetTextColor = function(self, r, g, b) self.color = { r, g, b } end
	return t
end
A.Button = function(parent, text)
	local b = w.widget(parent)
	b.text = A.Text(b)
	b.text:SetText(text)
	b.FitWidth = function(min) b:SetWidth(math.max(min or 90, #(b.text.words or "") * 6 + 32)) end
	b.SetOff = function(on) b.off = on end
	return b
end
A.Input = function(parent, opts)
	local e = w.widget(parent)
	e.HasFocus = function() return false end
	e.hint = A.Text(e)
	e.hint:SetText(opts and opts.hint or "")
	return e
end
A.MainButton = function(b, on) used.MainButton = used.MainButton + 1; b.main = on end
A.Close = function(parent, onClick)
	local b = w.widget(parent)
	b:SetScript("OnClick", onClick)
	return b
end
A.Colors = function() return { TITLE = { 1, 1, 1 }, VALUE = { 1, 1, 1 }, TEXT = { 0.9, 0.9, 0.9 }, LABEL = { 0.8, 0.7, 0.6 },
	GOOD = { 0, 1, 0 }, BAD = { 1, 0, 0 }, OFF = { 0.5, 0.5, 0.5 }, WARN = { 1, 0.8, 0 } } end
A.Accent = function() return 0.3, 0.8, 0.5 end
A.Media = function(file) return "media/" .. file end
A.Chip = function(parent)
	used.Chip = used.Chip + 1
	local c = w.widget(parent)
	c.SetOn = function(on) c.on = on end
	return c
end
A.ProgressBar = function(parent)
	used.ProgressBar = used.ProgressBar + 1
	local b = w.widget(parent)
	b.fill = w.widget(b)
	b.fill.SetVertexColor = function(self, r, g, bb) self.color = { r, g, bb } end
	b.SetValue = function(self, v) self.value = v end
	return b
end
A.PaintAccent = function() used.PaintAccent = used.PaintAccent + 1 return true end
A.Rule = function(parent) used.Rule = used.Rule + 1 return w.widget(parent) end

w.load("CompareTip.lua")
w.load("Window.lua")
w.load("MyWeights.lua")
w.load("Marks.lua")
w.load("Advisor.lua")
w.load("Looks.lua")
local Advisor, Looks, Stats, Compare = NS.Advisor, NS.Looks, NS.Stats, NS.Compare
T.check(type(Looks) == "table" and type(Looks.Paint) == "function", "Looks.lua is loaded")

rawset(_G, "CreateColor", function(r, g, b, a) return { r = r, g = g, b = b, a = a } end)
local SHADE = { off = false, record = function(tex, o, lo, hi) tex.grad = { o = o, lo = lo, hi = hi } end }
-- The frames: IsVisible follows the parent chain; Line regions (Frame:CreateLine) record their ends.
local lines = 0
local makeFrame = CreateFrame
rawset(_G, "CreateFrame", function(kind, name, parent, template)
	local f = makeFrame(kind, name, parent, template)
	function f:SetParent(p) self.parent = p end
	function f:IsVisible()
		local at = self
		while at do
			if at.shown == false then return false end
			at = at.parent
		end
		return true
	end
	-- (Textures record their gradient, color and draw layer; SHADE.off: a client without
	-- SetGradient.)
	function f:CreateTexture(_, layer, _, sub)
		local t = w.widget(self)
		t.layer, t.sub = layer, sub
		t.SetColorTexture = function(tex, r, g, b, a) tex.color = { r, g, b, a } end
		t.SetGradient = SHADE.off and false or SHADE.record
		return t
	end
	function f:CreateLine()
		lines = lines + 1
		local l = w.widget(self)
		l.SetThickness = function(region, n) region.thick = n end
		l.SetColorTexture = function(region, r, g, b, a) region.color = { r, g, b, a } end
		l.SetDrawLayer = function(region, layer, sub) region.layer, region.sub = layer, sub end
		l.SetStartPoint = function(region, _, _, x, y) region.from = { x, y } end
		l.SetEndPoint = function(region, _, _, x, y) region.to = { x, y } end
		return l
	end
	return f
end)
w.dui("Login")

-- (The items made here outlive T.reset: kept, and put back by reset().)
local kept = {}
local function keep(link)
	for k, v in pairs(WORLD.items) do kept[k] = v end
	return link
end
local function reset()
	T.reset()
	for k, v in pairs(kept) do WORLD.items[k] = v end
end
local function gear(def)
	def.equipLoc = def.equipLoc or "INVTYPE_CHEST"
	def.subclassID = def.subclassID or 4
	return keep(T.item(def))
end
local function arm(def)
	def.classID = 2
	def.subclassID = def.equipLoc == "INVTYPE_2HWEAPON" and 1 or 7
	return keep(T.item(def))
end

-- =============================================================================================
-- The three cases, as the mockups have them
-- =============================================================================================
local W = { STR = 1, AGI = 0.8, STA = 0.5, ARMOR = 0.01, MH_DPS = 2, OH_DPS = 1, INT = 0 }
local function ctx(worn, class, weights)
	return Compare.Context({ class = class or "WARRIOR", level = 60, weights = weights or W }, worn, {}, {})
end
local function explain(link, c, kind, price)
	local rec = Stats.Of(link)
	local v = Compare.Evaluate(rec, c, nil, {})
	local ins, outs = Compare.Pieces(rec, c, v, nil)
	local ex = Advisor.Explain({ rec = rec, v = v, ins = ins, outs = outs, weights = c.weights, level = 60,
		typical = c.typical, price = price, kind = kind or "sale", ctx = c })
	ex.entry = { kind = kind or "sale", group = v.group, twoHand = v.twoHand, key = rec.key, link = link, name = rec.name,
		quality = rec.quality, price = price, gain = v.gain, pct = v.pct, empty = v.empty }
	return ex
end
local function stats(list)
	local out = {}
	for i, s in ipairs(list) do out[i] = s.stat end
	return table.concat(out, ",")
end

local OLD_SHOULDERS = gear({ name = "Fortified Spaulders", equipLoc = "INVTYPE_SHOULDER", ilvl = 26,
	raw = { ITEM_MOD_STRENGTH_SHORT = 2, ITEM_MOD_AGILITY_SHORT = 3, RESISTANCE0_NAME = 139 } })
local NEW_SHOULDERS = gear({ name = "Elite Shoulders", equipLoc = "INVTYPE_SHOULDER", ilvl = 30,
	raw = { ITEM_MOD_STRENGTH_SHORT = 6, RESISTANCE0_NAME = 149, ITEM_MOD_INTELLECT_SHORT = 4 } })

T.case("the model: shoulders against shoulders", function()
	reset()
	local ex = explain(NEW_SHOULDERS, ctx({ [3] = OLD_SHOULDERS }), "sale", 10500)
	local m = Looks.Model(ex)
	T.eq(m.win, true, "an upgrade"); T.eq(m.empty, false, "not an empty slot"); T.eq(m.pair, false, "one piece comes off")
	T.eq(stats(m.cards), "STR,ARMOR,AGI,INT", "gains first (Strength, Armor), then the loss (Agility), then what Arms has no use for")
	T.eq(stats(m.chips), "STR,ARMOR,AGI", "the chips leave out what is of no use")
	T.eq(m.power, nil, "no Power bars any more")
	T.eq(m.cards[4].dim, true, "Intellect is dim")
	T.eq(m.cards[1].color, Looks.STAT_COLOR.STR, "Strength in its color"); T.eq(Looks.STAT_COLOR.STR[2], 0.42, "the mockup's Strength")
	T.eq(m.cards[2].color[1], 0.86, "Armor tan, as Glowey's Essentials has it")
	T.eq(m.cards[3].color[1], 0.8, "Agility green-yellow")
	T.eq(m.cards[3].up, false, "Agility goes down"); T.eq(m.cards[1].up, true, "Strength up")
	T.check(m.ribbon:find("%% Better$") ~= nil, "the winner's ribbon: a percent, Better (" .. m.ribbon .. ")")
	T.eq(m.head, "Elite Shoulders wins", "the headline"); T.eq(m.headTone, "GOOD", "in GOOD")
	T.eq(m.price, NS.Money(10500), "the price")
	T.eq(#m.say, 2, "two lines")
	T.check(m.say[1]:find("^Gain ") and m.say[1]:find("+4 Strength", 1, true), "what you gain, in the stat's words: " .. m.say[1])
	T.check(m.say[1]:find("|cffff6b59", 1, true), "Strength's number in Strength's color")
	T.check(m.say[2]:find("^Lose ") and m.say[2]:find("3 Agility", 1, true), "what you give up: " .. m.say[2])
	T.eq(m.score, Advisor.Points(ex.score), "Gear Score: the pick's points"); T.eq(m.base, Advisor.Points(ex.base), "and yours")
	-- (With the character sheet: the sheet's numbers, in the color of the stat behind them.)
	T.eq(m.sheetSay, false, "these lines are the stats' own (Classic RPG leaves them out: its Status rows say them)")
	local said, fromSheet = Looks.Say(ex, { { label = "Attack Power", key = "ap", change = 8, now = 300, with = 308 },
		{ label = "Melee Crit Chance", key = "crit", change = -0.15, pct = true, now = 5, with = 4.85 } })
	T.eq(fromSheet, true, "the character sheet's lines are marked as such (Classic RPG keeps them)")
	T.check(said[1]:find("+8 Attack Power", 1, true) and said[1]:find("|cffff8c4d", 1, true), "+8 Attack Power, in AP's orange: " .. said[1])
	T.check(said[2]:find("0.15% Melee Crit Chance", 1, true) and said[2]:find("|cffffd133", 1, true), "the crit given up, in gold: " .. said[2])
end)

T.case("the model: at most four stats on a card and five chips", function()
	reset()
	local worn = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 1 } })
	local many = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 9, ITEM_MOD_AGILITY_SHORT = 8, ITEM_MOD_STAMINA_SHORT = 7,
		RESISTANCE0_NAME = 300, ITEM_MOD_INTELLECT_SHORT = 5, ITEM_MOD_SPIRIT_SHORT = 4, ITEM_MOD_HIT_RATING_SHORT = 10 } })
	local m = Looks.Model(explain(many, ctx({ [5] = worn }, "WARRIOR", { STR = 1, AGI = 0.8, STA = 0.5, ARMOR = 0.01, HIT = 3, SPI = 0.1 })))
	T.eq(#m.cards, 4, "four on a card"); T.eq(#m.chips, 5, "five chips")
	for i = 2, #m.chips do T.check(math.abs(m.chips[i - 1].value) >= math.abs(m.chips[i].value), "biggest first") end
end)

-- The pair: a Fury warrior's sword and mace against a two-handed axe.
local SABRE = arm({ name = "Twisted Sabre", equipLoc = "INVTYPE_WEAPON", raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 16.7,
	ITEM_MOD_STAMINA_SHORT = 2, ITEM_MOD_SPIRIT_SHORT = 5 } })
local HAMMER = arm({ name = "Diamond Hammer", equipLoc = "INVTYPE_WEAPON", raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 16.2 } })
local AXE = arm({ name = "Brutal War Axe", equipLoc = "INVTYPE_2HWEAPON", ilvl = 30, raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40,
	ITEM_MOD_STRENGTH_SHORT = 20, ITEM_MOD_AGILITY_SHORT = 20 } })

T.case("the model: a two-hander against a pair", function()
	reset()
	local ex = explain(AXE, ctx({ [16] = SABRE, [17] = HAMMER }), "sale", 9015)
	local m = Looks.Model(ex)
	T.eq(m.pair, true, "two pieces come off"); T.eq(m.win, true, "and the axe wins")
	local names = {}
	for _, s in ipairs(m.cards) do names[#names + 1] = s.name end
	T.eq(m.cards[1].stat, "MH_DPS", "the biggest gain first: the damage")
	T.check(table.concat(names, ","):find("Weapon DPS", 1, true), "the main hand's DPS named Weapon DPS against a two-hander")
	local oh
	for _, s in ipairs(m.cards) do if s.stat == "OH_DPS" then oh = s end end
	T.check(oh and oh.up == false and oh.loss, "the off hand's DPS goes: a loss")
	T.eq(oh and oh.color, Looks.STAT_COLOR.MH_DPS, "Weapon DPS in Attack Power's orange")
	-- (Each hand's own amounts on its small card.)
	T.eq(Looks.PieceStat(ex.gone[2], "OH_DPS"), 16.2, "the mace's DPS is the off hand's")
	T.eq(Looks.PieceStat(ex.gone[2], "MH_DPS"), 0, "and no main hand's")
	T.eq(Looks.PieceStat(ex.gone[1], "MH_DPS"), 16.7, "the sabre's")
	T.eq(Looks.SubLine(ex.added[1], ex.entry), "Two-Hand, Item Level 30", "the axe's line: Two-Hand and its item level")
end)

local HOOD = gear({ name = "Azure Silk Hood", equipLoc = "INVTYPE_HEAD", ilvl = 29,
	raw = { ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 34, ITEM_MOD_INTELLECT_SHORT = 10 } })

T.case("the model: an empty slot", function()
	reset()
	local ex = explain(HOOD, ctx({ [5] = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 3 } }) }), "bags")
	local m = Looks.Model(ex)
	T.eq(m.empty, true, "empty"); T.eq(m.ribbon, "Fills a Slot", "its ribbon")
	T.eq(m.head, "Azure Silk Hood fills the empty Head slot", "the headline"); T.eq(m.base, "0", "Gear Score 0 for the empty slot")
	T.eq(m.price, "In Bags", "from the bags: no price, where it is")
	T.eq(stats(m.cards), "STA,ARMOR,INT", "the gains, then the stat of no use")
	T.eq(#m.say, 1, "one line: nothing is given up")
end)

-- The user's case (2026-12-01): a level 18 Frost mage, Windsong Bangles (Spell Damage 1, Healing 1)
-- worn, Greenweave Bracers of the Whale (Stamina 3, Spirit 3) in the bags.
local WINDSONG = gear({ name = "Windsong Bangles", equipLoc = "INVTYPE_WRIST", subclassID = 1, raw = { ITEM_MOD_SPELL_POWER_SHORT = 1 } })
local GREENWEAVE = gear({ name = "Greenweave Bracers of the Whale", equipLoc = "INVTYPE_WRIST", subclassID = 1,
	raw = { ITEM_MOD_STAMINA_SHORT = 3, ITEM_MOD_SPIRIT_SHORT = 3 } })
local FROST = { STA = 0.46, INT = 0.48, SPI = 0.45, SPELL_DMG_ARCANE = 0.22, SPELL_DMG_FIRE = 0.31, SPELL_DMG_FROST = 0.47,
	SPELL_CRIT = 0.97, MP5 = 0.89, SPELL_DMG = 0.5 }

-- No meaningless corner: each one changes, or the spec weighs it and an item or the character has it.
local function meaningful(axes, weights, label)
	for _, a in ipairs(axes) do
		local wt = weights[a.stat] or 0
		T.check(a.changed or wt > 0, label .. ": " .. a.stat .. " changes or is weighed")
		T.check(a.changed or a.now ~= 0 or ({ STR = 1, AGI = 1, STA = 1, INT = 1, SPI = 1 })[a.stat],
			label .. ": " .. a.stat .. " is on an item or the character")
	end
end

T.case("the Stat Graph: only the stats that change (3 to 8), topped up to 3 with the spec's most weighted the character has, in families", function()
	reset()
	local c = ctx({ [9] = WINDSONG }, "MAGE", FROST)
	local ex = explain(GREENWEAVE, c)
	local axes = Looks.Graph(ex, c)
	T.eq(#axes, 4, "four stats change: four corners, nothing added")
	local by = {}
	for _, a in ipairs(axes) do by[a.stat] = a end
	for _, a in ipairs(axes) do T.check(a.changed, a.stat .. ": changes") end
	for _, stat in ipairs({ "STA", "SPI", "SPELL_DMG", "HEAL" }) do T.check(by[stat] and by[stat].changed, stat .. " changes: a corner") end
	T.eq(by.INT, nil, "no Intellect: it doesn't change, and four corners are enough")
	T.eq(by.SPELL_DMG_FIRE, nil, "no Fire Damage: neither item nor the character has any")
	T.eq(by.SPELL_DMG_ARCANE, nil, "no Arcane Damage either")
	meaningful(axes, FROST, "Frost mage")
	-- (Per corner: the bigger of the two at the rim.)
	T.eq(by.STA.vNew, 1, "Stamina 0 -> 3: the new one at the rim"); T.eq(by.STA.vNow, 0, "and none now: the middle")
	T.eq(by.SPELL_DMG.vNow, 1, "Spell Damage 1 -> 0: now at the rim"); T.eq(by.SPELL_DMG.vNew, 0, "new at the middle")
	-- (Two changes: topped up to three with the most weighted stat the character has; never a weapon's
	-- DPS, even the spec's most weighted with a staff worn.)
	local staff = arm({ name = "Oak Staff", equipLoc = "INVTYPE_2HWEAPON", raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 9 } })
	local cuffA = gear({ name = "Plain Cuffs", equipLoc = "INVTYPE_WRIST", subclassID = 1, raw = { ITEM_MOD_INTELLECT_SHORT = 1 } })
	local cuffB = gear({ name = "Better Cuffs", equipLoc = "INVTYPE_WRIST", subclassID = 1,
		raw = { ITEM_MOD_INTELLECT_SHORT = 2, ITEM_MOD_STAMINA_SHORT = 1 } })
	local dpsW = {}
	for k, v in pairs(FROST) do dpsW[k] = v end
	dpsW.MH_DPS, dpsW.RANGED_DPS = 3, 2
	local c4 = ctx({ [9] = cuffA, [16] = staff }, "MAGE", dpsW)
	local few = Looks.Graph(explain(cuffB, c4), c4)
	T.eq(#few, 3, "two change: three corners")
	T.eq(stats(few), "STA,INT,SPI", "Stamina and Intellect change, Spirit (weighed, every character has it) makes three, in families")
	for _, a in ipairs(few) do T.check(a.stat ~= "MH_DPS" and a.stat ~= "RANGED_DPS", a.stat .. ": no weapon DPS corner for a caster") end
	local spi = few[3]
	T.eq(spi.changed, false, "Spirit doesn't change"); T.eq(spi.vNow, Looks.GRAPH_MID, "the middle ring"); T.eq(spi.vNew, spi.vNow, "the same for both")
	meaningful(few, dpsW, "two changes")
	for _, a in ipairs(axes) do
		if a.changed then T.eq(math.max(a.vNow, a.vNew), 1, a.stat .. ": the bigger reaches the rim") end
	end
	T.eq(by.STA.label, "+3", "Stamina's change: +3"); T.eq(by.SPELL_DMG.label, "-1", "Spell Damage's: -1")
	T.eq(by.SPELL_DMG.loss, true, "a loss"); T.eq(by.STA.gain, true, "a gain")
	-- (In families: a family's corners side by side.)
	local fams, last = {}, nil
	for _, a in ipairs(axes) do
		local f = Looks.FAMILY_OF[a.stat]
		if f ~= last then
			T.check(not fams[f], "the " .. tostring(f) .. " corners side by side")
			fams[f], last = true, f
		end
	end
	T.eq(Looks.FAMILY_OF.SPI, Looks.FAMILY_OF.INT, "Spirit beside Intellect, Spell Damage and Healing")
	-- (Many changes: at most eight, nothing added.)
	local worn = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 1 } })
	local many = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 9, ITEM_MOD_AGILITY_SHORT = 8, ITEM_MOD_STAMINA_SHORT = 7,
		RESISTANCE0_NAME = 300, ITEM_MOD_INTELLECT_SHORT = 5, ITEM_MOD_SPIRIT_SHORT = 4, ITEM_MOD_HIT_RATING_SHORT = 10,
		ITEM_MOD_CRIT_RATING_SHORT = 6, ITEM_MOD_ATTACK_POWER_SHORT = 20 } })
	local c2 = ctx({ [5] = worn }, "WARRIOR", W)
	local big = Looks.Graph(explain(many, c2), c2)
	T.eq(#big, 8, "nine changes: eight corners")
	for _, a in ipairs(big) do T.check(a.changed, a.stat .. ": a change") end
	-- (The shoulders: four change, four corners.)
	local c3 = ctx({ [3] = OLD_SHOULDERS })
	local sh = Looks.Graph(explain(NEW_SHOULDERS, c3), c3)
	T.eq(#sh, 4, "the shoulders: four corners")
	meaningful(sh, W, "shoulders")
end)

T.case("the Status bars: the bigger of now and new fills the bar; what stays, then the gain or the loss", function()
	local p = Looks.BarParts(1, 0)
	T.eq(p.keep, 0, "1 -> 0: nothing stays"); T.eq(p.from, 0, "the loss from the start"); T.eq(p.to, 1, "over the whole of what was 1")
	T.eq(p.tone, "BAD", "in BAD")
	p = Looks.BarParts(2, 6)
	T.near(p.keep, 1 / 3, "2 -> 6: a third stays"); T.near(p.from, 1 / 3, "the gain from there"); T.eq(p.to, 1, "to the end")
	T.eq(p.tone, "GOOD", "in GOOD")
	p = Looks.BarParts(3, 1)
	T.near(p.keep, 1 / 3, "3 -> 1: a third stays"); T.eq(p.to, 1, "the loss up to what was 3"); T.eq(p.tone, "BAD", "BAD")
	p = Looks.BarParts(0, 0)
	T.eq(p.tone, nil, "0 -> 0: nothing to show")
end)

-- =============================================================================================
-- Drawn in the Advisor's own window
-- =============================================================================================
local view, panel
local function frames()
	for _, fr in ipairs(w.frames_) do
		if fr.name == "GloweyGearAdvisor" then panel = fr end
		if fr.name == "GloweyGearAdvisorView" then view = fr end
	end
end
local otherWho = false
local function open(worn, bag, who)
	reset()
	w.DUI.Char = nil
	rawset(_G, "CharacterFrame", false)
	WORLD.class, WORLD.level = who and who.class or "WARRIOR", who and who.level or 60
	WORLD.trees = who and who.trees or { { name = "Arms", spent = 0 }, { name = "Fury", spent = 31 }, { name = "Protection", spent = 0 } }
	w.set("advisorTab", false)
	WORLD.worn = worn
	WORLD.bags = { bag }
	-- (Another character, or back from one: its class, level and spec read again, as at a level-up.)
	if who or otherWho then w.fire("PLAYER_LEVEL_UP") end
	otherWho = who ~= nil
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	Advisor.Open({ key = Stats.Key(bag), kind = "bags" })
	w.frames(3)
	frames()
end
-- Every text Looks drew is inside the detail's width (a wrapped one in its width, a plain one as
-- long as its words).
local function inside(label)
	local dw = view.detailChild.width
	local worst = 0
	for kind, list in pairs(Looks.D.pool) do
		if kind:find("^text") then
			for _, t in ipairs(list) do
				local p = t.points[1]
				if t.shown and p and type(p[4]) == "number" then
					local wide = (t.wrap and (t.width or 0) > 0) and t.width or #(t.words or "") * 6
					worst = math.max(worst, p[4] + wide)
				end
			end
		end
	end
	T.check(worst <= dw + 0.5, label .. ": every text inside the " .. dw .. " px detail (furthest " .. worst .. ")")
end
local function shownText(text)
	for kind, list in pairs(Looks.D.pool) do
		if kind:find("^text") then
			for _, t in ipairs(list) do if t.shown and t.words == text then return t end end
		end
	end
	return nil
end

T.case("Advisor Look: a dropdown on the Gear Advice page, Trading Cards by default", function()
	T.eq(NS.DEFAULTS.advisorLook, "cards", "Trading Cards by default")
	local found
	for _, g in ipairs(NS.OptionsPages[1].groups) do
		for _, item in ipairs(g.items) do if item.key == "advisorLook" then found = item end end
	end
	T.check(found and found.type == "dropdown" and found.label == "Advisor Look", "a dropdown named Advisor Look")
	T.eq(table.concat(found.order, ","), "cards,chips,rpg", "its three choices in order")
	T.eq(found.values.cards, "Trading Cards", "Trading Cards"); T.eq(found.values.chips, "Stat Chips", "Stat Chips")
	T.eq(found.values.rpg, "Classic RPG", "Classic RPG"); T.eq(found.values.full, nil, "no Full Details: that is Stats for Nerds now")
	T.eq(found.hidden, nil, "never hidden"); T.check(#found.desc > 20, "with a description")
end)

T.case("Trading Cards: the shoulders, side by side, the winner marked and the one replaced dimmed", function()
	w.set("advisorLook", nil)
	open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
	T.eq(Advisor.S.mode, "free", "in its own window")
	T.eq(Advisor.Look(), "cards", "no setting: Trading Cards")
	T.eq(Advisor.S.shown, "cards", "drawn as cards")
	local s = Looks.shown
	T.eq(s.look, "cards", "the cards look"); T.eq(s.layout, "across", "two cards side by side at the window's width")
	T.eq(table.concat(s.stats, ","), "STR,ARMOR,AGI,INT", "the stats, gains first")
	T.eq(s.colors.STR, Looks.STAT_COLOR.STR, "Strength's color"); T.eq(s.colors.INT, "OFF", "the useless one dim")
	T.eq(s.winner, "new", "the pick wins"); T.check(s.ribbon and s.ribbon:find("Better"), "with a ribbon")
	T.eq(s.dimmed, true, "the one replaced is dimmed"); T.eq(s.vs, "VS", "VS between")
	T.eq(s.buttons, 1, "from the bags: Stats for Nerds only (nothing to search for)")
	T.check(shownText("Elite Shoulders wins"), "the headline shows")
	T.check(shownText("Fortified Spaulders"), "your shoulders' card"); T.check(shownText("Gear Score"), "with a Gear Score")
	T.check(used.Chip > 0, "the change chips are Daylight UI's chips (API.Chip)")
	T.check(used.PaintAccent > 0, "the ribbon and VS in the accent (API.PaintAccent)")
	T.check(used.Rule > 0, "rules between the rows (API.Rule)")
	T.check(view.detailChild.width > 300, "the detail is " .. view.detailChild.width .. " px")
	inside("cards, across")
	-- (Narrower: the cards go top and bottom.)
	panel.width = 560
	Advisor.Paint()
	T.eq(Looks.shown.layout, "stacked", "narrower: stacked")
	inside("cards, stacked at " .. view.detailChild.width)
	panel.width = 720
	Advisor.Paint()
end)

T.case("Stats for Nerds: the full details of the same pick, and back", function()
	T.eq(Advisor.S.shown, "cards", "cards first")
	T.eq(Advisor.MathAvailable(), true, "the math can be shown")
	Advisor.ShowMath(true)
	T.eq(Advisor.S.shown, "full", "Stats for Nerds: the full details")
	T.eq(Looks.shown, nil, "the look is put away")
	local heading
	for _, list in pairs(Advisor.Texts) do
		for _, t in ipairs(list) do if t.shown and t.words == "What It Changes" then heading = t end end
	end
	T.check(heading, "the stat table's heading shows")
	T.check(view.back and view.back.shown and view.back.text.words == "Back to Trading Cards", "with Back to Trading Cards at the top")
	view.back.scripts.OnClick(view.back)
	T.eq(Advisor.S.shown, "cards", "back to the cards"); T.eq(view.back.shown, false, "and Back is gone")
	-- (Stats for Nerds is for the pick it was asked on: another pick shows its look.)
	Advisor.ShowMath(true)
	Advisor.S.shownId = nil
	Advisor.Paint()
	T.eq(Advisor.S.shown, "cards", "a pick shown afresh starts on its look")
end)

T.case("each look: the shoulders, the pair, the empty slot", function()
	local cases = {
		{ "shoulders", { [3] = OLD_SHOULDERS }, NEW_SHOULDERS },
		{ "pair", { [16] = SABRE, [17] = HAMMER }, AXE },
		{ "empty", { [5] = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 3 } }) }, HOOD },
	}
	for _, look in ipairs({ "cards", "chips", "rpg" }) do
		w.set("advisorLook", look)
		for _, c in ipairs(cases) do
			local at = look .. ", " .. c[1]
			open(c[2], c[3])
			T.eq(Advisor.S.sel, "bags:" .. Stats.Key(c[3]), at .. ": the pick shown")
			T.eq(Advisor.S.shown, look, at .. ": drawn in that look")
			local s = Looks.shown
			T.check(s and s.look == look, at .. ": Looks drew it")
			T.eq(s.winner, "new", at .. ": the pick wins")
			T.eq(s.buttons, 1, at .. ": Stats for Nerds")
			if look == "rpg" and not s.model.sheetSay then
				-- (Lines from the stats would only repeat the Status rows: none.)
				T.check(s.head and s.say and #s.say == 0, at .. ": a headline, and no line repeating Status")
				-- (What is left, headline, price and buttons, starts one GAP under the panels: no blank band, no overlap.)
				local low = 0
				for _, p in ipairs(s.panels or {}) do low = math.max(low, p.y + p.h) end
				T.eq(s.verdictBox and s.verdictBox.y, low + 8, at .. ": the verdict right under the panels")
				T.eq(s.verdictBox and s.verdictBox.h, 12 + 13 + 6 + 6 + 26 + 12, at .. ": headline, price beside it, the button; nothing between")
			else
				T.check(s.head and s.say and #s.say >= 1 and #s.say <= 2, at .. ": a headline and one or two lines")
			end
			inside(at)
			if c[1] == "pair" then
				if look == "cards" then T.eq(s.minis, 2, at .. ": the pair as two small cards") end
				T.check(not s.dimmed or look ~= "rpg", at .. ": fine")
			elseif c[1] == "empty" then
				if look ~= "rpg" then T.eq(s.emptyCard, "Empty Head Slot", at .. ": the empty slot's card") end
				T.eq(s.ribbon, look ~= "rpg" and "Fills a Slot" or nil, at .. ": Fills a Slot")
			else
				T.eq(s.dimmed, look ~= "rpg" and true or nil, at .. ": yours dimmed")
			end
			if look == "chips" then
				T.check(#s.chips >= 1 and #s.chips <= 5, at .. ": one to five chips")
				T.check(s.colors[s.chips[1]] == Looks.STAT_COLOR[s.chips[1]], at .. ": each chip in its stat's color")
			elseif look == "rpg" then
				T.check(#s.status >= 1, at .. ": Status rows")
				local titles = {}
				for _, p in ipairs(s.panels) do titles[#titles + 1] = p.title end
				table.sort(titles)
				T.eq(table.concat(titles, ","), "Equip,Stat Graph,Status", at .. ": three panels, no Power")
				local toned = 0
				for _, stat in ipairs(s.status) do if s.bars[stat] and s.bars[stat].tone then toned = toned + 1 end end
				T.eq(toned, #s.status, at .. ": each row's change on its bar in GOOD or BAD")
				T.check(s.graph.axes >= 3 and s.graph.axes <= 8, at .. ": three to eight corners (" .. s.graph.axes .. ")")
				T.eq(s.graph.fills, s.graph.axes, at .. ": the new shape filled, a wedge for each corner")
				T.check(s.graph.lines >= 20, at .. ": rings, spokes, outlines and the dashed now (" .. s.graph.lines .. " lines)")
				local l = Looks.D.pool.line and Looks.D.pool.line[1]
				T.check(lines > 0 and l and l.from and l.to, at .. ": drawn with Line regions (" .. lines .. " made)")
			end
		end
	end
	T.check(used.ProgressBar > 0, "the Status bars are Daylight UI's progress pills (API.ProgressBar)")
	-- (The bar's fill takes the stat's color.)
	local bar = Looks.D.pool.bar and Looks.D.pool.bar[1]
	T.check(bar and bar.fill.color and bar.fill.color[1] > 0, "a Status bar in its stat's color")
	w.set("advisorLook", nil)
end)

-- Every shown piece of a pool.
local function pool(kind)
	local out = {}
	for _, r in ipairs(Looks.D.pool[kind] or {}) do if r.shown then out[#out + 1] = r end end
	return out
end
local function same(c, want, label)
	T.check(c and want and math.abs(c.r - want[1]) < 1e-6 and math.abs(c.g - want[2]) < 1e-6 and math.abs(c.b - want[3]) < 1e-6,
		label .. " (" .. (c and ("%.2f %.2f %.2f"):format(c.r, c.g, c.b) or "none") .. ")")
end
local MAGE18 = { class = "MAGE", level = 18,
	trees = { { name = "Arcane", spent = 0 }, { name = "Fire", spent = 0 }, { name = "Frost", spent = 10 } } }

T.case("Classic RPG's Stat Graph: a gem in the stats' colors, now outlined, no loss shading, the changes marked under the names", function()
	w.set("advisorLook", "rpg")
	open({ [9] = WINDSONG }, GREENWEAVE, MAGE18)
	T.eq(Advisor.S.shown, "rpg", "the Frost mage's bracers in Classic RPG")
	local g = Looks.shown.graph
	T.eq(g.axes, 4, "the four stats that change")
	local has = {}
	for _, stat in ipairs(g.stats) do has[stat] = true end
	T.check(has.STA and has.SPI and has.SPELL_DMG, "Stamina, Spirit and Spell Damage")
	T.check(not has.SPELL_DMG_FIRE and not has.SPELL_DMG_ARCANE, "no Fire or Arcane Damage: nobody has any")
	-- (The wedges: one per corner, each from its stat's color to the next's, about 0.45: light enough
	-- for the now outline to read.)
	T.eq(g.mode, "fill", "filled")
	local wedges = pool("wedge")
	T.eq(#wedges, g.axes, "a wedge for each corner")
	for i, t in ipairs(wedges) do
		local from, to = g.stats[i], g.stats[i % g.axes + 1]
		T.eq(t.grad and t.grad.o, "HORIZONTAL", "wedge " .. i .. ": a horizontal gradient")
		same(t.grad and t.grad.lo, Looks.STAT_COLOR[from], "wedge " .. i .. ": its left edge in " .. from .. "'s color")
		same(t.grad and t.grad.hi, Looks.STAT_COLOR[to], "wedge " .. i .. ": its right edge in " .. to .. "'s color")
		T.check(t.grad and math.abs(t.grad.lo.a - 0.45) < 0.03, "wedge " .. i .. ": about 0.45 alpha")
		T.eq(g.wedges[i].from, from, "the wedge's stats, in order")
	end
	local depth = pool("wedgedepth")
	T.eq(#depth, g.axes, "a depth wedge over each")
	T.check(depth[1] and depth[1].grad and depth[1].grad.o == "VERTICAL" and depth[1].grad.hi.a >= 0.4 and depth[1].grad.lo.a == 0,
		"dark at the middle, clear at the rim")
	T.check(depth[1] and wedges[1] and depth[1].sub > wedges[1].sub, "over the color")
	-- (No loss shading: a loss is the dent inside the now outline, its red dot and its label.)
	T.eq(#pool("lossshade"), 0, "no loss-shading wedges")
	T.eq(g.losses, nil, "nothing shaded")
	-- (Now: a dashed 2 px outline in the VALUE ink at about 0.8, above the rings and the rim.)
	T.eq(g.outline, "dashed", "now: dashed")
	local nowLines, ringSub = 0, nil
	for _, l in ipairs(pool("line")) do
		if l.sub == 4 and l.thick == 2 and l.color and l.color[1] == 1 and l.color[2] == 1 and math.abs(l.color[4] - 0.8) < 0.06 then
			nowLines = nowLines + 1
		end
		if l.color and l.color[1] == 0.5 then ringSub = l.sub end
	end
	T.check(nowLines >= g.axes, "the now outline, dashed, over the rings and the rim (" .. nowLines .. " dashes)")
	T.eq(ringSub, 0, "rings and spokes under it")
	-- (Dots on the corners, and "+3" / "-1" on a line under each name, smaller, in GOOD or BAD.)
	local marks = {}
	for _, mk in ipairs(g.marks) do marks[mk.stat] = mk end
	T.eq(marks.STA and marks.STA.text, "+3", "Stamina +3")
	T.check(marks.STA and marks.STA.color[1] == 0 and marks.STA.color[2] == 1, "a gain's mark in GOOD")
	T.eq(marks.SPELL_DMG and marks.SPELL_DMG.text, "-1", "Spell Damage -1")
	T.check(marks.SPELL_DMG and marks.SPELL_DMG.color[1] == 1 and marks.SPELL_DMG.color[2] == 0, "a loss's mark in BAD")
	T.check(shownText("+3") and shownText("-1"), "the changes written")
	for _, mk in ipairs(g.marks) do
		T.check(mk.y >= mk.nameY + 13, mk.stat .. ": the change on the line under the name (" .. mk.y .. " vs " .. mk.nameY .. ")")
		T.check(math.abs((mk.x + mk.w / 2) - (mk.nameX + mk.nameW / 2)) <= 1, mk.stat .. ": centered under it")
	end
	local plus = shownText("+3")
	T.check(plus and Looks.D.pool["text.tiny"] and (function()
		for _, t in ipairs(Looks.D.pool["text.tiny"]) do if t == plus then return true end end
	end)(), "the change smaller than the name (tiny)")
	local dots, changed = pool("dot"), 0
	for _, stat in ipairs(g.stats) do if marks[stat] then changed = changed + 1 end end
	T.eq(#dots, changed, "a dot on each corner that changes")
	T.check(dots[1] and dots[1].layer == "OVERLAY", "over everything")
	-- (The key: Now an outline, New a gradient swatch.)
	T.eq(Looks.shown.legend.new, "gradient", "New: a swatch of the gem's colors")
	T.check(pool("swatch")[1] and pool("swatch")[1].grad, "shaded")
	inside("rpg, Frost mage")
	-- (No SetGradient on this client: outlines alone, the new one in the stats' colors.)
	SHADE.off = true
	for _, list in pairs(Looks.D.pool) do for _, t in ipairs(list) do if t.layer then t.SetGradient = false end end end
	Advisor.Paint()
	g = Looks.shown.graph
	T.eq(g.mode, "outline", "no gradients: outlines only")
	T.eq(#pool("wedge"), 0, "no wedges"); T.eq(#pool("lossshade"), 0, "no shades"); T.eq(g.fills, 0, "nothing filled")
	local colored = {}
	for _, l in ipairs(pool("line")) do
		for _, stat in ipairs(g.stats) do
			local c = Looks.STAT_COLOR[stat]
			if l.thick == 2 and l.color and c and l.color[1] == c[1] and l.color[2] == c[2] and l.color[3] == c[3] then colored[stat] = true end
		end
	end
	for _, stat in ipairs(g.stats) do T.check(colored[stat], "the new outline in " .. stat .. "'s color") end
	T.eq(Looks.shown.legend.new, "swatch", "New: a plain swatch")
	SHADE.off = false
	for _, list in pairs(Looks.D.pool) do for _, t in ipairs(list) do if t.layer then t.SetGradient = SHADE.record end end end
	w.set("advisorLook", nil)
end)

T.case("Classic RPG's Status bars: SP 1 -> 0 is an empty bar with a thin half-alpha red strip over what was 1", function()
	w.set("advisorLook", "rpg")
	open({ [9] = WINDSONG }, GREENWEAVE, MAGE18)
	local bars = Looks.shown.bars
	local sp = bars.SPELL_DMG or bars.HEAL
	T.check(sp, "a bar for what is given up")
	if sp then
		T.eq(sp.keep, 0, "nothing stays"); T.eq(sp.tone, "BAD", "the loss in BAD")
		T.eq(sp.segX, 0, "from the start"); T.eq(sp.segW, sp.width, "over the whole of what was 1: its true length")
		T.check((sp.segH or 99) < sp.h, "a thin strip (" .. tostring(sp.segH) .. " of " .. tostring(sp.h) .. " px)")
		T.eq(sp.segA, 0.5, "at half alpha, so a loss reads small")
	end
	local sta = bars.STA or bars.SPI
	T.check(sta and sta.tone == "GOOD" and sta.segX == 0 and sta.segW == sta.width, "0 -> 3: all of it a gain, in GOOD")
	T.check(sta and sta.segH == sta.h and sta.segA == 1, "a gain the bar's full height, solid")
	for stat, b in pairs(bars) do
		T.check(b.width <= (Looks.BAR_W or 0) and b.width >= 40, stat .. ": a short bar (" .. b.width .. " px)")
	end
	-- (The shoulders: Strength 2 -> 6, a third in Strength's color, the rest GOOD.)
	open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
	local str = Looks.shown.bars.STR
	T.near(str.keep, 1 / 3, "Strength: a third stays"); T.eq(str.tone, "GOOD", "the gain in GOOD")
	T.eq(str.segX + str.segW, str.width, "up to the end")
	local agi = Looks.shown.bars.AGI
	T.check(agi and agi.tone == "BAD" and agi.segX == 0 and agi.segW == agi.width and agi.segA == 0.5,
		"Agility 3 -> 0: the thin half-alpha strip, all of it")
	local first = Looks.D.pool.bar[1]
	T.near(first.value, Looks.shown.bars[Looks.shown.status[1]].keep, "the bar's own fill is what stays")
	w.set("advisorLook", nil)
end)

-- The user's case (2026-12-01, in game): a mage, Sash of Sorrow (Intellect 1) worn, Lesser Belt of
-- the Spire (Stamina 4, Spirit 3, 8 more Armor) in the bags.
local SASH = gear({ name = "Sash of Sorrow", equipLoc = "INVTYPE_WAIST", subclassID = 1,
	raw = { ITEM_MOD_INTELLECT_SHORT = 1, RESISTANCE0_NAME = 10 } })
local BELT = gear({ name = "Lesser Belt of the Spire", equipLoc = "INVTYPE_WAIST", subclassID = 1,
	raw = { ITEM_MOD_STAMINA_SHORT = 4, ITEM_MOD_SPIRIT_SHORT = 3, RESISTANCE0_NAME = 18 } })

local function overlap(a, b)
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
local function inBox(px, py, b, pad)
	return px >= b.x - pad and px <= b.x + b.w + pad and py >= b.y - pad and py <= b.y + b.h + pad
end
-- Classic RPG's layout: the panels and the verdict inside the detail and apart; the Equip line, the
-- Status bars and the graph's labels inside their panels; no label touching the graph's rim (the
-- shape is inside it) or another label.
local function layout(label)
	local s, dw = Looks.shown, view.detailChild.width
	local P = {}
	for _, p in ipairs(s.panels or {}) do P[p.title] = p end
	T.check(P.Equip and P.Status and P["Stat Graph"] and s.verdictBox, label .. ": Equip, Status, Stat Graph and the verdict placed")
	if not (P.Equip and P.Status and P["Stat Graph"] and s.verdictBox) then return end
	local list = { P.Equip, P.Status, P["Stat Graph"], s.verdictBox }
	for i, a in ipairs(list) do
		T.check(a.x >= 0 and a.y >= 0 and a.x + a.w <= dw + 0.5, label .. ": box " .. i .. " inside the " .. dw .. " px detail")
		for j = i + 1, #list do T.check(not overlap(a, list[j]), label .. ": boxes " .. i .. " and " .. j .. " apart") end
	end
	local e = s.equip
	T.check(e.right <= P.Equip.x + P.Equip.w - 10 and e.y + 13 <= P.Equip.y + P.Equip.h, label .. ": the Equip line inside its panel")
	for stat, b in pairs(s.bars) do
		T.check(b.x >= P.Status.x and b.x + b.width <= P.Status.x + P.Status.w - 10 and b.y + b.h <= P.Status.y + P.Status.h,
			label .. ": " .. stat .. "'s bar inside Status")
	end
	local g, G = s.graph, P["Stat Graph"]
	for i, box in ipairs(g.labels) do
		local stat = g.stats[i]
		T.check(box.x >= G.x + 2 and box.x + box.w <= G.x + G.w - 2 and box.y >= G.y + 20 and box.y + box.h <= s.legend.y,
			label .. ": " .. stat .. "'s label inside the graph panel, above the key")
		local touch = false
		for k = 1, #g.rim do
			local a, b = g.rim[k], g.rim[k % #g.rim + 1]
			for t = 0, 1, 1 / 64 do
				if inBox(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, box, 2) then touch = true end
			end
		end
		T.check(not touch, label .. ": " .. stat .. "'s label clear of the shape")
		for j = i + 1, #g.labels do T.check(not overlap(box, g.labels[j]), label .. ": " .. stat .. "'s label apart from " .. g.stats[j] .. "'s") end
	end
end

T.case("Classic RPG, calmer: one Status panel with every change incl. Armor, Equip on one line, a graph of the changes only", function()
	w.set("advisorLook", "rpg")
	for _, width in ipairs({ 720, 900, 560 }) do
		local at = tostring(width)
		open({ [6] = SASH }, BELT, MAGE18)
		panel.width = width
		Advisor.Paint()
		local s = Looks.shown
		T.eq(Advisor.S.shown, "rpg", at .. ": Classic RPG")
		T.eq(s.layout, width >= 720 and "two" or "one", at .. ": " .. (width >= 720 and "two columns" or "stacked"))
		-- (One Status panel; no Power panel.)
		local titles = {}
		for _, p in ipairs(s.panels or {}) do titles[#titles + 1] = p.title end
		table.sort(titles)
		T.eq(table.concat(titles, ","), "Equip,Stat Graph,Status", at .. ": Equip, Status and the Stat Graph, no Power")
		T.check(not shownText("Power"), at .. ": no Power title")
		-- (Every changed stat, Armor too, in the graph's order; the graph only those.)
		T.eq(table.concat(s.status, ","), "STA,ARMOR,INT,SPI", at .. ": a row for each change, Armor included, in the graph's order")
		T.eq(table.concat(s.graph.stats, ","), table.concat(s.status, ","), at .. ": the graph's corners are the same stats")
		for _, stat in ipairs(s.graph.stats) do T.check(stat ~= "MH_DPS" and stat ~= "RANGED_DPS", at .. ": no DPS corner") end
		T.eq(#pool("lossshade"), 0, at .. ": no loss shading")
		T.check(shownText("ARM") and shownText("10") and shownText("18"), at .. ": ARM 10 -> 18 in Status")
		local int = s.bars.INT
		T.check(int and int.tone == "BAD" and int.keep == 0 and int.segW == int.width and int.segA == 0.5,
			at .. ": INT 1 -> 0: an empty bar, a thin half-alpha strip of its true length")
		-- (Equip: one line, no Now / New labels, both names in their quality's color.)
		local e = s.equip
		T.check(e, at .. ": the Equip line")
		if e then
			T.eq(e.full[1], "Sash of Sorrow", at .. ": yours, in full in the tooltip")
			T.eq(e.full[2], "Lesser Belt of the Spire", at .. ": the pick, in full in the tooltip")
			local nowT, newT = shownText(e.now), shownText(e.new)
			T.check(nowT and newT and nowT.points[1][5] == newT.points[1][5], at .. ": both names on one line")
			T.check(e.newX > e.arrowX and e.arrowX > e.x, at .. ": yours, the arrow, the pick")
			if e.cut then
				T.check(e.now:find("%.%.%.$") or e.new:find("%.%.%.$"), at .. ": a cut name ends in ...")
				local P = {}
				for _, p in ipairs(s.panels) do P[p.title] = p end
				T.check((#e.full[1] + #e.full[2]) * 6 > P.Equip.w - 50, at .. ": cut only when both don't fit")
			else
				T.eq(e.now .. "|" .. e.new, e.full[1] .. "|" .. e.full[2], at .. ": whole names when they fit")
			end
			T.check(e.hover.tipLines[1]:find("Sash of Sorrow", 1, true) and e.hover.tipLines[2]:find("Lesser Belt of the Spire", 1, true),
				at .. ": the full names on hover")
			e.hover.scripts.OnEnter(e.hover)
			e.hover.scripts.OnLeave(e.hover)
		end
		local P = {}
		for _, p in ipairs(s.panels or {}) do P[p.title] = p end
		for kind, list in pairs(Looks.D.pool) do
			if kind:find("^text") and P.Equip then
				for _, t in ipairs(list) do
					local y = t.shown and t.points[1] and -t.points[1][5]
					if y and y >= P.Equip.y and y < P.Equip.y + P.Equip.h then
						T.check(t.words ~= "Now" and t.words ~= "New", at .. ": no Now / New label in Equip")
					end
				end
			end
		end
		layout(at)
		inside(at)
	end
	-- (An empty slot: "Empty Head Slot" -> the hood.)
	panel.width = 720
	open({ [5] = gear({ raw = { ITEM_MOD_STRENGTH_SHORT = 3 } }) }, HOOD)
	T.eq(Looks.shown.equip and Looks.shown.equip.full[1], "Empty Head Slot", "an empty slot: Empty Head Slot")
	T.eq(Looks.shown.equip and Looks.shown.equip.full[2], "Azure Silk Hood", "-> the hood")
	layout("empty")
	-- (Stacked, a name too long for the line: cut with "...", the whole of it on hover.)
	local LONG = gear({ name = "Exceptionally Long Lesser Belt of the Spire of the Whale", equipLoc = "INVTYPE_WAIST", subclassID = 1,
		raw = { ITEM_MOD_STAMINA_SHORT = 4, ITEM_MOD_SPIRIT_SHORT = 3, RESISTANCE0_NAME = 18 } })
	open({ [6] = SASH }, LONG, MAGE18)
	panel.width = 560
	Advisor.Paint()
	local e = Looks.shown.equip
	T.eq(e and e.cut, true, "a long name: cut")
	T.eq(e and e.now, "Sash of Sorrow", "the short one whole")
	T.check(e and e.new:find("%.%.%.$") and #e.new < #e.full[2], "the long one ends in ... (" .. tostring(e and e.new) .. ")")
	T.check(e and e.hover.tipLines[2]:find(e.full[2], 1, true), "its whole name on hover")
	layout("long name, 560")
	inside("long name, 560")
	-- (Wider: whole names.)
	open({ [6] = SASH }, BELT, MAGE18)
	panel.width = 1400
	Advisor.Paint()
	T.eq(Looks.shown.equip and Looks.shown.equip.cut, false, "wide: nothing cut")
	T.eq(Looks.shown.equip and Looks.shown.equip.now, "Sash of Sorrow", "the whole name")
	layout("1400")
	panel.width = 720
	w.set("advisorLook", nil)
end)

T.case("Classic RPG's graph grows with the room: bigger than before at the window's width and stacked", function()
	w.set("advisorLook", "rpg")
	-- (Before: R = min(column - 40, 200) / 2 - 16: 65 px at 720, 84 stacked at 560.)
	for _, c in ipairs({ { 720, 65 }, { 560, 84 } }) do
		open({ [6] = SASH }, BELT, MAGE18)
		panel.width = c[1]
		Advisor.Paint()
		local R = Looks.shown.graph.R or 0
		T.check(R > c[2], c[1] .. ": radius " .. R .. " > " .. c[2])
	end
	panel.width = 720
	w.set("advisorLook", nil)
end)

T.case("Trading Cards: the winner's ribbon stays inside the card and the detail", function()
	w.set("advisorLook", "cards")
	for _, width in ipairs({ 720, 560 }) do
		open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
		panel.width = width
		Advisor.Paint()
		local b = Looks.shown.ribbonBox
		T.check(b, width .. ": a ribbon")
		if b then
			T.check(b.x >= b.cardX and b.x + b.w <= b.cardX + b.cardW,
				width .. ": inside the card (" .. b.x + b.w .. " <= " .. b.cardX + b.cardW .. ")")
			T.check(b.x + b.w <= view.detailChild.width, width .. ": inside the detail")
			T.check(b.y >= 0, width .. ": not above the detail's top")
			T.check(b.y + b.h <= b.cardTop, width .. ": above the card's top line, never across it (" .. b.y + b.h .. " <= " .. b.cardTop .. ")")
		end
	end
	panel.width = 720
	w.set("advisorLook", nil)
end)

-- A long source label (a translation: "Recompensa de mision", "Recompense de quete") and the
-- badge are wider than the pick's card together: the badge takes a row of its own above the
-- label, never over it (seen measured in French, Spanish, Russian with Daylight UI's fonts).
local function overlaps(a, b) return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h end
T.case("Trading Cards: the winner's badge never covers the pick's label", function()
	w.set("advisorLook", "cards")
	local L, was = NS.L, rawget(NS.L, "In Bags")
	for _, label in ipairs({ "In Bags", "A Source Label Long Enough To Meet It" }) do
		rawset(L, "In Bags", label)
		for _, width in ipairs({ 720, 560 }) do
			open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
			panel.width = width
			Advisor.Paint()
			local b = Looks.shown.ribbonBox
			local at = width .. ", " .. label
			T.check(b and b.label, at .. ": a badge and its label")
			if b and b.label then
				T.check(not overlaps(b, b.label), at .. ": the badge clear of the label (" .. b.label.x + b.label.w .. " / " .. b.x .. ")")
				T.check(b.x >= b.cardX and b.x + b.w <= b.cardX + b.cardW, at .. ": inside the card")
				T.check(b.y + b.h <= b.cardTop and b.label.y + b.label.h <= b.cardTop, at .. ": both above the card's top line")
				if label == "In Bags" then T.eq(b.stacked, false, at .. ": one row when they fit") end
			end
		end
	end
	rawset(L, "In Bags", was)
	panel.width = 720
	w.set("advisorLook", nil)
end)

T.case("Stat Chips: the price once, on the verdict's line", function()
	w.set("advisorLook", "chips")
	for _, width in ipairs({ 720, 560 }) do
		open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
		panel.width = width
		Advisor.Paint()
		local price, n = Looks.shown.model.price, 0
		for kind, list in pairs(Looks.D.pool) do
			if kind:find("^text") then
				for _, t in ipairs(list) do if t.shown and t.words == price then n = n + 1 end end
			end
		end
		T.eq(n, 1, width .. ": " .. price .. " once")
	end
	panel.width = 720
	w.set("advisorLook", nil)
end)

T.case("Prices Outdated: a line above the list in the warning ink, covering no row, in every look", function()
	local Window = NS.Window
	local picks, age = Window.Picks, NS.Market.Age
	NS.Market.Age = function() return 30 * 3600 end
	for _, look in ipairs({ "cards", "chips", "rpg" }) do
		w.set("advisorLook", look)
		open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
		local rec = Stats.Of(NEW_SHOULDERS)
		Window.Picks = function() return { groups = { SHOULDER = { { key = rec.key, link = NEW_SHOULDERS, name = rec.name,
			quality = rec.quality, gain = 3, pct = 20, price = 10500 } } } } end
		WORLD.bags = {}
		w.fire("BAG_UPDATE_DELAYED"); w.advance(0.4)
		Advisor.Open({ group = "SHOULDER", key = Stats.Key(NEW_SHOULDERS), kind = "sale" })
		w.frames(2)
		T.eq(Advisor.S.sel, "sale:" .. Stats.Key(NEW_SHOULDERS), look .. ": the one for sale")
		local note = view.staleNote
		T.check(note and note.shown, look .. ": the note shows")
		T.check(note and note.words and note.words:find("Prices Outdated", 1, true) and note.words:find("Scan the Auction House again", 1, true),
			look .. ": Prices Outdated, and what to do")
		T.check(note and note.color and note.color[1] == 1 and note.color[2] == 0.8, look .. ": in the warning ink")
		T.check(not (view.list.outdatedOver and view.list.outdatedOver.shown), look .. ": nothing laid over the list")
		if note and note.points[1] then
			local noteTop, listTop = -note.points[1][5], -view.list.points[1][5]
			T.check(listTop >= noteTop + 13, look .. ": the list starts under the note (" .. listTop .. " >= " .. noteTop + 13 .. ")")
			T.eq(-view.detail.points[1][5], noteTop, look .. ": the detail stays where it was")
		end
	end
	-- (A fresh list: no note.)
	NS.Market.Age = function() return 60 end
	Advisor.Paint()
	T.check(view.staleNote and view.staleNote.shown == false, "a fresh list: no note")
	Window.Picks, NS.Market.Age = picks, age
	WORLD.bags = {}
	w.set("advisorLook", nil)
end)

T.case("no stat that counts changes: the empty line says Custom weights on Custom, the spec otherwise", function()
	local realWho = NS.Who
	NS.Who = function() return { class = "WARRIOR", spec = "CUSTOM", level = 60, weights = {} } end
	T.eq(NS.Looks.NoChange(), "No stat with a Custom weight changes.", "Custom: names Custom weights")
	NS.Who = function() return { class = "WARRIOR", spec = "ARMS", level = 60, weights = {} } end
	T.eq(NS.Looks.NoChange(), "No stat this spec uses changes.", "a spec: the spec's line")
	NS.Who = realWho
end)

T.case("the setting: a saved Full Details reads as Trading Cards; an unknown look too", function()
	w.set("advisorLook", "full")
	open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
	T.eq(Advisor.Look(), "cards", "the old Full Details: Trading Cards")
	T.eq(Advisor.S.shown, "cards", "drawn as cards")
	T.eq(Advisor.MathAvailable(), true, "with Stats for Nerds for every number")
	Advisor.ShowMath(true)
	T.eq(Advisor.S.shown, "full", "Stats for Nerds: the table and the sentences")
	T.check(view.back and view.back.shown and view.back.text.words == "Back to Trading Cards", "and Back to Trading Cards")
	Advisor.ShowMath(false)
	w.set("advisorLook", "something")
	w.frames(2)
	T.eq(Advisor.Look(), "cards", "an unknown look: Trading Cards")
	T.eq(Advisor.S.shown, "cards", "drawn as cards again on the setting's change")
	w.set("advisorLook", nil)
end)

T.case("the controller: X Stats for Nerds, Y Search Auction House, LB / RB the slot's choices", function()
	open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
	local keys = {}
	for _, k in ipairs(panel.padKeys or {}) do keys[k.key] = k end
	T.check(keys.X and keys.Y, "X and Y are the advisor's")
	T.eq(keys.X.label(), "Stats for Nerds", "X: Stats for Nerds")
	T.eq(keys.X.when(), true, "available on a pick")
	keys.X.run()
	T.eq(Advisor.S.shown, "full", "X shows the math"); T.eq(keys.X.label(), "Back", "then X is Back")
	keys.X.run()
	T.eq(Advisor.S.shown, "cards", "and back")
	T.eq(keys.Y.label, "Search Auction House", "Y: Search Auction House")
	T.eq(keys.Y.when(), false, "nothing to search for an item in the bags")
	T.eq(Advisor.Searchable({ kind = "sale", name = "Elite Shoulders", link = NEW_SHOULDERS }), true, "an item for sale can be searched")
	T.eq(Advisor.Searchable({ kind = "set" }), false, "a pair's own pick can't (its hands can, in Upgrades for Sale)")
	local tabs, at = panel.padTabs()
	T.eq(#tabs, 1, "one choice for the shoulders"); T.eq(at, 1, "the one shown")
	T.eq(panel.padTabsLabel, "Choices", "LB / RB: Choices")
	-- (For sale: Upgrades for Sale's pick for the slot and its other choice. LB / RB steps between
	-- them; Search Auction House shows, dimmed away from an Auction House.)
	local other = gear({ name = "Other Shoulders", equipLoc = "INVTYPE_SHOULDER", raw = { ITEM_MOD_STRENGTH_SHORT = 5, RESISTANCE0_NAME = 150 } })
	local Window = NS.Window
	local picks = Window.Picks
	local function row(link, price)
		local rec = Stats.Of(link)
		return { key = rec.key, link = link, name = rec.name, quality = rec.quality, gain = 3, pct = 20, price = price }
	end
	Window.Picks = function() return { groups = { SHOULDER = { row(NEW_SHOULDERS, 10500), row(other, 8000) } } } end
	WORLD.bags = {}
	w.fire("BAG_UPDATE_DELAYED"); w.advance(0.4)
	Advisor.Open({ group = "SHOULDER", key = Stats.Key(NEW_SHOULDERS), kind = "sale" })
	w.frames(2)
	T.eq(Advisor.S.sel, "sale:" .. Stats.Key(NEW_SHOULDERS), "the one for sale shown")
	T.eq(#Advisor.Choices(), 2, "two choices for the slot")
	T.eq(Looks.shown.buttons, 2, "Search Auction House and Stats for Nerds")
	T.eq(keys.Y.when(), false, "Y: nothing to search in away from an Auction House")
	T.eq(Looks.shown.model.price, NS.Money(10500), "its price")
	local was = Advisor.S.sel
	T.eq(Advisor.Step(1), true, "RB steps")
	w.frames(2)
	T.eq(Advisor.S.sel, "sale:" .. Stats.Key(other), "to the other choice")
	tabs, at = panel.padTabs()
	T.eq(#tabs, 2, "two tabs for LB / RB"); T.eq(at, 2, "the second shown")
	tabs[1]:Click()
	w.frames(2)
	T.eq(Advisor.S.sel, was, "a choice's tab goes back to the first")
	Window.Picks = picks
	WORLD.bags = {}
end)

T.case("the look picker in the Advisor's header: a menu with a mouse, the next look on each press otherwise", function()
	w.set("advisorLook", nil)
	open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
	local lb = view.lookButton
	T.check(lb and lb.shown, "the picker shows in the header")
	T.eq(lb.text.words, "Look: Trading Cards", "and names the look")
	-- (No menu: each press is the next look.)
	A.Menu = nil
	lb.scripts.OnClick(lb)
	w.frames(2)
	T.eq(NS.Get("advisorLook"), "chips", "pressed: Stat Chips")
	T.eq(Advisor.S.shown, "chips", "drawn at once"); T.eq(lb.text.words, "Look: Stat Chips", "and the picker says so")
	-- (A menu of the four, with the mouse.)
	local asked
	A.Menu = function(owner, keys, values, current, onPick) asked = { owner = owner, keys = keys, values = values, current = current, pick = onPick } end
	lb.scripts.OnClick(lb)
	T.check(asked and asked.owner == lb, "a menu under the picker")
	T.eq(table.concat(asked.keys, ","), "cards,chips,rpg", "the three looks"); T.eq(asked.current, "chips", "the one on now")
	T.eq(asked.values.rpg, "Classic RPG", "by name")
	asked.pick("rpg")
	w.frames(2)
	T.eq(Advisor.S.shown, "rpg", "picked: Classic RPG")
	T.check(lb.shown, "the picker stays")
	T.eq(Advisor.NextLook(), "cards", "after Classic RPG, round to Trading Cards")
	-- (Stats for Nerds from Classic RPG: Back returns to Classic RPG, the look picked.)
	Advisor.ShowMath(true)
	T.eq(Advisor.S.shown, "full", "Stats for Nerds")
	T.check(view.back and view.back.shown and view.back.text.words == "Back to Classic RPG", "Back to Classic RPG")
	view.back.scripts.OnClick(view.back)
	T.eq(Advisor.S.shown, "rpg", "back on Classic RPG")
	A.Menu = nil
	w.set("advisorLook", nil)
end)

T.case("a look change repaints, and nothing runs while the advisor is shut", function()
	open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
	local before = used.Skin
	w.dui("StyleChanged")
	w.frames(2)
	T.check(used.Skin > before, "StyleChanged: the shells drawn again")
	Advisor.Close()
	T.eq(Advisor.Wants(), false, "shut")
	before = used.Skin
	w.dui("StyleChanged")
	w.frames(2)
	T.eq(used.Skin, before, "shut: nothing drawn")
	w.set("advisorTab", true)
end)

return T.done()
