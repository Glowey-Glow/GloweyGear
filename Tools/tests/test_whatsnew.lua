-- GearGuide.lua's 1.6.0 What's New: its lines, and its tour's steps on the stand-in world. Each
-- step's when() gates as meant (a pick to show or none, a class with an off-hand talent or not),
-- and its open(), target() and close() run without an error and light what they should: the
-- Gear Advisor's look and Look picker on a real pick, Stats for Nerds (and back), the options'
-- Advisor Look row when there is no pick, the Upgrades for Sale rows' Why? button and the money
-- boxes; what a step opened is put back by its close() (or kept for a next step that shows the
-- same). Every L["..."] key GearGuide.lua uses has a line in all six language files.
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
rawset(_G, "INVTYPE_2HWEAPON", "Two-Hand")
rawset(_G, "INVTYPE_WEAPON", "One-Hand")
rawset(_G, "CreateColor", function(r, g, b, a) return { r = r, g = g, b = b, a = a } end)
rawget(_G, "C_AddOns").GetAddOnMetadata = function() return nil end

-- Frames that know their parent and children (Guide.FindText walks GetRegions / GetChildren) and
-- whose IsVisible follows the parent chain.
local function track(f, parent, text)
	f.kids = f.kids or {}
	if parent then
		parent.kids = parent.kids or {}
		parent.kids[#parent.kids + 1] = f
	end
	f.isText = text or nil
	-- (A number for every Get... the stand-in has no answer for: the tour's card measures and places.)
	local mt = getmetatable(f)
	if mt and not mt.numbered then
		local old = mt.__index
		mt.__index = function(t, key)
			if type(key) == "string" and key:match("^Get") then return function() return 0 end end
			if type(old) == "function" then return old(t, key) end
			return old and old[key]
		end
		mt.numbered = true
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
	function f:GetRegions()
		local out = {}
		for _, k in ipairs(self.kids) do if k.isText then out[#out + 1] = k end end
		return unpack(out)
	end
	function f:GetChildren()
		local out = {}
		for _, k in ipairs(self.kids) do if not k.isText then out[#out + 1] = k end end
		return unpack(out)
	end
	return f
end

-- Daylight UI's widgets, on stand-in frames.
local A = w.DUI.API
A.Skin = function() end
A.Text = function(parent)
	local t = track(w.widget(parent), parent, true)
	t.GetStringWidth = function(self) return #(self.words or "") * 6 end
	t.GetStringHeight = function() return 13 end
	t.SetWordWrap = function(self, on) self.wrap = on end
	t.SetTextColor = function(self, r, g, b) self.color = { r, g, b } end
	return t
end
A.Button = function(parent, text)
	local b = track(w.widget(parent), parent)
	b.text = A.Text(b)
	b.text:SetText(text)
	b.FitWidth = function(min) b:SetWidth(math.max(min or 90, #(b.text.words or "") * 6 + 32)) end
	b.SetOff = function(on) b.off = on end
	return b
end
A.Input = function(parent, opts)
	local e = track(w.widget(parent), parent)
	e.HasFocus = function() return false end
	e.hint = A.Text(e)
	e.hint:SetText(opts and opts.hint or "")
	return e
end
A.MainButton = function(b, on) b.main = on end
A.Close = function(parent, onClick)
	local b = track(w.widget(parent), parent)
	b:SetScript("OnClick", onClick)
	return b
end
A.Colors = function() return { TITLE = { 1, 1, 1 }, VALUE = { 1, 1, 1 }, TEXT = { 0.9, 0.9, 0.9 }, LABEL = { 0.8, 0.7, 0.6 },
	GOOD = { 0, 1, 0 }, BAD = { 1, 0, 0 }, OFF = { 0.5, 0.5, 0.5 }, WARN = { 1, 0.8, 0 } } end
A.Accent = function() return 1, 0.82, 0 end
A.Media = function(file) return "media/" .. file end
A.Chip = function(parent)
	local c = track(w.widget(parent), parent)
	c.SetOn = function(on) c.on = on end
	return c
end
A.ProgressBar = function(parent)
	local b = track(w.widget(parent), parent)
	b.fill = w.widget(b)
	b.fill.SetVertexColor = function(self, r, g, bb) self.color = { r, g, bb } end
	b.SetValue = function(self, v) self.value = v end
	return b
end
A.PaintAccent = function() return true end
A.Rule = function(parent) return track(w.widget(parent), parent) end

local makeFrame = CreateFrame
rawset(_G, "CreateFrame", function(kind, name, parent, template)
	local f = track(makeFrame(kind, name, parent, template), parent)
	-- (A named frame is a global, as in the game: GearGuide.lua finds the Advisor's view by name.)
	if name then rawset(_G, name, f) end
	function f:CreateTexture(_, layer, _, sub)
		local t = track(w.widget(self), self)
		t.layer, t.sub = layer, sub
		t.SetColorTexture = function(tex, r, g, b, a) tex.color = { r, g, b, a } end
		t.SetGradient = function() end
		return t
	end
	-- (The tour's light pulses: an animation group of stand-ins.)
	function f:CreateAnimationGroup()
		local g = track(w.widget(self), self)
		g.CreateAnimation = function() return track(w.widget(g), g) end
		return g
	end
	function f:CreateLine()
		local l = track(w.widget(self), self)
		for _, m in ipairs({ "SetThickness", "SetColorTexture", "SetDrawLayer", "SetStartPoint", "SetEndPoint" }) do
			l[m] = function() end
		end
		return l
	end
	return f
end)

w.load("CompareTip.lua")
w.load("Window.lua")
w.load("MyWeights.lua")
w.load("Marks.lua")
w.load("Advisor.lua")
w.load("Looks.lua")
-- The guide: the shared engine, then Gear's side of it (as the .toc has them, after the rest here:
-- GearGuide.lua looks everything of the others' up when a step runs).
local fight = false
rawset(_G, "InCombatLockdown", function() return fight end)
for _, g in ipairs({ "GloweyGuide", "DaylightGuides" }) do if rawget(_G, g) == nil then rawset(_G, g, false) end end
w.load("Libs/GloweyLib/Guide.lua")
w.load("GearGuide.lua")
w.dui("Login")

local Advisor, Guide = NS.Advisor, NS.Guide
local NEWS = NS.GuideNews
-- 1.11.0: Missing Enchants (where it is and that it starts off) and the tooltip fix, no tour.
T.check(type(NEWS) == "table" and NEWS[1] and NEWS[1].version == "1.11.0", "the newest news entry is 1.11.0")
T.check(NEWS[1].tour == nil and type(NEWS[1].lines) == "table" and #NEWS[1].lines == 2, "1.11.0: two lines, no tour")
for i, line in ipairs(NEWS[1].lines) do
	T.check(type(line) == "string" and line ~= "" and not line:find("%%s"), "1.11.0 line " .. i .. " is filled in")
end
T.check(NEWS[1].lines[1]:find("Missing Enchants", 1, true) ~= nil and NEWS[1].lines[1]:find("Gear Advice", 1, true) ~= nil
	and NEWS[1].lines[1]:find("Shows On", 1, true) ~= nil and NEWS[1].lines[1]:find("Off until turned on.", 1, true) ~= nil,
	"1.11.0 names Missing Enchants, where it is, and that it starts off: " .. tostring(NEWS[1].lines[1]))
T.check(NEWS[1].lines[2]:find("Fixed: tooltips no longer stay on ", 1, true) ~= nil
	and NEWS[1].lines[2]:find("Retrieving item information", 1, true) ~= nil, "1.11.0: the tooltip fix: " .. tostring(NEWS[1].lines[2]))
-- 1.10.0: the Best Gear window, with its card as the tour, and the two tooltip fixes.
T.check(type(NEWS) == "table" and NEWS[2] and NEWS[2].version == "1.10.0", "1.10.0's entry next")
T.check(type(NEWS[2].lines) == "table" and #NEWS[2].lines == 3, "1.10.0: three lines")
for i, line in ipairs(NEWS[2].lines) do
	T.check(type(line) == "string" and line ~= "" and not line:find("%%s"), "1.10.0 line " .. i .. " is filled in")
end
T.check(NEWS[2].lines[1]:find("Best Gear in Bags", 1, true) ~= nil, "1.10.0 names the switch")
T.check(type(NEWS[2].tour) == "table" and #NEWS[2].tour.steps == 1 and NEWS[2].tour.steps[1].title == NS.L["Best Gear"], "1.10.0's tour: the Best Gear card")
-- 1.9.0 (owner decision D7): one line naming Window Placement, the row that replaced Dock to the
-- Auction House, and its two choices.
T.check(NEWS[3] and NEWS[3].version == "1.9.0", "1.9.0's entry next")
T.check(NEWS[3].tour == nil and type(NEWS[3].lines) == "table" and #NEWS[3].lines == 1, "1.9.0: one line, no tour")
local l190 = NEWS[3].lines[1]
T.check(type(l190) == "string" and not l190:find("%%s") and l190:find("Window Placement", 1, true) ~= nil
	and l190:find("Snap", 1, true) ~= nil and l190:find("Floating", 1, true) ~= nil
	and l190:find("Dock to the Auction House", 1, true) ~= nil, "1.9.0 names Window Placement, its choices and the old row: " .. tostring(l190))
local N180 = NEWS[4]
T.check(N180 and N180.version == "1.8.0", "1.8.0's entry next")
T.check(N180.tour == nil and type(N180.lines) == "table" and #N180.lines == 4, "1.8.0: four lines, no tour")
for i, line in ipairs(N180.lines) do
	T.check(type(line) == "string" and line ~= "" and not line:find("%%s"), "1.8.0 line " .. i .. " is filled in")
end
T.check(N180.lines[3]:find("Include Poor Items", 1, true) ~= nil, "1.8.0 names the new switch: " .. tostring(N180.lines[3]))
T.check(NEWS[5] and NEWS[5].version == "1.7.0" and #NEWS[5].lines == 5, "1.7.0's entry next, five lines")
local entry
for _, n in ipairs(NEWS) do if n.version == "1.6.0" then entry = n end end
T.check(entry ~= nil, "1.6.0's entry is still there")
local steps = entry.tour and entry.tour.steps
T.check(type(steps) == "table" and #steps >= 6, "with a tour of its steps")

local function gear(def)
	def.equipLoc = def.equipLoc or "INVTYPE_CHEST"
	def.subclassID = def.subclassID or 4
	return T.item(def)
end
local OLD = gear({ name = "Fortified Spaulders", equipLoc = "INVTYPE_SHOULDER", ilvl = 26,
	raw = { ITEM_MOD_STRENGTH_SHORT = 2, ITEM_MOD_AGILITY_SHORT = 3, RESISTANCE0_NAME = 139 } })
local NEW = gear({ name = "Elite Shoulders", equipLoc = "INVTYPE_SHOULDER", ilvl = 30,
	raw = { ITEM_MOD_STRENGTH_SHORT = 6, RESISTANCE0_NAME = 149, ITEM_MOD_INTELLECT_SHORT = 4 } })

local function world(class, bag)
	w.DUI.Char = nil
	WORLD.class, WORLD.level = class or "WARRIOR", 60
	WORLD.trees = class == "MAGE" and { { name = "Arcane", spent = 31 }, { name = "Fire", spent = 0 }, { name = "Frost", spent = 20 } }
		or { { name = "Arms", spent = 0 }, { name = "Fury", spent = 31 }, { name = "Protection", spent = 0 } }
	w.set("advisorTab", false)
	WORLD.worn = { [3] = OLD }
	WORLD.bags = bag and { bag } or {}
	w.fire("PLAYER_LEVEL_UP")
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.fire("BAG_UPDATE_DELAYED"); w.advance(0.4)
end
local function byTitle(title, kind)
	for _, s in ipairs(steps) do
		if s.title == title and (kind == nil or s[kind]) then return s end
	end
end
local function asks(fn) if type(fn) == "function" then return fn() end return fn end
-- A step as the engine runs it: open(), then the card's words and its target, then close(nextStep).
local function run(step, nextStep)
	if step.open then step.open() end
	w.frames(2)
	local title, text, key = step.title, asks(step.text), asks(step.key)
	T.check(type(title) == "string" and #title > 0, "a title: " .. tostring(title))
	T.check(type(text) == "string" and #text > 0, title .. ": its words")
	T.check(key == nil or (type(key) == "string" and key:find("%.$")), title .. ": its key point ends with a period")
	local plain = key and key:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or ""
	T.check(key == nil or (#plain >= 10 and #plain <= 90), title .. ": the key point is 10 to 90 letters (" .. #plain .. ")")
	local target = step.target and step.target() or nil
	if step.close then step.close(nextStep) end
	w.frames(1)
	return target
end
local function visible(t)
	if type(t) ~= "table" then return false end
	if t.IsVisible then return t:IsVisible() == true end
	for _, f in ipairs(t) do if not (f.IsVisible and f:IsVisible()) then return false end end
	return #t > 0
end

T.case("the lines: one per new thing, keywords in the accent, nothing left as a hole", function()
	T.check(#entry.lines >= 8 and #entry.lines <= 12, #entry.lines .. " lines")
	for _, line in ipairs(entry.lines) do
		T.check(type(line) == "string" and not line:find("%%s"), "no %s left: " .. line)
	end
	T.check(entry.lines[1]:find("|cffffd100Trading Cards|r", 1, true), "Trading Cards in the accent: " .. entry.lines[1])
	local all = table.concat(entry.lines, "\n")
	for _, word in ipairs({ "Stat Chips", "Classic RPG", "Advisor Look", "Stats for Nerds", "Character Sheet", "How It's Worked Out",
		"Max Price per Item", "Max Spend for All Slots", "Why?", "Two-Hand", "One-Hand", "Equipped", "12% better" }) do
		T.check(all:find(word, 1, true), "the lines name " .. word)
	end
end)

T.case("the lines take the look's accent at login, not only as the file loads", function()
	-- (Before the look is known, or without Daylight UI, the accent at load may be another: the
	-- lines are made again at PLAYER_LOGIN, in the same table.)
	local was = A.Accent
	A.Accent = function() return 0, 1, 0 end
	w.fire("PLAYER_LOGIN")
	T.check(entry.lines[1]:find("|cff00ff00Trading Cards|r", 1, true), "at login: the accent of the moment: " .. entry.lines[1])
	T.check(not entry.lines[1]:find("ffd100", 1, true), "the load-time accent gone")
	A.Accent = was
end)

T.case("when(): a pick shows the Advisor's own cards; none, the options' Advisor Look row", function()
	world("WARRIOR", NEW)
	T.check(Advisor.Collect()[1] ~= nil, "a pick: the shoulders in the bags")
	T.eq(byTitle("Advisor Looks", "advisor").when(), true, "the look on the Advisor")
	T.eq(byTitle("Advisor Looks", "options").when(), false, "not the options row")
	T.eq(byTitle("Look Picker").when(), true, "the Look picker")
	T.eq(byTitle("Stats for Nerds").when(), true, "Stats for Nerds")
	T.eq(byTitle("Dual Wield Talents").when(), true, "a warrior: the off-hand talent's card")
	world("MAGE", nil)
	T.eq(#Advisor.Collect(), 0, "no pick")
	T.eq(byTitle("Advisor Looks", "advisor").when(), false, "no Advisor look")
	T.eq(byTitle("Advisor Looks", "options").when(), true, "the options row instead")
	T.eq(byTitle("Look Picker").when(), false, "no Look picker")
	T.eq(byTitle("Stats for Nerds").when(), false, "no Stats for Nerds")
	T.eq(byTitle("Dual Wield Talents").when(), false, "a mage: no off-hand talent")
	T.eq(byTitle("Why? and Search").when, nil, "Why? and Search: left out by its target alone")
end)

T.case("the Advisor's steps: open on the pick, light the look, the picker and the math; shut again", function()
	world("WARRIOR", NEW)
	T.eq(Advisor.Wants(), false, "shut before")
	local looks, picker, nerds = byTitle("Advisor Looks", "advisor"), byTitle("Look Picker"), byTitle("Stats for Nerds")
	-- (Into the next Advisor step: it stays open.)
	local t = run(looks, picker)
	T.check(visible(t), "the look's detail is lit")
	T.eq(Advisor.S.shown, "cards", "Trading Cards on the pick")
	T.eq(Advisor.Wants(), true, "still open for the Look picker")
	t = run(picker, nerds)
	T.check(visible(t) and t.text and t.text.words == "Look: Trading Cards", "the Look picker is lit: " .. tostring(t and t.text and t.text.words))
	nerds.open()
	w.frames(2)
	T.eq(Advisor.S.shown, "full", "Stats for Nerds shows the full details")
	T.check(visible(nerds.target()), "and lights them")
	T.check(asks(nerds.key):find("Back to Trading Cards", 1, true), "its key names Back to Trading Cards: " .. asks(nerds.key))
	-- (Back to the step before: the math put away, the Advisor kept.)
	nerds.close(picker)
	w.frames(1)
	T.eq(Advisor.S.math, false, "back: the math put away")
	T.eq(Advisor.Wants(), true, "and the Advisor still open")
	-- (On to a step of Upgrades for Sale: the Advisor shut.)
	run(nerds, byTitle("Why? and Search"))
	T.eq(Advisor.Wants(), false, "shut after the last Advisor step")
	T.eq(Advisor.S.math, false, "with no math left on")
	-- (An Advisor the player had open stays open.)
	Advisor.Open()
	w.frames(2)
	run(looks, nil)
	T.eq(Advisor.Wants(), true, "an Advisor open before the tour stays open")
	Advisor.Close()
end)

T.case("no pick: the options' Advisor Look row", function()
	world("MAGE", nil)
	local step = byTitle("Advisor Looks", "options")
	local opened, closed = {}, 0
	local open, close, row = Guide.OpenOption, Guide.CloseOptions, Guide.OptionRow
	local fakeRow = track(w.widget(screen), screen)
	Guide.OpenOption = function(page, key) opened[#opened + 1] = page .. "/" .. key end
	Guide.CloseOptions = function() closed = closed + 1 end
	Guide.OptionRow = function(key, label) if key == "advisorLook" and label == "Advisor Look" then return fakeRow end end
	local t = run(step, nil)
	T.eq(opened[1], "gear/advisorLook", "opens the Gear Advice page on Advisor Look")
	T.eq(t, fakeRow, "and lights its row")
	T.eq(closed, 1, "closed after")
	T.check(asks(step.text):find("Trading Cards", 1, true), "the words name the looks")
	Guide.OpenOption, Guide.CloseOptions, Guide.OptionRow = open, close, row
end)

T.case("Upgrades for Sale's steps: the rows' Why? button and the money boxes", function()
	world("WARRIOR", NEW)
	local Window = NS.Window
	local why, money = byTitle("Why? and Search"), byTitle("Gold, Silver and Copper")
	-- Without a frame to show (a Daylight UI without its pieces): open() fails, the step is left out.
	if not Window.frame then Window.Open(); Window.Close() end
	local built = Window.frame
	T.check(built ~= nil, "the window is built on these stand-ins")
	if not built then
		local ok = pcall(why.open)
		T.eq(ok, false, "no window: open() says so (the engine leaves the step out)")
		return
	end
	Window.Close()
	local was = Window.IsShown()
	T.eq(was, false, "shut before")
	local t = run(money, why)
	T.check(type(t) == "table" and #t >= 2 and visible(t), "the money boxes and their labels are lit")
	local hasBox = false
	for _, f in ipairs(t) do if f == Window.frame.value or f == Window.frame.spend then hasBox = true end end
	T.check(hasBox, "Max Price per Item's and Max Spend's boxes among them")
	T.eq(Window.IsShown(), true, "still open for the next Upgrades for Sale step")
	-- (A row's Why? button, found by its words: a stand-in row in the window.)
	local row = track(w.widget(Window.frame), Window.frame)
	local b = A.Button(row, "Why?")
	why.open()
	T.eq(why.target(), b, "Why? is lit")
	b:Hide()
	T.eq(why.target(), nil, "no row with Why?: nothing to light (the step is left out)")
	why.close(nil)
	T.eq(Window.IsShown(), false, "the window shut again, as it was")
	-- (A window the player had open stays open.)
	Window.Open()
	run(money, nil)
	T.eq(Window.IsShown(), true, "open before the tour: still open")
	Window.Close()
end)

T.case("the off-hand talent's card: the talent's name, Two-Hand and One-Hand", function()
	world("WARRIOR", nil)
	local step = byTitle("Dual Wield Talents")
	T.eq(step.target, nil, "a card in the middle")
	local t = run(step, nil)
	T.eq(t, nil, "nothing lit")
	T.check(asks(step.key):find("Two-Hand", 1, true) and asks(step.key):find("One-Hand", 1, true), "Two-Hand and One-Hand: " .. asks(step.key))
end)

T.case("the tour's end puts everything back", function()
	world("WARRIOR", NEW)
	byTitle("Advisor Looks", "advisor").open()
	w.frames(2)
	T.eq(Advisor.Wants(), true, "open mid-tour")
	entry.tour.finished("skip")
	w.frames(1)
	T.eq(Advisor.Wants(), false, "skipped: the Advisor shut")
end)

T.case("the engine: the What's New note offers Start Tour, and the tour walks its steps", function()
	world("WARRIOR", NEW)
	local errs = {}
	rawset(_G, "DaylightUIInstaller", false)
	rawset(_G, "DaylightUITour", false)
	rawset(_G, "DaylightUITourAsk", false)
	rawset(_G, "DaylightUIAsk", false)
	rawset(_G, "geterrorhandler", function() return function(e) errs[#errs + 1] = tostring(e) end end)
	-- (A player updating from 1.5.x: the notes newer than it, so 1.6.0's tour is among them. The
	-- Help card's What's New shows only the newest three, and 1.9.0 pushed 1.6.0 out of those.)
	_G.GloweyGearDB = _G.GloweyGearDB or {}
	_G.GloweyGearDB.guide = type(_G.GloweyGearDB.guide) == "table" and _G.GloweyGearDB.guide or {}
	_G.GloweyGearDB.guide.newsSeen = "1.5.0"
	Guide.News(false)
	T.eq(#errs, 0, "the note shows without an error (" .. table.concat(errs, " | ") .. ")")
	-- (Which steps open, and which card shows: the step's title as the card reads it.)
	local opened, wrapped = {}, {}
	for _, st in ipairs(steps) do
		if st.open then
			wrapped[st] = st.open
			local real = st.open
			st.open = function() opened[#opened + 1] = st.title .. (st.options and " (options)" or "") return real() end
		end
	end
	T.eq(Guide.Run(Guide.NEWS_TOUR, false), true, "the What's New tour runs")
	T.eq(Guide.Running(), true, "and is up")
	w.advance(1.2)
	T.eq(Advisor.Wants(), true, "its first step opened the Gear Advisor")
	for _ = 1, 12 do
		if not Guide.Running() then break end
		Guide.Next()
		w.advance(1.2)
	end
	T.eq(Guide.Running(), false, "Next to the end")
	T.eq(Advisor.Wants(), false, "the Advisor shut at the end")
	T.eq(NS.Window.IsShown(), false, "Upgrades for Sale shut at the end")
	T.eq(#errs, 0, "no error on the way (" .. table.concat(errs, " | ") .. ")")
	T.eq(table.concat(opened, ", "):gsub("Look Picker, Look Picker", "Look Picker"),
		"Advisor Looks, Look Picker, Stats for Nerds, Why? and Search, Gold, Silver and Copper",
		"each step with something to open opened it, in order (no options row with a pick)")
	for st, real in pairs(wrapped) do st.open = real end
end)

T.case("the options path the guide names comes from GloweyLib Hub.Path when drawn (audit 2026-12-17 #9)", function()
	T.eq(type(NS.GearSpecPath), "function", "the guide's path is there")
	local lines = NS.GearSpecLines
	T.eq(type(lines), "table", "the welcome and tour lines are there")
	local realHub, realStandalone = NS.Hub, NS.standalone
	NS.standalone = nil
	local asked = {}
	NS.Hub = { Path = function(name, page) asked[#asked + 1] = { name, page } return "Plugins > Glowey's Gear > " .. page end }
	T.eq(NS.GearSpecPath(), "Plugins > Glowey's Gear > Gear Advice", "Daylight UI 3.0.1+: the plugin's own section, the Spec page")
	T.eq(asked[1][1], "GloweyGear", "asked for this addon"); T.eq(asked[1][2], "Gear Advice", "and the page the Spec row is on")
	T.eq(lines.welcome(), "Stat weights are a starting point and can be wrong. Set the spec in Daylight UI's options: Plugins > Glowey's Gear > Gear Advice.", "welcome line")
	T.eq(lines.check(), "Check the spec in Daylight UI's options: Plugins > Glowey's Gear > Gear Advice.", "tour key")
	NS.Hub = { Path = function() return "Plugins > Glowey's > Gear > Gear Advice" end }
	T.eq(NS.GearSpecPath(), "Plugins > Glowey's > Gear > Gear Advice", "an older Daylight UI that folds: Hub's words, never our own")
	NS.Hub = { Path = function() return nil end }
	T.eq(NS.GearSpecPath(), nil, "no Daylight UI: no path")
	T.eq(lines.welcome(), "Stat weights are a starting point and can be wrong. Set the spec in /glowey, Gear.", "welcome: Glowey's own window")
	T.eq(lines.check(), "Check the spec in /glowey, Gear.", "tour key: Glowey's own window")
	NS.Hub = nil
	T.eq(NS.GearSpecPath(), nil, "no hub: no path")
	NS.Hub = { Path = function() return "Plugins > Glowey's Gear > Gear Advice" end }
	NS.standalone = true
	T.eq(lines.check(), "Check the spec in /glowey, Gear.", "Gear on its own: /glowey even with a path")
	NS.Hub, NS.standalone = realHub, realStandalone
end)

T.case("every L[...] key in GearGuide.lua has a line in all six language files", function()
	local function read(rel)
		local h = assert(io.open(ADDON_ROOT .. "/" .. rel, "r"))
		local s = h:read("*a")
		h:close()
		return s
	end
	local src = read("GearGuide.lua")
	local keys = {}
	for k in src:gmatch('L%["(.-)"%]') do keys[k] = true end
	local n = 0
	for _ in pairs(keys) do n = n + 1 end
	T.check(n > 40, n .. " keys")
	for _, lang in ipairs({ "deDE", "esES", "frFR", "koKR", "ruRU", "zhCN" }) do
		local text = read("Locales/" .. lang .. ".lua")
		local missing = {}
		for k in pairs(keys) do
			if not text:find('L["' .. k .. '"] =', 1, true) then missing[#missing + 1] = k end
		end
		T.eq(#missing, 0, lang .. ": every key (" .. table.concat(missing, " | ") .. ")")
	end
end)

return T.done()
