-- Glowey's Gear: a Daylight UI plugin.
-- Scores gear for your spec, compares it with what you wear and carry, and (from the second
-- half of stage 1 on) lists the best upgrades for sale on the Auction House by improvement per
-- gold, with the same verdict on item tooltips and bag slots.
--
-- This file: the namespace's shared pieces (settings, saved variables, a small event bus, chat
-- output), the wiring between the game's events and the engine (who the player is, what they
-- own), and the registration with Daylight UI with the first options page.
-- The engine itself is Stats.lua, Spec.lua, Score.lua, Compare.lua and Rank.lua (pure Lua,
-- tested offline: Tools/tests); every game call it needs is in Game.lua. ARCHITECTURE.md has
-- the whole map. Built on DaylightUI.API, or without Daylight UI on Host.lua's stand-in for it; nothing of Daylight UI's is copied.
--
-- luacheck: read globals CreateFrame C_Timer geterrorhandler
-- luacheck: read globals DEFAULT_CHAT_FRAME

local ADDON, ns = ...
local L = ns.L

local DUI = ns.DUI or _G.DaylightUI   -- (ns.DUI: Host.lua; the global only in the offline tests)
local API = ns.API or (DUI and DUI.API)   -- Daylight UI's, or without it Host.lua's stand-in
if not API or API.major ~= 1 then
	ns.off = true
	return
end

ns.ADDON, ns.DUI, ns.API = ADDON, DUI, API
local me = API.For(ADDON)
ns.me = me

-- (The line as the chat shows it; the tours' quest reward sample draws the same: Sample.lua.)
function ns.ChatLine(text) return "|cff5fd38dGlowey's Gear|r: " .. tostring(text) end
function ns.Print(text)
	DEFAULT_CHAT_FRAME:AddMessage(ns.ChatLine(text))
end

local function try(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then geterrorhandler()(err) end
	return ok
end

-- ---------------------------------------------------------------------------------------------
-- A bus between this plugin's files
-- ---------------------------------------------------------------------------------------------
--   "WhoChanged"    the class, spec, level or weights in use changed
--   "OwnedChanged"  what is worn or carried changed: verdicts are stale
--   "ItemsArrived"  item data came in for something (at most once a second)
--   "Setting"       (path) a setting of ours changed
local listeners = {}

function ns.On(name, fn)
	local list = listeners[name]
	if not list then
		list = {}
		listeners[name] = list
	end
	list[#list + 1] = fn
end

function ns.Fire(name, ...)
	local list = listeners[name]
	if not list then return end
	for i = 1, #list do try(list[i], ...) end
end

-- ---------------------------------------------------------------------------------------------
-- What our own code costs (for /gear debug)
-- ---------------------------------------------------------------------------------------------
-- ns.Perf.Time(part, ms) adds time a part of the plugin just used; within one frame the times of
-- a part add up, and the largest such frame total of the last minute is kept. ns.Perf.Count
-- (name, n) counts things that happen. Both are kept in six ten-second buckets, so "the last
-- minute" costs a handful of numbers and no table is made while the game runs.
-- Parts: "market" (reading the Auction House's list), "scoring", "paint", "context" (reading
-- what is owned), "marks" (bag and tooltip answers). A frame is told from the next by
-- Game.Time(), which is the same for everything in one frame.
local Perf = { max = {}, count = {}, cur = {} }
ns.Perf = Perf
local BUCKET = 10

local function slot(store, name)
	local s = store[name]
	if not s then
		s = { 0, 0, 0, 0, 0, 0, at = 0 }
		store[name] = s
	end
	local now = math.floor(ns.Game.Time() / BUCKET)
	if now ~= s.at then
		-- (Buckets older than a minute are emptied as time moves on.)
		for b = s.at + 1, math.min(now, s.at + 6) do s[b % 6 + 1] = 0 end
		s.at = now
	end
	return s, now % 6 + 1
end

function Perf.Time(name, ms)
	local c = Perf.cur[name]
	if not c then
		c = { frame = -1, sum = 0 }
		Perf.cur[name] = c
	end
	local frame = ns.Game.Time()
	if c.frame ~= frame then c.frame, c.sum = frame, 0 end
	c.sum = c.sum + ms
	local s, i = slot(Perf.max, name)
	if c.sum > s[i] then s[i] = c.sum end
end

function Perf.Count(name, n)
	local s, i = slot(Perf.count, name)
	s[i] = s[i] + (n or 1)
end

-- The largest frame total of a part, and how often a thing happened, in the last minute.
function Perf.Max(name)
	local s = slot(Perf.max, name)
	return math.max(s[1], s[2], s[3], s[4], s[5], s[6])
end
function Perf.Sum(name)
	local s = slot(Perf.count, name)
	return s[1] + s[2] + s[3] + s[4] + s[5] + s[6]
end

function Perf.Lines()
	local out = {}
	out[1] = ("longest frame of our own work in the last minute, by part (ms): market %.1f, scoring %.1f, paint %.1f, context %.1f, marks %.1f, price checks %.1f"):format(
		Perf.Max("market"), Perf.Max("scoring"), Perf.Max("paint"), Perf.Max("context"), Perf.Max("marks"), Perf.Max("check"))
	out[2] = ("in the last minute: %d refreshes, %d new jobs, %d reads of what is owned, %d paints, %d full arranges, %d bag repaints"):format(
		Perf.Sum("refresh"), Perf.Sum("job"), Perf.Sum("context"), Perf.Sum("paint"), Perf.Sum("arrange"), Perf.Sum("bags"))
	out[3] = ("events in the last minute: %d item-data arrivals waited for (%.0f a second), %d Auction House list"):format(
		Perf.Sum("itemEvents"), Perf.Sum("itemEvents") / 60, Perf.Sum("listEvents"))
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Settings (in Daylight UI's profile, under this plugin's name)
-- ---------------------------------------------------------------------------------------------
local DEFAULTS = {
	enabled = true,
	minGain = 3,            -- percent: smaller gains are not shown
	bestArmor = false,      -- only the heaviest armor type the class wears now
	includePoor = false,    -- Poor-quality (gray) items suggested too (Compare.lua: out.poor)
	maxPrice = 50,          -- gold per item; 0 = no limit
	maxSpend = 0,           -- gold for every slot's pick together; 0 = no limit (Rank.Budget)
	mode = "perGold",       -- "perGold" | "biggest"
	tooltips = true,        -- (second half) a row on item tooltips
	bagMarks = true,        -- (second half) a corner mark on bag slots
	bestGear = false,       -- Best Gear, the list beside the open bag (BagBest.lua)
	bestGearClick = true,   -- a click on its row equips the item
	bestGearFind = true,    -- pointing at its row searches the bag for the item
	enchantMarks = false,   -- Missing Enchants: a mark on character-window slots missing an enchant (Enchants.lua)
	recipeArrow = true,     -- the upgrade arrow on Glowey's Recipes' list (GloweyGearAPI.ShowArrow); until
	-- 2026-12-08 that arrow followed Recipes' "Mark the Route Step" (CarryArrow below)
	bagCorner = "bottom_right", -- one of Daylight UI's four corner names. Its bags draw the bind tag top left, the
	-- item level bottom left and the equipment-set mark top right (DaylightUI_Bags\Items.lua:499-500,
	-- :686-696 in Daylight UI 2.1.2);
	-- bottom right holds only stack counts, which gear never has.
	dock = true,            -- (until 1.9.0) "Dock to the Auction House"; read only to carry it into
	-- winPlace (ns.Placement, MigratePlacement)
	winPlace = "",          -- Window Placement: "snap" | "float"; "" = not picked yet (the profile's old
	-- dock answers for it). Kept in DEFAULTS so GloweyLib Host.lua's Mirror and TakeIn, which copy
	-- only keys the defaults have, carry the choice between Daylight UI and Gear's own copy
	questPick = true,       -- (stage 2) a chat line naming the best reward of a quest with a choice
	questSell = false,      -- (stage 2) with no upgrade among them, which sells for most. Off: Daylight UI's
	-- quest window already marks that reward with a coin (DaylightUI\Npc\Window.lua:32, :292)
	alert = true,           -- (stage 2) one chat line when a scan finds a better buy for a slot
	yieldBags = false,      -- (stage 2) another addon marks bag upgrades and ours stands down
	yieldTips = false,      -- (stage 2) the same for the tooltip row
	advisorTab = true,      -- a Gear Advisor tab on the character window (Advisor.lua); off: its own window
	advisorLook = "cards",  -- how the Gear Advisor shows a pick (Looks.lua): "cards", "chips" or "rpg"
	spots = {},             -- saved window spots (Host.Spot: "window" = the Upgrades window, free)
}
ns.DEFAULTS = DEFAULTS

-- Read once and kept until a setting of ours changes (GloweyLib's Settings.lua): a value Daylight
-- UI answered is kept once logged in; a default standing in for a nil answer is never kept
-- (Daylight UI answers nil for a module it has not switched on yet: the next read asks again, so
-- the real value is found as soon as it is there). Made before any handler of ours, so its
-- SettingChanged runs first.
local Set = ns.Settings.New(ADDON, DEFAULTS)
ns.Get = Set.Get

-- Writes a setting of ours through Daylight UI (its options page and "SettingChanged" follow):
-- true once written.
ns.SetSetting = Set.Set

-- The ranking options as Rank.Arrange takes them.
function ns.RankOptions(level)
	-- (Kept in gold, silver and copper as fractions: 0.5 is 50s; read to the copper.)
	return { mode = ns.Get("mode"), maxPrice = math.floor((tonumber(ns.Get("maxPrice")) or 0) * 10000 + 0.5),
		maxSpend = math.floor((tonumber(ns.Get("maxSpend")) or 0) * 10000 + 0.5),
		minPct = tonumber(ns.Get("minGain")) or 0, level = level, alternatives = 10 }
end

-- ---------------------------------------------------------------------------------------------
-- Saved variables: GloweyGearDB (what is not a setting)
-- ---------------------------------------------------------------------------------------------
--   v            the shape's version, for Migrate
--   updateCheck  Update.lua's switch (false = off)
--   arrowCarried true once Glowey's Recipes' old "Mark the Route Step" was carried over to the
--                recipeArrow setting (CarryArrow)
--   chars        [<character GUID>] = { spec = "auto" | "<SPEC KEY>" | "CUSTOM", last = "<SPEC KEY>", name = "Name",
--                bought = { [<item key>] = <server time> } }: bought from an Upgrades for Sale row
--                and not yet worn or in the bags (ns.Bought); dropped once it is, or after 30 days
--   houses       (Market.lua) one saved gear list per Auction House
--   houseMoves   (Market.lua) [<old house key>] = { to = <rules key>, at = time }: an old house
--                merged into the rules key (Market.MoveHouses), and when
--   overlap      (Overlap.lua) { asked, hand = { [<character GUID>] = GloweyLib Handover's records } }
--   weights      (MyWeights.lua) the player's own stat weights, only the stats they set:
--                [<CLASS>][<SPEC KEY>] = { [<stat key>] = number }; account-wide
--   trainers     (Trainers.lua) the weapon masters seen, account-wide: [<NPC id>] = { name, map,
--                city, continent, faction, lines = { [<skill line>] = true }, costs = { [<line>] =
--                copper }, at }; each visit's list joined to the last
--   custom       (MyWeights.lua) Custom, the player's own full weights, one per class:
--                [<CLASS>] = { base = "auto" | "none" | "<SPEC KEY>", weights = { [<stat key>] = number } }
local DB_VERSION = 3

-- v2 -> v3: Custom is new. A class with edits of a spec's weights gets a Custom that starts out
-- scoring exactly as that spec does (Based On the spec with the most edits; the first in the
-- data's order on a tie), so picking Custom keeps the advice the player tuned. Nothing else
-- moves: every spec keeps its edits and every character its Spec choice.
local function CustomFromEdits(db)
	if type(db.custom) ~= "table" then db.custom = {} end
	for class, specs in pairs(db.weights) do
		if type(class) == "string" and type(specs) == "table" and db.custom[class] == nil then
			local order = {}
			for _, key in ipairs(ns.Spec.List(class)) do order[#order + 1] = key end
			for key in pairs(specs) do
				if type(key) == "string" and not ns.Spec.Info(class, key) then order[#order + 1] = key end
			end
			local best, most = nil, 0
			for _, key in ipairs(order) do
				local t = specs[key]
				local n = 0
				if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
				if n > most and ns.Spec.Info(class, key) then best, most = key, n end
			end
			if best then db.custom[class] = { base = best, weights = {} } end
		end
	end
end

local function Migrate(db)
	-- Steps run oldest first; each leaves db.v at its own number.
	--   v1 -> v2: characters are kept by GUID, not by "Realm-Name" (the game stopped giving
	--   realm names on 2026-11-20, which turned every key into "-Name"). The old records stay
	--   where they are; ns.Char() copies a character's own into its GUID record when it can
	--   tell which one that is.
	--   v2 -> v3: CustomFromEdits.
	if type(db.v) ~= "number" or db.v < 2 then db.v = 2 end
	if db.v > DB_VERSION then db.v = DB_VERSION end
	if type(db.chars) ~= "table" then db.chars = {} end
	if type(db.houses) ~= "table" then db.houses = {} end
	if type(db.weights) ~= "table" then db.weights = {} end
	if db.v == 2 then
		CustomFromEdits(db)
		db.v = 3
	end
	if type(db.custom) ~= "table" then db.custom = {} end
	return db
end

local migrated   -- the table Migrate has been through this session
function ns.DB()
	local db = _G.GloweyGearDB
	if type(db) ~= "table" then
		db = { v = DB_VERSION }
		_G.GloweyGearDB = db
	end
	if migrated ~= db then
		Migrate(db)
		migrated = db
	end
	return db
end

-- The record a character had under the old "Realm-Name" key, when exactly one can be its own:
-- the one under today's realm name when the game gives one, else the only old record that ends
-- in "-<Name>". Two to choose from: none is taken (a wrong spec is worse than Auto).
local function OldRecord(chars, name)
	local realm = ns.Game.Realm()
	if realm and type(chars[realm .. "-" .. name]) == "table" then return chars[realm .. "-" .. name] end
	local found, count = nil, 0
	local tail = "-" .. name
	for key, record in pairs(chars) do
		if type(key) == "string" and type(record) == "table" and not key:find("^Player%-")
			and key:sub(-#tail) == tail then
			found, count = record, count + 1
		end
	end
	if count == 1 then return found end
	return nil
end

-- This character's own table, or nil while the game does not know the character yet. Kept by
-- GUID (Game.Guid), which stays the same whatever the game says the realm is called.
function ns.Char()
	local guid = ns.Game.Guid()
	if not guid then return nil end
	local chars = ns.DB().chars
	local c = chars[guid]
	if type(c) ~= "table" then
		c = { spec = "auto" }
		local name = ns.Game.Name()
		local old = name and OldRecord(chars, name)
		if old then
			if type(old.spec) == "string" then c.spec = old.spec end
			if type(old.last) == "string" then c.last = old.last end
		end
		c.name = name
		chars[guid] = c
	end
	return c
end

-- ---------------------------------------------------------------------------------------------
-- Who the player is, and what they own (kept until something changes)
-- ---------------------------------------------------------------------------------------------
local Spec, Compare, Stats = ns.Spec, ns.Compare, ns.Stats

Spec.GetChoice = function()
	local c = ns.Char()
	return c and c.spec or "auto"
end
Spec.GetLast = function()
	local c = ns.Char()
	return c and c.last or nil
end
Spec.SetLast = function(key)
	local c = ns.Char()
	if c then c.last = key end
end

local who, whoWhy, context

-- BOUGHT, ON ITS WAY. An item bought at the Auction House goes to the mailbox, not the bags, so
-- the game shows nothing owned for a while. Bought from a row of Upgrades for Sale (Check.lua
-- hears the purchase, Window.lua says whether the key was one of its rows), it is kept per
-- character (by GUID) and counted as carried (Compare.Context's bought): its row goes, and its
-- slot is offered only what beats it. Kept past the session until it is worn or in the bags; an
-- Auction House mail is kept 30 days, so after that it is dropped (sold, mailed on, deleted).
local MAIL_DAYS = 30
local function ServerNow()
	local f, secret = rawget(_G, "GetServerTime"), rawget(_G, "issecretvalue")
	if type(f) ~= "function" then return nil end
	local ok, t = pcall(f)
	if ok and type(t) == "number" and not (secret and secret(t)) then return t end
	return nil
end

-- The keys still on their way, oldest dropped (a list, for Compare.Context).
function ns.BoughtKeys()
	local c = ns.Char()
	local b = c and c.bought
	if type(b) ~= "table" then return nil end
	local now, out = ServerNow(), {}
	for key, at in pairs(b) do
		if now and type(at) == "number" and now - at > MAIL_DAYS * 86400 then
			b[key] = nil
		else
			out[#out + 1] = key
		end
	end
	table.sort(out)
	return out
end

-- An Upgrades for Sale row's item was bought: owned from now on.
function ns.Bought(key)
	if type(key) ~= "string" then return false end
	local c = ns.Char()
	if not c then return false end
	if type(c.bought) ~= "table" then c.bought = {} end
	c.bought[key] = ServerNow() or 0
	context = nil
	ns.Fire("OwnedChanged")
	return true
end

-- { class, spec, level, weights, how }, or nil and why ("noclass", "noweights", "nolevel").
function ns.Who()
	if who == nil and whoWhy == nil then
		who, whoWhy = Spec.Current()
		if who == nil and whoWhy == nil then whoWhy = "noweights" end
		-- (For the hit cap: Compare.lua's header.)
		if who then who.hitMod = ns.HitMod() end
	end
	return who, whoWhy
end

-- The hit the character has that is not on gear (talents, mostly): { melee = , spell = } in
-- percent, kept per character. Read from the game only out of a fight (the calls are secret
-- in one): at login and when talents or the level change (not more often: a buff that gives
-- hit would be taken for the character's own each time). A hunter's is the ranged figure. A
-- value outside 0 to 30 is not believed.
function ns.HitMod()
	local c = ns.Char()
	return c and type(c.hit) == "table" and c.hit or nil
end

-- Reads it; true when it changed.
function ns.ReadHitMod()
	if ns.Game.InCombat() then return false end
	local c = ns.Char()
	local melee, ranged, spell = ns.Game.HitModifiers()
	if not c or not melee then return false end
	if ns.Game.Class() == "HUNTER" then melee = ranged end
	if melee < 0 or melee > 30 or spell < 0 or spell > 30 then return false end
	local old = c.hit
	if type(old) == "table" and old.melee == melee and old.spell == spell then return false end
	c.hit = { melee = melee, spell = spell }
	return true
end

-- What is worn and carried, scored for ns.Who(): a Compare context, or nil when there is no one
-- to score for. Never built in a fight (the last one stands until the fight ends): nothing
-- read here is secret, but a fight is no time to walk the bags.
local WaitFor   -- (below: a link still loading is waited for)
function ns.Context()
	if context then return context end
	local w = ns.Who()
	if not w then return nil end
	if ns.Game.InCombat() then return nil end
	local t0 = ns.Game.Clock()
	context = Compare.FromGame(w, { bestArmor = ns.Get("bestArmor") == true, includePoor = ns.Get("includePoor") == true,
		bought = ns.BoughtKeys() })
	-- (Bought ones now worn or in the bags: the real copy counts from here on.)
	local c = context.arrived and ns.Char()
	for _, key in ipairs(context.arrived or {}) do
		if c and type(c.bought) == "table" then c.bought[key] = nil end
	end
	for i = 1, context.pending do WaitFor(context.waiting[i]) end
	Perf.Time("context", ns.Game.Clock() - t0)
	Perf.Count("context")
	return context
end

-- The verdict on one item: Compare.Evaluate's table (a shared one: read it, do not keep it), or
-- nil and why ("off", "noweights"..., "pending", "notgear", "busy" in a fight with nothing kept).
-- carried = true for an item that is itself in the bags: it and every other copy of it there are
-- left out of what it is compared with.
-- worn = true: compared with what is worn alone, nothing in the bags (the tooltip row's "Equipped").
local verdict = {}
local excludeOpts = {}
local WORN_ONLY = { wornOnly = true }
function ns.Verdict(link, carried, worn)
	if ns.Get("enabled") == false then return nil, "off" end
	local ctx = ns.Context()
	if not ctx then
		local _, why = ns.Who()
		return nil, why or "busy"
	end
	local rec, why = Stats.Of(link)
	if not rec then
		if why == "pending" then WaitFor(link) end
		return nil, why
	end
	ns.lastSeen = rec
	local opts
	if worn then
		opts = WORN_ONLY
	elseif carried then
		excludeOpts.exclude = rec.key
		opts = excludeOpts
	end
	return Compare.Evaluate(rec, ctx, opts, verdict)
end

local function WhoChanged()
	who, whoWhy, context = nil, nil, nil
	ns.Fire("WhoChanged")
end

-- The player's own stat weights changed (MyWeights.lua): what is scored is stale at once, and the
-- others hear "WhoChanged" a moment after the last change (a slider being dragged changes the
-- weights at every step, and each "WhoChanged" scores the window's list again).
local weightsSoon = false
function ns.WeightsChanged()
	Spec.Touched()
	who, whoWhy, context = nil, nil, nil
	if weightsSoon then return end
	weightsSoon = true
	C_Timer.After(0.25, function()
		weightsSoon = false
		WhoChanged()
	end)
end

local function OwnedChanged()
	context = nil
	ns.Fire("OwnedChanged")
end

-- Bag and equipment events come in bursts (a vendor run fires dozens): one refresh a moment
-- after the last of them, and never in a fight (it runs when the fight ends). Most bursts move
-- nothing that is gear (loot, reagents, a stack split): when the worn and carried gear reads the
-- same as when the context was built (Compare.OwnedPrint) and no owned item that waited for its
-- data has it now (Compare.Arrived), the context stands and nobody is told. force: something
-- else the context depends on changed (the weapon skills).
local DELAY = 0.3
local waiting, afterFight, forced = false, false, false
-- The look itself, out of a fight: a moment after a burst, and at a fight's end.
local function LookOwned()
	local must = forced
	forced = false
	if not must and context and context.print ~= nil and Compare.OwnedPrint() == context.print
		and not Compare.Arrived(context) then
		Perf.Count("ownedSame")
		return
	end
	OwnedChanged()
end
local function Soon(force)
	if force then forced = true end
	if waiting then return end
	waiting = true
	C_Timer.After(DELAY, function()
		waiting = false
		if ns.Game.InCombat() then
			afterFight = true
			return
		end
		LookOwned()
	end)
end

-- Item data arriving. At an Auction House these events come by the tens of thousands (the
-- game sends one for every item anybody's code makes it load), so nothing of ours hears them
-- unless it waits for one: an item a verdict or the owned gear found still loading is waited
-- for by its ID (GloweyLib's Items.lua, whose one listener is on only while anything waits), and
-- its arrival costs a counter and two tests here, and nothing else:
--   * what is owned is read again only when some owned item was still waiting for its data,
--     and then only when that item's data is in (Soon looks, a few calls, before building);
--   * otherwise the others hear one "ItemsArrived" a second at most, which Marks.lua and
--     Quest.lua use, and only when an answer of their own was waiting;
--   * the window does not wait here at all: a list being scored hears about its own parked
--     items itself, by item ID (Window.lua).
local itemsSoon = false
local function ItemArrived()
	Perf.Count("itemEvents")
	if context and context.pending > 0 then return Soon() end
	if itemsSoon then return end
	itemsSoon = true
	C_Timer.After(1, function()
		itemsSoon = false
		if not ns.Game.InCombat() then ns.Fire("ItemsArrived") end
	end)
end

-- A link whose data the game has not loaded yet ("pending"): its arrival is waited for (one wait
-- per item, whoever found it missing; the game is asked to load it).
local ITEM_WAIT = "GloweyGear"   -- (Items.lua's owner key for these waits)
function WaitFor(link)
	local itemID = Stats.ItemID(link)
	if itemID then ns.Items.Want(itemID, ITEM_WAIT, ItemArrived) end
end

-- The spec picker's words: the game's own tree names once it has them, ours for the specs that
-- are not simply a tree (Spec.VARIANTS; design/data-format.md, section 8), and Custom last (the
-- player's own weights: Spec.lua, "Custom").
local VARIANT = { LEVELING = L["Leveling"], FERAL_BEAR = L["Bear"] }
local CUSTOM = Spec.CUSTOM
local specValues = { auto = L["Auto"], [CUSTOM] = L["Custom"] }
local specOrder = { "auto", CUSTOM }   -- Auto first, then the data's own order (not by the alphabet), Custom
local function SpecNames()
	local class = ns.Game.Class()
	if not class then return end
	local trees = ns.Game.Trees()
	local list = Spec.List(class)
	for i = #specOrder, #list + 2, -1 do specOrder[i] = nil end
	for i, key in ipairs(list) do
		specOrder[i + 1] = key
		local label, ours = Spec.Label(class, key, trees)
		if ours then label = VARIANT[key] or label end
		-- (Before the game has tree names: the key as words, "BEAST_MASTERY" -> "Beast Mastery".)
		specValues[key] = label or key:lower():gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end)
	end
	specOrder[#list + 2] = CUSTOM
end
ns.SpecValues = specValues

-- The line that says what gear is scored with: the spec (and whether the player edited its
-- weights), or Custom; for a Custom that weighs nothing, where to set it.
function ns.ScoringLine(w)
	if type(w) ~= "table" then return "" end
	if w.spec == CUSTOM then
		local any = false
		for _, v in pairs(w.weights or {}) do
			if v ~= 0 then any = true break end
		end
		if not any then
			-- (The page name in the look's accent, text rule 6: GloweyLib Guide.Pop; plain without it.)
			local G, page = ns.Guide, L["Stat Weights"]
			if type(G) == "table" and type(G.Pop) == "function" then
				local ok, out = pcall(G.Pop, page)
				if ok and type(out) == "string" then page = out end
			end
			return L["Custom weights are all 0: set them on the %s page."]:format(page)
		end
		return L["Scoring gear with Custom weights, level %d."]:format(w.level)
	end
	if (w.custom or 0) > 0 then
		return L["Scoring gear for %s, level %d (custom weights)."]:format(specValues[w.spec] or w.spec, w.level)
	end
	return L["Scoring gear for %s, level %d."]:format(specValues[w.spec] or w.spec, w.level)
end

-- WHEN THE TALENTS ARE READ. The trees come from the trait system (Game.Trees), and the game
-- may not have them at login: the list of builds arrives with TRAIT_CONFIG_LIST_UPDATED. Until
-- they are readable the spec is the last one found for the character, or the class default, so
-- on a first session a level 60 could sit on "Leveling". Three things close that gap:
--   * the events below, each of which asks again a moment later;
--   * a few looks on a timer after login, in case no event comes (Recheck);
--   * nothing is read in a fight: a look that falls in one waits for the fight's end.
-- Event names, each checked in the generated docs:
--   TRAIT_CONFIG_LIST_UPDATED, TRAIT_CONFIG_UPDATED   DOC SharedTraitsDocumentation.lua:867, :873
--   PLAYER_TALENT_UPDATE, ACTIVE_TALENT_GROUP_CHANGED DOC SpecializationInfoDocumentation.lua:503, :447
--   PLAYER_LEVEL_UP                                   DOC UnitDocumentation.lua:3832
--   PLAYER_ENTERING_WORLD                             DOC SystemDocumentation.lua:136
local whoAfterFight = false
local function ReadWho()
	if ns.Game.InCombat() then
		whoAfterFight = true
		return
	end
	SpecNames()
	local hitChanged = ns.ReadHitMod()
	-- Read afresh; the others are told only when the answer is another one (the same spec,
	-- level and weights leave every verdict as it was, and what is owned need not be read again).
	local old = who
	who, whoWhy = nil, nil
	local new = ns.Who()
	if old and new and old.class == new.class and old.spec == new.spec and old.level == new.level
		and old.weights == new.weights and not hitChanged
		-- (The off-hand talent's rank: the Gear Advisor names it even where no weight changes.)
		and (old.offHand and old.offHand.rank) == (new.offHand and new.offHand.rank) then
		return
	end
	context = nil
	ns.Fire("WhoChanged")
end

local LOOKS = { 1, 3, 8, 20 }   -- seconds after login, while the trees are still not readable
local function Recheck(i)
	local delay = LOOKS[i]
	if not delay then return end
	C_Timer.After(delay, function()
		if ns.Game.InCombat() then
			whoAfterFight = true
		elseif ns.Game.Trees() then
			local w = ns.Who()
			-- (Readable now. Read again only if the answer so far was made without them.)
			if not w or w.how ~= "talents" then ReadWho() end
			return
		end
		Recheck(i + 1)
	end)
end

local frame = CreateFrame("Frame")
local EVENTS = {
	TRAIT_CONFIG_LIST_UPDATED = "who", TRAIT_CONFIG_UPDATED = "who", PLAYER_TALENT_UPDATE = "who",
	ACTIVE_TALENT_GROUP_CHANGED = "who", PLAYER_LEVEL_UP = "who", PLAYER_ENTERING_WORLD = "who",
	-- Weapon skills learned change what can be wielded (DOC SkillInfoDocumentation.lua:105).
	SKILL_LINES_CHANGED = "skills",
	-- Worn and carried: DOC PaperDollInfoDocumentation.lua:386, ContainerDocumentation.lua:677.
	PLAYER_EQUIPMENT_CHANGED = "owned", BAG_UPDATE_DELAYED = "owned",
	PLAYER_REGEN_ENABLED = "fight",
}
for event in pairs(EVENTS) do pcall(frame.RegisterEvent, frame, event) end
local whoSoon = false
frame:SetScript("OnEvent", function(_, event)
	local kind = EVENTS[event]
	if kind == "who" then
		-- (PLAYER_LEVEL_UP comes before UnitLevel changes on some clients: a moment later. A
		-- burst of these events is one look.)
		if whoSoon then return end
		whoSoon = true
		C_Timer.After(0.1, function()
			whoSoon = false
			ReadWho()
		end)
	elseif kind == "owned" then
		Soon()
	elseif kind == "skills" then
		Soon(true)
	elseif kind == "fight" then
		if whoAfterFight then
			whoAfterFight = false
			ReadWho()
		end
		if afterFight then
			afterFight = false
			LookOwned()
		end
	end
end)

-- ---------------------------------------------------------------------------------------------
-- The data, and login
-- ---------------------------------------------------------------------------------------------
ns.dataProblems = Spec.Load(ns.WeightData)

-- Until 2026-12-08 Glowey's Recipes' "Mark the Route Step" also switched this addon's arrow on its
-- list. Now each addon has its own setting: a player who had that switch off finds the arrow off
-- too, once (Recipes' API.RouteMarks; db.arrowCarried marks it done, so the arrow is the player's
-- own from then on).
local function CarryArrow()
	local db = ns.DB()
	if db.arrowCarried then return end
	local R = rawget(_G, "DaylightRecipes")
	local api = type(R) == "table" and R.API or nil
	if type(api) ~= "table" or type(api.RouteMarks) ~= "function" then return end
	db.arrowCarried = true
	local ok, on = pcall(api.RouteMarks)
	if ok and on == false then ns.SetSetting("recipeArrow", false) end
end
ns.CarryArrow = CarryArrow

-- Window Placement (1.9.0): "snap" (Upgrades for Sale docks beside the Auction House; Gear's
-- windows are in Daylight UI's window room) or "float" (they stay where dragged, out of the room).
-- A profile with no Window Placement of its own ("") answers with its old dock switch (off =
-- Floating).
function ns.Placement()
	local v = ns.Get("winPlace")
	if v == "snap" or v == "float" then return v end
	return ns.Get("dock") == false and "float" or "snap"
end
function ns.Snaps() return ns.Placement() ~= "float" end

-- "Dock to the Auction House" carried into Window Placement once, at login: a profile that turned
-- docking off and has no Window Placement yet is written Floating. Only then: a profile on the old
-- default (docked) already reads Snap, and writing it would make Daylight UI keep a profile its
-- setup guide has not saved yet (DaylightUI DB.lua:1135-1143, DB.Keep); a dock switched off is a
-- change the player made, so that profile is already kept. Once written, the old switch is never
-- read again for it. True when it wrote.
local function MigratePlacement()
	local v = ns.Get("winPlace")
	if v == "snap" or v == "float" then return false end
	if ns.Get("dock") ~= false then return false end
	return ns.SetSetting("winPlace", "float") == true
end
ns.MigratePlacement = MigratePlacement

me.On("Login", function()
	ns.DB()
	CarryArrow()
	MigratePlacement()
	SpecNames()
	ns.ReadHitMod()
	WhoChanged()
	-- (Worked out now, out of a fight, rather than at the first question.)
	ns.Who()
	if not ns.Game.Trees() then Recheck(1) end
end)

me.On("SettingChanged", function(scope, path)
	if scope ~= ADDON then return end
	if path == "bestArmor" or path == "includePoor" or path == "enabled" then context = nil end
	ns.Fire("Setting", path)
end)

-- ---------------------------------------------------------------------------------------------
-- /gear
-- ---------------------------------------------------------------------------------------------
-- Stage 1, first half: says who it scores for. The second half makes the bare word open the
-- Upgrades for Sale window (Window.lua sets ns.OpenWindow).
local function Status()
	local w, why = ns.Who()
	if not w then
		if why == "noweights" then
			ns.Print(L["No stat weights for this class yet: no gear advice."])
		else
			ns.Print(L["Character not loaded yet. Try again in a moment."])
		end
		return
	end
	ns.Print(ns.ScoringLine(w))
end

local function Debug()
	local w = ns.Who()
	if w and w.spec == CUSTOM then
		-- Custom (Spec.lua): what the stats left unset follow, then the numbers set.
		ns.Print(("spec %s.CUSTOM (%s), level %d; Custom, unset stats follow: %s"):format(w.class, tostring(w.how), w.level,
			w.base and (w.base .. " (" .. tostring(ns.MyWeights and ns.MyWeights.Base(w.class)) .. ")") or "none, 0"))
		local own = ns.MyWeights and ns.MyWeights.Get(w.class, CUSTOM)
		local list = {}
		for key, value in pairs(own or {}) do list[#list + 1] = ("%s %.4g"):format(key, value) end
		table.sort(list)
		ns.Print("Custom weights set: " .. (#list > 0 and table.concat(list, ", ") or "none"))
	elseif w then
		local info = Spec.Info(w.class, w.spec) or {}
		print(("spec %s.%s (%s), level %d; weights: %s, confidence %s%s"):format(w.class, w.spec, tostring(w.how), w.level,
			tostring(info.source), tostring(info.confidence),
			info.sourcePath and (", " .. info.sourcePath .. " @ " .. tostring(info.sourceCommit):sub(1, 10)) or ""))
		-- The player's own weights for this spec (MyWeights.lua), over the recommendation.
		local own = ns.MyWeights and ns.MyWeights.Get(w.class, w.spec)
		local list = {}
		for key, value in pairs(own or {}) do list[#list + 1] = ("%s %.4g"):format(key, value) end
		table.sort(list)
		print("your own weights: " .. (#list > 0 and table.concat(list, ", ") or "none (all Glowey's recommendation)"))
	end
	-- The hit cap, as Compare.lua counts it.
	local ctx = ns.Context()
	if ctx and ctx.hit then
		local h = ctx.hit
		print(("hit: %s %.2f%% of %d (%.2f%% not from gear), spell %.2f%% of %d (%.2f%% not from gear)%s"):format(
			h.ranged and "ranged" or "melee", h.have.HIT, h.cap.HIT, h.mod.HIT, h.have.SPELL_HIT, h.cap.SPELL_HIT, h.mod.SPELL_HIT,
			h.dual and ("; dual wielding: from %d%% to %d%% hit counts for %d%% of its weight"):format(h.cap.HIT, h.cap.DUAL,
				Compare.DUAL_SHARE * 100) or ""))
	elseif ctx then
		print("hit: this spec's weights do not value hit, so no cap is worked out")
	end
	if ns.Overlap then
		for _, surface in ipairs({ "bags", "tips" }) do
			print(("other addons on %s: %s"):format(surface, ns.Overlap.Describe(surface)))
		end
	end
	if not ns.Game.Trees() then print("talent trees: not readable right now (the spec above was found without them)") end
	print(("character: %s, realm name %s, realm number %s, faction %s; saved under its GUID: %s"):format(
		tostring(ns.Game.Name()), ns.Game.Realm() and ("\"" .. ns.Game.Realm() .. "\"") or "not given by the game",
		tostring(ns.Game.RealmID()), tostring(ns.Game.Faction()), ns.Char() and "yes" or "no"))
	for _, problem in ipairs(ns.dataProblems) do print("weights: " .. problem) end
	local unknown = {}
	for key, n in pairs(Stats.unknown) do unknown[#unknown + 1] = key .. " x" .. n end
	table.sort(unknown)
	print("item records kept: " .. Stats.Cached() .. "; stat keys with no mapping: " .. (#unknown > 0 and table.concat(unknown, ", ") or "none"))
	-- The last item a verdict was asked for (hover one, then type /gear debug): its key, what
	-- the stat call gave, and how many effect lines its tooltip data has.
	local seen = ns.lastSeen
	if seen then
		local names = {}
		for key, value in pairs(seen.stats) do names[#names + 1] = ("%s %.4g"):format(key, value) end
		table.sort(names)
		local n = Stats.Uncounted(seen)
		local e = seen.effects
		print(("last item: %s; key %s; stats: %s"):format(tostring(seen.name), tostring(seen.key), #names > 0 and table.concat(names, ", ") or "none"))
		print(e and ("its tooltip: %d equip, %d use, %d proc effect lines; bonuses the stat call gave: %d; effects not counted: %d"):format(
			e.equip, e.use, e.proc, seen.counted or 0, n) or "its tooltip: the game gave no effect line types")
		local fields = ns.Game.ItemEffectFields and ns.Game.ItemEffectFields(seen.link)
		if fields and #fields > 0 then print("fields on its effect lines: " .. table.concat(fields, ", ")) end
	end
	-- What our own code cost in the last minute, and what the window's job is doing.
	for _, line in ipairs(Perf.Lines()) do print(line) end
	if ns.Window and ns.Window.Debug then
		for _, line in ipairs(ns.Window.Debug()) do print(line) end
	end
	-- What searches corrected since the list was read (Check.lua).
	if ns.Check and ns.Check.Debug then
		for _, line in ipairs(ns.Check.Debug()) do print(line) end
	end
	-- What Market.lua saw of the Auction House's list: events, rows read, rows skipped and why.
	if ns.Market and ns.Market.Debug then
		for _, line in ipairs(ns.Market.Debug()) do print(line) end
		if ns.Sweep then
			for _, line in ipairs(ns.Sweep.Debug()) do print(line) end
		end
	end
end

local function Command(rest)
	rest = type(rest) == "string" and rest:lower():match("^%s*(%S*)") or ""
	if rest == "debug" then return Debug() end
	if rest == "advisor" and ns.Advisor then return ns.Advisor.Open() end
	if type(ns.OpenWindow) == "function" then return ns.OpenWindow() end
	Status()
end
-- /gear, its own command; /dui gear does the same through Daylight UI.
local slashes = rawget(_G, "SlashCmdList")
if type(slashes) == "table" then
	rawset(_G, "SLASH_GLOWEYGEAR1", "/gear")
	slashes.GLOWEYGEAR = function(msg) Command(msg) end
end
pcall(function()
	me.RegisterCommand("gear", Command, L["Gear advice and upgrades"])
end)

-- ---------------------------------------------------------------------------------------------
-- Options and registration
-- ---------------------------------------------------------------------------------------------
local MODES = { perGold = L["Most per Gold"], biggest = L["Biggest Gain"] }
-- (Window Placement: the same words as Glowey's Recipes'.)
local PLACEMENTS = { snap = L["Snap"], float = L["Floating"] }
-- (The Gear Advisor's looks: Advisor.LookNames says the same words.)
local ADVISOR_LOOKS = { cards = L["Trading Cards"], chips = L["Stat Chips"], rpg = L["Classic RPG"] }
local CORNERS = { top_left = L["Top Left"], top_right = L["Top Right"], bottom_left = L["Bottom Left"],
	bottom_right = L["Bottom Right"] }

local function Off(get) return get("enabled") == false end

-- An amount of money on the options page (maxPrice, maxSpend): a "custom" row Window.MoneyRow draws
-- (build once, update at every paint, 28 high; fits: it stays in a narrow card).
local function MoneyItem(key, label, desc, step)
	return { type = "custom", label = label, desc = desc, disabled = Off, fits = true,
		build = function(row) ns.Window.MoneyRow(row, key, label, desc, ns.Window[step]) end,
		update = function(row) if row.MoneyShow then row.MoneyShow() end end,
		height = function() return 28 end }
end

-- The two surfaces that are Daylight UI's: with its tooltips or its bags switched off there is
-- nothing for the switch to act on, so it is dimmed (API.IsModuleEnabled, DUI DaylightUI\API.lua
-- :897-900; the modules register as "Tooltip" and "Bags": DaylightUI_Tooltip\Module.lua:9,
-- DaylightUI_Bags\Module.lua:5). An API without the call dims nothing.
-- Without Daylight UI (Host.lua) the tooltip row is drawn by TipFallback.lua, so it is on;
-- the bag mark has no bags to go on, so its rows are hidden (NoDaylight below).
local function ModuleOff(name)
	if ns.standalone then return name ~= "Tooltip" end
	if type(API.IsModuleEnabled) ~= "function" then return false end
	local ok, on = pcall(API.IsModuleEnabled, name)
	return ok and on == false
end
ns.ModuleOff = ModuleOff
local function NoTooltips() return ModuleOff("Tooltip") end
local function NoBags() return ModuleOff("Bags") end
local function NoDaylight() return ns.standalone == true end
-- (Glowey's Recipes not loaded: the arrow has no list to go on, so its switch is dimmed.)
local function NoRecipes()
	local A = rawget(_G, "C_AddOns")
	if type(A) ~= "table" or type(A.IsAddOnLoaded) ~= "function" then return true end
	local ok, on = pcall(A.IsAddOnLoaded, "DaylightRecipes")
	return not (ok and on == true)
end

local pages = {
	{ id = "gear", label = L["Gear Advice"],
	  desc = L["Scores gear for the spec; finds the best upgrades per gold."],
	  groups = {
		{ label = L["Gear Advice"], items = {
			{ type = "toggle", key = "enabled", label = L["Show Gear Advice"],
			  desc = L["Scores gear against what is equipped and in bags."] },
			{ type = "dropdown", label = L["Spec"], values = specValues, order = specOrder,
			  desc = L["Auto: the talent tree with the most points. Custom: Stat Weights page."],
			  get = function()
				local choice = Spec.GetChoice()
				return specValues[choice] and choice or "auto"
			  end,
			  set = function(value)
				local c = ns.Char()
				if not c then return end
				-- (Only a choice the picker lists: Auto, a spec of the class, Custom.)
				local class = ns.Game.Class()
				if value ~= "auto" and value ~= CUSTOM and not (class and Spec.Info(class, value)) then return false end
				c.spec = value
				if ns.MyWeights and ns.MyWeights.FollowChoice then ns.MyWeights.FollowChoice() end
				WhoChanged()
			  end,
			  default = function() return "auto" end, disabled = Off },
			{ type = "slider", key = "minGain", label = L["Smallest Gain to Show"], min = 0, max = 20, step = 1,
			  desc = L["Hides upgrades under this percent."], disabled = Off },
			{ type = "toggle", key = "bestArmor", label = L["Best Armor Type Only"],
			  desc = L["Hides armor lighter than the heaviest type the class wears at this level."], disabled = Off },
			{ type = "toggle", key = "includePoor", label = L["Include Poor Items"],
			  desc = L["Suggests gray items too: bags, quests and Auction House."], disabled = Off },
		} },
		{ label = L["Upgrades for Sale"], items = {
			-- (Money boxes, as in the window's footer: a slider could only show whole gold. Window.MoneyRow.)
			MoneyItem("maxPrice", L["Max Price per Item"],
				L["Pricier items are never suggested. Type 1g 50s, 50s or 25c; empty: no limit."], "StepPrice"),
			MoneyItem("maxSpend", L["Max Spend for All Slots"],
				L["The most all picks may cost together, chosen by gain per gold. Empty: no limit."], "StepSpend"),
			{ type = "dropdown", key = "mode", label = L["Best Pick"], values = MODES, order = { "perGold", "biggest" },
			  desc = L["Most per Gold: most gain per gold. Biggest Gain: most gain under the max price."],
			  disabled = Off },
			-- (1.9.0: Window Placement, the same row as Glowey's Recipes'. Over winPlace with get/set, so
			-- a profile that never picked one ("") reads its old "Dock to the Auction House":
			-- ns.Placement. saves and the "scope:key" alsoKeys are what Daylight UI gives a keyed plugin
			-- row (DaylightUI API.lua pluginRow); a get/set row names them itself (Options/Registry.lua
			-- Options.Saves), so Options.FindRow, API.SettingRows and jumps find it. The bare key is
			-- for the page's own Find.)
			{ type = "dropdown", label = L["Window Placement"], values = PLACEMENTS, order = { "snap", "float" },
			  saves = { ADDON, "winPlace" }, alsoKeys = { ADDON .. ":winPlace", "winPlace" },
			  desc = L["Snap: moves beside game windows. Floating: stays where dragged."],
			  get = function() return ns.Placement() end,
			  set = function(value)
				if value ~= "snap" and value ~= "float" then return false end
				ns.SetSetting("winPlace", value)
			  end,
			  default = function() return "snap" end, disabled = Off },
			{ type = "toggle", key = "alert", label = L["Chat Alert"],
			  desc = L["A chat line when a slot has a better buy than last scan."], disabled = Off },
		} },
		{ label = L["Quest Rewards"], items = {
			{ type = "toggle", key = "questPick", label = L["Best Reward in Chat"],
			  desc = L["A chat line names the quest reward that is the biggest upgrade."], disabled = Off },
			{ type = "toggle", key = "questSell", label = L["Vendor Value Hint"],
			  desc = L["No upgrade among the rewards: names the one that sells for the most."],
			  disabled = function(get) return get("enabled") == false or get("questPick") == false end },
		} },
		{ label = L["Shows On"], items = {
			{ type = "toggle", key = "tooltips", label = L["Item Tooltips"],
			  desc = L["A tooltip row: how much better than the equipped item."],
			  disabled = function(get) return get("enabled") == false or NoTooltips() end },
			{ type = "toggle", key = "advisorTab", label = L["Gear Advisor Tab"],
			  desc = L["A character window tab: why each upgrade is one. Off: Upgrades for Sale opens it in its own window."],
			  disabled = Off },
			{ type = "dropdown", key = "advisorLook", label = L["Advisor Look"], values = ADVISOR_LOOKS,
			  order = { "cards", "chips", "rpg" },
			  desc = L["How a pick shows. Every number: Stats for Nerds, on each pick."],
			  disabled = Off },
			{ type = "toggle", key = "bagMarks", label = L["Bag Slots"],
			  desc = L["Marks bag and bank slots holding an upgrade."],
			  hidden = NoDaylight,
			  disabled = function(get) return get("enabled") == false or NoBags() end },
			{ type = "dropdown", key = "bagCorner", label = L["Bag Corner"], values = CORNERS,
			  order = { "top_left", "top_right", "bottom_left", "bottom_right" },
			  desc = L["Where the mark sits in the slot."],
			  hidden = NoDaylight,
			  disabled = function(get) return get("enabled") == false or get("bagMarks") == false or NoBags() end },
			{ type = "toggle", key = "bestGear", label = L["Best Gear in Bags"],
			  desc = L["A list beside the open bag: items that beat what is equipped."], disabled = Off },
			{ type = "toggle", key = "bestGearClick", label = L["Click to Equip"],
			  desc = L["Best Gear: a click on a row equips the item."],
			  disabled = function(get) return get("enabled") == false or get("bestGear") ~= true end },
			{ type = "toggle", key = "bestGearFind", label = L["Find in Bag"],
			  desc = L["Best Gear: pointing at a row dims every other item in the bag."],
			  disabled = function(get) return get("enabled") == false or get("bestGear") ~= true end },
			{ type = "toggle", key = "enchantMarks", label = L["Missing Enchants"],
			  desc = L["Marks character window slots that can take an enchant and have none."], disabled = Off },
			{ type = "toggle", key = "recipeArrow", label = L["Arrow in Glowey's Recipes"],
			  desc = L["An arrow on recipes in Glowey's Recipes that make an upgrade."],
			  disabled = function(get) return get("enabled") == false or NoRecipes() end },
		} },
		{ label = L["About the Numbers"], items = {
			{ type = "text", label = L["Stat weights are a starting point. Many level 60 specs use WoWSims (wowsims.com) values; the rest, and all below level 60, are Glowey's."] },
		} },
	  } },
}

ns.OptionsPages = pages   -- (read by the tests: every option is registered and shown)

-- Stat Weights: the player's own, and the way back to Glowey's recommendation (MyWeights.lua).
if ns.MyWeights then table.insert(pages, ns.MyWeights.Page()) end

-- The "Newer Version Alert" switch (GloweyLib Update.lua), on the first page.
if ns.UpdateGroup then table.insert(pages[1].groups, ns.UpdateGroup()) end
-- "Overlaps With Other Addons" (GloweyLib Clash.lua: the window of other addons doing the same jobs), there too.
-- Under its "Found now" line, the two choices of who shows upgrades: each switch names the addons
-- loaded for that place (Overlap.Relabel writes the words: Daylight UI's options take only a
-- string for a switch's label and description, Options\Registry.lua:63-69, and read them when
-- the page is built, so they are set at login, when an addon loads and as the page opens). A
-- switch shows only while another addon does the same there; the bag one needs Daylight UI's bags.
do
	local function NoRivals(surface) return not ns.Overlap or #ns.Overlap.Rivals(surface) == 0 end
	local yield = {
		bags = { type = "toggle", key = "yieldBags", label = L["Upgrade Marks on Bags"],
		  desc = L["Upgrade Marks on Bags"], disabled = Off,
		  hidden = function() return NoDaylight() or NoRivals("bags") end },
		tips = { type = "toggle", key = "yieldTips", label = L["Upgrade Advice on Tooltips"],
		  desc = L["Upgrade Advice on Tooltips"], disabled = Off,
		  hidden = function() return NoRivals("tips") end },
	}
	ns.YieldItems = yield
	local group = ns.ClashGroup and ns.ClashGroup() or { label = L["Other Addons"], items = {} }
	local at = math.min(2, #group.items + 1)
	table.insert(group.items, at, yield.bags)
	table.insert(group.items, at + 1, yield.tips)
	table.insert(pages[1].groups, group)
	pages[1].onShow = function() if ns.Overlap and ns.Overlap.Relabel then pcall(ns.Overlap.Relabel) end end
end
-- Help: Retake Tour and What's New (Guide.lua, GearGuide.lua).
if ns.Guide and ns.Guide.HelpGroup then table.insert(pages[1].groups, ns.Guide.HelpGroup()) end

local ok, err = pcall(function()
	-- (Daylight UI 3.0.1 and later (API 1.30+) give each plugin its own section on the options rail,
	-- under this title; an older one with another of Glowey's plugins on folds them under one
	-- "Glowey's" entry: GloweyLib Hub.lua MINOR 6.)
	local spec = { addon = ADDON, dui = DUI,
		plugin = {
			title = "Glowey's Gear",
			icon = "Interface\\AddOns\\" .. ADDON .. "\\Media\\icon-glyph.png",
			needs = { 1, 12 },
			short = L["Gear"],
			color = { 0.37, 0.83, 0.55 },
			blurb = L["Gear advice, and the best upgrades for sale per gold."],
		},
		module = { plugin = ADDON, label = L["Gear"], defaults = DEFAULTS, options = { pages = pages } },
		words = { open = L["Open"], pages = L["Its settings, a page each."] },
		hubIcon = "Interface\\AddOns\\" .. ADDON .. "\\Media\\glowey-hub.png",
		hubBlurb = L["Glowey's plugins, in one place."],
		hubDesc = L["Glowey's plugins, in one place."],
	}
	if ns.Hub then ns.Hub.Join(spec) else
		DUI:RegisterPlugin(ADDON, spec.plugin)
		DUI:RegisterModule(ADDON, spec.module)
	end
end)
if not ok then geterrorhandler()(err) end

ns.ok = true
