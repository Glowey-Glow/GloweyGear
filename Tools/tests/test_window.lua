-- Window.lua's logic on the stand-in world (mocks.lua, T.world): the rows drawn from a ranked
-- view, which sentence stands in for an empty list, where the window goes beside its host, what
-- is searched for, and that moving a control arranges again without scoring again. No frame is
-- built here (the stand-in Daylight UI has no Skin or Text): everything below is logic.
-- The globals stay locked: Window.lua may read only what T.world() and the lines below gave it.
-- luacheck: read globals UISpecialFrames

local w = T.world()
w.load("Market.lua")
w.load("Sweep.lua")
rawset(_G, "UIParent", {})
rawset(_G, "GameTooltip", {})
rawset(_G, "C_Item", {})
rawset(_G, "ITEM_QUALITY_COLORS", {})
rawset(_G, "GetMoneyString", function(copper) return copper .. "c" end)
rawset(_G, "UISpecialFrames", {})
rawset(_G, "DaylightUIAuctionHouse", false)
w.load("CompareTip.lua")
w.load("Window.lua")
local Window, Market, Stats, Rank = NS.Window, NS.Market, NS.Stats, NS.Rank
local ah = w.ah

w.dui("Login")

local function gear(def)
	def.equipLoc = def.equipLoc or "INVTYPE_CHEST"
	def.subclassID = def.subclassID or 4
	return T.item(def)
end
local function str(n) return { ITEM_MOD_STRENGTH_SHORT = n } end
-- A character, and a saved list read through Market from a stand-in Auction House.
local function setup(rowsFor)
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.trees = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 20 }, { name = "Protection", spent = 0 } }
	WORLD.worn, WORLD.bags = {}, {}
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
end
-- Runs frames until the job has ended and nothing is waiting to be refreshed.
local function scored(limit)
	for _ = 1, limit or 400 do
		if not Window.S.running and not (Window.S.stale and Window.IsShown()) then return true end
		w.frames(1)
	end
	return not Window.S.running
end
-- The cases below this line run without a frame (the stand-in Daylight UI has none to build it
-- from): whether the window is on screen is what the test says. The real test, on a real
-- frame, is put back for the last case.
local realShown = Window.IsShown
local onScreen = false
local function show(on)
	onScreen = on
	Window.IsShown = function() return onScreen end
	if on and Window.S.stale then Window.Refresh(Window.S.force) end
end

T.case("the window registers itself", function()
	T.eq(NS.OpenWindow, Window.Toggle, "/gear toggles it")
	T.eq(Window.frame, nil, "no frame on a Daylight UI without the pieces it is built from")
	WORLD.trees = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 20 }, { name = "Protection", spent = 0 } }
	w.dui("Login")
	local lines = #w.chat
	Window.Toggle()
	T.eq(#w.chat, lines + 1, "the bare word then still answers in chat")
	T.eq(Window.Open(), false, "and Open says it could not")
end)

T.case("the row model: one row per slot in order, alternatives under the selected one", function()
	local function r(name) return { name = name } end
	local view = { groups = {
		CHEST = { r("c1"), r("c2"), r("c3") }, HEAD = { r("h1") }, RANGED = { r("r1"), r("r2") },
		FINGER = {},
	}, over = {}, listed = 6 }
	local m = Window.Model(view, nil)
	T.eq(#m, 3, "three slots with a pick (an empty group has no row)")
	T.eq(m[1].group, "HEAD", "head first"); T.eq(m[2].group, "CHEST", "then chest"); T.eq(m[3].group, "RANGED", "ranged last")
	T.eq(m[1].kind, "slot", "slot rows"); T.eq(m[2].row.name, "c1", "showing the best pick")
	T.eq(m[2].more, 2, "and how many alternatives"); T.eq(m[1].more, 0, "none for a single pick"); T.eq(m[2].open, false, "closed")
	m = Window.Model(view, "CHEST")
	T.eq(#m, 5, "the selected slot's alternatives are listed")
	T.eq(m[2].open, true, "open"); T.eq(m[3].kind, "alt", "an alternative"); T.eq(m[3].row.name, "c2", "second best")
	T.eq(m[4].row.name, "c3", "third"); T.eq(m[5].group, "RANGED", "then the next slot")
	m = Window.Model(view, "HEAD")
	T.eq(#m, 3, "a slot with no alternatives opens nothing"); T.eq(m[1].open, false, "and is not marked open")
	T.eq(#Window.Model(view, "WAIST"), 3, "a selected slot that has no pick adds nothing")
	T.eq(#Window.Model(nil), 0, "no view, no rows")
end)

T.case("which sentence stands in for an empty list", function()
	local function state(f)
		local base = { enabled = true, who = true, market = "ready", hasList = true, listed = 0, dui = true,
			money = function(c) return (c / 10000) .. "g" end }
		for k, v in pairs(f) do base[k] = v end
		return Window.EmptyState(base)
	end
	local text
	local key = state({ enabled = false })
	T.eq(key, "off", "switched off wins")
	key = state({ who = false, whoWhy = "noweights" }); T.eq(key, "noweights", "no weights for the class")
	key = state({ who = false, whoWhy = "nolevel" }); T.eq(key, "notready", "the character is not ready")
	key = state({ market = "none", hasList = false }); T.eq(key, "nolist", "no list: run a Full Scan")
	key, text = state({ market = "none", hasList = false, dui = false }); T.eq(key, "nolistown", "no list: our own read")
	-- (The button's name in the look's accent, as the tours write it; never a fixed gold.)
	T.check(not text:find("|cffffd100", 1, true), "not the fixed gold: " .. text)
	local realGuide = NS.Guide
	NS.Guide = { Pop = function(t) return "<accent>" .. t .. "</accent>" end }
	local _, accented = state({ market = "none", hasList = false, dui = false })
	T.check(accented:find("<accent>Scan the Auction House</accent>", 1, true), "through the guide's accent: " .. accented)
	NS.Guide = realGuide
	key, text = state({ market = "none", hasList = false, dui = false, other = "Auctionator" })
	T.eq(key, "nolistother", "no list: another addon's full scan"); T.check(text:find("Auctionator", 1, true), "names it: " .. text)
	key, text = state({ market = "reading", hasList = false, done = 1200, total = 30000 })
	T.eq(key, "reading", "the first list is being read"); T.check(text:find("1200 of 30000", 1, true), "with its progress: " .. text)
	key = state({ market = "reading", hasList = false, done = 0, total = 0 }); T.eq(key, "asking", "asked, no rows yet")
	key = state({ market = "reading", listed = 3 }); T.eq(key, nil, "a list being read again still shows the old rows")
	key = state({ listed = 2, scoring = true }); T.eq(key, nil, "rows found so far show while the rest is scored")
	key, text = state({ scoring = true, left = 420 }); T.eq(key, "scoring", "nothing found yet, still scoring")
	T.check(text:find("420", 1, true), "says how many are left")
	key = state({ fight = true }); T.eq(key, "fight", "a fight")
	key, text = state({ over = 850000 }); T.eq(key, "over", "only the max price hides upgrades")
	T.check(text:find("85g", 1, true), "and says what it would take: " .. text)
	-- the price named is the cheapest hidden row, not the biggest gain (the audit of 2026-12-08)
	key, text = state({ spend = { nCut = 1, cut = { HEAD = { price = 100000 } }, cutLow = { HEAD = { price = 10000 } } } })
	T.eq(key, "spend", "only the max spend leaves slots out"); T.check(text:find(" 1g ", 1, true), "the cheapest row's price: " .. text)
	T.eq(Window.Over({ over = { HEAD = { price = 100000 } }, overLow = { HEAD = { price = 20000 } } }), 20000,
		"max price: the cheapest hidden row")
	key = state({}); T.eq(key, "nothing", "nothing to buy")
	for _, f in ipairs({ { enabled = false }, { who = false }, { market = "none", hasList = false }, { fight = true }, {} }) do
		local _, sentence = state(f)
		T.check(type(sentence) == "string" and sentence:match("%.$"), "a plain sentence: " .. tostring(sentence))
	end
end)

T.case("where the window goes", function()
	T.eq(Window.Mode(true, true, false, false), "docked", "beside the open Auction House")
	T.eq(Window.Mode(true, true, true, false), "tab", "folded: only its tab")
	T.eq(Window.Mode(true, true, true, true), "tab", "folded wins over an earlier free opening")
	T.eq(Window.Mode(true, false, false, false), "hidden", "docking off: not by itself")
	T.eq(Window.Mode(true, false, true, true), "free", "docking off: on its own when opened")
	T.eq(Window.Mode(false, true, false, true), "free", "no Auction House: on its own")
	T.eq(Window.Mode(false, true, false, false), "hidden", "no Auction House, not opened")
	-- the host's left and right edges and the screen, all in the same units
	T.eq(Window.DockSide({ left = 16, right = 976 }, 1920, 340), "right", "room on the right")
	T.eq(Window.DockSide({ left = 900, right = 1860 }, 1920, 340), "left", "no room on the right: the left")
	T.eq(Window.DockSide({ left = 200, right = 1700 }, 1920, 340), nil, "room on neither side")
	T.eq(Window.DockSide({ left = 0, right = 1580 }, 1920, 340), "right", "exactly enough is enough")
	T.eq(Window.DockSide({ left = 340, right = 1900 }, 1920, 340), "left", "on the left too")
	T.eq(Window.DockSide({ left = 16, right = 976 }, 1280, 340 * 1.3), nil, "a scaled-up window needs more room")
	T.eq(Window.DockSide({ left = 16 }, 1920, 340), nil, "a host that cannot be measured docks nowhere")
	T.eq(Window.DockSide(nil, 1920, 340), nil, "nor one that is not there")
end)

T.case("the max price ladder", function()
	T.eq(Window.StepPrice(50, 1), 75, "up"); T.eq(Window.StepPrice(50, -1), 40, "down")
	T.eq(Window.StepPrice(0.1, -1), 0.1, "never under the first step (10 silver)")
	T.eq(Window.StepPrice(1, -1), 0.5, "under a gold: silver steps")
	T.eq(Window.StepPrice(0.25, 1), 0.5, "and back up")
	T.eq(Window.StepPrice(1000, 1), 0, "past the top is no limit"); T.eq(Window.StepPrice(0, 1), 0, "which stays")
	T.eq(Window.StepPrice(0, -1), 1000, "down from no limit")
	T.eq(Window.StepPrice(55, 1), 75, "from a value the options slider set: the next step up")
	T.eq(Window.StepPrice(55, -1), 50, "or down")
	for gold = 0, 1000, 5 do
		local up, down = Window.StepPrice(gold, 1), Window.StepPrice(gold, -1)
		T.check((up == 0 or up > gold) and down > 0 and (gold == 0 or down < gold or down == 0.1), "every step moves the right way (" .. gold .. ")")
	end
	T.eq(Window.StepSpend(5, -1), 2, "max spend steps under 5 gold too"); T.eq(Window.StepSpend(1, -1), 1, "never under 1 gold")
end)

T.case("money typed in a box: gold, silver and copper", function()
	local P = Window.ParseMoney
	T.eq(P("1g 50s 25c"), 15025, "all three coins"); T.eq(P("50s"), 5000, "silver alone"); T.eq(P("25c"), 25, "copper alone")
	T.eq(P("1G50S"), 15000, "capitals, no spaces"); T.eq(P("  2g  "), 20000, "spaces around")
	T.eq(P("5"), 50000, "a plain number is gold, as before"); T.eq(P("1.5"), 15000, "1.5 is 1g 50s"); T.eq(P("0,5"), 5000, "a comma for the point")
	T.eq(P(""), 0, "empty: no limit"); T.eq(P("0"), 0, "0: no limit")
	T.eq(P("abc"), nil, "words it can't read"); T.eq(P("5x"), nil, "a coin it doesn't know"); T.eq(P("5g abc"), nil, "a stray word")
	T.eq(P("-5"), nil, "below zero")
	T.eq(Window.MoneyInput(15025), "1g 50s 25c", "the box shows all three"); T.eq(Window.MoneyInput(5000), "50s", "only the coins there are")
	T.eq(Window.MoneyInput(0), "", "nothing: empty, so the box shows No Limit")
	T.eq(Window.Copper(0.5), 5000, "a setting of 0.5 gold is 50 silver"); T.eq(Window.Copper(0.0025), 25, "and 0.0025 is 25 copper")
	for _, c in ipairs({ 1, 99, 100, 15025, 999999 }) do T.eq(P(Window.MoneyInput(c)), c, "what the box shows reads back (" .. c .. ")") end
end)

T.case("the search text", function()
	T.eq(Window.SearchText({ name = "Jade Ring of the Bear" }), "Jade Ring of the Bear", "the whole name, suffix and all")
	T.eq(Window.SearchText({ name = "  Cutthroat's Pants of the Bandit " }), "Cutthroat's Pants of the Bandit", "trimmed")
	T.eq(Window.SearchText({ link = "|cff1eff00|Hitem:15139::::::::33:1489:::1:12751::::::|h[Cutthroat's Pants of the Bandit]|h|r" }),
		"Cutthroat's Pants of the Bandit", "from a full link when the name is missing")
	T.eq(Window.SearchText({ name = "|cff1eff00Jade Ring|r" }), "Jade Ring", "color codes are not searched")
	T.eq(Window.SearchText({ link = "item:15139" }), nil, "nothing to search for without a name")
	T.eq(Window.SearchText({ name = "" }), nil, "or with an empty one"); T.eq(Window.SearchText(nil), nil, "or no row")
	-- a row as the job makes it carries the rolled item's own name
	T.reset()
	gear({ id = 7001, name = "Jade Ring", equipLoc = "INVTYPE_FINGER" })
	local rolled = gear({ id = 7001, suffix = 1204, name = "Jade Ring of the Bear", equipLoc = "INVTYPE_FINGER", raw = str(9) })
	local job = Rank.Job(NS.Compare.Context({ class = "WARRIOR", level = 60, weights = { STR = 1 } }, {}, {}))
	job:Add("item:" .. Stats.Key(rolled), 100)
	job:Run()
	T.eq(#job.rows, 1, "the saved key scores as the roll")
	T.eq(Window.SearchText(job.rows[1]), "Jade Ring of the Bear", "and is searched by the roll's name")
end)

T.case("the search hand-off", function()
	local asked = {}
	w.ahmod.ns.BuyPage = { Submit = function(text, anywhere)
		asked[#asked + 1] = text
		asked.anywhere = anywhere
		return true
	end }
	w.ahmod.ns.Window = { frame = { tab = "sell" } }
	w.ahmod.ns.Window.ShowTab = function(id)
		asked[#asked + 1] = "tab:" .. id
		w.ahmod.ns.Window.frame.tab = id
	end
	local host = { shown = true }
	function host:IsVisible() return self.shown end
	function host.GetEffectiveAlpha() return 1 end
	function host.GetLeft() return 16 end
	rawset(_G, "DaylightUIAuctionHouse", host)
	ah.open = true
	w.fire("AUCTION_HOUSE_SHOW")
	T.eq(Window.Search({ name = "Jade Ring of the Bear" }), true, "handed to Daylight UI")
	T.eq(asked[1], "tab:buy", "the Buy tab first"); T.eq(asked[2], "Jade Ring of the Bear", "then the search")
	T.eq(asked.anywhere, true, "in every category, not only the one picked there")
	T.eq(Window.Search({ name = "Onyx Ring" }), true, "again"); T.eq(asked[3], "Onyx Ring", "already on Buy: only the search")
	-- a Daylight UI that changed: the chat line
	w.ahmod.ns.BuyPage = nil
	local lines = #w.chat
	T.eq(Window.Search({ name = "Onyx Ring" }), false, "not handed over")
	T.eq(#w.chat, lines + 1, "one chat line"); T.check(w.chat[#w.chat]:find("Type Onyx Ring in", 1, true), "saying what to type: " .. w.chat[#w.chat])
	w.ahmod.ns.BuyPage = { Submit = function() error("changed") end }
	T.eq(Window.Search({ name = "Onyx Ring" }), false, "a Submit that raises is caught"); T.eq(#w.chat, lines + 2, "and the player is told")
	-- the window not on screen, the Auction House closed: a click only selects
	host.shown = false
	ah.open = false
	w.fire("AUCTION_HOUSE_CLOSED")
	T.eq(Window.Search({ name = "Onyx Ring" }), false, "nothing to hand to"); T.eq(#w.chat, lines + 2, "and no chat line away from an Auction House")
	rawset(_G, "DaylightUIAuctionHouse", false)
	w.advance(3)
end)

T.case("scoring in slices, then arranging again without scoring again", function()
	T.reset()
	local worn = gear({ raw = str(10) })
	local cheap = gear({ name = "Cheap", raw = str(12) })       -- +20% for 2g: 10 per gold
	local big = gear({ name = "Big", raw = str(20) })           -- +100% for 40g: 2.5 per gold
	local dear = gear({ name = "Dear", raw = str(30) })         -- +200% for 400g: over the default 50g
	local tiny = gear({ name = "Tiny", raw = str(10.2) })       -- +2%: under the smallest gain
	local helm = gear({ name = "Helm", equipLoc = "INVTYPE_HEAD", raw = str(5) })   -- an empty slot
	local list = { { cheap, 20000 }, { big, 400000 }, { dear, 4000000 }, { tiny, 100 }, { helm, 5000 } }
	for i = 1, 600 do list[#list + 1] = { gear({ raw = str(1) }), 100 + i } end      -- 600 that are no upgrade
	setup(list)
	WORLD.worn[5] = worn
	show(false)
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	T.eq(Window.S.stale, true, "a window that is not up does not score")
	T.eq(Window.S.job, nil, "no job yet")
	Window.Refresh()
	T.eq(Window.S.job, nil, "asked to refresh while it is not up: still nothing")

	w.clockStep = 0.4     -- (a look at the clock costs 0.4 ms: a slice of 3 ms is a handful of items)
	show(true)
	local job = Window.S.job
	T.check(job ~= nil and Window.S.running, "a job runs once it is up")
	w.frames(1)
	T.eq(job.seen, 0, "the first tick paints, it does not score")
	w.frames(8)
	T.check(job.seen > 0 and job.seen < 60, "then it feeds and scores in slices (" .. job.seen .. " scored after eight more frames)")
	T.check(scored(), "to its end")
	w.clockStep = 0.05
	T.eq(job.seen, 605, "every saved item was looked at"); T.eq(job:Done(), true, "and the job is done")
	local view = Window.S.view
	T.eq(#job.rows, 5, "five upgrades found")
	T.eq(view.listed, 3, "three shown: the dear one is over the max price, the tiny one under the smallest gain")
	T.eq(view.groups.CHEST[1].name, "Cheap", "most per gold first"); T.eq(view.groups.CHEST[2].name, "Big", "then the next")
	T.eq(view.groups.HEAD[1].name, "Helm", "the empty slot's pick")
	T.eq(Window.GainText(view.groups.HEAD[1]), "Empty Slot", "an empty slot in words")
	T.eq(Window.GainText(view.groups.CHEST[1]), "20% better", "a gain as a percent, with what it is")
	T.eq(Window.Over(view), 4000000, "what the max price hides")
	local model = Window.S.model
	T.eq(#model, 2, "two slot rows"); T.eq(model[1].group, "HEAD", "in slot order"); T.eq(model[2].more, 1, "chest has one alternative")

	-- the controls: arranged again, never scored again (once a frame, on the next one)
	local stats, seen = WORLD.calls.ItemStats, job.seen
	local set = w.set
	local function wset(path, value) set(path, value); w.frames(1) end
	wset("mode", "biggest")
	T.check(Window.S.job == job, "the same job after the mode switch")
	T.eq(Window.S.view.groups.CHEST[1].name, "Big", "biggest gain first now")
	wset("maxPrice", 500)
	T.eq(Window.S.view.groups.CHEST[1].name, "Dear", "a higher max price lets the dear one in"); T.eq(Window.S.view.listed, 4, "four shown")
	wset("maxPrice", 0)
	T.eq(Window.S.view.listed, 4, "no limit: the same four")
	wset("minGain", 0)
	T.eq(Window.S.view.listed, 5, "no smallest gain: the tiny one too")
	wset("maxPrice", 1)
	T.eq(Window.S.view.listed, 2, "one gold: only the two cheapest")
	T.eq(Window.EmptyState(Window.Facts()), nil, "rows to show")
	wset("minGain", 3); wset("maxPrice", 0); wset("mode", "perGold")
	local arranged = NS.Perf.Sum("arrange")
	set("maxPrice", 5); set("maxPrice", 6); set("maxPrice", 0); w.frames(1)
	T.eq(NS.Perf.Sum("arrange") - arranged, 1, "a slider's burst of steps is one arrangement")
	T.eq(job.seen, seen, "nothing was scored again"); T.eq(WORLD.calls.ItemStats, stats, "and no item was read again")
	T.check(Window.S.job == job and not Window.S.running, "still the one finished job")

	-- what is owned unchanged: the same job; changed: a new one
	Window.Refresh()
	T.check(Window.S.job == job and not Window.S.running, "a refresh with nothing changed keeps the job, and scores nothing")
	WORLD.worn[5] = big
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)
	w.set("maxPrice", 50)
	w.frames(2)
	T.check(Window.S.job ~= job, "new gear on: scored again")
	T.check(scored(), "to its end")
	T.eq(Window.S.view.groups.CHEST, nil, "nothing under 50g beats the new chest")
	T.eq(Window.S.view.over.CHEST.name, "Dear", "the dear one would")
	local facts = Window.Facts()
	facts.listed = 0   -- (as if the helm were not for sale)
	local key, text = Window.EmptyState(facts)
	T.eq(key, "over", "with only that left, the hint"); T.check(text:find("4000000c", 1, true), "names its price: " .. text)
end)

T.case("items the game had not loaded: parked, asked for, scored when they come", function()
	T.reset()
	show(false)
	local late = gear({ name = "Late", raw = str(50), loaded = false })
	local lateID = Stats.ItemID(late)
	setup({ { late, 100 }, { gear({ raw = str(1) }), 100 } })
	-- (the scan saw the item; a later session's cache does not have it)
	WORLD.items[T_ident(late)].loaded = false
	Stats.Forget()
	show(true)
	w.frames(6)
	local job = Window.S.job
	T.eq(job.nParked, 1, "one is parked"); T.eq(#job.rows, 1, "the other is an upgrade for the empty slot")
	T.eq(Window.S.running, true, "the job is not done while an item is out")
	T.eq(WORLD.requested[#WORLD.requested], lateID, "the game was asked for it")
	local asked = #WORLD.requested
	w.advance(2)
	T.eq(#WORLD.requested, asked, "once, not on every tick")
	-- item data for other things: nothing happens
	local seen = job.seen
	for _ = 1, 500 do w.fire("GET_ITEM_INFO_RECEIVED", 987654, true) end
	w.frames(3)
	T.eq(job.seen, seen, "events for items that are not ours score nothing")
	T.load(late)
	w.fire("GET_ITEM_INFO_RECEIVED", lateID, true)
	T.check(scored(), "its own event finishes the job")
	T.eq(job.seen, seen + 1, "only the late item was scored"); T.eq(job.nParked, 0, "nothing left waiting")
	T.eq(Window.S.view.groups.CHEST[1].name, "Late", "and it is the best pick now")
	T.eq(Window.Facts().unread, 0, "nothing unread")
end)

T.case("a job whose items never arrive ends, and the window says how many could not be read", function()
	T.reset()
	show(false)
	local never, never2 = gear({ name = "Never", raw = str(50) }), gear({ name = "Never 2", raw = str(60) })
	setup({ { never, 100 }, { never2, 100 }, { gear({ name = "Fine", raw = str(5) }), 100 } })
	WORLD.items[T_ident(never)].loaded = false
	WORLD.items[T_ident(never2)].loaded = false
	Stats.Forget()
	show(true)
	w.advance(3)
	T.eq(Window.S.running, true, "still waiting after three seconds")
	local stats, infos = WORLD.calls.ItemStats, WORLD.calls.ItemInfo
	w.advance(20)
	T.eq(Window.S.running, false, "it ends by itself"); T.eq(Window.S.job:Done(), true, "done")
	T.eq(Window.S.job.gaveUp, 2, "two given up")
	T.eq(WORLD.calls.ItemStats, stats, "and it did not hammer the game meanwhile: no stat call"); T.eq(WORLD.calls.ItemInfo, infos, "no item info call")
	T.eq(#WORLD.requested, 4, "each asked for twice in all")
	T.eq(Window.Facts().unread, 2, "the window knows")
	local debug = table.concat(Window.Debug(), "\n")
	T.check(debug:find("job done", 1, true) and debug:find("2 given up", 1, true), "and /gear debug says so: " .. debug)
	local timers = #w.timers
	w.advance(5)
	T.check(#w.timers <= timers, "a finished job leaves no ticking behind")
end)

T.case("nothing is scored while the window is hidden or folded", function()
	T.reset()
	show(false)
	local list = {}
	for i = 1, 300 do list[i] = { gear({ raw = str(i % 30) }), 100 + i } end
	setup(list)
	local stats = WORLD.calls.ItemStats or 0
	local before = Window.S.job
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(1)
	Window.Dirty(true); w.advance(1)
	for _ = 1, 500 do w.fire("GET_ITEM_INFO_RECEIVED", 5, true) end
	w.advance(2)
	T.check(Window.S.job == before, "no new job while it is away"); T.eq((WORLD.calls.ItemStats or 0), stats, "no item read")
	T.eq(Window.S.stale, true, "what changed is remembered")
	-- shown: it scores; hidden part way: it stops; shown again: it goes on with the same job
	w.clockStep = 0.4
	show(true)
	w.frames(8)
	local job = Window.S.job
	local seen = job.seen
	T.check(job ~= before and seen > 0 and seen < 300, "a new job, part way (" .. seen .. ")")
	show(false)
	w.frames(40)
	T.eq(job.seen, seen, "hidden: not one more item")
	show(true)
	Window.S.ticking = false   -- (the frame's OnShow starts the ticking again; without a frame the test does)
	Window.Refresh()
	w.frames(3)
	w.clockStep = 0.05
	T.check(scored(), "shown again: the same job goes on to its end"); T.check(Window.S.job == job, "the same job")
	T.eq(job.seen, 300, "everything looked at exactly once")
end)

T.case("scoring waits for the Auction House's list to be read", function()
	T.reset()
	show(true)
	local list = {}
	for i = 1, 40 do list[i] = { gear({ raw = str(i) }), 100 + i } end
	setup(list)
	T.check(scored(), "scored")
	local first = Window.S.job
	-- a new, longer list arrives: while it is read nothing is scored
	for i = 1, 5000 do ah.rows[#ah.rows + 1] = { itemID = Stats.ItemID(list[i % 40 + 1][1]), link = list[i % 40 + 1][1], buyout = 50, count = 1 } end
	ah.rows[#ah.rows + 1] = { itemID = 1, link = gear({ id = 880001, name = "New", raw = str(90) }), buyout = 7, count = 1 }
	ah.rows[#ah.rows].itemID = 880001
	w.fire("REPLICATE_ITEM_LIST_UPDATE")
	for _ = 1, 60 do if not Market.Looking() then break end w.frames(1) end
	w.frames(2)
	T.eq(Market.State(), "reading", "the list is being read")
	local stats = WORLD.calls.ItemStats
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.5)
	Window.Refresh(true)
	T.eq(Market.State(), "reading", "still reading")
	T.check(Window.S.job == first and not Window.S.running, "no new job while the list is read")
	T.eq(WORLD.calls.ItemStats, stats, "and no item scored")
	for _ = 1, 600 do
		if Market.State() ~= "reading" then break end
		w.frames(1)
	end
	T.check(scored(), "one job when the list is saved")
	T.check(Window.S.job ~= first, "a new one"); T.eq(Window.S.view.groups.CHEST[1].name, "New", "with the new list's best")
	T.eq(NS.Perf.Sum("job") >= 2, true, "counted")
end)

T.case("a slice of scoring keeps to its time whatever an item costs", function()
	T.reset()
	show(false)
	local list = {}
	for i = 1, 400 do list[i] = { gear({ raw = str(i % 50) }), 100 + i } end
	setup(list)
	show(true)
	w.frames(2)
	-- cheap items: many a tick; dear items (each look at the clock costs 1 ms here): few
	local job = Window.S.job
	local function perTick(step)
		w.clockStep = step
		local before = job.seen
		w.frames(1)
		return job.seen - before
	end
	local cheap = perTick(0.01)
	local dear = perTick(1)
	local dearer = perTick(2.9)
	w.clockStep = 0.05
	T.check(cheap > 20, "cheap items: many in a tick (" .. cheap .. ")")
	T.check(dear >= 1 and dear <= 3, "dear items: the tick ends after two or three (" .. dear .. ")")
	T.check(dearer <= 1, "an item as dear as the whole slice: one, and the tick ends (" .. dearer .. ")")
	T.check(scored(), "to the end")
end)

T.case("a flood of item-data events rebuilds and repaints next to nothing", function()
	T.reset()
	show(false)
	local list = {}
	for i = 1, 60 do list[i] = { gear({ raw = str(i) }), 100 + i } end
	setup(list)
	show(true)
	T.check(scored(), "scored")
	local job = Window.S.job
	local walks, jobs, refreshes, paints = WORLD.calls.BagLinks, NS.Perf.Sum("job"), NS.Perf.Sum("refresh"), NS.Perf.Sum("paint")
	local seen, stats = job.seen, WORLD.calls.ItemStats
	for _ = 1, 100 do
		for k = 1, 50 do w.fire("GET_ITEM_INFO_RECEIVED", 400000 + k, true) end
		w.frames(1)
	end
	w.advance(2)
	T.check(Window.S.job == job, "5,000 events: the same job"); T.eq(job.seen, seen, "nothing scored again")
	T.eq(WORLD.calls.ItemStats, stats, "no item read"); T.eq(WORLD.calls.BagLinks, walks, "what is owned not read again")
	T.eq(NS.Perf.Sum("job"), jobs, "no new job"); T.eq(NS.Perf.Sum("refresh"), refreshes, "no refresh")
	T.eq(NS.Perf.Sum("paint"), paints, "no paint"); T.eq(Window.S.running, false, "nothing running")
	T.eq(NS.Perf.Sum("itemEvents"), 0, "and not one of them reached us: nothing of ours waited (GloweyLib's Items.lua)")
end)

T.case("a new list is a new job; switched off is no job", function()
	local job = Window.S.job
	local id = Stats.ItemID(job.rows[1].link)
	show(false)
	ah.rows[#ah.rows + 1] = { itemID = id, link = T.link(id), buyout = 5, count = 1 }
	w.fire("REPLICATE_ITEM_LIST_UPDATE")
	w.advance(5)
	T.eq(Market.List().rows, 61, "the new list is in")
	T.eq(Window.S.stale, true, "MarketChanged marks the hidden window stale")
	show(true)
	T.check(Window.S.job ~= job, "scored from the new list")
	T.check(scored(), "to its end")
	w.set("enabled", false)
	w.frames(2)
	T.eq(Window.S.job, nil, "switched off: no job"); T.eq((Window.EmptyState(Window.Facts())), "off", "and the window says so")
	w.set("enabled", true)
	w.frames(2)
	T.check(scored(), "and on again")
end)

-- Not pixels, but every line of the frame code run once on stand-in widgets (a method that does
-- not exist, a nil compared, a state that cannot be left would raise here): built, painted with
-- rows and without, docked right and left, folded, loose, free, dragged, and its controls pressed.
T.case("the frames: built, placed and pressed on stand-in widgets", function()
	Window.IsShown = realShown
	local A = w.DUI.API
	local skinned = 0
	A.Skin = function() skinned = skinned + 1 end
	A.Text = function(parent)
		local t = w.widget(parent)
		t.GetStringWidth = function() return 60 end
		t.GetStringHeight = function() return 13 end
		return t
	end
	A.Button = function(parent, text)
		local b = w.widget(parent)
		b.text = w.widget(b)
		b.text:SetText(text)
		b.FitWidth = function(min) b:SetWidth(min or 90) end
		return b
	end
	A.Input = function(parent)
		local e = w.widget(parent)
		e.focused = false
		e.HasFocus = function() return e.focused end
		e.SetFocus = function() e.focused = true end
		e.ClearFocus = function()
			if not e.focused then return end
			e.focused = false
			if e.lost then e.lost(e) end
		end
		e.HookScript = function(_, name, fn) if name == "OnEditFocusLost" then e.lost = fn end end
		return e
	end
	A.Close = function(parent, onClick)
		local b = w.widget(parent)
		b:SetScript("OnClick", onClick)
		return b
	end
	A.Colors = function() return { TITLE = { 1, 1, 1 }, VALUE = { 1, 1, 1 }, TEXT = { 1, 1, 1 }, LABEL = { 1, 1, 1 }, GOOD = { 0, 1, 0 } } end
	A.Accent = function() return 0.3, 0.8, 0.5 end
	A.Media = function(file) return "media/" .. file end
	local screen = w.widget()
	screen.width = 1920
	rawset(_G, "UIParent", screen)
	local tip = w.widget()
	tip.shown = false
	rawset(_G, "GameTooltip", tip)
	-- A stand-in for Host.lua's calls (ns.Host): what the window hands it is kept; Daylight UI's
	-- global scale is 0.5 here, so a window given it shows.
	local hosted, spots = {}, {}
	NS.Host = {
		Window = function(frame, opts) hosted[frame] = opts return true end,
		Scaled = function(frame, opts) hosted.scaled = { frame = frame, opts = opts } end,
		Rescale = function(frame)
			local o = hosted.scaled.opts
			frame:SetScale(o.own() * (o.docked() and 1 or 0.5))
		end,
		Moved = function() hosted.moved = (hosted.moved or 0) + 1 end,
		Spot = function(key, legacy)
			local s = {}
			function s.Get()
				if spots[key] then return spots[key] end
				local old = legacy.get()
				if old then spots[key] = old; legacy.clear() end
				return old
			end
			function s.Save(t) spots[key] = t return true end
			return s
		end,
	}
	local followed = {}
	NS.Pad = { On = function() return true end, Follow = function(frame, close) followed[frame] = close or true end,
		Stick = function() end, Settle = function(aim) followed.aim = aim end }

	T.reset()
	local worn = gear({ raw = str(10) })
	local a, b = gear({ name = "A", raw = str(12) }), gear({ name = "B", raw = str(14) })
	local c = gear({ name = "C", equipLoc = "INVTYPE_HEAD", raw = str(3) })
	setup({ { a, 100 }, { b, 300 }, { c, 50 } })
	WORLD.worn[5] = worn
	w.fire("PLAYER_EQUIPMENT_CHANGED"); w.advance(0.4)

	Window.failed = nil
	T.eq(Window.Open(), true, "it opens")
	local f, tab = Window.frame, Window.tab
	T.check(f ~= nil and f:IsShown(), "shown"); T.eq(Window.S.mode, "free", "on its own (no Auction House window)")
	T.check(followed[f] ~= nil and followed[tab] ~= nil, "the window and its tab are given to the controller kit")
	T.check(hosted[f] ~= nil and type(hosted[f].close) == "function", "the window is given to Host.Window, with its Escape")
	T.eq(hosted.scaled.frame, f, "and to Host.Scaled")
	T.eq(hosted[f].room(), true, "on its own: in Daylight UI's window room"); T.eq(f:GetScale(), 0.5, "with Daylight UI's scale")
	T.check(scored(), "scored on showing")
	T.eq(#Window.S.model, 2, "two slot rows"); T.check(f.first ~= nil and f.first.entry.group == "HEAD", "the first row is the first slot")
	T.check(skinned > 0, "the shell is laid out"); T.check(not tab:IsShown(), "no tab on its own")
	T.eq(f.padFirst(), f.first, "the controller starts on the first row")

	-- a list read 24 hours ago or more says "Prices Outdated" under its age, in the warning ink;
	-- decided when the window paints (a scan saved, a refresh), never on a timer
	local function aged(seconds)
		Market.Saved().at = Market.Now() - seconds
		Window.Refresh(false)
		scored()
		w.frames(2)
	end
	local inked
	f.outdated.SetTextColor = function(_, r, g, bl) inked = { r, g, bl } end
	T.check(not f.outdated:IsShown(), "a fresh list: no Prices Outdated line")
	aged(23 * 3600 + 59 * 60)
	T.check(not f.outdated:IsShown(), "23 h 59 min old: still fresh")
	aged(24 * 3600)
	T.check(f.outdated:IsShown(), "24 h old: the line shows"); T.eq(f.outdated:GetText(), "Prices Outdated", "and says so")
	T.check(inked and inked[1] == 1 and inked[2] == 0.76, "in the warning ink")
	T.check(not f.sub:GetText():find("Prices Outdated", 1, true), "said once, not again in the line above")
	T.check(f.sub:GetText():find("^Scoring gear for "), "the line under the title names the spec: " .. f.sub:GetText())
	-- scored with Custom (the Spec picker): the line says so; a Custom worth nothing says where to set it
	local realWho = NS.Who
	NS.Who = function() return { class = "WARRIOR", spec = "CUSTOM", level = 60, weights = { STR = 1 } } end
	T.check(Window.SubText(Window.Facts()):find("^Scoring gear with Custom weights, level 60%."), "Custom: " .. Window.SubText(Window.Facts()))
	NS.Who = function() return { class = "WARRIOR", spec = "CUSTOM", level = 60, weights = { STR = 0 } } end
	T.check(Window.SubText(Window.Facts()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find("^Custom weights are all 0: set them on the Stat Weights page%."),
		"an empty Custom: " .. Window.SubText(Window.Facts()))
	NS.Who = realWho
	-- (Laid over the list, its rows greyed out under it, 2026-11-28; the overlay takes no clicks.)
	T.check(f.first and f.first.dimmed == true, "the rows are greyed out")
	T.check(f.scroll.outdatedOver and f.scroll.outdatedOver:IsShown(), "the overlay is over the list")
	T.check(not (f.scroll.outdatedOver.IsMouseEnabled and f.scroll.outdatedOver:IsMouseEnabled()), "and lets clicks through to the rows")
	-- (A row whose price a search confirmed since is not outdated: in full color, the rest grey.)
	local checkedRow = f.first.entry.row
	checkedRow.checkedAt = Market.Now() - 60
	Window.Rearrange()
	w.frames(2)
	T.check(f.first.entry.row == checkedRow and not f.first.dimmed, "a price checked a minute ago: in full color")
	checkedRow.checkedAt = Market.Now() - 25 * 3600
	Window.Rearrange()
	w.frames(2)
	T.check(f.first.dimmed == true, "checked over a day ago: outdated again")
	checkedRow.checkedAt = nil
	aged(30 * 3600)
	T.check(f.outdated:IsShown() and Window.Facts().outdated == true, "older still: still outdated")
	aged(0)
	T.check(not f.outdated:IsShown(), "a new scan: the line goes")
	T.check(f.first and not f.first.dimmed, "a new scan: the rows in full color again")

	-- a slot row opens its alternatives; an alternative row is drawn; a second click closes them
	local chest
	for _, child in ipairs(w.frames_) do
		if child.entry and child.entry.group == "CHEST" and child.entry.kind == "slot" then chest = child end
	end
	T.check(chest ~= nil and chest.entry.more == 1, "the chest row has one alternative")
	chest:Click()
	T.eq(Window.S.selected, "CHEST", "selected"); T.eq(#Window.S.model, 3, "its alternative is listed")
	T.eq(followed.aim, chest, "the controller's cursor stays on the row pressed")
	chest.scripts.OnEnter(chest)
	T.check(tip:IsShown(), "hovering a row shows the item's tooltip")
	-- beside it, the piece it replaces (CompareTip.lua)
	local rep = chest.entry.row.replaces
	T.check(rep ~= nil and rep.link ~= nil, "the chest row says what it replaces")
	local ct
	for _, fr in ipairs(w.frames_) do if fr.name == "GloweyGearCompareTip" then ct = fr end end
	T.check(ct ~= nil and ct:IsShown(), "hovering shows the comparison beside the item's tooltip")
	T.check(chest.UpdateTooltip ~= nil, "the row keeps it placed while hovered")
	chest.UpdateTooltip(chest)
	chest.scripts.OnLeave(chest)
	T.check(not tip:IsShown(), "and leaving hides it")
	T.check(not ct:IsShown(), "and the comparison with it")
	chest:Click()
	T.eq(Window.S.selected, nil, "a second click closes it"); T.eq(#Window.S.model, 2, "back to two rows")
	-- (The owner's screenshot, 2026-12-08: a row with the ">" had its percent and price left of the
	-- rows without one. One right edge for every row, arrow or not.)
	local edges = {}
	for _, child in ipairs(w.frames_) do
		if child.entry and child.entry.kind == "slot" and child:IsShown() then
			local p = child.gain.points and child.gain.points[1]
			local q = child.price.points and child.price.points[1]
			edges[#edges + 1] = { more = child.entry.more > 0, gainX = p and p[4], priceTo = q and q[2] }
		end
	end
	local withArrow, without
	for _, e in ipairs(edges) do
		if e.more then withArrow = e else without = e end
	end
	T.check(withArrow ~= nil and without ~= nil, "a row with the arrow and one without")
	T.eq(withArrow and withArrow.gainX, without and without.gainX, "the percent ends on the same right edge")
	T.check(withArrow and withArrow.priceTo ~= nil, "the price hangs under the percent")

	-- the controls write the same settings as the options page
	w.set("maxPrice", 50)
	f.plus:Click(); T.eq(NS.Get("maxPrice"), 75, "plus: the next step up")
	f.minus:Click(); f.minus:Click(); T.eq(NS.Get("maxPrice"), 40, "minus: down")
	-- an amount typed in a box, Enter: the setting (exact, off the ladder); empty is no limit
	f.value:SetFocus(); f.value:SetText("123"); f.value.scripts.OnEnterPressed(f.value)
	T.eq(NS.Get("maxPrice"), 123, "a typed max price is kept as typed")
	f.value:SetFocus(); f.value:SetText("1g 50s 25c"); f.value.scripts.OnEnterPressed(f.value)
	T.eq(NS.Get("maxPrice"), 1.5025, "gold, silver and copper typed: kept as gold to the copper")
	T.eq(NS.RankOptions(30).maxPrice, 15025, "and read as 15025 copper")
	w.frames(1); T.eq(f.value:GetText(), "1g 50s 25c", "the box shows it in coins")
	f.value:SetFocus(); f.value:SetText("lots"); f.value.scripts.OnEnterPressed(f.value)
	T.eq(NS.Get("maxPrice"), 1.5025, "text it can't read keeps the setting")
	f.value:SetFocus(); f.value:SetText("123"); f.value.scripts.OnEnterPressed(f.value)
	T.check(not f.value:HasFocus(), "and the box lets go")
	f.plus:Click(); T.eq(NS.Get("maxPrice"), 150, "plus from a typed amount: the next step up")
	f.spend:SetFocus(); f.spend:SetText("750"); f.spend.scripts.OnEnterPressed(f.spend)
	T.eq(NS.Get("maxSpend"), 750, "a typed max spend")
	f.spendPlus:Click(); T.eq(NS.Get("maxSpend"), 1000, "its plus steps up")
	w.frames(3)
	-- (Pilot, Gear-3: what the picks cost sits right above the Max Spend box, not under the title.)
	T.check(f.spendNote.shown and (f.spendNote:GetText() or ""):find("in all, of ", 1, true), "the spend note above its box: " .. tostring(f.spendNote:GetText()))
	T.check(not f.sub:GetText():find("max spend", 1, true), "and not in the line under the title")
	f.spend:SetFocus(); f.spend:SetText(""); f.spend.scripts.OnEnterPressed(f.spend)
	T.eq(NS.Get("maxSpend"), 0, "emptied: no limit")
	w.frames(3)
	T.check(not f.spendNote.shown, "no max spend: no spend note")
	f.value:SetFocus(); f.value:SetText("999"); f.value.scripts.OnEscapePressed(f.value)
	T.eq(NS.Get("maxPrice"), 150, "Escape keeps the setting as it was")
	-- the options page's row: the same box, built into a row of its own (a custom row)
	local row = _G.CreateFrame("Frame", nil, f)
	Window.MoneyRow(row, "maxSpend", "Max Spend for All Slots", "desc", Window.StepSpend)
	row.box:SetFocus(); row.box:SetText("75s"); row.box.scripts.OnEnterPressed(row.box)
	T.eq(NS.Get("maxSpend"), 0.75, "the options row takes silver")
	T.eq(row.box:GetText(), "75s", "and shows it in coins")
	row.plus:Click(); T.eq(NS.Get("maxSpend"), 1, "its plus steps up to a gold")
	T.eq(row.box:GetText(), "1g", "shown again after the step")
	NS.SetSetting("maxSpend", 0); row.MoneyShow(); T.eq(row.box:GetText(), "", "no limit: empty, the box's No Limit shows")
	-- (Daylight UI's options row: its own Refresh calls Update, which calls the item's update. The
	-- money row's update must not call back into that Refresh: it looped to a stack overflow.)
	for _, key in ipairs({ "maxPrice", "maxSpend" }) do
		local item
		for _, g in ipairs(NS.OptionsPages[1].groups) do
			for _, it in ipairs(g.items) do if it.type == "custom" and it.build and it.label == (key == "maxPrice" and "Max Price per Item" or "Max Spend for All Slots") then item = it end end
		end
		T.check(item ~= nil, key .. ": the options page's money row")
		local duiRow = _G.CreateFrame("Frame", nil, f)
		local calls = 0
		-- (Built first, then the row's own Refresh and Update put on it, as Daylight UI does.)
		item.build(duiRow)
		duiRow.Refresh = function() duiRow.Update() end
		duiRow.Update = function()
			calls = calls + 1
			if calls > 50 then error("update ran " .. calls .. " times: a loop") end
			item.update(duiRow)
		end
		NS.SetSetting(key, 2.5)
		local ok, err = pcall(duiRow.Refresh)
		T.check(ok, key .. ": Daylight UI's Refresh draws the row once, no loop (" .. tostring(err) .. ")")
		T.eq(calls, 1, key .. ": update ran once")
		T.eq(duiRow.box:GetText(), "2g 50s", key .. ": the box shows the amount")
		NS.SetSetting(key, 0)
	end
	f.mode:Click(); T.eq(NS.Get("mode"), "biggest", "the Best Pick button switches")
	local tabs, at = f.padTabs()
	T.eq(at, 2, "LB / RB know which is on"); tabs[1]:Click(); T.eq(NS.Get("mode"), "perGold", "and switch it")
	-- (Pilot, Gear-3: A on a slot row only shows or hides its choices, wherever the window is.)
	T.eq(f.padSelect(chest), NS.L["Show Choices"], "A shows a closed slot's choices")
	chest:Click()
	T.eq(f.padSelect(chest), NS.L["Hide Choices"], "and hides them once open")
	local alt
	for _, child in ipairs(w.frames_) do
		if child.entry and child.entry.kind == "alt" and child.shown then alt = child end
	end
	T.check(alt ~= nil, "an alternative row is drawn")
	T.eq(f.padSelect(alt), false, "A on an alternative does nothing, so it says nothing")
	alt:Click()
	T.eq(Window.S.selected, "CHEST", "and a click on it leaves the choices as they are")
	chest:Click()
	T.eq(Window.S.selected, nil, "closed again")
	-- every row: a second line with Why? and Search, which the D-pad skips (X and Y do the same)
	T.check(chest.search ~= nil and chest.search.shown, "Search on the row")
	T.check(chest.why ~= nil, "a Why? button on the row")
	T.eq(chest.why.shown, Window.CanAdvise(chest.entry), "shown where the Gear Advisor can show the row")
	local Y, X
	for _, k in ipairs(f.padKeys) do
		if k.key == "Y" then Y = k end
		if k.key == "X" then X = k end
	end
	T.check(X ~= nil and X.label == NS.L["Why?"], "X is Why?")
	T.check(Y ~= nil and Y.label == NS.L["Search"], "Y is Search")
	-- the rows are taller by the buttons' line, and the list's height is theirs added up
	local sum = 0
	for _, child in ipairs(w.frames_) do
		if child.entry and child.shown and child.parent == f.child then sum = sum + (child.height or 0) end
	end
	T.eq(chest.height, 42, "a slot row: name, then the slot's name beside its buttons (13 + 3 + 18, 8 round)")
	T.eq(f.child.height, sum, "the scrolled list is as tall as its rows")
	T.eq(f.range, math.max(0, sum - 364), "and scrolls by what is past the 364 px it shows")

	-- the X closes a window on its own
	f.close:Click()
	T.check(not f:IsShown(), "closed"); T.eq(Window.S.free, false, "and stays closed")

	-- Daylight UI's Auction House window comes up: docked on its right, tops level
	-- (Its own scripts run, then any HookScript'ed after them, as the game runs them.)
	local function hookable(fr)
		function fr:HookScript(name, fn)
			local old = self.scripts[name]
			self.scripts[name] = function(...)
				if old then old(...) end
				fn(...)
			end
		end
		return fr
	end
	-- (On screen: shown, and every parent up the chain too. Its opacity: its own times its
	-- parents', as the game draws it.)
	local function drawn(fr)
		local up = fr
		while up do
			if up.shown == false then return false end
			up = up.parent
		end
		return true
	end
	local function drawnAlpha(fr)
		local alpha, up = 1, fr
		while up do
			alpha = alpha * (up.alpha or 1)
			up = up.parent
		end
		return alpha
	end
	-- (No hooksecurefunc on anyone's frame: every call to it is kept, and the host's own methods
	-- must stay its own.)
	local secureHooks = {}
	local realHook = rawget(_G, "hooksecurefunc")
	rawset(_G, "hooksecurefunc", function(t, name, fn)
		secureHooks[#secureHooks + 1] = tostring(name)
		return realHook(t, name, fn)
	end)
	local host = hookable(w.widget())
	host.rect = { 16, 976, 900 }
	function host:GetLeft() return self.rect[1] end
	function host:GetRight() return self.rect[2] end
	function host:GetTop() return self.rect[3] end
	function host:SetAlpha(alpha) self.alpha = alpha end
	function host.GetEffectiveAlpha() return 1 end
	local hostOwn = { SetPoint = host.SetPoint, SetAlpha = host.SetAlpha, SetScale = host.SetScale }
	local uiOwn = { SetPoint = rawget(screen, "SetPoint"), SetAlpha = rawget(screen, "SetAlpha"), SetScale = rawget(screen, "SetScale") }
	-- (Daylight UI's window room: Room.Lay lays its windows out again, through me.Hook.)
	local room = { Lay = function() end }
	w.DUI.Win = { Room = room }
	rawset(_G, "DaylightUIAuctionHouse", host)
	w.ahmod.ns.BuyPage = { Submit = function(text) host.searched = text return true end }
	w.ahmod.ns.Window = { frame = { tab = "buy" } }
	ah.open = true
	w.fire("AUCTION_HOUSE_SHOW")
	w.frames(1)
	T.eq(Window.S.mode, "docked", "docked"); T.eq(Window.S.side, "right", "on the right")
	-- (The owner's decision of 2026-12-08: nothing of the host is hooked; it is followed as its
	-- child, by its own scripts and Daylight UI's API.)
	T.eq(#secureHooks, 0, "no hooksecurefunc anywhere: " .. table.concat(secureHooks, ","))
	for name, fn in pairs(hostOwn) do T.eq(rawget(host, name), fn, "the host's " .. name .. " is its own") end
	for name, fn in pairs(uiOwn) do T.eq(rawget(screen, name), fn, "UIParent's " .. name .. " is its own") end
	T.eq(f:GetParent(), host, "the window is the host's child: it moves, scales and hides with it")
	T.eq(tab:GetParent(), host, "and so is its tab")
	host:SetAlpha(0.4)
	T.eq(drawnAlpha(f), 0.4, "the host fading: the window fades with it, in the same frame")
	host:SetAlpha(1)
	host.shown = false
	T.eq(drawn(f), false, "the host hidden: the window is off the screen with it, at once")
	T.eq(drawn(tab), false, "the tab too")
	host.shown = true
	T.check(drawn(f), "back with it")
	T.check(f:IsShown() and tab:IsShown(), "window and tab shown")
	T.check(f.points[1][1] == "TOPLEFT" and f.points[1][2] == host and f.points[1][3] == "TOPRIGHT" and f.points[1][4] == 0
		and f.points[1][5] == 0, "flush against the host's right edge, tops level")
	T.check(tab.points[1][2] == f and tab.points[1][3] == "TOPRIGHT", "the tab at the window's outer top corner")
	T.eq(f.padSecond, true, "beside the Auction House it does not take the controller's cursor")
	T.eq(hosted[f].room(), false, "docked: not in the window room"); T.eq(f:GetScale(), 1, "nor Daylight UI's scale on top of the host's")
	T.check((hosted.moved or 0) > 0, "the room is told it docked")
	T.eq(f.padSelect(chest), NS.L["Show Choices"], "A still only shows choices there")
	T.check(Y.when(chest), "Y searches there")
	chest:Click()
	T.eq(host.searched, nil, "a click on the row no longer searches")
	chest:Click()
	chest.search:Click()
	T.eq(host.searched, "B", "the row's Search searches the best pick in the Buy page")
	host.searched = nil
	Y.run(chest)
	T.eq(host.searched, "B", "and so does Y on a controller")

	-- folded: only the tab, at the host's corner; remembered
	f.close:Click()
	T.check(not f:IsShown() and tab:IsShown(), "the X folds it to its tab"); T.eq(GloweyGearDB.window.folded, true, "remembered")
	T.check(tab.points[1][2] == host and tab.points[1][1] == "TOPLEFT" and tab.points[1][3] == "TOPRIGHT",
		"the tab at the host's top right corner")
	tab.scripts.OnEnter(tab); tab.scripts.OnLeave(tab)
	tab:Click()
	T.check(f:IsShown(), "the tab opens it again"); T.eq(GloweyGearDB.window.folded, nil, "remembered too")

	-- the host is dragged (Daylight UI's Win.Drag ends in its OnDragStop): no room on the right,
	-- then on neither side
	host.rect = { 900, 1860, 900 }
	host.scripts.OnDragStop(host)
	T.eq(Window.S.side, "left", "to the left when the right has no room")
	T.check(f.points[1][1] == "TOPRIGHT" and f.points[1][3] == "TOPLEFT", "flush against the left edge")
	T.check(tab.points[1][1] == "TOPRIGHT" and tab.points[1][2] == f, "the tab on the far side there")
	host.rect = { 200, 1700, 900 }
	host.scripts.OnDragStop(host)
	-- (The owner's decision of 2026-12-08, GloweyLib's Dock: no room on either side, it folds to its
	-- tab at the host's top corner; the tab pressed puts it out on its own.)
	T.eq(Window.S.mode, "tab", "no room on either side: folded to its tab"); T.check(tab:IsShown() and not f:IsShown(), "only the tab")
	T.check(tab.points[1][2] == host and tab.points[1][1] == "TOPLEFT" and tab.points[1][3] == "TOPRIGHT", "at the host's top right corner")
	T.eq(GloweyGearDB.window.folded, nil, "the player's own fold is not touched")
	tab:Click()
	T.eq(Window.S.mode, "free", "its tab pressed: out on its own, where the player left it"); T.check(not tab:IsShown(), "with no tab")
	T.check(f:IsShown() and f.points[1][2] == screen, "placed on the screen, not on the host")
	T.eq(f:GetParent(), screen, "and no longer the host's child")
	Window.Toggle()
	T.check(not f:IsShown(), "/gear puts it away there"); Window.Toggle(); T.check(f:IsShown(), "and brings it back")
	host.rect = { 16, 976, 900 }
	host.scripts.OnDragStop(host)
	T.eq(Window.S.mode, "docked", "docked again once there is room")
	T.eq(f:GetParent(), host, "the host's child again")
	-- resized to the screen's right edge (its OnSizeChanged): to the left
	host.rect = { 600, 1700, 900 }
	host.scripts.OnSizeChanged(host)
	T.eq(Window.S.side, "left", "grown to the right edge: the window goes left")
	host.rect = { 16, 976, 900 }
	host.scripts.OnSizeChanged(host)
	T.eq(Window.S.side, "right", "back on the right")
	-- another of Daylight UI's windows opens and its window room slides this one right: one look
	-- once the slide is over (Room.Lay, heard through me.Hook), none before
	host.rect = { 900, 1860, 900 }
	room.Lay()
	T.eq(Window.S.side, "right", "mid-slide: not yet looked at")
	w.advance(0.3)
	T.eq(Window.S.side, "left", "the slide over: on the side with room")
	host.rect = { 16, 976, 900 }
	room.Lay()
	w.advance(0.3)
	T.eq(Window.S.side, "right", "slid back: on the right again")
	-- Daylight UI scales its window (Ctrl + wheel: its AuctionHouse scale setting): a look a frame
	-- later; the window takes the scale as its child, never on its own
	host.rect = { 900, 1860, 900 }
	w.DUI:Set("AuctionHouse", "scale", 1.2)
	w.frames(1)
	T.eq(Window.S.side, "left", "scaled wider: looked at again")
	T.eq(f:GetScale(), 1, "its own scale stays 1: the host's is its")
	host.rect = { 16, 976, 900 }
	w.DUI:Set("AuctionHouse", "scale", 1)
	w.frames(1)
	T.eq(Window.S.side, "right", "and back")

	-- Escape belongs to the Auction House window while docked: Host.Window's close() leaves it be
	hosted[f].close()
	T.check(f:IsShown() and Window.S.mode == "docked", "docked: Escape is not ours")
	T.eq(GloweyGearDB.window.folded, nil, "and folds nothing")

	-- Window Placement (1.9.0, owner decision D7; replaces Dock to the Auction House). Floating while
	-- docked: out on its own (the player was looking at it), at its own spot, off the host, out of
	-- Daylight UI's window room, and the room told at once
	local movedBefore = hosted.moved or 0
	w.set("winPlace", "float")
	T.eq(Window.S.mode, "free", "Floating: out on its own, still shown")
	T.check(f:IsShown() and not tab:IsShown(), "the window shown, no tab")
	T.eq(f:GetParent(), screen, "no longer the Auction House window's child")
	T.check(f.points[1][2] == screen, "placed on the screen, not on the host")
	T.eq(hosted[f].room(), false, "Floating: not in Daylight UI's window room (it stays where dragged)")
	T.eq((hosted.moved or 0) - movedBefore, 1, "the window room is told, once")
	-- the Auction House window dragged, resized, slid: a floating window stays where it is
	local spot = { unpack(f.points[1]) }
	host.rect = { 900, 1860, 900 }
	host.scripts.OnDragStop(host)
	host.scripts.OnSizeChanged(host)
	room.Lay(); w.advance(0.3)
	T.eq(Window.S.mode, "free", "Floating: never docked again by the host moving")
	T.check(f.points[1][2] == spot[2] and f.points[1][4] == spot[4] and f.points[1][5] == spot[5], "nor moved")
	host.rect = { 16, 976, 900 }
	host.scripts.OnDragStop(host)
	-- closed on Floating: the Auction House does not bring it back by itself
	f.close:Click()
	T.eq(Window.S.mode, "hidden", "Floating, closed: away"); T.check(not f:IsShown() and not tab:IsShown(), "window and tab")
	host.scripts.OnDragStop(host)
	T.eq(Window.S.mode, "hidden", "and stays away")
	-- /gear with the Auction House up on Floating: out on its own, and put away again (Dock says
	-- "none" to a pane it does not place only when its answer changes; 1.8.1 with docking off did
	-- nothing here)
	Window.Toggle()
	T.eq(Window.S.mode, "free", "/gear on Floating, Auction House open: on its own"); T.check(f:IsShown() and not tab:IsShown(), "shown, no tab")
	T.eq(f:GetParent(), screen, "on the screen")
	Window.Toggle()
	T.eq(Window.S.mode, "hidden", "/gear again: away"); T.check(not f:IsShown(), "hidden")
	-- Snap again with the Auction House open: docked beside it
	movedBefore = hosted.moved or 0
	w.set("winPlace", "snap")
	T.eq(Window.S.mode, "docked", "Snap: docked again"); T.eq(f:GetParent(), host, "the host's child again")
	T.eq((hosted.moved or 0) - movedBefore, 1, "Snap: the window room told once")
	T.eq(hosted[f].room(), false, "docked: not in the window room")

	-- DaylightMogul's Auction House window up, on Snap: the dock leaves Gear out (accept: not
	-- "mogul"), and /gear and the X still open and close it on its own (1.8.1 did nothing here:
	-- Dock says "none" only when a pane's answer changes, Window.lua Place)
	local mogul = hookable(w.widget())
	mogul.rect = { 16, 976, 900 }
	function mogul:GetLeft() return self.rect[1] end
	function mogul:GetRight() return self.rect[2] end
	function mogul:GetTop() return self.rect[3] end
	function mogul.GetEffectiveAlpha() return 1 end
	rawset(_G, "DaylightMogulMain", mogul)
	w.fire("AUCTION_HOUSE_SHOW"); w.frames(1)
	local mogulMode = Window.S.mode
	T.check(mogulMode ~= "docked", "DaylightMogul's window up: never docked to it (" .. tostring(mogulMode) .. ")")
	if f:IsShown() then Window.Toggle() end
	T.eq(Window.S.mode, "hidden", "Mogul up, Snap: put away"); T.check(not f:IsShown(), "hidden")
	Window.Toggle()
	T.eq(Window.S.mode, "free", "Mogul up, Snap: /gear opens Upgrades for Sale on its own")
	T.check(f:IsShown() and f:GetParent() == screen, "shown, on the screen")
	f.close:Click()
	T.eq(Window.S.mode, "hidden", "Mogul up, Snap: the X closes it"); T.check(not f:IsShown(), "hidden")
	Window.Toggle()
	T.eq(Window.S.mode, "free", "Mogul up, Snap: /gear opens it again")
	f.close:Click()
	rawset(_G, "DaylightMogulMain", nil)
	w.fire("AUCTION_HOUSE_SHOW"); w.frames(1)
	T.eq(Window.S.mode, "docked", "DaylightMogul's window gone: docked to Daylight UI's again")

	-- the Auction House closes: gone with it; /gear then opens it on its own, where it is dragged to
	host.shown = false
	ah.open = false
	w.fire("AUCTION_HOUSE_CLOSED")
	w.frames(1)
	T.eq(Window.S.mode, "hidden", "gone with the Auction House"); T.check(not f:IsShown() and not tab:IsShown(), "window and tab")
	Window.Toggle()
	T.eq(Window.S.mode, "free", "/gear: on its own"); T.eq(f.padSecond, nil, "taking the controller's cursor")
	T.eq(hosted[f].room(), true, "Snap, on its own: in Daylight UI's window room")
	w.set("winPlace", "float")
	T.eq(hosted[f].room(), false, "Floating, on its own: out of it")
	T.eq(Window.S.mode, "free", "and still out")
	w.set("winPlace", nil)
	hosted[f].close()
	T.check(not f:IsShown() and Window.S.free == false, "on its own: Escape closes it")
	Window.Toggle()
	f:Hide()
	T.eq(Window.S.free, false, "hidden by the game: closed, and it stays closed")
	Window.Toggle()
	T.check(f:IsShown(), "open again")
	T.eq(#UISpecialFrames, 0, "the window's own name is never on the game's Escape list (Host.Window's stand-in is)")
	function f.GetLeft() return 700 end
	function f.GetTop() return 650 end
	local moved = hosted.moved or 0
	f.scripts.OnDragStart(f); f.scripts.OnDragStop(f)
	T.eq(spots.window.x, 350, "its place is kept, in UIParent units (Host.Spot)"); T.eq(spots.window.y, 325, "both ways")
	T.eq(GloweyGearDB.window.x, nil, "not in the account's saved state any more")
	T.eq(#f.points, 1, "anchored by one point after a drag"); T.eq(hosted.moved, moved + 1, "and the room is told")
	Window.Close(); Window.Open()
	T.check(f.points[1][1] == "TOPLEFT" and f.points[1][4] == 700 and f.points[1][5] == 650, "and it opens there again")
	-- a spot saved the old way (GloweyGearDB.window.x / y) is moved into Host.Spot once
	spots.window = nil
	GloweyGearDB.window.x, GloweyGearDB.window.y = 100, 200
	Window.Close(); Window.Open()
	T.check(f.points[1][4] == 200 and f.points[1][5] == 400, "the old spot is used")
	T.check(spots.window and spots.window.x == 100 and GloweyGearDB.window.x == nil, "moved in, and cleared there")

	-- an empty state paints too, and our own read's button shows only when it is the way
	T.check(not f.scan:IsShown(), "no Read button while Daylight UI's Auction House is the one in use")
	w.settings.AuctionHouse.enabled = false
	ah.open = true
	w.fire("AUCTION_HOUSE_SHOW")
	w.set("enabled", false)
	w.frames(2)
	T.check(f.empty:IsShown() and f.empty:GetText():find("is off in the options", 1, true), "the sentence for an empty list is drawn")
	w.set("enabled", true)
	w.frames(2)
	T.check(scored(), "scored again")
	T.check(f.scan:IsShown(), "the Scan button where our own scan is the way")
	T.eq(f.scan.text:GetText(), NS.L["Scan the Auction House"], "named for what it does")
	T.check(not f.bar:IsShown(), "no bar before a scan")
	f.scan:Click()
	T.eq(NS.Sweep.Running(), true, "a click starts the scan")
	T.eq(f.scan.text:GetText(), NS.L["Stop Scan"], "the button stops it now"); T.check(f.bar:IsShown(), "and the bar shows")
	T.check(f.barText:GetText():find("categories", 1, true), "with how far it is: " .. tostring(f.barText:GetText()))
	-- (Its words grow a line as the count grows: laid out again then, and only then.)
	local perfCount, paints = NS.Perf.Count, 0
	NS.Perf.Count = function(name, k) if name == "paint" then paints = paints + 1 end return perfCount(name, k) end
	w.advance(1); NS.Fire("SweepProgress")
	T.eq(paints, 0, "progress alone: the words set in place")
	local oneLine, asked = f.barText.GetStringHeight, 0
	f.barText.GetStringHeight = function() asked = asked + 1; return asked == 1 and 13 or 26 end
	w.advance(1); NS.Fire("SweepProgress")
	T.eq(paints, 1, "a second line: the window laid out again")
	w.advance(1); NS.Fire("SweepProgress")
	T.eq(paints, 1, "the same two lines: in place again")
	NS.Perf.Count = perfCount
	f.barText.GetStringHeight = oneLine
	f.scan:Click()
	T.eq(NS.Sweep.Running(), false, "a second click pauses it")
	T.eq(f.scan.text:GetText(), NS.L["Resume Scan"], "and the button goes on with it"); T.check(f.bar:IsShown(), "the bar stays")
	T.eq(ah.calls.ask, 0, "the whole-house list is never asked for")

	-- the game's own Auction House window, Daylight UI's not up: docked to it the same way
	local game = hookable(w.widget())
	game.rect = { 16, 976, 900 }
	function game:GetLeft() return self.rect[1] end
	function game:GetRight() return self.rect[2] end
	function game:GetTop() return self.rect[3] end
	game.alpha = 1
	function game:GetEffectiveAlpha() return self.alpha end
	rawset(_G, "AuctionHouseFrame", game)
	GloweyGearDB.window.folded = nil
	w.fire("AUCTION_HOUSE_SHOW"); w.frames(1)   -- (its window is looked for as the Auction House opens)
	T.eq(Window.S.mode, "docked", "docked to the game's window"); T.eq(Window.S.side, "right", "on its right")
	T.check(f.points[1][1] == "TOPLEFT" and f.points[1][2] == game and f.points[1][3] == "TOPRIGHT" and f.points[1][4] == 0
		and f.points[1][5] == 0, "flush against its right edge, tops level")
	T.check(Y.when(chest), "the controller's Search there too")
	-- a click searches in the game's window: Buy tab, no category, the name, the search
	local did = {}
	rawset(_G, "AuctionHouseFrameDisplayMode", { Buy = "buy", ItemBuy = "itembuy", CommoditiesBuy = "cbuy", ItemSell = "sell" })
	game.displayMode = "sell"
	function game:SetDisplayMode(mode) self.displayMode = mode; did[#did + 1] = "mode:" .. mode end
	local cats = { SetSelectedCategory = function(_, picked) did[#did + 1] = "category:" .. tostring(picked) end }
	function game.GetCategoriesList() return cats end
	game.SearchBar = {
		SetSearchText = function(_, text) did[#did + 1] = "text:" .. text end,
		StartSearch = function() did[#did + 1] = "search" end,
	}
	local lines = #w.chat
	T.eq(Window.Search({ name = "Jade Ring of the Bear" }), true, "the game's window took it")
	T.eq(table.concat(did, ","), "mode:buy,category:nil,text:Jade Ring of the Bear,search", "Buy tab, any category, the name, searched")
	T.eq(#w.chat, lines, "no chat line")
	did = {}
	T.eq(Window.Search({ name = "Onyx Ring" }), true, "again")
	T.eq(table.concat(did, ","), "category:nil,text:Onyx Ring,search", "already buying: no tab change")
	game.SearchBar.StartSearch = function() error("changed") end
	T.eq(Window.Search({ name = "Onyx Ring" }), false, "a search bar that raises is caught")
	T.check(w.chat[#w.chat]:find("Type Onyx Ring in", 1, true), "and the player is told what to type")
	game.SearchBar = nil
	T.eq(f:GetParent(), game, "the game's window's child")
	-- parked at no opacity (Daylight UI's window standing in for it, Follow.lua: under its see-through
	-- holder) as Daylight UI's own opens: its OnShow
	game.alpha = 0
	host.shown = false
	host:Show()
	T.check(Window.S.mode == "docked" and f.points[1][2] == host, "Daylight UI's window as it opens")
	T.eq(f:GetParent(), host, "its child now")
	-- Daylight UI's opening fade starts at 0: still its host (the window fades in with it)
	function host.GetEffectiveAlpha() return 0 end
	host:Hide(); host:Show()
	T.eq(f:GetParent(), host, "at the first frame of its fade in too")
	function host.GetEffectiveAlpha() return 1 end
	-- its swap icon: the game's window handed back (unparked), then Daylight UI's shuts: its OnHide
	game.alpha = 1
	host:Hide()
	T.check(Window.S.mode == "docked" and f.points[1][2] == game, "back on the game's window as Daylight UI's goes")
	T.eq(f:GetParent(), game, "the game's child again")
	-- parked again with Daylight UI's window shut (another addon's window over it): no host
	game.alpha = 0
	game.scripts.OnHide = game.scripts.OnHide or function() end
	ah.open = false
	w.fire("AUCTION_HOUSE_CLOSED")
	w.frames(1)
	T.check(Window.S.mode ~= "docked", "a parked game window is not docked to")
	T.eq(#secureHooks, 0, "still no hooksecurefunc anywhere: " .. table.concat(secureHooks, ","))
	rawset(_G, "hooksecurefunc", realHook)
	host.shown = false
	rawset(_G, "AuctionHouseFrame", nil)
	w.settings.AuctionHouse.enabled = true
	rawset(_G, "DaylightUIAuctionHouse", false)
end)

T.case("a price a search confirmed in the last day is not outdated (the audit of 2026-12-08)", function()
	local now = 1700100000
	T.eq(Window.Confirmed({ price = 5 }, now), false, "never checked")
	T.eq(Window.Confirmed({ checkedAt = now - 30 }, now), true, "checked just now")
	T.eq(Window.Confirmed({ checkedAt = now - 24 * 3600 }, now), false, "a day ago: no longer")
	local set = { isSet = true, main = { checkedAt = now - 5 }, off = {} }
	T.eq(Window.Confirmed(set, now), false, "a pair with one hand unchecked")
	set.off.checkedAt = now - 9
	T.eq(Window.Confirmed(set, now), true, "both hands checked")
	T.eq(Window.Confirmed(nil, now), false, "nothing")
end)

T.case("a list 24 hours old or more is Prices Outdated; a fresher one is not", function()
	T.eq(Window.Outdated(nil), false, "no list: nothing to say"); T.eq(Window.OutdatedText(nil), nil, "and no line")
	T.eq(Window.Outdated(0), false, "just read")
	T.eq(Window.Outdated(24 * 3600 - 1), false, "a second short of a day")
	T.eq(Window.OutdatedText(23 * 3600), nil, "23 h: no line")
	T.eq(Window.Outdated(24 * 3600), true, "a day exactly")
	T.eq(Window.OutdatedText(24 * 3600), "Prices Outdated", "the line")
	T.eq(Window.OutdatedText(72 * 3600), "Prices Outdated", "three days")
	T.eq(Window.AgeText(30 * 3600), "List read 30 hours ago.", "the age line keeps to the age, in whole words")
	T.eq(Window.AgeText(3600), "List read 1 hour ago.", "one hour"); T.eq(Window.AgeText(120), "List read 2 minutes ago.", "minutes")
	T.eq(Window.AgeText(60), "List read 1 minute ago.", "one minute")
	T.eq(Window.AgeText(50 * 3600), "List read more than two days ago.", "past two days")
end)

T.case("a row's gain in words: far better, better, empty; and the mark for an effect not counted", function()
	T.eq(Window.GainText({ pct = 12.4, empty = false, replaces = {} }), "12% better", "a percent says better")
	T.eq(Window.GainText({ pct = 340, far = true, empty = false, replaces = {} }), "Far Better", "beyond what a percent can say (the audit's M2)")
	T.eq(Window.GainText({ pct = nil, empty = false, replaces = {} }), "Better", "a worn item that scores nothing is not an empty slot (the audit's M3)")
	T.eq(Window.GainText({ pct = 40, empty = true }), "Empty Slot", "only a slot with nothing in it is empty")
	T.eq(Window.GainText({ pct = nil, empty = true }), "Empty Slot", "with or without a percent")
	local plain = T.item({ equipLoc = "INVTYPE_TRINKET", raw = { ITEM_MOD_STAMINA_SHORT = 5 }, effects = { equip = 0 } })
	local odd = T.item({ equipLoc = "INVTYPE_TRINKET", raw = { ITEM_MOD_STAMINA_SHORT = 5 }, effects = { use = 1 } })
	T.eq(Window.Uncounted({ link = plain }), false, "an item that is fully counted")
	T.eq(Window.Uncounted({ link = odd }), true, "an item with a Use effect the score leaves out (the audit's M1)")
	T.eq(Window.Uncounted({ link = "item:999999" }), false, "an item not loaded says nothing")
end)


T.case("parked items: waited for through GloweyLib's Items (both events, only while parked), asked at the job's pace", function()
	T.reset()
	show(false)
	local function heard(event)
		local n = 0
		for _, f in ipairs(w.frames_) do if f.events[event] then n = n + 1 end end
		return n
	end
	local libAsked = 0
	rawget(_G, "C_Item").RequestLoadItemDataByID = function() libAsked = libAsked + 1 end
	local late, refused = gear({ name = "Late", raw = str(50) }), gear({ name = "Refused", raw = str(60) })
	setup({ { late, 100 }, { refused, 100 }, { gear({ raw = str(1) }), 100 } })
	WORLD.items[T_ident(late)].loaded = false
	WORLD.items[T_ident(refused)].loaded = false
	Stats.Forget()
	T.eq(heard("GET_ITEM_INFO_RECEIVED") + heard("ITEM_DATA_LOAD_RESULT"), 0, "nothing parked: neither event heard")
	show(true)
	w.frames(6)
	local job = Window.S.job
	T.eq(job.nParked, 2, "two parked")
	T.eq(heard("GET_ITEM_INFO_RECEIVED"), 1, "GET_ITEM_INFO_RECEIVED heard on one frame")
	T.eq(heard("ITEM_DATA_LOAD_RESULT"), 1, "ITEM_DATA_LOAD_RESULT too")
	T.check(NS.Items.Waiting(Stats.ItemID(late), "GloweyGear.Window"), "a wait per parked item")
	T.eq(libAsked, 0, "Items asked the game for nothing: the asks are the job's own")
	T.eq(#WORLD.requested, 2, "Pump asked for each once")
	-- A failed load gives its row up; the other loads.
	w.fire("ITEM_DATA_LOAD_RESULT", Stats.ItemID(refused), false)
	T.eq(job.nParked, 1, "the refused one let go"); T.eq(job.gaveUp, 1, "and given up")
	T.load(late)
	w.fire("ITEM_DATA_LOAD_RESULT", Stats.ItemID(late), true)
	w.fire("GET_ITEM_INFO_RECEIVED", Stats.ItemID(late), true)
	T.check(scored(), "the job ends")
	T.eq(job.seen, 4, "the late item scored once (three listings and its second look)")
	T.eq(Window.S.view.groups.CHEST[1].name, "Late", "and it is the pick")
	T.eq(heard("GET_ITEM_INFO_RECEIVED") + heard("ITEM_DATA_LOAD_RESULT"), 0, "done: neither event heard")
	T.eq(libAsked, 0, "still nothing asked by Items")
	rawget(_G, "C_Item").RequestLoadItemDataByID = nil
end)

T.case("switched off, the job lets its waits go", function()
	T.reset()
	show(false)
	local late = gear({ name = "Late", raw = str(50) })
	setup({ { late, 100 } })
	WORLD.items[T_ident(late)].loaded = false
	Stats.Forget()
	show(true)
	w.frames(6)
	T.check(NS.Items.Waiting(Stats.ItemID(late), "GloweyGear.Window"), "parked and waited for")
	w.set("enabled", false)
	Window.Refresh(true)
	T.eq(NS.Items.Waiting(Stats.ItemID(late), "GloweyGear.Window"), false, "switched off: let go")
	w.set("enabled", true)
end)

T.case("in a fight the controller's settle waits for its end (Guide.lua's ns.Pad)", function()
	-- (/gear in a fight: the game's controller code refuses addon code then and says "Interface
	-- action failed because of an AddOn" itself, Blizzard_GamepadSmartNavigation/SecureHelper.lua.)
	local fight = false
	rawset(_G, "InCombatLockdown", function() return fight end)
	for _, g in ipairs({ "GloweyGuide", "DaylightGuides" }) do if rawget(_G, g) == nil then rawset(_G, g, false) end end
	local settled = {}
	w.DUI.Pad = { On = function() return true end, Settle = function(aim) settled[#settled + 1] = aim or false end,
		Follow = function() end, Scrolls = function() end, Rescan = function() end, Leaving = function() end }
	local stub = NS.Pad
	w.load("Libs/GloweyLib/Guide.lua")
	T.check(NS.Pad ~= stub and type(NS.Pad.Settle) == "function", "the real ns.Pad")
	local f = Window.frame
	T.check(f ~= nil, "the window was built")
	Window.Close()
	f.shape = nil
	fight = true
	Window.Open()
	T.check(f:IsShown(), "it opens in a fight")
	w.frames(2)
	T.eq(#settled, 0, "but the controller's kit is not asked to settle in it")
	fight = false
	w.fire("PLAYER_REGEN_ENABLED")
	w.frames(2)
	T.eq(#settled, 1, "it settles once the fight is over")
	w.fire("PLAYER_REGEN_ENABLED")
	T.eq(#settled, 1, "and only once")
	Window.Close()
	f.shape = nil
	Window.Open()
	T.eq(#settled, 2, "out of a fight: at once")
	Window.Close()
	NS.Pad = stub
	w.DUI.Pad = nil
	rawset(_G, "InCombatLockdown", nil)
end)

-- The owner's saves, 2026-12-08: "14438 listings could not be read." (account 75337581#1, US-PvP,
-- also 20619 in an older house) and "3910 listings could not be read." (account 865818049#1, US-PvP,
-- read 2026-12-01), each a list saved before the count was fixed (0 items lost: the rows were plain
-- items' further listings). Such a count is dropped (Market.lua, LOST_V): no listings line until the
-- next read. The real saved files are read when they are on this machine; the copies below are their
-- house entries' own fields (and two of their items) for anywhere else.
T.case("a list saved before the unread-listings fix says nothing about listings", function()
	T.reset()
	local copies = {
		{ at = 1796759836, readAt = 1796759806, rows = 233080, by = "dui", lost = 0, lostRows = 14438,
		  items = { "7945#24789#2.4.41.14", "821#670#4.2.8.4" } },
		{ at = 1795932748, readAt = 1795932722, rows = 318865, by = "dui", lost = 0, lostRows = 20619,
		  items = { "7945#24789#2.4.41.14" } },
		{ at = 1796205315, readAt = 1796205290, rows = 249574, by = "dui", lost = 0, lostRows = 3910,
		  items = { "10273::::::::::::1:12720#40999#4.3.59.7", "821#670#4.2.8.4" } },
	}
	local real = 0
	local SV = "D:/World of Warcraft/_forever_/WTF/Account/%s/SavedVariables/GloweyGear.lua"
	for _, account in ipairs({ "75337581#1", "865818049#1" }) do
		local chunk = loadfile(SV:format(account))
		if chunk then
			local env = {}
			setfenv(chunk, env)
			if pcall(chunk) and type(env.GloweyGearDB) == "table" and type(env.GloweyGearDB.houses) == "table" then
				for _, e in pairs(env.GloweyGearDB.houses) do
					if type(e) == "table" and (tonumber(e.lostRows) or 0) > 0 and e.lostV == nil then
						copies[#copies + 1] = e
						real = real + 1
					end
				end
			end
		end
	end
	local house = Market.House()
	T.check(house ~= nil, "a house")
	for i, e in ipairs(copies) do
		local was = e.lostRows
		GloweyGearDB.houses[house] = e
		local facts = Window.Facts()
		T.eq(facts.unreadRows, 0, "save " .. i .. " (" .. was .. " listings, old format): no listings counted")
		local note = Window.ListNote(facts) or ""
		T.eq(note:find("could not be read", 1, true), nil, "save " .. i .. ": no 'could not be read' line: " .. note)
		T.eq(e.lostRows, nil, "save " .. i .. ": the old count is dropped from the save")
		T.eq(e.lost, 0, "save " .. i .. ": its item count kept")
	end
	print(("  (%d real saved house%s read)"):format(real, real == 1 and "" or "s"))
	-- a list read today keeps its count, and the line shows
	GloweyGearDB.houses[house] = { at = Market.Now(), readAt = Market.Now(), rows = 10, by = "own", lost = 0,
		lostRows = 2, lostV = Market.LOST_V, items = { "821#670#4.2.8.4" } }
	local facts = Window.Facts()
	T.eq(facts.unreadRows, 2, "today's format: counted")
	T.eq(Window.ListNote(facts), "2 listings could not be read.", "and said")
	GloweyGearDB.houses[house] = nil
end)

return T.done()
