-- Glowey's Gear's welcome, what's new and tour (the engine: Guide.lua, the file shared by
-- Glowey's Daylight UI plugins). Loaded before Core.lua, so the options page can show the Help
-- card (Retake Tour, What's New); everything of Core.lua's and Window.lua's is looked up when
-- it is needed.
--
-- The tour's cards: what the plugin does, where the list opens (the Upgrades for Sale window, opened
-- and lit), the Gear Advisor and its Stats for Nerds, the tooltip row, the bag mark, Best Gear's switch,
-- quest rewards, custom weights, and where the numbers come from (and that they can be wrong). A card only comes up while what it
-- names shows with the settings as they are ("What shows now" below); with Show Gear Advice off,
-- its switch is lit instead. On a controller the cards, the welcome and What's
-- New take the D-pad through Guide.lua's own ns.Pad.
-- Each card's one thing to do or remember is its `key` (Guide.lua draws it as a band under the
-- words, in the bright ink); the words above it don't say it again.
-- After an update, a news entry may carry a What's New tour (Guide.lua MINOR 4): 1.6.0's opens
-- the Gear Advisor on its first pick (its looks, the Look picker, Stats for Nerds), then Upgrades
-- for Sale (the rows' Why? and Search, the money boxes), and puts back what it opened.
-- What the cards show is a sample, the same for every player with or without a list of their own
-- (Sample.lua: Upgrades for Sale, the Advisor, and a small frame of ours for the tooltip row, the
-- bag mark and the quest reward's chat line). On while a card with `sample` is up, gone after it.

-- luacheck: read globals CreateFrame
local ADDON, ns = ...
local Guide = ns.Guide
if not Guide then return end
local L = ns.L
local Pop = Guide.Pop
-- (A keyword in the accent; a look not ready yet leaves the word plain. The news lines are made
-- as the file loads and again at login, when the look's accent is known: NewsLines.)
local function P(text)
	local ok, s = pcall(Pop, text)
	return ok and s or tostring(text)
end

-- Where the Spec setting is in Daylight UI's options, asked when the text is drawn: GloweyLib Hub's
-- Path gives the rail's own words and the page ("Plugins > Glowey's Gear > Gear Advice" on Daylight
-- UI 3.0.1 and later, where each plugin has its own section under its title; "Plugins > Glowey's >
-- Gear > Gear Advice" while an older one folds Glowey's plugins). nil without Daylight UI, or while
-- Gear runs on its own (ns.standalone): then the line names Glowey's own window (/glowey).
local function SpecPath()
	if ns.standalone then return nil end
	local H = ns.Hub
	local ok, path = pcall(function() return H and H.Path and H.Path(ADDON, L["Gear Advice"]) end)
	if ok and type(path) == "string" and path ~= "" then return path end
	return nil
end
ns.GearSpecPath = SpecPath
-- The welcome's line and the tour's last key: with the path when there is one, else /glowey.
local function SpecLine()
	local path = SpecPath()
	if path then return L["Stat weights are a starting point and can be wrong. Set the spec in Daylight UI's options: %s."]:format(path) end
	return L["Stat weights are a starting point and can be wrong. Set the spec in /glowey, Gear."]
end
local function CheckLine()
	local path = SpecPath()
	if path then return L["Check the spec in Daylight UI's options: %s."]:format(path) end
	return L["Check the spec in %s, Gear."]:format("/glowey")
end
ns.GearSpecLines = { welcome = SpecLine, check = CheckLine }

-- What the welcome lists; the first version's "what's new" is the same three lines.
local WINDOW = L["Upgrades for Sale: each slot's best Auction House upgrade per gold. /gear opens it."]
local TOOLTIP = L["Item tooltips: how much better than the equipped item, or the level to wear it."]
local BAGS = L["A green plus on bag and bank upgrades."]

-- The Upgrades for Sale window, when Window.lua is loaded and says where its frame is
-- (ARCHITECTURE.md 7.2: ns.Window.Open / Close; the frame under whichever name it is kept).
local putBack   -- (Window.Peek's answer while a card has the window out)
local function Window() return type(ns.Window) == "table" and ns.Window or nil end
local function WindowFrame()
	local W = Window()
	local f = W and (W.frame or W.window) or nil
	if type(f) == "table" and type(f.IsShown) == "function" then return f end
	return nil
end
local function CloseWindow()
	local back = putBack
	putBack = nil
	if back then pcall(back) end
end
-- The sample (Sample.lua), or nil without it.
local function Sample() return type(ns.Sample) == "table" and ns.Sample or nil end
local function SampleOn()
	local s = Sample()
	if s then s.On() end
	return s
end
local function SampleOff()
	local s = Sample()
	if s then s.Off() end
end
local function SampleLoading()
	local s = Sample()
	return s ~= nil and s.Loading()
end
-- (Out for a card only when it was away or on its way out: a window the player had open stays open.)
local function OpenWindow()
	local W = Window()
	if not (W and type(W.Peek) == "function") then error("no window") end
	if putBack then return end
	putBack = W.Peek()
	if not WindowFrame() then error("no window") end
end
-- The list with the sample in it, for a card.
local function OpenList()
	SampleOn()
	OpenWindow()
end
local function ShownWindow()
	local f = WindowFrame()
	if f and f:IsShown() then return f end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- What shows now: a card about something switched off, or left to another addon, is left out.
-- ---------------------------------------------------------------------------------------------
local function AdviceOn() return ns.Get("enabled") ~= false end
local function AdviceOff() return not AdviceOn() end
-- Ours on a surface ("tips" | "bags"): our switches on, Daylight UI's module there, and not left to
-- another addon (Overlap.lua).
local function Ours(surface, module)
	if ns.ModuleOff and ns.ModuleOff(module) then return false end
	local O = ns.Overlap
	if not O then return AdviceOn() end
	return O.Ours(surface) and not O.Yields(surface)
end
local function OnTooltips() return Ours("tips", "Tooltip") end
local function OnBags() return Ours("bags", "Bags") end
local function OnQuests() return AdviceOn() and ns.Get("questPick") ~= false end

-- Which full scan fills Upgrades for Sale: the same answer the empty list gives (Window.lua's Facts).
local function FilledBy()
	local M = ns.Market
	local _, why = M.CanScan()
	if why == "dui" then return L["Fills after a full scan in Daylight UI's Auction House."] end
	if why == "other" then
		local names = M.Others()
		return string.format(L["Fills after a full scan in %s."], #names > 0 and table.concat(names, ", ") or "Daylight Mogul")
	end
	return L["Press Scan the Auction House at the Auction House to fill it."]
end

-- ---------------------------------------------------------------------------------------------
-- 1.6.0's What's New tour: the Gear Advisor's looks, Stats for Nerds, the rows' Why? and Search,
-- the money boxes, the off-hand talents. (Guide.lua's header: step = { title, text, key, target,
-- open, close, when }; a target that shows nothing leaves its step out.)
-- ---------------------------------------------------------------------------------------------
local function Advisor() return type(ns.Advisor) == "table" and ns.Advisor or nil end
-- The Advisor's view (Advisor.lua BuildView: one frame, put in whichever window holds it).
local function View()
	local f = rawget(_G, "GloweyGearAdvisorView")
	if type(f) == "table" and f.IsVisible and f:IsVisible() then return f end
	return nil
end
local function Shown(region)
	if type(region) == "table" and region.IsVisible and region:IsVisible() then return region end
	return nil
end
local function InFight()
	local G = ns.Game
	return type(G) == "table" and type(G.InCombat) == "function" and G.InCombat() == true
end

-- What the tour opened, to put back as it was: our own window, the game's character window, or a
-- page of Daylight UI's character window (and the page it was on).
local adv
-- Up, and not on its way out: a closing window (its fade) still shows for a moment, and Back from
-- the next card comes within it.
local function AdvisorUp(A)
	if not (A.Wants and A.Wants()) then return false end
	local mode, H = A.S and A.S.mode, ns.Host
	if mode == "dui" then
		local C = A.DuiChar and A.DuiChar() or nil
		return C == nil or C.Window.IsOpen() == true
	end
	local own = rawget(_G, "GloweyGearAdvisor")
	if mode == "free" and own and H and H.Shown then return H.Shown(own) == true end
	return true
end
local function OpenAdvisor()
	local A = Advisor()
	if not A then error("no advisor") end
	-- (On the sample's first pick.)
	SampleOn()
	if adv or AdvisorUp(A) then return end
	local C = A.DuiChar and A.DuiChar() or nil
	local cf = A.GameChar and A.GameChar() or nil
	adv = {
		duiWasOpen = C and C.Window.IsOpen() or false,
		duiPage = C and C.window and C.window.current or nil,
		gameWasShown = cf ~= nil and cf:IsShown() == true,
	}
	if not A.Open() then
		adv = nil
		error("not opened")
	end
end
local function ShutAdvisor()
	local A, was = Advisor(), adv
	adv = nil
	if not (A and was) then return end
	if A.ShowMath and A.S and A.S.math then pcall(A.ShowMath, false) end
	local mode = A.S and A.S.mode
	if mode == "dui" then
		local C = A.DuiChar and A.DuiChar() or nil
		if not C then return end
		if was.duiWasOpen then
			-- (It was open on another page: back to that one.)
			if was.duiPage and was.duiPage ~= A.PAGE then pcall(C.Follow.Select, was.duiPage) end
			return
		end
		-- (Daylight UI's own way to shut it with the game's: Follow.Close; then its window.)
		if type(C.Follow.Close) == "function" then pcall(C.Follow.Close) end
		if type(C.Window.Close) == "function" and C.Window.IsOpen() then pcall(C.Window.Close) end
		return
	end
	A.Close()
	-- (The game's window opened for it: shut again, out of a fight, as the game's own key does.)
	local cf, toggle = A.GameChar and A.GameChar() or nil, rawget(_G, "ToggleCharacter")
	if mode == "game" and not was.gameWasShown and cf and cf:IsShown() and not InFight() and type(toggle) == "function" then
		pcall(toggle, "PaperDollFrame")
	end
end

-- A step's close(nextStep): what it opened stays for a next step that shows the same, and so does the sample.
local function Leaving(kind)
	return function(nextStep)
		if not (nextStep and nextStep[kind]) then
			if kind == "advisor" then ShutAdvisor()
			elseif kind == "window" then CloseWindow()
			elseif kind == "options" then Guide.CloseOptions() end
		end
		if not (nextStep and nextStep.sample) then SampleOff() end
	end
end
-- Every end of a tour (Done, Skip, Escape, a fight, an error): nothing of it stays.
local function TourOver()
	pcall(ShutAdvisor)
	CloseWindow()
	SampleOff()
end
-- (The sample's items asked for as a tour starts, so they are there by its first card.)
local function TourStart()
	local s = Sample()
	if s and AdviceOn() then s.Ask() end
end

-- The Gear Advisor on the sample's pick, in one look (nil: the player's own), or on Stats for Nerds.
local function OpenOn(look, math)
	return function()
		local s = SampleOn()
		if s then s.look, s.math = look, math end
		OpenAdvisor()
		local A = Advisor()
		if math then A.ShowMath(true) else A.Dirty() end
	end
end
local function CloseOn(nextStep)
	local s, A = Sample(), Advisor()
	if s then s.look, s.math = nil, nil end
	if A and A.S and A.S.math then pcall(A.ShowMath, false) end
	Leaving("advisor")(nextStep)
end
-- The pick's side of it (all of it while the sample's items are on their way).
local function PickPart()
	local v = View()
	return v and (Shown(v.detail) or (SampleLoading() and v)) or nil
end
-- One of our own small frames in place of what only the game can show (Sample.Preview).
local function OpenPreview(kind)
	return function()
		local s = SampleOn()
		if s then s.Preview(kind) end
	end
end
local function ClosePreview(nextStep)
	local s = Sample()
	if s then s.Preview(nil) end
	Leaving("sample")(nextStep)
end
local function PreviewPart()
	local s = Sample()
	return s and s.PreviewFrame() or nil
end

local function LookNames()
	local A = Advisor()
	local n = A and A.LookNames and A.LookNames() or {}
	return n.cards or L["Trading Cards"], n.chips or L["Stat Chips"], n.rpg or L["Classic RPG"]
end
local function TwoHand() return ns.GameText and ns.GameText("INVTYPE_2HWEAPON", "Two-Hand") or "Two-Hand" end
local function OneHand() return ns.GameText and ns.GameText("INVTYPE_WEAPON", "One-Hand") or "One-Hand" end

-- Stats for Nerds on the sample's pick: in the first tour and in 1.6.0's What's New.
local function NerdsCard()
	return { title = L["Stats for Nerds"], advisor = true, sample = true,
	  when = AdviceOn,
	  text = function()
		return string.format(L["Every number: the %s table (Health, Mana, Attack Power...) and %s."],
			Pop(L["Character Sheet"]), Pop(L["How It's Worked Out"]))
	  end,
	  key = function()
		local A = Advisor()
		local name = A and A.LookName and A.LookName(A.Look()) or L["Trading Cards"]
		return L["%s at the top returns to the look."]:format(L["Back to %s"]:format(name))
	  end,
	  open = OpenOn(nil, true),
	  close = CloseOn,
	  target = function()
		local A = Advisor()
		if SampleLoading() then return PickPart() end
		if not (A and A.S and A.S.shown == "full") then return nil end
		return PickPart()
	  end }
end

local TOUR_160 = {
	-- The looks, one card each, all on the sample's pick.
	{ title = L["Advisor Looks"], advisor = true, sample = true,
	  when = AdviceOn,
	  text = function()
		local a, b, c = LookNames()
		return string.format(L["%s, %s or %s: gains first, each stat in its own color."], Pop(a), Pop(b), Pop(c))
	  end,
	  key = L["Click an item in the list to see it in the look."],
	  open = OpenOn("cards"),
	  close = CloseOn,
	  target = PickPart },
	{ title = L["Stat Chips"], advisor = true, sample = true,
	  when = AdviceOn,
	  text = L["A chip for each stat that changes: up or down, and by how much."],
	  open = OpenOn("chips"),
	  close = CloseOn,
	  target = PickPart },
	{ title = L["Classic RPG"], advisor = true, sample = true,
	  when = AdviceOn,
	  text = L["An old console status screen: each stat now and with the pick, and a graph."],
	  open = OpenOn("rpg"),
	  close = CloseOn,
	  target = PickPart },
	{ title = L["Look Picker"], advisor = true, sample = true,
	  when = AdviceOn,
	  text = function()
		local A = Advisor()
		local name = A and A.LookName and A.LookName(A.Look()) or L["Trading Cards"]
		return string.format(L["%s switches the look for every pick."], Pop(L["Look: %s"]:format(name)))
	  end,
	  key = L["Advisor Look on the Gear Advice page is the same setting."],
	  open = OpenOn(),
	  close = CloseOn,
	  target = function() local v = View() return v and Shown(v.lookButton) end },
	NerdsCard(),
	-- Upgrades for Sale: the rows' buttons, the money boxes.
	{ title = L["Why? and Search"], window = true, sample = true,
	  when = AdviceOn,
	  text = function()
		return string.format(L["On each row: %s opens the Gear Advisor; %s finds the item in the Auction House."],
			Pop(L["Why?"]), Pop(L["Search"]))
	  end,
	  key = L["Right-click a row: the Gear Advisor too."],
	  open = OpenList,
	  close = Leaving("window"),
	  target = function()
		local f = ShownWindow()
		return f and (Guide.FindText(f, L["Why?"]) or (SampleLoading() and f)) or nil
	  end },
	{ title = L["Gold, Silver and Copper"], window = true, sample = true,
	  when = AdviceOn,
	  text = function()
		return string.format(L["%s and %s take gold, silver and copper."],
			Pop(L["Max Price per Item"]), Pop(L["Max Spend for All Slots"]))
	  end,
	  key = L["Type 1g 50s, 50s or 25c; a plain number is gold."],
	  open = OpenList,
	  close = Leaving("window"),
	  target = function()
		local f = ShownWindow()
		if not f then return nil end
		local list = {}
		for _, k in ipairs({ "spendLabel", "spend", "spendPlus", "priceLabel", "value", "plus" }) do
			if Shown(f[k]) then list[#list + 1] = f[k] end
		end
		return #list > 0 and list or nil
	  end },
	-- The off-hand talents: only for a class that has one (Spec.OFFHAND).
	{ title = L["Dual Wield Talents"],
	  when = function()
		local G, S = ns.Game, ns.Spec
		local class = G and G.Class and G.Class()
		return AdviceOn() and class ~= nil and type(S) == "table" and type(S.OFFHAND) == "table" and S.OFFHAND[class] ~= nil
	  end,
	  text = function()
		local who = ns.Who and ns.Who() or nil
		local oh = type(who) == "table" and who.offHand or nil
		local name = type(oh) == "table" and oh.name or L["Off-hand talent"]
		return string.format(L["%s ranks are read from the talents: they raise the off hand's worth."], Pop(name))
	  end,
	  key = function() return L["The talents decide: a %s weapon or two %s weapons."]:format(TwoHand(), OneHand()) end },
}

-- The Best Gear card (BagBest.lua, off until switched on), lighting its switch: in the first tour
-- and in 1.10.0's What's New.
local function BestGearCard()
	return { title = L["Best Gear"], options = true,
	  when = AdviceOn,
	  text = function()
		return string.format(L["%s adds a list beside the open bag: items that beat what is equipped."],
			Pop(L["Best Gear in Bags"]))
	  end,
	  key = L["Point at a row to find the item in the bag. Click to equip it."],
	  open = function() Guide.OpenOption("gear", "bestGear") end,
	  close = Leaving("options"),
	  target = function() return Guide.OptionRow("bestGear", L["Best Gear in Bags"]) end }
end

-- 1.6.0's lines, keywords in the accent: made as the file loads and again at login, when the
-- look's accent is known (the same table, refilled; Fishing's and Addon Skins' guides do the same).
local news160 = {}
local function NewsLines()
	for k in pairs(news160) do news160[k] = nil end
	local lines = {
		string.format(L["Gear Advisor: three looks, %s, %s and %s; pick one with %s or the Look button."],
			P(L["Trading Cards"]), P(L["Stat Chips"]), P(L["Classic RPG"]), P(L["Advisor Look"])),
		string.format(L["%s on each pick: every number, and a button back to the look."], P(L["Stats for Nerds"])),
		string.format(L["%s table: Health, Mana, Attack Power, crit and Armor, now and with the item."], P(L["Character Sheet"])),
		string.format(L["%s: the highest contributor, the total points, and what replacing gives and takes."],
			P(L["How It's Worked Out"])),
		string.format(L["%s and %s take gold, silver and copper: 1g 50s, 50s or 25c."],
			P(L["Max Price per Item"]), P(L["Max Spend for All Slots"])),
		string.format(L["Upgrades for Sale rows: %s opens the Gear Advisor, %s searches the Auction House."],
			P(L["Why?"]), P(L["Search"])),
		string.format(L["Dual Wield talents decide between a %s weapon and two %s weapons."], P(TwoHand()), P(OneHand())),
		string.format(L["Two-handed weapons are named %s and measured against what they replace."], P(TwoHand())),
		string.format(L["Worn gear reads %s; a gain reads 12%% better."], P(rawget(_G, "EQUIPPED") or "Equipped")),
		L["Fixed: a stack overflow on the options page with Daylight UI."],
	}
	for k, line in ipairs(lines) do news160[k] = line end
	return news160
end
-- 1.7.0's lines, made the same way (no tour of its own).
local news170 = {}
local function NewsLines170()
	for k in pairs(news170) do news170[k] = nil end
	local lines = {
		string.format(L["%s: one set of weights per class, on the %s page; pick it in %s."],
			P(L["Custom"]), P(L["Stat Weights"]), P(L["Spec"])),
		string.format(L["%s counts apart from Armor, with the game's own amounts."], P(L["Bonus Armor"])),
		string.format(L["Weapon speed counts a little: %s and %s on the %s page."],
			P(L["Main Hand Speed"]), P(L["Off Hand Speed"]), P(L["Stat Weights"])),
		string.format(L["%s is a page of the game's character window without Daylight UI."], P(L["Gear Advisor"])),
		L["Who can use what follows the game's own data: classes, races and professions."],
	}
	for k, line in ipairs(lines) do news170[k] = line end
	return news170
end
-- 1.8.0's lines, made the same way (no tour of its own).
local news180 = {}
local function NewsLines180()
	for k in pairs(news180) do news180[k] = nil end
	local lines = {
		string.format(L["Tooltip rows compare with %s, not a slot name."], P(rawget(_G, "EQUIPPED") or "Equipped")),
		L["Untrained weapon types name the city that teaches them, with the fee."],
		string.format(L["Gray items are no longer suggested; %s brings them back."], P(L["Include Poor Items"])),
		string.format(L["Bought from %s: its row goes, and the item counts as owned."], P(L["Upgrades for Sale"])),
	}
	for k, line in ipairs(lines) do news180[k] = line end
	return news180
end
-- 1.9.0's line (owner decision D7: Window Placement replaced Dock to the Auction House).
local news190 = {}
local function NewsLines190()
	news190[1] = string.format(L["%s replaces Dock to the Auction House: %s docks, %s stays where dragged."],
		P(L["Window Placement"]), P(L["Snap"]), P(L["Floating"]))
	return news190
end
-- 1.10.0's lines, made the same way; its tour is the Best Gear card.
local news1100 = {}
local function NewsLines1100()
	news1100[1] = string.format(L["%s adds a list beside the open bag: items that beat what is equipped."],
		P(L["Best Gear in Bags"]))
	news1100[2] = L["Fixed: several copies of one item now show the same upgrade as one."]
	news1100[3] = string.format(L["Fixed: the tooltip row compares with %s only, not with gear in the bags."],
		P(rawget(_G, "EQUIPPED") or "Equipped"))
	return news1100
end
-- 1.11.0's lines, made the same way: Missing Enchants, and the tooltip fix (the game's own
-- "Retrieving item information" text, RETRIEVING_ITEM_INFO in GlobalStrings).
local news1110 = {}
local function NewsLines1110()
	news1110[1] = string.format(L["%s (%s > %s): a mark on each slot that can take an enchant and has none. Off until turned on."],
		P(L["Missing Enchants"]), P(L["Gear Advice"]), P(L["Shows On"]))
	news1110[2] = string.format(L["Fixed: tooltips no longer stay on %s."],
		P(rawget(_G, "RETRIEVING_ITEM_INFO") or "Retrieving item information"))
	return news1110
end
-- 1.12.0's line, made the same way: the tour's sample (Sample.lua).
local news1120 = {}
local function NewsLines1120()
	news1120[1] = string.format(L["%s: shows marked sample gear and prices. No Auction House scan needed."], P(L["Retake Tour"]))
	return news1120
end
do
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_LOGIN")
	f:SetScript("OnEvent", function(self)
		self:UnregisterAllEvents()
		NewsLines()
		NewsLines170()
		NewsLines180()
		NewsLines190()
		NewsLines1100()
		NewsLines1110()
		NewsLines1120()
	end)
end

-- What changed, newest first: shown once after an update ("What's New" in the options shows
-- them again). The first version's notes only ever show from that button: a new player gets
-- the welcome, which marks them as read.
local NEWS = {
	{ version = "1.12.0", lines = NewsLines1120() },
	{ version = "1.11.0", lines = NewsLines1110() },
	{ version = "1.10.0", tour = { steps = { BestGearCard() } }, lines = NewsLines1100() },
	{ version = "1.9.0", lines = NewsLines190() },
	{ version = "1.8.0", lines = NewsLines180() },
	{ version = "1.7.0", lines = NewsLines170() },
	{ version = "1.6.0", tour = { steps = TOUR_160, start = TourStart, finished = TourOver }, lines = NewsLines() },
	{ version = "1.4.0", lines = {
		L["Gear Advisor: a character window tab showing why each upgrade is one, stat by stat, with the spec's weights and points per gold."],
	} },
	{ version = "1.2.0", lines = {
		L["Comparison tooltips: hover a row in Upgrades for Sale to see the piece it replaces and the stat changes."],
		L["Full scans from AuctionMaster, AHDB, Auctioneer and ForeverForge Auction fill the list; Gear's own scan works beside Auctionator, TSM and Oribos Exchange."],
	} },
	{ version = "1.1.0", lines = {
		L["Custom stat weights: a box per stat on the Stat Weights page. The rest follow Glowey's recommendation; Revert restores it."],
		L["Works without Daylight UI: settings in /glowey. In Blizzard Style, Upgrades for Sale docks beside the Auction House."],
	} },
	{ version = "1.0.0", lines = {
		WINDOW,
		TOOLTIP,
		BAGS,
		L["Stat weights for every class and talent tree, with leveling values."],
		L["Quest rewards: a chat line names the best one."],
	} },
}
-- (For the tests: the entries and their tours.)
ns.GuideNews = NEWS

Guide.Setup({
	name = "Glowey's Gear",
	db = function() return _G.GloweyGearDB end,
	-- (The guide ships with the first version: nobody had the plugin before it.)
	existing = function() return false end,
	intro = L["Glowey's Gear scores gear for the spec and names upgrades over the equipped and bag gear."],
	heading = L["What It Adds:"],
	takes = function()
		local list = { WINDOW }
		if OnTooltips() then list[#list + 1] = TOOLTIP end
		if OnBags() then list[#list + 1] = BAGS end
		list[#list + 1] = SpecLine()
		return list
	end,
	tour = "gear",
	news = NEWS,
	decline = { label = L["Okay"], fn = function() end },
})

Guide.AddTour("gear", {
	start = TourStart,
	finished = TourOver,
	steps = {
	{ title = "Glowey's Gear",
	  text = L["Each item's score: its stats times the spec's stat weights."],
	  key = L["Upgrade: beats the best item for that slot, equipped or in bags."] },
	-- (Show Gear Advice off: nothing below shows anything, so the tour goes to the switch.)
	{ title = L["Show Gear Advice"], options = true,
	  when = AdviceOff,
	  text = L["Gear advice is off in the options."],
	  key = L["Scores gear against what is equipped and in bags."],
	  open = function() Guide.OpenOption("gear", "enabled") end,
	  close = Leaving("options"),
	  target = function() return Guide.OptionRow("enabled", L["Show Gear Advice"]) end },
	{ title = L["Upgrades for Sale"], window = true, sample = true,
	  when = AdviceOn,
	  text = function()
		return string.format(L["%s opens this list: each slot's best Auction House upgrade. %s explains a row; %s finds it."],
			Pop("/gear"), Pop(L["Why?"]), Pop(L["Search"]))
	  end,
	  key = FilledBy,
	  enter = OpenList,
	  leave = Leaving("window"),
	  part = ShownWindow },
	{ title = L["Gear Advisor"], advisor = true, sample = true,
	  when = AdviceOn,
	  text = function()
		return string.format(L["Why a pick is an upgrade, stat by stat. %s in the options sets how it shows."], Pop(L["Advisor Look"]))
	  end,
	  key = L["Click an item in the list to see it in the look."],
	  open = OpenOn(),
	  close = CloseOn,
	  target = PickPart },
	NerdsCard(),
	{ title = L["Item Tooltips"], sample = true,
	  when = OnTooltips,
	  text = L["A row says how much better than the equipped item, or the level to wear it. Gear the class can't wear gets none."],
	  key = L["Point at any gear to see it."],
	  enter = OpenPreview("tip"),
	  leave = ClosePreview,
	  part = PreviewPart },
	{ title = L["Bag Slots"], sample = true,
	  when = OnBags,
	  text = function()
		return string.format(L["%s in the options moves the mark."], Pop(L["Bag Corner"]))
	  end,
	  key = L["Green plus on a bag or bank slot: an upgrade. Equip it."],
	  enter = OpenPreview("bags"),
	  leave = ClosePreview,
	  part = PreviewPart },
	BestGearCard(),
	{ title = L["Quest Rewards"], sample = true,
	  when = OnQuests,
	  text = function()
		if OnTooltips() then return L["Reward choices: the best one is named in chat and on its tooltip."] end
		return L["A chat line names the quest reward that is the biggest upgrade."]
	  end,
	  key = L["Pick the named reward: the biggest upgrade."],
	  enter = OpenPreview("quest"),
	  leave = ClosePreview,
	  part = PreviewPart },
	{ title = L["Custom Stat Weights"], options = true,
	  text = function()
		return string.format(L["%s in the options: a box per stat the spec uses. Unchanged ones follow Glowey's recommendation."],
			Pop(L["Stat Weights"]))
	  end,
	  key = function() return L["%s puts a spec's weights back to Glowey's."]:format(L["Revert This Spec"]) end,
	  enter = function() Guide.OpenOption("weights") end,
	  leave = Leaving("options"),
	  part = function() return Guide.OptionRow(nil, L["Custom Stat Weights"]) end },
	{ title = L["About the Numbers"],
	  text = function()
		return string.format(L["Stat weights are a starting point and can be wrong. %s in the options replays this tour."],
			Pop(L["Retake Tour"]))
	  end,
	  key = CheckLine },
} })
