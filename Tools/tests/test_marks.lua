-- Marks.lua on a stand-in for Daylight UI and its bags: the words for every verdict, the tooltip
-- row's contract, the bag widget's contract, one verdict per link until something changes,
-- what refreshes, nothing worked out in a fight, and standing down without the bags.
-- (The stand-ins follow DaylightUI\API.lua:1610-1629 for me.AddTooltipLines and
-- DaylightUI_Bags\Plugins.lua:76-117, :172-207 for the Baganator-style calls.)
-- luacheck: ignore 111 112 113 121 122 212
setmetatable(_G, nil)

local function read(rel)
	local handle = assert(io.open(ADDON_ROOT .. "/" .. rel, "r"))
	local source = handle:read("*a")
	handle:close()
	return source
end
local function run(rel, ns) return assert(loadstring(read(rel), "@" .. rel))("GloweyGear", ns) end

-- ---- the game and Daylight UI, as far as Core.lua and Marks.lua touch them ---------------------
local timers, frames, handlers, settings, tipLines, textures
local combat = false
local locale = "enUS"
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
geterrorhandler = function() return function(err) error(err, 0) end end
GetLocale = function() return locale end
UnitName = function() return "Tester" end
GetRealmName = function() return "Test Realm" end
NUM_BAG_SLOTS = 4
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function texture()
	textures = textures + 1
	return { SetColorTexture = function() end, SetSize = function() end, SetPoint = function() end }
end
CreateFrame = function(_, _, parent)
	local f = { events = {}, parent = parent, shown = false }
	function f:RegisterEvent(event) self.events[event] = true end
	function f:UnregisterEvent(event) self.events[event] = nil end
	function f:SetScript(_, fn) self.script = fn end
	function f:SetSize(w, h) self.w, self.h = w, h end
	function f:SetParent(p) self.parent = p end
	function f:CreateTexture() return texture() end
	frames[#frames + 1] = f
	return f
end
local function fire(event, ...)
	for _, f in ipairs(frames) do
		if f.events[event] and f.script then f.script(f, event, ...) end
	end
end
local function tick()
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do fn() end
end
local function dui(event, ...)
	for _, fn in ipairs(handlers[event] or {}) do fn(...) end
end
local function set(path, value)
	settings[path] = value
	dui("SettingChanged", "GloweyGear", path)
end

-- Daylight UI's bags: the stand-in records what is registered and how often a repaint is asked.
local bags
local function Shim(own)
	bags = { widgets = {}, repaints = 0 }
	return {
		DaylightUI = own,
		API = {
			RegisterCornerWidget = function(label, id, onUpdate, onInit, position)
				bags.widgets[#bags.widgets + 1] = { label = label, id = id, onUpdate = onUpdate, onInit = onInit,
					corner = position and position.corner, priority = position and position.priority }
			end,
			RequestItemButtonsRefresh = function() bags.repaints = bags.repaints + 1 end,
		},
	}
end

-- A whole plugin from nothing: the locale table, the weights, the engine over the mock game,
-- Core.lua, Marks.lua. opts: shim ("own" Daylight UI's, "other" Baganator itself, nil none),
-- me = false (a Daylight UI with no tooltip lines), lang.
local verdicts, module
local slots = {}
local function boot(opts)
	opts = opts or {}
	timers, frames, handlers, settings, tipLines, textures = {}, {}, {}, {}, {}, 0
	combat, locale = false, opts.lang or "enUS"
	slots = {}
	GloweyGearDB = nil
	Baganator = (opts.shim == "own" and Shim(true)) or (opts.shim == "other" and Shim(nil)) or nil
	if not opts.shim then bags = nil end
	DaylightUI = {
		API = {
			major = 1, minor = 12,
			GetSetting = function(scope, path) if scope == "GloweyGear" then return settings[path] end end,
			Colors = opts.colors and function() return opts.colors end or nil,
			For = function(name)
				local me = {
					name = name,
					On = function(event, fn) handlers[event] = handlers[event] or {}; table.insert(handlers[event], fn) end,
					RegisterCommand = function() return true end,
				}
				if opts.me ~= false then
					me.AddTooltipLines = function(kind, fn)
						tipLines[#tipLines + 1] = { kind = kind, fn = fn }
						return {}
					end
				end
				return me
			end,
		},
		RegisterPlugin = function() end,
		RegisterModule = function(_, _, def) module = def end,
	}
	local game = NS.Game
	NS = { Game = game }
	game.InCombat = function() return combat end
	T.reset()
	local function into(rel) return run(rel, NS) end
	T.libs(into, "early")
	run("Locales/Locales.lua", NS)
	if locale ~= "enUS" then run("Locales/" .. locale .. ".lua", NS) end
	T.libs(into, "late")
	run("Data/Weights.lua", NS)
	for _, file in ipairs({ "Stats.lua", "Spec.lua", "Score.lua", "Compare.lua", "Rank.lua" }) do run(file, NS) end
	-- (The shared guide and this plugin's side of it load before Core.lua, as the .toc has them.)
	if opts.guide then
		run("Libs/GloweyLib/Guide.lua", NS)
		run("GearGuide.lua", NS)
	end
	run("Core.lua", NS)
	run("Trainers.lua", NS)
	run("Marks.lua", NS)
	-- (Every verdict worked out is counted.)
	verdicts = 0
	local real = NS.Verdict
	NS.Verdict = function(...)
		verdicts = verdicts + 1
		return real(...)
	end
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.trees = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 20 }, { name = "Protection", spent = 0 } }
	dui("Login")
	return NS.Marks
end

local function helm(strength, more)
	local def = { equipLoc = "INVTYPE_HEAD", subclassID = 4, raw = { ITEM_MOD_STRENGTH_SHORT = strength } }
	for k, v in pairs(more or {}) do def[k] = v end
	return T.item(def)
end
-- What is owned changed, as the game says it: the events, then Core's short wait.
local function owned()
	fire("BAG_UPDATE_DELAYED")
	tick()   -- Core's 0.3 s
	tick()   -- Marks' own repaint a moment later
end

-- A tooltip, as Daylight UI hands it over: Row collects what would be drawn.
local function tooltip(link, noRow)
	local rows = {}
	local add = function(label, value, color) rows[#rows + 1] = { label = label, value = value, color = color } end
	local lines = { Line = add }
	if not noRow then lines.Row = add end
	tipLines[1].fn(lines, { link = link, itemID = 1, style = "rich" })
	return rows
end

local function widget(corner)
	for _, w in ipairs(bags.widgets) do
		if w.corner == corner then return w end
	end
end
-- One bag slot asked, as Daylight UI's bags do: the frame is made once, then onUpdate.
local function slot(corner, link, bag)
	local w = widget(corner)
	local key = corner .. (bag or 0)
	slots[key] = slots[key] or w.onInit({})
	return w.onUpdate(slots[key], { itemLink = link, itemID = 1, bagID = bag or 0, slotID = 1 }), slots[key]
end

-- ---------------------------------------------------------------------------------------------
T.case("the words for every kind of verdict, in English", function()
	local M = boot()
	local C = M.COLOR
	local function v(t)
		local out = { group = "CHEST", usable = true, gain = 0, score = 10, base = 10, pct = 0 }
		for k, x in pairs(t) do out[k] = x end
		return out
	end
	local text, color, kind = M.Advice(v({ gain = 12, pct = 12.4, replaces = {} }), 3)
	T.eq(text, "12% better than Equipped", "an upgrade"); T.eq(color, C.good, "in the good color"); T.eq(kind, "up", "kind")
	-- (A two-hander is weighed in the main hand's group, but is called Two-Hand, as its tooltip says,
	-- and is measured against what it would replace: both hands, or a worn two-hander.)
	T.eq(M.ItemSlot({ group = "MAINHAND", twoHand = true }), "Two-Hand", "a two-hander is Two-Hand")
	T.eq(M.ItemSlot({ group = "MAINHAND" }), "Main Hand", "a main hand is Main Hand")
	T.eq(M.Advice(v({ group = "MAINHAND", twoHand = true, against = "WEAPONS", gain = 2, pct = 7.2, replaces = {} }), 0),
		"7.2% better than Equipped", "against both hands: Equipped, no slot named")
	T.eq(M.Advice(v({ group = "MAINHAND", twoHand = true, against = "TWOHAND", gain = 2, pct = 7.2, replaces = {} }), 0),
		"7.2% better than Equipped", "against a worn two-hander")
	T.eq(M.Advice(v({ group = "MAINHAND", against = "TWOHAND", gain = -2, pct = -7.2, replaces = {} }), 0),
		"7.2% worse than Equipped", "a one-hander worse than the worn two-hander")
	T.eq(M.Text(v({ gain = 12, pct = 12.4, replaces = {} }), 3), "12% better", "its short form")
	T.eq(select(2, M.Text(v({ gain = 12, pct = 12.4, replaces = {} }), 3)), C.good, "the short form's color")

	text, color, kind = M.Advice(v({ gain = 2, pct = 2.5, replaces = {} }), 3)
	T.eq(text, "2.5% better than Equipped", "a gain under Smallest Gain to Show keeps its number"); T.eq(kind, "small", "kind")
	T.eq(color, nil, "in the tooltip's own color"); T.eq(M.Text(v({ gain = 2, pct = 2.5, replaces = {} }), 3), nil, "and has no short form")
	T.eq(select(3, M.Advice(v({ gain = 2, pct = 2.5, replaces = {} }), 0)), "up", "with the smallest gain at 0 it is an upgrade")

	text, color, kind = M.Advice({ group = "FINGER", usable = true, gain = 5, score = 5, base = 0, empty = true }, 3)
	T.eq(text, "Fills the empty Finger slot", "nothing owned for the slot"); T.eq(color, C.good, "good"); T.eq(kind, "empty", "kind")
	T.eq(M.Text({ group = "FINGER", usable = true, gain = 5, score = 5, base = 0, empty = true }, 3), "Empty Slot", "short form")

	-- a slot that holds an item worth nothing to the spec is not empty (the audit's M3)
	local zero = { group = "TRINKET", usable = true, gain = 5, score = 5, base = 0, empty = false, replaces = {} }
	text, color, kind = M.Advice(zero, 3)
	T.eq(text, "Better than Equipped", "better than something, with nothing to measure a percent against"); T.eq(kind, "better", "kind"); T.eq(color, C.good, "good")
	T.eq(M.Text(zero, 3), "Better", "its short form is not 'Empty Slot'")
	-- beyond what a percent can say (the audit's M2)
	local far = { group = "NECK", usable = true, gain = 15, score = 15, base = 0.07, pct = 340, far = true, empty = false, replaces = {} }
	text, color, kind = M.Advice(far, 3)
	T.eq(text, "Far better than Equipped", "words, not a four-digit percent"); T.eq(kind, "far", "kind"); T.eq(color, C.good, "good")
	T.eq(M.Text(far, 3), "Far Better", "short form")
	-- an empty slot is said in words even when a percent exists
	text, color, kind = M.Advice({ group = "FINGER", usable = true, gain = 5, score = 5, base = 0, pct = 40, empty = true }, 3)
	T.eq(kind, "empty", "empty wins over a percent"); T.eq(text, "Fills the empty Finger slot", "its words"); T.eq(color, C.good, "good")
	-- a dual wielder's off-hand upgrade names the off hand (the audit's M4)
	text = M.Advice({ group = "OFFHAND", offHand = true, usable = true, gain = 8, score = 26, base = 18, pct = 44.4, empty = false, replaces = {} }, 3)
	T.eq(text, "44% better than Equipped", "the hand it would go in, unnamed")

	text, color, kind = M.Advice(v({ gain = -3, pct = -30, replaces = {} }), 3)
	T.eq(text, "30% worse than Equipped", "worse: by how much (2026-11-28)"); T.eq(color, C.soft, "soft"); T.eq(kind, "same", "kind")
	T.eq(M.Advice(v({ gain = 0, pct = 0, replaces = {} }), 0), "No better than Equipped", "the same score: no better")
	T.eq(M.Advice(v({ gain = -0.01, pct = -0.01, replaces = {} }), 0), "No better than Equipped", "a loss that rounds to nothing: no better")
	T.eq(M.Text(v({ gain = -3, pct = -30, replaces = {} }), 3), nil, "no short form")
	T.eq(select(3, M.Advice(v({ gain = 0, pct = 0, replaces = {} }), 0)), "same", "an equal item is not an upgrade, even at 0")

	text, color, kind = M.Advice({ group = "NECK", usable = true, gain = 0, score = 0, base = 0, empty = true }, 3)
	T.eq(text, "No stats this spec uses", "nothing the weights count"); T.eq(color, C.soft, "soft"); T.eq(kind, "none", "kind")

	text, color, kind = M.Advice(v({ usable = false, reason = "level", atLevel = 40, gain = 9, pct = 90 }), 3)
	T.eq(text, "Wearable at level 40", "later"); T.eq(color, C.wait, "in the waiting color"); T.eq(kind, "later", "kind")

	text, color, kind = M.Advice({ group = "MAINHAND", usable = false, reason = "skill", atLevel = 1, gain = 1 }, 3)
	T.eq(text, "Train at a Weapon Master", "an untrained weapon: where it is taught"); T.eq(color, C.wait, "waiting"); T.eq(kind, "skill", "kind")
	text, color, kind = M.Advice({ group = "MAINHAND", twoHand = true, usable = false, reason = "skill", atLevel = 20, trainLevel = 20, gain = 1 }, 3)
	T.eq(text, "Train at level 20", "not taught yet: the level it is taught from"); T.eq(color, C.wait, "waiting"); T.eq(kind, "skill", "kind")
	text, color, kind = M.Advice({ group = "HEAD", usable = false, reason = "profession", atLevel = 1, gain = 1, needLine = 202, needRank = 150, needName = "Engineering" }, 3)
	T.eq(text, "Needs Engineering (150)", "a profession's item"); T.eq(color, C.wait, "waiting"); T.eq(kind, "prof", "kind")
	text = M.Advice({ group = "HEAD", usable = false, reason = "profession", atLevel = 1, gain = 1, needLine = 202, needRank = 150 }, 3)
	T.eq(text, "Needs a profession skill", "with no name from the game")

	for _, reason in ipairs({ "armor", "weapon", "tool", "lighter", "dualwield" }) do
		T.eq(M.Advice(v({ usable = false, reason = reason }), 3), nil, "no row for: " .. reason)
		T.eq(M.Text(v({ usable = false, reason = reason }), 3), nil, "and no short form")
	end
	T.eq(M.Advice({ usable = false, reason = "armor" }, 3), nil, "not gear at all: nothing")
	T.eq(M.Advice(nil, 3), nil, "no verdict: nothing"); T.eq(M.Text(nil), nil, "no short form either")

	-- every group has a slot word
	for _, group in ipairs(NS.Compare.GROUPS) do
		T.check(M.SlotName(group) ~= "", group .. " has a slot word")
	end
	T.eq(M.SlotName("MAINHAND"), "Main Hand", "the main hand"); T.eq(M.SlotName("NOPE"), "", "an unknown group is empty, not an error")
	INVTYPE_CHEST = "Brust"
	T.eq(M.SlotName("CHEST"), "Brust", "the game's own word when it has one")
	INVTYPE_CHEST = nil
end)

T.case("no comparison line names a slot: it says Equipped (2026-12-08)", function()
	-- The owner: "27% worse than the Back" read wild; a comparison says what it is measured
	-- against as "Equipped". Only the empty-slot line names its slot.
	local GLOBALS = { "INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_CLOAK", "INVTYPE_CHEST",
		"INVTYPE_WRIST", "INVTYPE_HAND", "INVTYPE_WAIST", "INVTYPE_LEGS", "INVTYPE_FEET", "INVTYPE_FINGER",
		"INVTYPE_TRINKET", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND", "INVTYPE_RANGED", "INVTYPE_2HWEAPON" }
	local ENGLISH = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet",
		"Finger", "Trinket", "Main Hand", "Off Hand", "Ranged", "Two-Hand" }
	local SHAPES = {
		{ gain = 12, pct = 12.4 }, { gain = 2, pct = 2.5 }, { gain = 15, pct = 340, far = true },
		{ gain = 5, base = 0 }, { gain = -3, pct = -27 }, { gain = 0, pct = 0 },
	}
	local WEAPON = {
		{ group = "MAINHAND", twoHand = true, against = "WEAPONS" }, { group = "MAINHAND", twoHand = true, against = "TWOHAND" },
		{ group = "MAINHAND", twoHand = true, against = "MAINHAND" }, { group = "MAINHAND", against = "TWOHAND" },
		{ group = "OFFHAND", offHand = true },
	}
	for pass = 1, 2 do
		for i, g in ipairs(GLOBALS) do _G[g] = pass == 2 and ("ZSLOT" .. i) or nil end
		for _, lang in ipairs({ "enUS", "deDE", "esES", "frFR", "koKR", "ruRU", "zhCN" }) do
			local M = boot({ lang = lang })
			local words = {}
			for i, name in ipairs(ENGLISH) do words[#words + 1] = pass == 2 and ("ZSLOT" .. i) or name end
			local cases = {}
			for _, group in ipairs(NS.Compare.GROUPS) do cases[#cases + 1] = { group = group } end
			for _, w in ipairs(WEAPON) do cases[#cases + 1] = w end
			local seen = 0
			for _, c in ipairs(cases) do
				for _, s in ipairs(SHAPES) do
					local v = { usable = true, score = 10, base = 10, empty = false, replaces = {} }
					for k, x in pairs(c) do v[k] = x end
					for k, x in pairs(s) do v[k] = x end
					local text, _, kind = M.Advice(v, 3)
					T.check(type(text) == "string" and text ~= "", lang .. ": a line for " .. tostring(kind))
					for _, word in ipairs(words) do
						if text and text:find(word, 1, true) then
							T.check(false, lang .. ": '" .. text .. "' names the slot " .. word)
						end
					end
					seen = seen + 1
				end
			end
			T.check(seen > 80, lang .. ": every kind, slot and weapon case was read")
			-- the empty slot still names its slot, and the check above would see it
			local empty = M.Advice({ group = "FINGER", usable = true, gain = 5, score = 5, base = 0, empty = true }, 3)
			T.check(empty:find(words[11], 1, true) ~= nil, lang .. ": the empty-slot line names its slot (" .. empty .. ")")
		end
	end
	for _, g in ipairs(GLOBALS) do _G[g] = nil end
end)

T.case("percents are written whole from 10 up and with one decimal below", function()
	local M = boot()
	T.eq(M.Percent(12.4), "12", "12.4"); T.eq(M.Percent(12.5), "13", "12.5"); T.eq(M.Percent(150), "150", "150")
	T.eq(M.Percent(9.96), "10", "9.96 rounds up to a whole"); T.eq(M.Percent(9.94), "9.9", "9.94")
	T.eq(M.Percent(2.5), "2.5", "2.5"); T.eq(M.Percent(3), "3", "3 has no decimal"); T.eq(M.Percent(2.96), "3", "2.96")
	T.eq(M.Percent(0.04), "0.1", "a real gain never reads 0"); T.eq(M.Percent(0), "0", "zero"); T.eq(M.Percent(nil), "0", "nothing")
end)

T.case("every language fills its holes", function()
	local KEYS = {
		{ "%s%% better", { "12" }, { "12", "%" } },
		{ "%s%% better than Equipped", { "12" }, { "12", "%" } },
		{ "Better than Equipped", {}, {} },
		{ "Far better than Equipped", {}, {} },
		{ "Fills the empty %s slot", { "SLOT" }, { "SLOT" } },
		{ "No better than Equipped", {}, {} },
		{ "%s%% worse than Equipped", { "PCT" }, { "PCT" } },
		{ "Wearable at level %d", { 40 }, { "40" } },
		{ "No stats this spec uses", {}, {} },
		{ "Train at level %d", { 20 }, { "20" } },
		{ "Train at a Weapon Master", {}, {} },
		{ "Train at %s", { "CITY" }, { "CITY" } },
		{ "Empty Slot", {}, {} },
		{ "Gear Advice", {}, {} },
		{ "Special effect not counted in the score.", {}, {} },
	}
	for _, lang in ipairs({ "deDE", "esES", "frFR", "koKR", "ruRU", "zhCN" }) do
		local M = boot({ lang = lang })
		local L = NS.L
		for _, k in ipairs(KEYS) do
			local key, args, want = k[1], k[2], k[3]
			local ok, text = pcall(string.format, L[key], unpack(args))
			T.check(ok, lang .. ": " .. key .. " formats (" .. tostring(text) .. ")")
			T.check(L[key] ~= key, lang .. ": " .. key .. " is translated")
			for _, piece in ipairs(want) do
				T.check(ok and text:find(piece, 1, true) ~= nil, lang .. ": " .. key .. " shows " .. piece)
			end
			T.check(ok and not text:find("%%[sd]"), lang .. ": " .. key .. " leaves no hole")
		end
		-- and through the real functions
		local text = M.Advice({ group = "CHEST", usable = true, gain = 1, score = 2, base = 1, pct = 100, replaces = {} }, 3)
		T.check(type(text) == "string" and text:find("100", 1, true) and not text:find(M.SlotName("CHEST"), 1, true), lang .. ": the row reads " .. tostring(text))
		text = M.Advice({ group = "CHEST", usable = false, reason = "level", atLevel = 52 }, 3)
		T.check(type(text) == "string" and text:find("52", 1, true), lang .. ": the level reads " .. tostring(text))
	end
end)

T.case("the tooltip row's contract", function()
	local M = boot({ shim = "own" })
	T.eq(#tipLines, 1, "one registration"); T.eq(tipLines[1].kind, "item", "for item tooltips (which Daylight UI also runs on compare tooltips)")
	local worn = helm(10)
	local better = helm(15)
	local worse = helm(5)
	local later = helm(30, { minLevel = 70 })
	local cloth = T.item({ equipLoc = "INVTYPE_HEAD", classID = 4, subclassID = 1, raw = { ITEM_MOD_STRENGTH_SHORT = 99 } })
	local potion = T.item({ equipLoc = "" })
	WORLD.worn[1] = worn
	WORLD.level = 60
	owned()

	local rows = tooltip(better)
	T.eq(#rows, 1, "one row"); T.eq(rows[1].label, "Glowey's Gear", "its label")
	T.eq(rows[1].value, "50% better than Equipped", "the verdict in words"); T.eq(rows[1].color, M.COLOR.good, "its color is a { r, g, b } table")
	T.eq(#rows[1].color, 3, "three numbers")
	rows = tooltip(worse)
	T.eq(rows[1].value, "50% worse than Equipped", "not an upgrade"); T.eq(rows[1].color, M.COLOR.soft, "soft")
	T.eq(#tooltip(worn), 0, "what is worn gets no row")
	T.eq(#tooltip(cloth), 1, "lighter armor is still gear for the class")
	T.eq(#tooltip(potion), 0, "not gear: no row")
	T.eq(#tooltip(T.item({ equipLoc = "INVTYPE_RELIC", classID = 4, subclassID = 8, raw = {} })), 0, "gear the class can never wear: no row")
	rows = tooltip(later)
	T.eq(rows[1] and rows[1].value, "Wearable at level 70", "wearable later"); T.eq(rows[1] and rows[1].color, M.COLOR.wait, "waiting color")
	T.eq(#tooltip(nil), 0, "a secret or missing link: nothing")
	T.eq(#tooltip(T.item({ equipLoc = "INVTYPE_HEAD", loaded = false })), 0, "item data not here yet: nothing, the tooltip fills again")
	T.eq(tooltip(better, true)[1].value, "50% better than Equipped", "a Daylight UI without Row gets the same through Line")
	-- nothing breaks on odd arguments
	T.check(pcall(tipLines[1].fn, nil, nil), "no lines, no data")
	T.check(pcall(tipLines[1].fn, {}, { link = better }), "lines with no Row or Line")

	-- an item that is itself in the bags is compared with the rest, not with itself
	WORLD.bags = { better }
	owned()
	T.eq(tooltip(better)[1].value, "50% better than Equipped", "hovering the carried copy: still an upgrade over what is worn")
	T.eq(tooltip(worse)[1].value, "50% worse than Equipped", "others are compared with what is worn, not the better one in the bags")
	-- better than worn, with a better one in the bags: the row says how it compares with Equipped
	-- (owner, 2026-12-11), the bag mark stays with the best owned
	local middle = helm(12)
	WORLD.bags = { better, middle, middle }
	owned()
	T.eq(tooltip(middle)[1].value, "20% better than Equipped", "better than worn, whatever else is carried")
	T.eq(tooltip(better)[1].value, "50% better than Equipped", "the best one the same: against the worn helm")
	T.eq(M.Lookup("bag", middle).mark, false, "no mark: a better one is carried")
	T.eq(M.Lookup("bag", better).mark, true, "the best one is marked")
	-- what another addon is told: an upgrade over all that is owned, in the tooltip row's words
	local best = helm(18)
	local up, text = GloweyGearAPI.Upgrade(best)
	T.eq(up, true, "an upgrade over the carried 15 too"); T.eq(text, "80% better than Equipped", "measured against the worn 10")
	T.eq(GloweyGearAPI.Upgrade(helm(13)), false, "no better than the carried one: not an upgrade to get")
	-- however many of it are carried (players' reports: five read "No better than Equipped", one "50% better")
	for n = 5, 1, -1 do
		WORLD.bags = {}
		for i = 1, n do WORLD.bags[i] = better end
		owned()
		T.eq(tooltip(better)[1].value, "50% better than Equipped", n .. " carried: the same words")
		T.eq(M.Lookup("bag", better).mark, true, n .. " carried: marked in the bags")
	end

	-- the switches
	set("tooltips", false)
	T.eq(#tooltip(better), 0, "Item Tooltips off: no row")
	set("tooltips", nil)
	T.eq(#tooltip(better), 1, "on again: at once")
	set("enabled", false)
	T.eq(#tooltip(better), 0, "the plugin off: no row")
	set("enabled", nil)
	set("minGain", 60)
	rows = tooltip(better)
	T.eq(rows[1].value, "50% better than Equipped", "under a higher smallest gain the number stays"); T.eq(rows[1].color, nil, "but not in the good color")
	set("minGain", nil)
end)

T.case("Daylight UI's ink colors the row when it has them", function()
	local M = boot({ colors = { GOOD = { 0.1, 0.2, 0.3 }, LABEL = { 0.4, 0.5, 0.6 }, WARN = "bad" } })
	T.eq(M.COLOR.good[2], 0.2, "good from GOOD"); T.eq(M.COLOR.soft[3], 0.6, "soft from LABEL")
	T.eq(M.COLOR.wait[1], 1, "a role that is not a color keeps ours")
end)

T.case("one verdict per link until something changes", function()
	local M = boot({ shim = "own" })
	local worn, better, worse = helm(10), helm(15), helm(5)
	WORLD.worn[1] = worn
	WORLD.bags = { better }
	owned()
	verdicts, M.stats.computed = 0, 0
	for _ = 1, 20 do tooltip(better) end
	T.eq(verdicts, 1, "twenty fills of one tooltip are one verdict")
	for _ = 1, 20 do tooltip(worse) end
	T.eq(verdicts, 2, "another link, another one")
	for _ = 1, 20 do tooltip(worn) end
	T.eq(verdicts, 2, "what is worn needs none")
	for _ = 1, 20 do slot("bottom_right", better, 0) end
	T.eq(verdicts, 3, "the bag slot's view of the link is worked out once")
	for _ = 1, 20 do slot("top_left", better, 0); slot("bottom_left", better, 0); slot("top_right", better, 0) end
	T.eq(verdicts, 3, "the corners not in use never ask")
	local calls = WORLD.calls.ItemStats

	-- item data arriving for something else: what is owned reads the same, so nothing is redone
	local before = bags.repaints
	fire("GET_ITEM_INFO_RECEIVED", 424242, true); tick(); tick()
	for _ = 1, 5 do tooltip(better); slot("bottom_right", better, 0) end
	T.eq(verdicts, 3, "the same things owned: every answer is kept")
	T.eq(bags.repaints, before, "and the bags are left alone")
	T.eq(WORLD.calls.ItemStats, calls, "no item is read again")

	-- what is owned changes
	WORLD.bags = { better, worse }
	owned()
	T.eq(bags.repaints, before + 1, "something new in the bags: one repaint")
	tooltip(better); tooltip(better)
	T.eq(verdicts, 4, "and the answer is worked out again, once")
end)

T.case("what refreshes, and that a burst is one repaint", function()
	local M = boot({ shim = "own" })
	local worn, better = helm(10), helm(15)
	WORLD.worn[1] = worn
	WORLD.bags = { better }
	owned()
	local before = bags.repaints
	M.Refresh(); M.Refresh(); M.Refresh()
	T.eq(#timers, 1, "three requests wait as one")
	tick()
	T.eq(bags.repaints, before + 1, "one repaint")

	-- level
	verdicts = 0
	tooltip(better)
	WORLD.level = 61
	fire("PLAYER_LEVEL_UP"); tick(); tick()
	T.eq(bags.repaints, before + 2, "a level-up repaints the bags")
	tooltip(better)
	T.eq(verdicts, 2, "and the verdict is worked out for the new level")
	-- spec (talents)
	fire("PLAYER_TALENT_UPDATE"); tick(); tick()
	T.eq(bags.repaints, before + 2, "a talent event that leaves the spec as it was repaints nothing")
	local treesWere = WORLD.trees
	WORLD.trees = { { name = "One", spent = 0 }, { name = "Two", spent = 0 }, { name = "Three", spent = 51 } }
	fire("PLAYER_TALENT_UPDATE"); tick(); tick()
	T.eq(bags.repaints, before + 3, "a talent change that changes the spec repaints")
	WORLD.trees = treesWere
	fire("PLAYER_TALENT_UPDATE"); tick(); tick()
	before = before + 1
	-- gear
	WORLD.worn[1] = better
	WORLD.bags = { worn }
	fire("PLAYER_EQUIPMENT_CHANGED"); tick(); tick()
	T.eq(bags.repaints, before + 4, "an equipment change repaints")
	T.eq(#tooltip(better), 0, "the helm now worn has no row")
	T.eq(tooltip(worn)[1].value, "33% worse than Equipped", "the old one, now in the bags, is no upgrade")
	-- settings of ours
	local n = bags.repaints
	for _, path in ipairs({ "minGain", "bestArmor", "bagMarks", "bagCorner", "enabled", "tooltips" }) do
		set(path, settings[path])
		tick()
		n = n + 1
		T.eq(bags.repaints, n, path .. " repaints")
	end
	-- switched off, a change in the bags repaints nothing
	set("enabled", false); tick()
	n = bags.repaints
	WORLD.bags = {}
	owned()
	T.eq(bags.repaints, n, "with the plugin off the bags are left alone")
	set("enabled", nil); tick()
	n = bags.repaints
	for _, path in ipairs({ "maxPrice", "mode", "winPlace" }) do
		set(path, settings[path])
		tick()
		T.eq(bags.repaints, n, path .. " is not ours: nothing")
	end
end)

T.case("the bag widget's contract", function()
	local M = boot({ shim = "own" })
	T.eq(M.shim, true, "the stand-in was found")
	T.eq(#bags.widgets, 4, "one widget per corner")
	local seen, ids = {}, {}
	for _, w in ipairs(bags.widgets) do
		seen[w.corner] = true
		T.check(not ids[w.id], "ids differ: " .. tostring(w.id)); ids[w.id] = true
		T.check(type(w.id) == "string" and w.id:find("^daylightgear_"), "an id of ours")
		T.eq(w.label, "Gear Advice", "its label"); T.eq(w.priority, 0, "before the marks Daylight UI hooks up at 1")
		T.check(type(w.onUpdate) == "function" and type(w.onInit) == "function", "both functions")
	end
	T.check(seen.top_left and seen.bottom_right and seen.bottom_left and seen.top_right, "Daylight UI's four corner names")

	local worn, better, worse = helm(10), helm(15), helm(5)
	local pending = helm(20, { loaded = false })
	WORLD.worn[1] = worn
	WORLD.bags = { better, worse, pending }
	owned()
	textures = 0
	local shown, frame = slot("bottom_right", better, 0)
	T.eq(shown, true, "an upgrade in the bags: the mark shows in the default corner (bottom right)")
	T.check(type(frame) == "table" and type(frame.SetParent) == "function", "onInit gave a frame Daylight UI can parent")
	T.eq(frame.w, 11, "of the mark's size"); T.eq(textures, 4, "drawn when first shown")
	slot("bottom_right", better, 0)
	T.eq(textures, 4, "and only once")
	T.eq(slot("top_left", better, 0), false, "the other corners say no")
	T.eq(slot("top_right", better, 0), false, "all of them")
	T.eq(slot("bottom_right", worse, 0), false, "no upgrade: false, not nil")
	T.eq(slot("bottom_right", worn, 0), false, "a second copy of what is worn: no mark")
	T.eq(slot("bottom_right", T.item({ equipLoc = "" }), 0), false, "not gear: false")
	T.eq(slot("bottom_right", nil, 0), false, "an empty slot's details: false")
	T.check(pcall(widget("bottom_right").onUpdate, frame, nil), "no details at all does not raise")

	-- pending: nil asks Daylight UI to try again; when the data is in, it answers
	T.eq(slot("bottom_right", pending, 0), nil, "item data not loaded: nil (asked again)")
	T.load(pending)
	fire("GET_ITEM_INFO_RECEIVED", NS.Stats.ItemID(pending), true); tick(); tick()
	T.eq(slot("bottom_right", pending, 0), true, "loaded: an upgrade")

	-- the bank: compared with everything worn and carried
	T.eq(slot("bottom_right", pending, -1), false, "a bank copy of the best carried helm is no upgrade")
	T.eq(slot("bottom_right", helm(40), -1), true, "a better one in the bank is")

	-- small gains are not marked
	T.eq(slot("bottom_right", better, 0), false, "no longer the best carried: no mark")
	T.eq(slot("bottom_right", pending, 0), true, "the best carried one has it")
	set("minGain", 150); tick()
	T.eq(slot("bottom_right", pending, 0), false, "under Smallest Gain to Show: no mark")
	set("minGain", nil); tick()

	-- the switches, live
	local n = bags.repaints
	set("bagCorner", "bottom_left"); tick()
	T.eq(bags.repaints, n + 1, "Bag Corner asks for a repaint")
	T.eq(slot("bottom_right", pending, 0), false, "the old corner lets go")
	T.eq(slot("bottom_left", pending, 0), true, "the new one shows it, with no reload")
	set("bagCorner", "middle"); tick()
	T.eq(slot("bottom_right", pending, 0), true, "a corner that is not one: the default")
	set("bagCorner", nil); tick()
	set("bagMarks", false); tick()
	T.eq(slot("bottom_right", pending, 0), false, "Bag Slots off: no mark")
	set("bagMarks", nil); tick()
	T.eq(slot("bottom_right", pending, 0), true, "on again")
	set("enabled", false); tick()
	T.eq(slot("bottom_right", pending, 0), false, "the plugin off: no mark")
	set("enabled", nil); tick()
end)

T.case("in a fight nothing is worked out", function()
	local M = boot({ shim = "own" })
	local worn, better, other = helm(10), helm(15), helm(18)
	WORLD.worn[1] = worn
	WORLD.bags = { better }
	owned()
	tooltip(better); slot("bottom_right", better, 0)
	verdicts = 0
	local items, repaints = WORLD.calls.ItemInstant, bags.repaints
	combat = true
	T.eq(tooltip(better)[1].value, "50% better than Equipped", "what was known before the fight still shows")
	T.eq(slot("bottom_right", better, 0), true, "on the bag slot too")
	T.eq(#tooltip(other), 0, "an item not seen before: no row in a fight")
	T.eq(slot("bottom_right", other, 0), false, "and no mark (false: Daylight UI is not asked to try again)")
	T.eq(verdicts, 0, "no verdict was worked out"); T.eq(WORLD.calls.ItemInstant, items, "and no item was read")
	M.Refresh(); tick()
	T.eq(bags.repaints, repaints, "a refresh in a fight does not repaint the bags")
	T.eq(#tooltip(better), 0, "and nothing is worked out again until it ends")
	T.eq(verdicts, 0, "still none")
	combat = false
	fire("PLAYER_REGEN_ENABLED"); tick()
	T.eq(bags.repaints, repaints + 1, "the fight ends: one repaint")
	T.eq(tooltip(other)[1].value, "80% better than Equipped", "and the answers come (against the worn helm)")
	T.eq(slot("bottom_right", other, 0), true, "on the bags too")
	local n = bags.repaints
	fire("PLAYER_REGEN_ENABLED"); tick()
	T.eq(bags.repaints, n, "a fight with nothing put off repaints nothing")
end)

T.case("without Daylight UI's bags there is no mark, and no error", function()
	local M = boot({})
	T.eq(M.shim, false, "no stand-in: no bag mark")
	local worn, better = helm(10), helm(15)
	WORLD.worn[1] = worn
	owned()
	T.eq(tooltip(better)[1].value, "50% better than Equipped", "the tooltip row works all the same")
	local waiting = #timers
	M.Refresh(); M.Refresh()
	T.eq(#timers, waiting, "a refresh schedules nothing")
	combat = true; tooltip(helm(30)); combat = false
	T.check(pcall(fire, "PLAYER_REGEN_ENABLED"), "the end of a fight is quiet too")

	M = boot({ shim = "other" })
	T.eq(M.shim, false, "Baganator itself (not Daylight UI's stand-in) is left alone")
	T.eq(#bags.widgets, 0, "nothing registered with it")

	Baganator = { DaylightUI = true, API = { RegisterCornerWidget = "no" } }
	M = boot({ shim = nil })
	T.eq(M.shim, false, "a stand-in that changed shape: no mark, no error")
	Baganator = nil

	M = boot({ shim = "own", me = false })
	T.eq(#tipLines, 0, "a Daylight UI without tooltip lines: no row")
	T.eq(M.shim, true, "the bag mark still registers")
	M.Register()
	T.eq(#bags.widgets, 4, "registering twice adds nothing")
end)

T.case("with no weights for the class nothing shows", function()
	local M = boot({ shim = "own" })
	WORLD.class = "MONK"
	fire("PLAYER_TALENT_UPDATE"); tick(); tick()
	local link = helm(15)
	T.eq(#tooltip(link), 0, "no row"); T.eq(slot("bottom_right", link, 0), false, "no mark")
	T.check(M.Lookup("tip", link) == false, "and the answer is kept as nothing")
end)

T.case("the guide: the welcome, the tour and the Help card", function()
	InCombatLockdown = function() return combat end
	UIParent = {}
	boot({ guide = true })
	local Guide = NS.Guide
	T.check(type(NS.Pad) == "table" and type(NS.Pad.Follow) == "function", "Guide.lua brings the controller helper")
	T.check(type(Guide) == "table", "and the guide")
	-- the Help card is on the options page, with the shared file's own rows
	local help
	for _, group in ipairs(module.options.pages[1].groups) do
		if group.label == "Help" then help = group end
	end
	T.check(help ~= nil, "a Help group on the page")
	T.eq(help and help.items[1].label, "Retake Tour", "Retake Tour"); T.eq(help and help.items[2].label, "What's New", "What's New")
	T.eq(help and #help.items, 2, "and nothing to revert")
	for _, item in ipairs(help and help.items or {}) do
		T.eq(item.type, "button", item.label .. " is a button"); T.check(type(item.func) == "function", "with something to do")
	end
	-- first launch: nothing answered yet, and the saved table is the plugin's own
	fire("ADDON_LOADED", "GloweyGear")
	T.eq(Guide.Welcoming(), true, "a new player has the welcome waiting")
	T.eq(type(GloweyGearDB.guide), "table", "the guide keeps its keys in GloweyGearDB")
	T.eq(GloweyGearDB.v, 3, "which Core.lua still reads as its own")
	T.eq(Guide.Running(), false, "no tour runs by itself")
end)

T.case("an effect the score leaves out is said on the tooltip, in words (the audit's M1)", function()
	T.reset()
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.trees = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 20 }, { name = "Protection", spent = 0 } }
	WORLD.worn[13] = T.item({ equipLoc = "INVTYPE_TRINKET", raw = { ITEM_MOD_STRENGTH_SHORT = 5 } })
	WORLD.worn[14] = T.item({ equipLoc = "INVTYPE_TRINKET", raw = { ITEM_MOD_STRENGTH_SHORT = 5 } })
	fire("PLAYER_EQUIPMENT_CHANGED"); tick(); tick()
	local function tip(link)
		local rows, texts = {}, {}
		local lines = {
			Row = function(label, value, color) rows[#rows + 1] = { label = label, value = value, color = color } end,
			Text = function(text, color)
				-- (A verdict too long for the row comes as the sentence under its label: not a note.)
				local last = rows[#rows]
				if last and last.value == "" and not last.said then last.said = text return end
				texts[#texts + 1] = { text = text, color = color }
			end,
		}
		tipLines[1].fn(lines, { link = link, itemID = 1, style = "rich" })
		return rows, texts
	end
	local counted = T.item({ equipLoc = "INVTYPE_TRINKET", raw = { ITEM_MOD_STRENGTH_SHORT = 9, ITEM_MOD_CRIT_RATING_SHORT = 14 }, effects = { equip = 1 } })
	local rows, texts = tip(counted)
	T.eq(#rows, 1, "the Glowey's Gear row"); T.eq(#texts, 0, "and nothing more for an item that is fully counted")
	local use = T.item({ equipLoc = "INVTYPE_TRINKET", raw = { ITEM_MOD_STRENGTH_SHORT = 9 }, effects = { use = 1 } })
	rows, texts = tip(use)
	T.eq(#rows, 1, "the row"); T.eq(#texts, 1, "and one more line")
	T.eq(texts[1].text, "Special effect not counted in the score.", "in plain words")
	T.eq(texts[1].text, NS.Marks.NOTE, "the one sentence, shared with the window")
	local equip = T.item({ equipLoc = "INVTYPE_TRINKET", raw = { ITEM_MOD_STRENGTH_SHORT = 9 }, effects = { equip = 1 } })
	rows, texts = tip(equip)
	T.eq(#rows, 1, "the row"); T.eq(#texts, 1, "an Equip effect the stat call did not answer is said too")
	local blind = T.item({ equipLoc = "INVTYPE_TRINKET", raw = { ITEM_MOD_STRENGTH_SHORT = 9 } })
	rows, texts = tip(blind)
	T.eq(#rows, 1, "the row"); T.eq(#texts, 0, "when the game gives no line types, nothing is claimed")
	-- an older Daylight UI without lines.Text: the row still shows, nothing breaks
	local got = {}
	tipLines[1].fn({ Row = function(label, value) got[#got + 1] = value end }, { link = use, itemID = 1 })
	T.eq(#got, 1, "the row alone")
	-- asked once per item
	local calls = WORLD.calls.ItemEffects
	tip(use); tip(use); tip(equip)
	T.eq(WORLD.calls.ItemEffects, calls, "the tooltip's lines are counted once and kept")
end)

T.case("a verdict too long for the card's row goes on a line of its own, under its label", function()
	-- Daylight UI's Rich card for an item is 290 wide at most, 258 inside; a row keeps its value
	-- whole and cuts the LABEL to what is left (DaylightUI_Tooltip\Rich\Panel.lua:34, :25,
	-- :766-777). "Needs an untrained weapon skill" left no room for the label.
	local M = boot({ shim = "own" })
	T.eq(M.LABEL, "Glowey's Gear", "the row's label is the addon's name")
	T.check(M.Fits(M.LABEL, "12% better than Equipped"), "a short verdict fits beside its label")
	T.check(not M.Fits(M.LABEL, "Needs an untrained weapon skill"), "a long one does not")
	T.check(M.Fits(M.LABEL, "Train at a Weapon Master"), "the weapon skill line fits beside its label (2026-12-08)")
	T.check(M.Fits(M.LABEL, "Train at level 20"), "and so does its level form")
	T.check(M.Fits("x", "y", function() return 100 end), "measured widths are used when there are any: 100 + 100 fits")
	T.check(not M.Fits("x", "y", function() return 130 end), "130 + 130 does not")
	T.check(not M.Fits("장비 조언", "훈련하지 않은 무기 숙련이 필요합니다"), "wide characters count wide")
	-- every verdict sentence in every language: whichever layout is chosen, nothing is cut
	local longest = 0
	for _, lang in ipairs({ "enUS", "deDE", "esES", "frFR", "koKR", "ruRU", "zhCN" }) do
		local Ml = boot({ shim = "own", lang = lang })
		local L = NS.L
		local label = Ml.LABEL
		for _, key in ipairs({ "%s%% better than Equipped", "Far better than Equipped", "Better than Equipped", "Fills the empty %s slot",
			"No better than Equipped", "%s%% worse than Equipped", "No stats this spec uses", "Wearable at level %d", "Train at level %d", "Train at a Weapon Master", "Train at %s" }) do
			local text = L[key]:gsub("%%s%%%%", "12%%%%"):gsub("%%s", "Main Hand"):gsub("%%d", "60"):gsub("%%%%", "%%")
			local w = Ml.Width(label) + Ml.Width(text)
			if Ml.Fits(label, text) then
				T.check(w <= Ml.ROW_ROOM, lang .. ": a verdict kept in the row is within the row's room (" .. text .. ")")
				longest = math.max(longest, w)
			end
		end
	end
	T.check(longest > 0, "some verdicts do stay in the row")
	-- the two layouts, as the tooltip gets them
	boot({ shim = "own" })
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.worn[1] = helm(10)
	owned()
	local function tip(link)
		local rows, texts = {}, {}
		tipLines[1].fn({
			Row = function(label, value, color) rows[#rows + 1] = { label = label, value = value, color = color } end,
			Text = function(text, color) texts[#texts + 1] = { text = text, color = color } end,
		}, { link = link, itemID = 1, style = "rich" })
		return rows, texts
	end
	local rows, texts = tip(helm(15))
	T.eq(#rows, 1, "a short verdict: one row"); T.eq(rows[1].label, "Glowey's Gear", "label on the left")
	T.eq(rows[1].value, "50% better than Equipped", "value on the right"); T.eq(#texts, 0, "and no line besides")
	-- a weapon for an empty hand: a sentence too long for the row
	local sword = T.item({ equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 7, raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 } })
	rows, texts = tip(sword)
	T.eq(#rows, 1, "a long verdict: the label has a row to itself"); T.eq(rows[1].label, "Glowey's Gear", "the label")
	T.eq(rows[1].value, "", "with no value beside it")
	T.eq(#texts, 1, "and the sentence on a line of its own, where it can wrap")
	T.eq(texts[1] and texts[1].text, "Fills the empty Main Hand slot", "the whole sentence")
	T.check(texts[1] and texts[1].color ~= nil, "in the verdict's color")
	-- an older Daylight UI without lines.Text: the row as before, rather than nothing
	local got = {}
	tipLines[1].fn({ Row = function(label, value) got[#got + 1] = value end }, { link = sword, itemID = 1 })
	T.eq(got[1], "Fills the empty Main Hand slot", "without lines.Text the row carries the sentence")
end)

T.case("an untrained weapon skill: where or when to train it, on the tooltip (2026-12-08)", function()
	-- (The owner's Billy Club: a mace on a character without Maces read "Needs an untrained weapon
	-- skill". Maces 198 / Polearms 200: SkillLineAbility ClassMask 1115 / 1031; Polearms' only
	-- SkillRaceClassInfo MinLevel is 20, build 71309.)
	local function seen(class, level, skills, def)
		boot({ shim = "own" })
		WORLD.class, WORLD.level, WORLD.skills = class, level, skills
		if class ~= "WARRIOR" then WORLD.trees = nil end
		-- (The character as the game tells it: a new look at who, then the skills and bags.)
		fire("PLAYER_ENTERING_WORLD"); tick()
		fire("SKILL_LINES_CHANGED")
		owned()
		local item = T.item(def)   -- (after boot: it starts the world afresh)
		local rows, texts = {}, {}
		tipLines[1].fn({
			Row = function(label, value, color) rows[#rows + 1] = { label = label, value = value, color = color } end,
			Text = function(text, color) texts[#texts + 1] = { text = text, color = color } end,
		}, { link = item, itemID = 1, style = "rich" })
		return rows, texts
	end
	local mace = ({ equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 4, minLevel = 5,
		raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10, ITEM_MOD_STRENGTH_SHORT = 2 } })
	local polearm = ({ equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 6, minLevel = 18,
		raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20, ITEM_MOD_STRENGTH_SHORT = 5 } })

	-- a paladin (Maces trainable) who knows only Two-Handed Maces: where to train (an Alliance
	-- character: Ironforge, the only Alliance city teaching One-Handed Maces in the owner's table)
	local rows, texts = seen("PALADIN", 12, { [160] = true }, mace)
	T.eq(#rows, 1, "one row"); T.eq(rows[1].label, "Glowey's Gear", "under the addon's name")
	T.check(rows[1].value:find("^Train at Ironforge") ~= nil, "the row says where the skill is taught: " .. rows[1].value)
	T.eq(#texts, 0, "short enough to stay in the row")
	T.eq(rows[1].color, NS.Marks.COLOR.wait, "in the waiting color, as before")

	-- a level-gated skill: a level 12 warrior with no Polearms can't train it before 20
	rows, texts = seen("WARRIOR", 12, { [43] = true }, polearm)
	T.eq(rows[1] and rows[1].value, "Train at level 20", "Polearms are taught from level 20")
	T.eq(#texts, 0, "in the row too")
	-- from 20 on, the same polearm says where
	rows = seen("WARRIOR", 25, { [43] = true }, polearm)
	T.eq(rows[1] and rows[1].value, "Train at Stormwind City", "at 25: train it now, in Stormwind City")
	-- trained: the old 'skill' line is gone and the verdict is a comparison
	rows = seen("WARRIOR", 25, { [43] = true, [229] = true }, polearm)
	T.check(rows[1] and not rows[1].value:find("^Train at"),
		"with the skill learned the row compares instead: " .. tostring(rows[1] and rows[1].value))

	-- a class that can never learn it: no row (the game's own tooltip already shows the type in red)
	rows, texts = seen("MAGE", 30, { [43] = true, [136] = true }, mace)
	T.eq(#rows, 0, "a mage and a mace: nothing"); T.eq(#texts, 0, "no line either")
	rows = seen("ROGUE", 30, { [43] = true }, polearm)
	T.eq(#rows, 0, "a rogue and a polearm: nothing")

	-- in every language the two lines are translated and keep the level
	for _, lang in ipairs({ "deDE", "esES", "frFR", "koKR", "ruRU", "zhCN" }) do
		boot({ shim = "own", lang = lang })
		local M = NS.Marks
		local a = M.Advice({ group = "MAINHAND", usable = false, reason = "skill", gain = 1 }, 3)
		local b = M.Advice({ group = "MAINHAND", usable = false, reason = "skill", trainLevel = 20, gain = 1 }, 3)
		T.check(a ~= "Train at a Weapon Master" and a ~= "", lang .. ": translated (" .. tostring(a) .. ")")
		T.check(b and b:find("20", 1, true) ~= nil, lang .. ": the level shows (" .. tostring(b) .. ")")
	end
end)

-- ---------------------------------------------------------------------------------------------
-- Weapon masters (Trainers.lua): recorded at their windows, named on the tooltip (2026-12-08)
-- ---------------------------------------------------------------------------------------------
-- The trainer window and the map, as the game answers them (Blizzard_TrainerUI.lua:469, :618;
-- TooltipInfoDocumentation.lua:1148; MapDocumentation.lua:49, :312; UiMap rows of build 71309).
local MAPS = {
	[1414] = { mapID = 1414, name = "Kalimdor", mapType = 2, parentMapID = 947 },
	[1415] = { mapID = 1415, name = "Eastern Kingdoms", mapType = 2, parentMapID = 947 },
	[1456] = { mapID = 1456, name = "Thunder Bluff", mapType = 3, parentMapID = 1414 },
	[1454] = { mapID = 1454, name = "Orgrimmar", mapType = 3, parentMapID = 1414 },
	[1457] = { mapID = 1457, name = "Darnassus", mapType = 3, parentMapID = 1414 },
	[1458] = { mapID = 1458, name = "Undercity", mapType = 3, parentMapID = 1415 },
	[1453] = { mapID = 1453, name = "Stormwind City", mapType = 3, parentMapID = 1415 },
	[1455] = { mapID = 1455, name = "Ironforge", mapType = 3, parentMapID = 1415 },
	[1429] = { mapID = 1429, name = "Elwynn Forest", mapType = 3, parentMapID = 1415 },
	[1411] = { mapID = 1411, name = "Durotar", mapType = 3, parentMapID = 1414 },
	[2000] = { mapID = 2000, name = "Elder Rise", mapType = 5, parentMapID = 1456 },   -- (a micro map inside the city)
}
local SPELLNAME = { [266] = "Guns", [198] = "One-Handed Maces", [227] = "Staves", [200] = "Polearms" }
local window   -- { guid, name, faction, reaction, here, services = { { name, kind, id, cost } } }
local SECRET = {}
local function Game()
	issecretvalue = function(v) return v == SECRET end
	UnitGUID = function(unit) return unit == "npc" and window and window.guid or nil end
	UnitName = function(unit) if unit == "npc" then return window and window.name end return "Tester" end
	UnitFactionGroup = function(unit) return unit == "npc" and window and window.faction or nil end
	UnitReaction = function() return window and window.reaction or 4 end
	IsTradeskillTrainer = function() return false end
	GetNumTrainerServices = function() return window and #window.services or 0 end
	GetTrainerServiceInfo = function(i)
		local s = window.services[i]
		return s.name, s.kind
	end
	GetTrainerServiceCost = function(i) return window.services[i].cost or 0 end
	C_TooltipInfo = { GetTrainerService = function(i)
		local s = window.services[i]
		return s.id and { id = s.id } or nil
	end }
	C_Spell = { GetSpellName = function(id) return SPELLNAME[id] end }
	GetRealZoneText = function() return "" end
	C_Map = {
		GetBestMapForUnit = function() return window and window.here or WORLD.map end,
		GetMapInfo = function(id) return MAPS[id] end,
	}
	GetMoneyString = function(copper)
		local g, s = math.floor(copper / 10000), math.floor(copper / 100) % 100
		if g > 0 and s == 0 then return g .. "g" end
		if g > 0 then return g .. "g " .. s .. "s" end
		return s .. "s"
	end
end
local function NoGame()
	issecretvalue, UnitGUID, UnitFactionGroup, UnitReaction, IsTradeskillTrainer = nil, nil, nil, nil, nil
	GetNumTrainerServices, GetTrainerServiceInfo, GetTrainerServiceCost, C_TooltipInfo, C_Spell = nil, nil, nil, nil, nil
	GetRealZoneText, C_Map, GetMoneyString = nil, nil, nil
	UnitName = function() return "Tester" end
	window = nil
end
-- A visit: the window opens, the trainer is read a moment later.
local function visit(w)
	window = w
	fire("TRAINER_SHOW"); tick()
	fire("TRAINER_CLOSED")
	window = nil
end
-- The tooltip row for an item on a character as the game tells it.
local function tipRow(class, level, skills, race, faction, def)
	WORLD.class, WORLD.level, WORLD.skills, WORLD.race, WORLD.faction = class, level, skills, race, faction
	if class ~= "WARRIOR" then WORLD.trees = nil end
	fire("PLAYER_ENTERING_WORLD"); tick()
	fire("SKILL_LINES_CHANGED")
	owned()
	local item = T.item(def)
	local rows, texts = {}, {}
	tipLines[1].fn({
		Row = function(label, value, color) rows[#rows + 1] = { label = label, value = value, color = color } end,
		Text = function(text, color) texts[#texts + 1] = { text = text, color = color } end,
	}, { link = item, itemID = 1, style = "rich" })
	return rows[1] and rows[1].value or nil, rows, texts
end
-- The Billy Club (ItemSparse 4563: ClassID 2, SubclassID 4 One-Handed Mace, requires level 4).
local BILLY = { equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 4, minLevel = 4,
	raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3.9, ITEM_MOD_STRENGTH_SHORT = 1 } }
local DAGGER = { equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 15, minLevel = 5,
	raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 5, ITEM_MOD_AGILITY_SHORT = 2 } }
local POLEARM = { equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 6, minLevel = 18,
	raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20, ITEM_MOD_STRENGTH_SHORT = 5 } }

T.case("a weapon master's window is recorded: who, what, where, the fee; joined over visits", function()
	Game()
	boot({ shim = "own" })
	local svc = function(name, kind, id, cost) return { name = name, kind = kind, id = id, cost = cost } end
	-- the owner's screenshot: Ansekhwa, Thunder Bluff, seen by a Rogue; Guns and One-Handed Maces
	visit({ guid = "Creature-0-4407-1-123-3050-00001A2B3C", name = "Ansekhwa", faction = "Horde", reaction = 4,
		here = 2000, services = { svc("Learn Now", "header"), svc("Guns", "available", 266, 1000),
			svc("One-Handed Maces", "available", 198, 1000) } })
	local book = GloweyGearDB and GloweyGearDB.trainers
	local rec = book and book[3050]
	T.check(rec ~= nil, "kept under the NPC id from the GUID")
	T.eq(rec and rec.name, "Ansekhwa", "the trainer's name")
	T.eq(rec and rec.map, 1456, "the city's map, walked up from the micro map the player stood on")
	T.eq(rec and rec.city, "Thunder Bluff", "the city's name"); T.eq(rec and rec.continent, 1414, "on Kalimdor")
	T.eq(rec and rec.faction, "Horde", "the trainer's faction")
	T.check(rec and rec.lines[46] and rec.lines[54], "Guns (46) and One-Handed Maces (54)")
	T.eq(rec and rec.costs and rec.costs[54], 1000, "the fee read at Friendly: 10s")
	-- a second visit (a warrior, at Honored: no fee kept): Staves, matched by the game's own spell name
	visit({ guid = "Creature-0-4407-1-123-3050-00001A2B3C", name = "Ansekhwa", faction = "Horde", reaction = 6,
		here = 1456, services = { svc("Staves", "available", nil, 800), svc("Guns", "used", 266) } })
	rec = GloweyGearDB.trainers[3050]
	T.check(rec.lines[46] and rec.lines[54] and rec.lines[136], "the lists are joined: Guns, Maces and now Staves")
	T.eq(rec.costs[136], nil, "a discounted fee is not kept"); T.eq(rec.costs[54], 1000, "the earlier fee stays")
	-- a profession trainer, a class trainer's list and a secret GUID are not recorded
	visit({ guid = "Creature-0-4407-1-123-9999-00001A2B3C", name = "Other", faction = "Horde", here = 1456,
		services = { svc("Frost Armor", "available", 168) } })
	T.eq(GloweyGearDB.trainers[9999], nil, "no weapon skill offered: not a weapon master")
	visit({ guid = SECRET, name = "Hidden", faction = "Horde", here = 1456,
		services = { svc("Guns", "available", 266, 1000) } })
	local n = 0
	for _ in pairs(GloweyGearDB.trainers) do n = n + 1 end
	T.eq(n, 1, "a secret GUID: nothing read")
	-- in a fight nothing is read
	combat = true
	WORLD.combat = true
	InCombatLockdown = function() return true end
	visit({ guid = "Creature-0-4407-1-123-4000-00001A2B3C", name = "Fight", faction = "Horde", here = 1456,
		services = { svc("Guns", "available", 266, 1000) } })
	InCombatLockdown = nil
	combat, WORLD.combat = false, false
	T.eq(GloweyGearDB.trainers[4000], nil, "in a fight: nothing read")
	NoGame()
end)

T.case("the Billy Club on a Horde Rogue: Train at Thunder Bluff (the owner's table)", function()
	Game()
	boot({ shim = "own" })
	-- an Orc Rogue (race 2) with Daggers only, standing in Durotar (Kalimdor)
	WORLD.map = 1411
	local value, rows, texts = tipRow("ROGUE", 12, { [173] = true }, 2, "Horde", BILLY)
	T.eq(value, "Train at Thunder Bluff", "the only Horde city teaching One-Handed Maces")
	T.eq(#texts, 0, "in the row, not under it")
	T.eq(rows[1].color, NS.Marks.COLOR.wait, "in the waiting color")
	-- the fee: "· 10s" would run past the card's room beside the label, so it is left out
	T.check(not NS.Marks.Fits(NS.Marks.LABEL, "Train at Thunder Bluff · 10s"), "(with the fee it does not fit)")
	-- an Alliance character with no master known for it: the trainer's title
	boot({ shim = "own" })
	for line in pairs(NS.Trainers.SEED) do NS.Trainers.SEED[line] = nil end
	T.eq((tipRow("PALADIN", 12, { [160] = true }, 1, "Alliance", BILLY)), "Train at a Weapon Master",
		"nothing recorded for the faction: a weapon master")
	NoGame()
end)

T.case("no zone under the player: the skills kept, no city (never 'Train at Kalimdor'); a later visit names it", function()
	Game()
	boot({ shim = "own" })
	for line in pairs(NS.Trainers.SEED) do NS.Trainers.SEED[line] = nil end
	local svc = function(name, kind, id, cost) return { name = name, kind = kind, id = id, cost = cost } end
	local master = function(here) return { guid = "Creature-0-4407-1-123-3050-00001A2B3C", name = "Ansekhwa",
		faction = "Horde", reaction = 4, here = here, services = { svc("One-Handed Maces", "available", 198, 1000) } } end
	-- the game's best map is the continent itself (no zone found walking up)
	visit(master(1414))
	local rec = GloweyGearDB.trainers[3050]
	T.check(rec and rec.lines[54], "One-Handed Maces (54) kept")
	T.eq(rec and rec.city, nil, "no city recorded")
	T.eq(rec and rec.map, nil, "no city map recorded")
	T.eq(rec and rec.continent, 1414, "the continent still kept")
	WORLD.map = 1411
	local value = tipRow("ROGUE", 12, { [173] = true }, 2, "Horde", BILLY)
	T.eq(value, "Train at a Weapon Master", "no city known: the trainer's title, not 'Train at Kalimdor'")
	-- a later visit, in Thunder Bluff: the city filled in, the skills kept
	visit(master(1456))
	rec = GloweyGearDB.trainers[3050]
	T.eq(rec.city, "Thunder Bluff", "the later visit names the city"); T.eq(rec.map, 1456, "and its map")
	T.eq((tipRow("ROGUE", 12, { [173] = true }, 2, "Horde", BILLY)), "Train at Thunder Bluff", "named on the tooltip")
	-- a record 1.8.0 kept with the continent as its city: no 'Train at Kalimdor' either
	rec.map, rec.city = 1414, "Kalimdor"
	T.eq((tipRow("ROGUE", 12, { [173] = true }, 2, "Horde", BILLY)), "Train at a Weapon Master",
		"an old continent-as-city record: not named")
	NoGame()
end)

T.case("several cities: same continent first, then the race's capital; Polearms: level 20, then Undercity and its 1g", function()
	Game()
	-- (Short rows carry the fee: "Train at Darnassus · 10s" fits beside the label.)
	boot({ shim = "own" })
	-- Alliance Daggers (Darnassus, Ironforge, Stormwind City): a Human warrior in Elwynn Forest
	WORLD.map = 1429; fire("PLAYER_ENTERING_WORLD")
	T.eq((tipRow("WARRIOR", 12, { [43] = true }, 1, "Alliance", DAGGER)), "Train at Stormwind City",
		"Eastern Kingdoms, and the Human capital")
	-- a Night Elf on Kalimdor: Darnassus
	boot({ shim = "own" })
	WORLD.map = 1411; fire("PLAYER_ENTERING_WORLD")
	T.eq((tipRow("WARRIOR", 12, { [43] = true }, 4, "Alliance", DAGGER)), "Train at Darnassus · 10s", "on Kalimdor: Darnassus, 10s")
	-- the same Night Elf crosses to the Eastern Kingdoms: the kept answer moves with them
	WORLD.map = 1429; fire("PLAYER_ENTERING_WORLD")
	T.eq((tipRow("WARRIOR", 12, { [43] = true }, 4, "Alliance", DAGGER)), "Train at Ironforge · 10s",
		"Eastern Kingdoms: Ironforge and Stormwind City, neither the race's capital, by name")
	-- a Dwarf with no map known: the race's capital
	boot({ shim = "own" })
	WORLD.map = nil
	T.eq((tipRow("WARRIOR", 12, { [43] = true }, 3, "Alliance", DAGGER)), "Train at Ironforge · 10s", "the Dwarf capital")

	-- Horde Polearms: Undercity only; the level 20 gate first
	boot({ shim = "own" })
	WORLD.map = 1411; fire("PLAYER_ENTERING_WORLD")
	T.eq((tipRow("WARRIOR", 12, { [43] = true }, 2, "Horde", POLEARM)), "Train at level 20", "below 20: the level")
	T.eq((tipRow("WARRIOR", 25, { [43] = true }, 2, "Horde", POLEARM)), "Train at Undercity · 1g",
		"from 20: Undercity, with the 1g fee (it fits beside the label)")
	-- a recorded visit wins: a fee read at Undercity's master
	visit({ guid = "Creature-0-4407-1-123-4555-00001A2B3C", name = "Archibald", faction = "Horde", reaction = 5,
		here = 1458, services = { { name = "Polearms", kind = "available", id = 200, cost = 9000 } } })
	T.eq((tipRow("WARRIOR", 25, { [43] = true }, 2, "Horde", POLEARM)), "Train at Undercity · 90s", "the fee read in game")
	NoGame()
end)

T.case("Train at <city> fits beside the label in every language", function()
	for _, lang in ipairs({ "enUS", "deDE", "esES", "frFR", "koKR", "ruRU", "zhCN" }) do
		boot({ shim = "own", lang = lang })
		local M = NS.Marks
		local text = NS.L["Train at %s"]:format("Thunder Bluff")
		T.check(text:find("Thunder Bluff", 1, true) ~= nil, lang .. ": the city shows (" .. text .. ")")
		T.check(M.Fits(M.LABEL, text), lang .. ": fits beside the label (" .. text .. ")")
	end
	boot({ shim = "own" })
	T.check(NS.Marks.Fits(NS.Marks.LABEL, "Train at Stormwind City"), "the longest English city fits")
end)

T.case("GloweyGearAPI: another addon's question, answered and kept", function()
	local M = boot({ shim = "own" })
	local api = rawget(_G, "GloweyGearAPI")
	T.check(type(api) == "table" and type(api.Upgrade) == "function" and type(api.Watch) == "function", "the table and its two calls")
	local worn, better, worse = helm(10), helm(15), helm(5)
	WORLD.worn[1] = worn
	WORLD.bags = {}
	owned()
	verdicts, M.stats.computed = 0, 0
	local up, text, color = api.Upgrade(better)
	T.eq(up, true, "a better helm is an upgrade")
	T.check(type(text) == "string" and text ~= "", "with the row's words: " .. tostring(text))
	T.check(type(color) == "table", "and their color")
	T.eq(api.Upgrade(worse), false, "a worse one is not")
	T.eq(api.Upgrade(nil), false, "nor is nothing"); T.eq(api.Upgrade(42), false, "nor a number")
	local n = verdicts
	for _ = 1, 20 do api.Upgrade(better); api.Upgrade(worse) end
	T.eq(verdicts, n, "asked again and again: the answers are kept")
	-- told when the answers may have changed
	local told = 0
	T.eq(api.Watch(function() told = told + 1 end), true, "a watcher is taken"); T.eq(api.Watch("no"), false, "not a function: refused")
	api.Watch(function() error("a watcher that raises") end)
	WORLD.worn[1] = better
	owned()
	T.check(told >= 1, "what is worn changed: the watcher is told")
	T.eq(api.Upgrade(better), false, "and the helm now worn is no upgrade over itself")
end)

T.case("GloweyGearAPI.OnDress (version 5): handed to the Advisor's dressers, false without it", function()
	boot({ shim = "own" })
	local api = rawget(_G, "GloweyGearAPI")
	T.eq(api.version, 5, "version 5")
	local old = NS.Advisor
	NS.Advisor = nil
	T.eq(api.OnDress(function() end), false, "no Advisor: false")
	local got
	NS.Advisor = { OnDress = function(fn) got = fn return true end }
	local fn = function() end
	T.eq(api.OnDress(fn), true, "handed over")
	T.eq(got, fn, "the same function")
	NS.Advisor = old
end)

T.case("GloweyGearAPI.Compare: Gear's comparison beside another addon's tooltip", function()
	local M = boot({ shim = "own" })
	local api = rawget(_G, "GloweyGearAPI")
	T.eq(api.version, 5, "version 5")
	T.check(type(api.Compare) == "function" and type(api.HideCompare) == "function", "Compare and HideCompare")
	local shown, hidden = {}, 0
	NS.CompareTip = { Show = function(tip, row) shown[#shown + 1] = { tip = tip, row = row } end,
		Hide = function() hidden = hidden + 1 end }
	local worn, better = helm(10), helm(15)
	WORLD.worn[1] = worn
	WORLD.bags = {}
	owned()
	local tip = {}
	T.eq(api.Compare(tip, better), true, "a helm: shown")
	T.eq(shown[1] and shown[1].tip, tip, "beside the tooltip given")
	T.eq(shown[1].row.link, better, "for that item")
	T.eq(shown[1].row.replaces.link, worn, "against the helm worn")
	T.eq(api.Compare(tip, nil), false, "no item: not shown"); T.check(hidden >= 1, "and taken away")
	T.eq(api.Compare(nil, better), false, "no tooltip: not shown")
	combat = true
	T.eq(api.Compare(tip, better), false, "not in a fight")
	combat = false
	NS.CompareTip.Show = function() error("raises") end
	T.eq(api.Compare(tip, better), false, "an error inside never reaches the caller")
	api.HideCompare()
	NS.CompareTip = nil
	T.eq(api.Compare(tip, better), false, "without the file: nothing")
	api.HideCompare()
	T.check(M ~= nil, "booted")
end)

-- Premier Field Marshal's Beasthide Helmet (272760): ItemSparse.AllowableClass 1024 = Druid only,
-- RequiredLevel 60, leather. Seen in game on a non-druid under 60 reading "Wearable at level 60".
T.case("another class's item has no row; the druid's own reads its level", function()
	boot({ shim = "own" })
	run("Data/Limits.lua", NS)
	WORLD.worn[1] = helm(10)
	WORLD.level = 50
	owned()
	local beasthide = helm(30, { id = 272760, subclassID = 2, minLevel = 60, name = "Premier Field Marshal's Beasthide Helmet" })
	T.eq(#tooltip(beasthide), 0, "a level 50 warrior: no Wearable row for a Druid-only helm")
	WORLD.level = 60
	fire("PLAYER_LEVEL_UP"); tick(); tick()
	T.eq(#tooltip(beasthide), 0, "a level 60 warrior: no upgrade row either")
	WORLD.class, WORLD.level = "DRUID", 50
	WORLD.trees = { { name = "Balance", spent = 0 }, { name = "Feral Combat", spent = 31 }, { name = "Restoration", spent = 0 } }
	fire("PLAYER_LEVEL_UP"); tick(); tick()
	local rows = tooltip(beasthide)
	T.eq(rows[1] and rows[1].value, "Wearable at level 60", "a level 50 druid: wearable at 60")
end)

T.case("Arrow in Glowey's Recipes: its own setting (ShowArrow); the old Mark the Route Step carried over once", function()
	boot({ shim = "own" })
	local api = rawget(_G, "GloweyGearAPI")
	T.eq(api.version, 5, "version 5")
	T.eq(api.ShowArrow(), true, "on by default")
	settings.recipeArrow = false
	dui("SettingChanged", "GloweyGear", "recipeArrow", false)
	T.eq(api.ShowArrow(), false, "Arrow in Glowey's Recipes off: Recipes draws no arrow")
	settings.recipeArrow, settings.enabled = nil, false
	dui("SettingChanged", "GloweyGear", "enabled", false)
	T.eq(api.ShowArrow(), false, "Gear Advice off: none either")
	settings.enabled = nil
	dui("SettingChanged", "GloweyGear", "enabled", true)
	-- The carry: a player who had Recipes' Mark the Route Step off finds the arrow off, once.
	local wrote = {}
	DaylightUI.Set = function(_, scope, path, value)
		if scope == "GloweyGear" then settings[path] = value; wrote[#wrote + 1] = path end
		return true
	end
	_G.DaylightRecipes = { API = { RouteMarks = function() return false end } }
	GloweyGearDB.arrowCarried = nil
	NS.CarryArrow()
	T.eq(settings.recipeArrow, false, "Mark the Route Step was off: the arrow is off too")
	T.eq(GloweyGearDB.arrowCarried, true, "and the carry is marked done")
	dui("SettingChanged", "GloweyGear", "recipeArrow", false)
	T.eq(api.ShowArrow(), false, "Recipes is told: no arrow")
	settings.recipeArrow = true
	dui("SettingChanged", "GloweyGear", "recipeArrow", true)
	NS.CarryArrow()
	T.eq(settings.recipeArrow, true, "the player turned it back on: a later login leaves it")
	T.eq(#wrote, 1, "one write in all")
	-- Mark the Route Step on: nothing written.
	GloweyGearDB.arrowCarried, wrote = nil, {}
	_G.DaylightRecipes.API.RouteMarks = function() return true end
	NS.CarryArrow()
	T.eq(#wrote, 0, "Mark the Route Step on: the arrow's default stands")
	-- No Recipes (or one without RouteMarks): nothing marked, so a later Recipes is still asked.
	GloweyGearDB.arrowCarried = nil
	_G.DaylightRecipes = nil
	NS.CarryArrow()
	T.eq(GloweyGearDB.arrowCarried, nil, "no Recipes: not marked done")
	DaylightUI.Set = nil
end)

T.case("a Poor item: the tooltip still compares it, but no bag mark offers it (2026-12-08)", function()
	local M = boot({ shim = "own" })
	local api = rawget(_G, "GloweyGearAPI")
	WORLD.worn[1] = helm(10)
	WORLD.bags = {}
	owned()
	local gray = helm(15, { quality = 0, name = "Gray Helm" })
	local rows = tooltip(gray)
	T.eq(rows[1] and rows[1].value, "50% better than Equipped", "the row still says how it compares")
	T.eq(api.Upgrade(gray), false, "no upgrade mark: Poor items are not suggested")
	T.eq(api.Upgrade(helm(15, { name = "Green Helm" })), true, "an Uncommon one is")
	set("includePoor", true)
	tick()
	T.eq(api.Upgrade(gray), true, "Include Poor Items: the gray one is marked too")
	T.check(M ~= nil, "(booted)")
end)

T.case("GloweyGearAPI.BagMark: another addon's bag slots get the bag mark's answer (version 4)", function()
	local M = boot()
	local api = rawget(_G, "GloweyGearAPI")
	T.check(type(api.BagMark) == "function", "the call is there")
	T.eq(M.shim, false, "no Daylight UI bags here: only the call answers")
	local worn, better, worse = helm(10), helm(15), helm(5)
	local pending = helm(20, { loaded = false })
	WORLD.worn[1] = worn
	WORLD.bags = { better, worse, pending }
	owned()
	T.eq(api.BagMark(better, 0), true, "a better helm in the backpack: marked")
	T.eq(api.BagMark(better, 3), true, "in bag 3 too")
	T.eq(api.BagMark(worse, 0), false, "a worse one: not marked")
	T.eq(api.BagMark(pending, 1), nil, "item data not here yet: nil (ask again)")
	T.eq(api.BagMark(nil, 0), false, "no link: false"); T.eq(api.BagMark(42, 0), false, "a number: false")
	-- (Carried: judged against the rest of what is owned, so the carried upgrade is not compared
	-- with itself; Upgrade() judges it as one not owned yet, which it beats no longer.)
	T.eq(api.Upgrade(better), false, "Upgrade() says no for the carried one: BagMark is the call for bag slots")
	set("bagMarks", false); tick()
	T.eq(api.BagMark(better, 0), false, "Marks in Bags off: not marked")
	set("bagMarks", nil); tick()
	set("enabled", false); tick()
	T.eq(api.BagMark(better, 0), false, "Gear Advice off: not marked")
	set("enabled", nil); tick()
	T.eq(api.BagMark(better, 0), true, "on again: marked")
end)

return T.done()
