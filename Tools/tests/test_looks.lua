-- Looks.lua, the Gear Advisor's looks (Trading Cards, Stat Chips, Classic RPG): what each shows (the
-- stats, their order, their colors, the winner, the words), on stand-ins of the three cases the
-- mockups show (shoulders against shoulders, a two-hander against a pair, an empty slot), drawn in
-- the Advisor's own window; Show the Math and the way back; the Advisor Look setting; the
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
	function f:CreateLine()
		lines = lines + 1
		local l = w.widget(self)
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
	T.eq(stats(m.power), "STR,ARMOR,AGI", "three Power bars")
	T.eq(m.cards[4].dim, true, "Intellect is dim")
	T.eq(m.cards[1].color, Looks.STAT_COLOR.STR, "Strength in its color"); T.eq(Looks.STAT_COLOR.STR[2], 0.42, "the mockup's Strength")
	T.eq(m.cards[2].color[1], 0.86, "Armor tan, as Glowey's Essentials has it")
	T.eq(m.cards[3].color[1], 0.8, "Agility green-yellow")
	T.eq(m.cards[3].up, false, "Agility goes down"); T.eq(m.cards[1].up, true, "Strength up")
	T.check(m.ribbon:find("%% Better$") ~= nil, "the winner's ribbon: a percent, Better (" .. m.ribbon .. ")")
	T.eq(m.head, "Elite Shoulders wins", "the headline"); T.eq(m.headTone, "GOOD", "in GOOD")
	T.eq(m.price, NS.Money(10500), "the price")
	T.eq(#m.say, 2, "two lines")
	T.check(m.say[1]:find("^You gain ") and m.say[1]:find("+4 Strength", 1, true), "what you gain, in the stat's words: " .. m.say[1])
	T.check(m.say[1]:find("|cffff6b59", 1, true), "Strength's number in Strength's color")
	T.check(m.say[2]:find("^You give up ") and m.say[2]:find("3 Agility", 1, true), "what you give up: " .. m.say[2])
	T.eq(m.score, Advisor.Points(ex.score), "Gear Score: the pick's points"); T.eq(m.base, Advisor.Points(ex.base), "and yours")
	-- (With the character sheet: the sheet's numbers, in the color of the stat behind them.)
	local said = Looks.Say(ex, { { label = "Attack Power", key = "ap", change = 8, now = 300, with = 308 },
		{ label = "Melee Crit Chance", key = "crit", change = -0.15, pct = true, now = 5, with = 4.85 } })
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
	T.eq(m.head, "Azure Silk Hood fills your empty Head slot", "the headline"); T.eq(m.base, "0", "Gear Score 0 for the empty slot")
	T.eq(m.price, "In Your Bags", "from the bags: no price, where it is")
	T.eq(stats(m.cards), "STA,ARMOR,INT", "the gains, then the stat of no use")
	T.eq(#m.say, 1, "one line: nothing is given up")
end)

T.case("the Stat Graph: six corners, the changes first, as shares of the bigger of now and new", function()
	reset()
	local ex = explain(NEW_SHOULDERS, ctx({ [3] = OLD_SHOULDERS }))
	local axes = Looks.Graph(ex, W)
	T.eq(#axes, 6, "six corners")
	T.eq(axes[1].stat, "STR", "Strength first"); T.eq(axes[1].vNew, 1, "new: all of it"); T.near(axes[1].vNow, 2 / 6, "now: 2 of 6")
	T.eq(axes[3].stat, "AGI", "Agility"); T.eq(axes[3].vNew, 0, "a dent: none on the new one"); T.eq(axes[3].vNow, 1, "all of it now")
	for i = 4, 6 do T.eq(axes[i].vNow + axes[i].vNew, 0, "a weighted stat that doesn't change: at the middle") end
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
local function open(worn, bag)
	reset()
	w.DUI.Char = nil
	rawset(_G, "CharacterFrame", false)
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.trees = { { name = "Arms", spent = 0 }, { name = "Fury", spent = 31 }, { name = "Protection", spent = 0 } }
	w.set("advisorTab", false)
	WORLD.worn = worn
	WORLD.bags = { bag }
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
	T.eq(table.concat(found.order, ","), "cards,chips,rpg,full", "its four choices in order")
	T.eq(found.values.cards, "Trading Cards", "Trading Cards"); T.eq(found.values.chips, "Stat Chips", "Stat Chips")
	T.eq(found.values.rpg, "Classic RPG", "Classic RPG"); T.eq(found.values.full, "Full Details", "Full Details")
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
	T.eq(s.buttons, 1, "from the bags: Show the Math only (nothing to search for)")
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

T.case("Show the Math: the full details of the same pick, and back", function()
	T.eq(Advisor.S.shown, "cards", "cards first")
	T.eq(Advisor.MathAvailable(), true, "the math can be shown")
	Advisor.ShowMath(true)
	T.eq(Advisor.S.shown, "full", "Show the Math: the full details")
	T.eq(Looks.shown, nil, "the look is put away")
	local heading
	for _, list in pairs(Advisor.Texts) do
		for _, t in ipairs(list) do if t.shown and t.words == "What It Changes" then heading = t end end
	end
	T.check(heading, "the stat table's heading shows")
	T.check(view.back and view.back.shown and view.back.text.words == "Back to Trading Cards", "with Back to Trading Cards at the top")
	view.back.scripts.OnClick(view.back)
	T.eq(Advisor.S.shown, "cards", "back to the cards"); T.eq(view.back.shown, false, "and Back is gone")
	-- (Show the Math is for the pick it was asked on: another pick shows its look.)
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
			T.eq(s.buttons, 1, at .. ": Show the Math")
			T.check(s.head and s.say and #s.say >= 1 and #s.say <= 2, at .. ": a headline and one or two lines")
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
				T.check(#s.status >= 1 and #s.status <= 5, at .. ": Status lines")
				T.check(#s.power >= 1 and #s.power <= 3, at .. ": Power bars")
				T.check((s.segments or 0) >= 1, at .. ": each change on a bar in GOOD or BAD")
				T.eq(s.graph.axes, 6, at .. ": a hexagon")
				T.eq(s.graph.fills, 6, at .. ": the new shape filled, six triangles")
				T.check(s.graph.lines >= 30, at .. ": rings, spokes, outlines and the dashed now (" .. s.graph.lines .. " lines)")
				local l = Looks.D.pool.line and Looks.D.pool.line[1]
				T.check(lines > 0 and l and l.from and l.to, at .. ": drawn with Line regions (" .. lines .. " made)")
			end
		end
	end
	T.check(used.ProgressBar > 0, "the Power bars are Daylight UI's progress pills (API.ProgressBar)")
	-- (The bar's fill takes the stat's color.)
	local bar = Looks.D.pool.bar and Looks.D.pool.bar[1]
	T.check(bar and bar.fill.color and bar.fill.color[1] > 0, "a Power bar in its stat's color")
	w.set("advisorLook", nil)
end)

T.case("the setting: Full Details is today's view; an unknown look is Trading Cards", function()
	w.set("advisorLook", "full")
	open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
	T.eq(Advisor.S.shown, "full", "Full Details: the table and the sentences")
	T.eq(Looks.shown, nil, "no look drawn")
	T.eq(Advisor.MathAvailable(), false, "and no Show the Math: it is the math")
	T.check(not (view.back and view.back.shown), "no Back either")
	w.set("advisorLook", "something")
	w.frames(2)
	T.eq(Advisor.Look(), "cards", "an unknown look: Trading Cards")
	T.eq(Advisor.S.shown, "cards", "drawn as cards again on the setting's change")
	w.set("advisorLook", nil)
end)

T.case("the controller: X Show the Math, Y Search Auction House, LB / RB the slot's choices", function()
	open({ [3] = OLD_SHOULDERS }, NEW_SHOULDERS)
	local keys = {}
	for _, k in ipairs(panel.padKeys or {}) do keys[k.key] = k end
	T.check(keys.X and keys.Y, "X and Y are the advisor's")
	T.eq(keys.X.label(), "Show the Math", "X: Show the Math")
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
	T.eq(Looks.shown.buttons, 2, "Search Auction House and Show the Math")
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
	T.eq(table.concat(asked.keys, ","), "cards,chips,rpg,full", "the four looks"); T.eq(asked.current, "chips", "the one on now")
	T.eq(asked.values.rpg, "Classic RPG", "by name")
	asked.pick("rpg")
	w.frames(2)
	T.eq(Advisor.S.shown, "rpg", "picked: Classic RPG")
	-- (Full Details from the picker; Next from there is Trading Cards again.)
	asked.pick("full")
	w.frames(2)
	T.eq(Advisor.S.shown, "full", "Full Details"); T.check(lb.shown, "the picker stays")
	T.eq(Advisor.NextLook(), "cards", "after Full Details, round to Trading Cards")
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
