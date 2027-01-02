-- Glowey's Gear: the Gear Advisor. Why each upgrade is one, stat by stat.
--
--   Advisor.Open(pick)        the character window on the Gear Advisor tab (pick = { group, key, set }
--                             selects that item; nil keeps the selection)
--   Advisor.Wants()           -> true while the advisor is on screen (Window.lua scores the list then)
--   Advisor.Dirty()           paints again on the next frame (only while it is on screen)
--
-- The logic the tests cover is pure and at the top of the file:
--   Advisor.Explain(c)        -> ex: the stat-by-stat comparison of what goes on and what comes off
--   Advisor.Words(ex, w)      -> { { id, text }, ... }: the sentences that say it in plain words
--   Advisor.Effects(ex)       -> rows: what it does on the character sheet (the game's numbers)
--   Advisor.Sort(list)        -> the picks in slot order, what is owned first in a slot
--   Advisor.Amount(stat, n, signed), Advisor.Points(n), Advisor.Weight(stat, w), Advisor.StatName(stat)
--
-- WHAT IT SHOWS. On the left, Gear's picks: the best upgrade for sale per slot (the Upgrades for Sale
-- list's own rows, Window.Picks, so the same Max Price, Max Spend and Smallest Gain to Show), the main
-- hand and off hand that are a bigger upgrade bought together, the upgrades already in the bags
-- (ns.Verdict on each carried piece) and, while a quest's reward page is open, its best reward
-- (Quest.Best). Clicking one (A on a controller) shows on the right: the item, what it replaces
-- (worn or in the bags, or Empty Slot) and what stays on or goes on with it (the other hand), a table
-- of every stat that changes (yours, the new total, the change, the spec's weight and what the change
-- is worth: change x weight), the gain (with the stats' total and the hit cap's share above it when
-- hit past the cap counts for less), what the change does on the character sheet ("What It Does
-- for You": health, attack power, crit, armor... now and with it on: Advisor.Effects), and
-- sentences that explain it: the highest contributor and its share of the percent, the total
-- points and the percent, what replacing gives and takes, how points are made, what it costs and
-- what each gold buys, its item level against yours, how it binds. Hovering an item
-- shows its tooltip (the game's, so Daylight UI's Rich card) with Gear's comparison beside it
-- (CompareTip.lua), placed beside the window (Host.PlaceTip).
--
-- THE NUMBERS ARE THE ENGINE'S OWN. Compare.Pieces gives the pieces a verdict weighed; the stats of
-- what goes on less what comes off, each times ctx.weights (a one-hander in the off hand counts its
-- damage with the off-hand weights, as Compare.lua's offScore), add up to the verdict's gain exactly,
-- except for the hit cap (Compare.lua, THE HIT CAP), which values the outfit's total hit: that share
-- is its own line (ex.cap = gain - the sum of the lines), so the table always adds up to the gain.
-- Of it, what taking up two weapons (or putting one down) does to the hit already worn is a line of
-- its own (ex.dual, Advisor.DualShare): that is no hit past the cap. A weapon pair is weighed afresh
-- as Rank.Set weighs it (Advisor.PairVerdict), never from the numbers the list kept.
--
-- WHERE IT IS.
--   With Daylight UI's character window (its module on, the player's pick, 2.4.3 or later): a tab of
--   its own in that window's header, "Gear Advisor", after Statistics. Daylight UI 2.4.3 has no public
--   call for a plugin page there (API.md has none), so this is one guarded adapter, DuiChar(), over
--   what Character\Window.lua and Follow.lua do for their own pages: Window.Register(id, def) (:53),
--   an entry in Window.PAGES (:28-38, which Follow.Select and Window.PageInfo read: Follow.lua:124-130,
--   Window.lua:57-59), a header tab made the way Window.lua's tabButton makes them
--   (DaylightUI.Widgets.Tab with Win.TAB_SIZE and Colors.Tab: Window.lua:103-109) appended to
--   window.tabs (LayoutTabs lays them out right to left from the X and shows only those whose
--   def.Available() holds: :129-148; the controller's LB / RB step through window.tabs, Pad.lua:25-26)
--   and to open on it: with a mouse the game's window opened as Follow.Select opens it
--   (ToggleCharacter("PaperDollFrame"), Follow.lua:119-125), so Escape and the character key close it
--   as always, and our page once Daylight UI's Window.Open runs a frame later (Follow.Tick; a one-shot
--   flag on a hook put in once, OpenSoon); with the controller UI on Follow.OpenAlone (:156-167: the
--   game's window left shut, as Daylight UI does for the controller); in a fight Follow.ToggleInFight
--   with a mouse and our own window with the controller UI (ToggleInFight calls ToggleCharacter
--   after the fight). Window.ShowPage when it is open already (:187-205). Every read is type-checked, the version
--   is checked (DUI_KNOWN), the calls are pcall'd, and anything not as read falls back to the next.
--   Window.PAGES is made again on a language change (DUI.WithLanguage): the entry is put back
--   whenever it is missing.
--   With the game's own character window (no Daylight UI, its Character module off, or the game's
--   picked with its swap icon): a tab of that window's own, in the game's style. A side tab of the
--   game's kind (LargeSideTabButtonTemplate, the one CharacterFrame's mode tabs inherit:
--   Blizzard_UIPanels_Game\Camelot\CharacterFrame.xml:394-401, :568-604) under its last shown mode
--   tab swaps the window's content for the advisor's page, as the game's own tabs swap theirs, with
--   "Gear Advisor" in its title bar; any other tab, another page of the game's, or the window shutting
--   swaps it back (THE GEAR ADVISOR TAB OF THE GAME'S CHARACTER WINDOW, below). Nothing of the game's
--   is called: our page and tab are our own frames, followed by scripts only (HookScript, never
--   hooksecurefunc). ToggleCharacter (to open the window first) is called only out of a fight and
--   never with the controller UI on (it runs the game's gamepad focus code, which addon code taints:
--   Daylight UI's Follow.lua:119-123 says the same). The docked window beside the character window
--   (1.6.x) is gone: the page replaces it.
--   Neither (the tab switched off in the options, no character window to sit in, or a fight or the
--   controller UI with the window shut): a window of our own, on its own.
--
-- HOW A PICK SHOWS (Advisor Look, the Gear Advice page, or the Look picker in the header): Trading
-- Cards, Stat Chips or Classic RPG (Looks.lua), each with Stats for Nerds, which shows this file's own
-- detail for the same pick with Back to the look at its top (S.math, reset on another pick).
-- On a controller in our own window: X Stats for Nerds / Back,
-- Y Search Auction House (an item for sale), LB / RB the slot's choices (Advisor.Choices); A presses
-- what the cursor is on, as before.
--
-- NOTHING POLLS. It paints when it opens, when Gear's picks change (Window.lua fires "UpgradesChanged"
-- as it remodels), when what is worn or carried, the spec or the weights change ("OwnedChanged",
-- "WhoChanged"), a quest's reward page opens or closes ("QuestChanged"), a setting of ours changes,
-- or item data it waited for comes (Advisor.Await: a wait of its own on each item the detail found
-- still loading, and "ItemsArrived"): each at most once a frame, and only while it is
-- on screen (else it is marked stale and paints when it shows).
--
-- luacheck: read globals CreateFrame UIParent C_Timer C_Item GameTooltip ITEM_QUALITY_COLORS geterrorhandler
-- luacheck: read globals ToggleCharacter C_AddOns

local _, ns = ...
if ns.off or not ns.ok then return end

local L, API = ns.L, ns.API

-- The game's own word for a worn piece ("Equipped"), in the player's language.
local function EquippedWord() return rawget(_G, "EQUIPPED") or "Equipped" end
local Game, Compare, Stats, Score = ns.Game, ns.Compare, ns.Stats, ns.Score
-- The speed lines of the stat table, by hand (Score.lua, weapon speed).
local SPEED_HAND = { MH_SPEED = "MH", OH_SPEED = "OH" }

local Advisor = {}
ns.Advisor = Advisor

Advisor.PAGE = "gloweygear"          -- the page's id in Daylight UI's character window
Advisor.DUI_KNOWN = { 2, 4, 3 }      -- the Daylight UI the character window's inside parts were read in
local ICON = "Interface\\AddOns\\GloweyGear\\Media\\icon.png"

-- =============================================================================================
-- Logic (pure: tested offline)
-- =============================================================================================
-- The stats as the Stat Weights page lists them (MyWeights.ALL: every stat, box or not): their
-- order, unit and name.
local ORDER, UNIT, NAME = {}, {}, {}
for i, s in ipairs(ns.MyWeights and (ns.MyWeights.ALL or ns.MyWeights.LIST) or {}) do
	ORDER[s[1]], UNIT[s[1]], NAME[s[1]] = i, s[3], s[2]
end
Advisor.ORDER = ORDER

-- ex (optional): the explanation it's for. With a two-hander on either side, the main hand's DPS
-- row compares a main hand with a two-hander, so it's "Weapon DPS", as the game's own comparison
-- says "damage per second" for either.
function Advisor.StatName(stat, ex)
	if stat == "MH_DPS" and type(ex) == "table" and (ex.twoHand or ex.against == "TWOHAND") then return L["Weapon DPS"] end
	return NAME[stat] or tostring(stat)
end

local function trim(text)
	if not text:find("%.") then return text end
	return (text:gsub("0+$", ""):gsub("%.$", ""))
end

-- A stat's amount as an item shows it: "+8", "+1.4%" (hit, crit and the other percent stats),
-- "+12.5" (weapon damage per second). signed: always with its sign.
function Advisor.Amount(stat, n, signed)
	n = tonumber(n) or 0
	local a = math.abs(n)
	local text
	if UNIT[stat] == "pct" then
		text = trim(("%.2f"):format(a)) .. "%"
	elseif a == math.floor(a) then
		text = ("%d"):format(a)
	else
		text = trim(("%.1f"):format(a))
	end
	if n < 0 then return "-" .. text end
	return signed and ("+" .. text) or text
end

-- Score points: one decimal, two below 1 ("4.4", "0.35"); signed: with its sign.
function Advisor.Points(n, signed)
	n = tonumber(n) or 0
	local a = math.abs(n)
	local text = trim((a < 1 and "%.2f" or "%.1f"):format(a))
	if text == "0" then return "0" end
	if n < 0 then return "-" .. text end
	return signed and ("+" .. text) or text
end

-- The price sentence: what it costs, and the points it buys at the scale that reads: per gold when
-- that is 0.1 or more, else per 100 gold, else (still 0) the cost alone.
function Advisor.PriceText(money, perGold)
	perGold = tonumber(perGold) or 0
	if perGold >= 0.1 then
		return L["Costs %s: %s points per gold."]:format(money, Advisor.Points(perGold))
	end
	local hundred = Advisor.Points(perGold * 100)
	if hundred ~= "0" and perGold > 0 then
		return L["Costs %s: %s points per 100 gold."]:format(money, hundred)
	end
	return L["Costs %s."]:format(money)
end

-- A number to two significant figures, and never fewer whole digits ("0.63", "2.1", "12", "150").
function Advisor.Figures(x)
	x = tonumber(x) or 0
	if x == 0 or x ~= x then return "0" end
	local a = math.abs(x)
	local places = math.max(0, 1 - math.floor(math.log10(a) + 1e-9))
	local text = trim(("%." .. places .. "f"):format(a))
	if text == "0" then return "0" end
	return (x < 0 and "-" or "") .. text
end

-- A weight as the stat table shows it, to two significant figures: per point, per 1% for the
-- percent stats, and per 100 for armor, health and mana ("2.1 per 100"). (The Stat Weights page
-- keeps the full number; two figures are enough to follow the sum here.)
function Advisor.Weight(stat, w)
	w = tonumber(w) or 0
	if UNIT[stat] == "hundred" then return L["%s per 100"]:format(Advisor.Figures(w * 100)) end
	return Advisor.Figures(w)
end

-- The lines, biggest worth first (gains before losses of the same size), then in the Stat Weights
-- page's order: the same order every time.
function Advisor.ByWorth(a, b)
	local x, y = math.abs(a.value), math.abs(b.value)
	if x ~= y then return x > y end
	if (a.value >= 0) ~= (b.value >= 0) then return a.value >= 0 end
	local oa, ob = ORDER[a.stat] or 999, ORDER[b.stat] or 999
	if oa ~= ob then return oa < ob end
	return tostring(a.stat) < tostring(b.stat)
end

local OFF_KEY = { MH_DPS = "OH_DPS", MH_SPEED = "OH_SPEED", MH_SLOW = "OH_SLOW" }
local function into(sum, p)
	local remap = p.off and p.rec.equipLoc == "INVTYPE_WEAPON"
	for key, amount in pairs(p.rec.stats or {}) do
		if remap and OFF_KEY[key] then key = OFF_KEY[key] end
		sum[key] = (sum[key] or 0) + amount
	end
end
local function same(a, b) return a.rec == b.rec and a.off == b.off end
local function within(list, p)
	for _, q in ipairs(list) do if same(p, q) then return true end end
	return false
end

-- What switching between one weapon and two does to the worth of the hit the outfit has after the
-- change (Compare.lua's THE HIT CAP: a dual wielder's hit counts on up to the dual-wield cap):
-- the points, and true when the change takes up two weapons. 0 when it doesn't switch (or no ctx).
local WEAPON_GROUP = { MAINHAND = true, OFFHAND = true, TWOHAND = true }
function Advisor.DualShare(ctx, ins, outs)
	local h = ctx and ctx.hit
	if type(h) ~= "table" or type(h.have) ~= "table" or h.ranged or type(Compare.HitValue) ~= "function" then return 0, false end
	local hands = false
	local function dualOf(list)
		local on = false
		for _, p in ipairs(list) do
			if WEAPON_GROUP[Compare.GROUP_OF[p.rec.equipLoc] or ""] then hands = true end
			if p.off and p.rec.classID == 2 then on = true end
		end
		return on
	end
	local before, after = dualOf(outs or {}), dualOf(ins or {})
	if not hands or before == after then return 0, false end
	-- (The hit after: what is worn, the hands taken off, the new hands put on.)
	local worn = ctx.wornRec or {}
	local hit, spell = h.have.HIT or 0, h.have.SPELL_HIT or 0
	local m, o = worn[16], worn[17]
	if m then hit, spell = hit - (m.stats.HIT or 0), spell - (m.stats.SPELL_HIT or 0) end
	if o and o ~= m then hit, spell = hit - (o.stats.HIT or 0), spell - (o.stats.SPELL_HIT or 0) end
	for _, p in ipairs(ins or {}) do hit, spell = hit + (p.rec.stats.HIT or 0), spell + (p.rec.stats.SPELL_HIT or 0) end
	return Compare.HitValue(ctx, hit, spell, after) - Compare.HitValue(ctx, hit, spell, before), after
end

-- c = { rec, v (Compare.Evaluate's answer, or a weapon pair's numbers), ins, outs (Compare.Pieces),
--       weights, level, typical (ctx.typical), price (copper, for sale), kind, ctx (the context
--       the verdict was made in: for the two-weapons share of the hit) }
-- ex = { rec, kind, group, twoHand, offHand, gain, score, base, pct, far, empty, price, perGold,
--        added (pieces that go on), gone (pieces that come off), kept (on before and after),
--        lines = { { stat, now, new, delta, weight, value }, ... } biggest worth first,
--        sum (the lines' worth), cap (the hit cap's share: gain - sum - dual, 0 when none),
--        dual (what taking up two weapons, or putting one down, does to the hit's worth; dualOn:
--        two weapons after), so sum + cap + dual = gain,
--        top (up to two lines that add the most), lost (lines that take away), floored (the
--        percent is measured from half a typical piece: what it replaces is worth little) }
function Advisor.Explain(c)
	local v = c.v or {}
	local ex = { rec = c.rec, kind = c.kind, group = v.group, twoHand = v.twoHand, offHand = v.offHand, against = v.against,
		gain = tonumber(v.gain) or 0, score = tonumber(v.score) or 0, base = tonumber(v.base) or 0,
		pct = v.pct, far = v.far, empty = v.empty, price = c.price,
		added = {}, gone = {}, kept = {}, lines = {}, top = {}, lost = {} }
	local ins, outs = c.ins or {}, c.outs or {}
	for _, p in ipairs(ins) do
		if within(outs, p) then ex.kept[#ex.kept + 1] = p else ex.added[#ex.added + 1] = p end
	end
	for _, p in ipairs(outs) do
		if not within(ins, p) then ex.gone[#ex.gone + 1] = p end
	end
	local now, new = {}, {}
	for _, p in ipairs(ex.gone) do into(now, p) end
	for _, p in ipairs(ex.added) do into(new, p) end
	local weights = c.weights or {}
	local seen, sum = {}, 0
	local function line(key)
		if seen[key] then return end
		seen[key] = true
		local delta = (new[key] or 0) - (now[key] or 0)
		if delta > -1e-9 and delta < 1e-9 then return end
		local w = tonumber(weights[key]) or 0
		local value
		local hand = SPEED_HAND[key]
		if hand then
			-- (A weapon's speed: its worth is the speed preference's, Score.SpeedWorth, and the line
			-- shows only while the spec has a preference for that hand. Its "value each" is per
			-- second of the change.)
			if w == 0 then return end
			value = Score.SpeedWorth(new, weights, hand) - Score.SpeedWorth(now, weights, hand)
			if value > -1e-9 and value < 1e-9 then return end
			w = value / delta
		end
		-- (A stat nothing weighs and the Stat Weights page does not list: a ranged weapon's speed.)
		if w == 0 and not ORDER[key] then return end
		value = value or delta * w
		sum = sum + value
		ex.lines[#ex.lines + 1] = { stat = key, now = now[key] or 0, new = new[key] or 0, delta = delta, weight = w, value = value }
	end
	for key in pairs(new) do line(key) end
	for key in pairs(now) do line(key) end
	table.sort(ex.lines, Advisor.ByWorth)
	ex.sum = sum
	local tiny = 1e-6 * math.max(1, math.abs(ex.gain))
	local cap = ex.gain - sum
	if math.abs(cap) < tiny then cap = 0 end
	-- (Taking up two weapons, or putting one down, changes what the hit already worn is worth with
	-- no hit on the pieces at all: that share is its own, ex.dual, and ex.cap is what is left, the
	-- hit the pieces add or take past the cap.)
	local dual, dualOn = Advisor.DualShare(c.ctx, ins, outs)
	if cap ~= 0 and dual ~= 0 then
		cap = cap - dual
		if math.abs(cap) < tiny then cap = 0 end
	else
		dual = 0
	end
	ex.cap, ex.dual, ex.dualOn = cap, dual, dualOn
	for _, l in ipairs(ex.lines) do
		if l.value > 0 and #ex.top < 2 then ex.top[#ex.top + 1] = l end
		if l.value < 0 then ex.lost[#ex.lost + 1] = l end
	end
	local floor = (tonumber(c.typical) or 0) / 2
	ex.floored = not ex.empty and ex.pct ~= nil and ex.base < floor
	-- (What each gold of the real price buys. Rank.Value counts a price under the pocket floor as the
	-- floor: that is for ranking only, and said here it would be wrong.)
	if tonumber(c.price) and c.price > 0 then ex.perGold = ex.gain / (c.price / 10000) end
	return ex
end

-- "A and B", or "A" (two at most).
local function both(list, f)
	if #list == 0 then return nil end
	if #list == 1 then return f(list[1]) end
	return L["%s and %s"]:format(f(list[1]), f(list[2]))
end
-- "A, B and C": every one of them.
local function listOf(list)
	if #list == 0 then return nil end
	local text = list[#list]
	if #list > 1 then
		local head = list[1]
		for i = 2, #list - 1 do head = L["%s, %s"]:format(head, list[i]) end
		text = L["%s and %s"]:format(head, text)
	end
	return text
end
local function named(l, ex) return Advisor.Amount(l.stat, l.delta, true) .. " " .. Advisor.StatName(l.stat, ex) end
local function unsigned(l, ex) return Advisor.Amount(l.stat, math.abs(l.delta)) .. " " .. Advisor.StatName(l.stat, ex) end
local HIT_STAT = { HIT = true, SPELL_HIT = true }

-- Whether an off-hand weapon goes on or comes off in this comparison (one kept on both sides does
-- not change the sum): where the off-hand talent's worth shows.
function Advisor.OffHandWeighed(ex)
	for _, list in ipairs({ ex.added or {}, ex.gone or {} }) do
		for _, p in ipairs(list) do
			if p.off and p.rec and p.rec.classID == 2 then return true end
		end
	end
	return false
end

-- The sentences, in order. w = { spec, slot (the slot's name), pct (the percent as written, "12"),
-- percent(n) -> n written as the list writes a percent (Marks.Percent), money(copper) -> text,
-- level, oldLevel (item levels), levels, oldLevels (a pair's: two new, one or two replaced),
-- bind (the game's words for how it binds), offHand (ns.Who().offHand: the off-hand talent) }.
-- ids: why (the highest contributor), score (the total), percent (the floor, when it is used),
-- cap, dual, offhand (the off-hand talent's rank, when an off-hand weapon is weighed), replace (what replacing gives and takes, and how it comes out), how, price, outdated,
-- source, level, bind.
-- The highest contributor's percent is its share of the item's: its points over what the percent
-- is measured from (what is worn, or the floor), which is pct x its points / the gain, so the
-- shares of every line (and of the hit cap's and two weapons' lines) add up to the item's percent.
function Advisor.Words(ex, w)
	w = w or {}
	local out = {}
	local function say(id, text) out[#out + 1] = { id = id, text = text } end
	local percent = w.percent or function(n) return ("%d"):format(math.floor((tonumber(n) or 0) + 0.5)) end
	local pct = w.pct or (ex.pct and percent(ex.pct)) or "0"
	-- (A percent the list shows: not for an empty slot, nor one too big to say, nor no upgrade.)
	local shown = ex.pct ~= nil and not ex.far and not ex.empty and ex.gain > 0
	local top = ex.top[1]
	if top and ex.gain > 0 then
		local value, capped = top.value, false
		-- (Hit past the cap counts for less: the share it really adds, said as up to the cap.)
		if ex.cap < 0 and HIT_STAT[top.stat] then value, capped = math.max(0, top.value + ex.cap), true end
		if shown then
			local share = percent(ex.pct * value / ex.gain)
			say("why", (capped and L["Highest contributor: %s, %s points up to the hit cap, for a %s%% increase."]
				or L["Highest contributor: %s, %s points for a %s%% increase."]):format(named(top, ex), Advisor.Points(value), share))
		else
			say("why", (capped and L["Highest contributor: %s, %s points up to the hit cap."]
				or L["Highest contributor: %s, %s points."]):format(named(top, ex), Advisor.Points(value)))
		end
	end
	if ex.empty then
		say("score", L["Total points: %s. Empty slot: no percent."]:format(
			Advisor.Points(ex.gain)))
	elseif shown then
		say("score", L["Total points: %s for a %s%% increase."]:format(Advisor.Points(ex.gain), pct))
	else
		say("score", L["Total points: %s."]:format(Advisor.Points(ex.gain, ex.gain < 0)))
	end
	if shown and ex.floored then
		say("percent", L["The equipped item barely helps, so %s%% is measured against a typical item."]:format(pct))
	end
	if ex.cap < 0 then
		say("cap", L["Hit already capped: %s points taken off."]:format(Advisor.Points(-ex.cap)))
	elseif ex.cap > 0 then
		say("cap", L["The Hit lost was over the cap: %s points given back."]:format(Advisor.Points(ex.cap)))
	end
	if ex.dual and ex.dual ~= 0 then
		say("dual", (ex.dualOn and L["Two weapons change Hit's worth: %s points."]
			or L["One weapon instead of two changes Hit's worth: %s points."]):format(Advisor.Points(ex.dual, true)))
	end
	-- The off-hand talent (Spec.lua, "The off hand"): said when an off-hand weapon goes on or comes
	-- off (a second weapon, or a two-hander in place of two), as that is where it changes the sum.
	local oh = w.offHand
	if type(oh) == "table" and (tonumber(oh.rank) or 0) > 0 and Advisor.OffHandWeighed(ex) then
		say("offhand", L["%s (%d of %d): off-hand damage counts for %s%% more."]:format(
			oh.name or L["Off-hand talent"], oh.rank, oh.max or oh.rank, percent((tonumber(oh.bonus) or 0) * 100)))
	end
	-- What replacing gives and takes (every stat that changes) and how it comes out.
	local gains, losses = {}, {}
	for _, l in ipairs(ex.lines) do
		if l.delta > 0 then gains[#gains + 1] = named(l, ex) else losses[#losses + 1] = unsigned(l, ex) end
	end
	local news, olds = {}, {}
	for _, p in ipairs(ex.added) do if p.new then news[#news + 1] = p.rec.name or "" end end
	if #news == 0 then for _, p in ipairs(ex.added) do news[#news + 1] = p.rec.name or "" end end
	for _, p in ipairs(ex.gone) do olds[#olds + 1] = p.rec.name or "" end
	local new, old, gives, takes = listOf(news), listOf(olds), listOf(gains), listOf(losses)
	if ex.empty or not old then
		if new and gives then say("replace", L["Filling the empty %s slot with %s gives %s."]:format(w.slot or "", new, gives)) end
	elseif new and gives then
		if takes then gives = L["%s, and takes %s"]:format(gives, takes) end
		if ex.gain <= 0 then
			say("replace", L["Replacing %s with %s gives %s: not an upgrade."]:format(old, new, gives))
		elseif ex.far then
			say("replace", L["Replacing %s with %s gives %s: far better in all."]:format(old, new, gives))
		elseif shown then
			say("replace", L["Replacing %s with %s gives %s: %s%% better in all."]:format(old, new, gives, pct))
		else
			say("replace", L["Replacing %s with %s gives %s: better in all."]:format(old, new, gives))
		end
	elseif new and takes and ex.gain <= 0 then
		say("replace", L["Replacing %s with %s takes %s: not an upgrade."]:format(old, new, takes))
	end
	if w.custom then
		say("how", L["Each stat earns points by its Custom weight; they add up."])
	elseif w.spec and w.spec ~= "" then
		say("how", L["Each stat earns points by its worth to %s; they add up."]:format(w.spec))
	else
		say("how", L["Each stat earns points by its worth to the spec; they add up."])
	end
	if ex.perGold and w.money then
		say("price", Advisor.PriceText(w.money(ex.price), ex.perGold))
		-- (The list read 24 hours ago or more, as Upgrades for Sale says "Prices Outdated".)
		if w.outdated then
			say("outdated", L["Price from an old scan. Scan again to check."])
		end
	end
	if ex.kind == "bags" then
		say("source", L["In bags: equip it."])
	elseif ex.kind == "quest" then
		say("source", L["Quest reward: choose it."])
	end
	-- (A pair: both new pieces' levels, against the one or two they replace.)
	local pair = type(w.levels) == "table" and #w.levels >= 2 and w.levels or nil
	local mine = type(w.oldLevels) == "table" and both(w.oldLevels, tostring) or nil
	if pair and mine then
		say("level", L["Item levels %d and %d, against %s now."]:format(pair[1], pair[2], mine))
	elseif pair then
		say("level", L["Item levels %d and %d."]:format(pair[1], pair[2]))
	elseif w.level and w.oldLevel then
		say("level", L["Item level %d, against %d now."]:format(w.level, w.oldLevel))
	elseif w.level then
		say("level", L["Item level %d."]:format(w.level))
	end
	if w.bind then say("bind", w.bind) end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- What It Does for You: the stat changes on the character sheet, now and with the item on
-- ---------------------------------------------------------------------------------------------
-- Every number is the character sheet's own (Game.Sheet, Game.PlayerStat, Game.SheetFor: the calls
-- the sheet makes; Game.lua says where), and each change is worked out the way the sheet works it
-- out (Blizzard_UIPanels_Game\Camelot\PaperDollFrameStats.lua:264-334):
--   Health          Stamina: the first STAMINA_BREAK (20) give 1 each, every one after
--                   UnitHPPerStamina; plus the item's own health; times GetUnitMaxHealthModifier.
--   Mana            (a class with mana) Intellect: the first INTELLECT_BREAK (20) give 1 each, every
--                   one after MANA_PER_INTELLECT (15); plus the item's own mana.
--   Attack Power    GetAttackPowerForStat(stat, yours + change) - (stat, yours), for Strength and
--                   Agility, plus the item's attack power. Ranged Attack Power: the same with
--                   GetRangedAttackPowerForStat for Agility, plus ranged attack power.
--   Melee Crit      GetCritChanceFromStat for Agility (a fraction: x 100), plus the item's crit.
--   Spell Crit      (a class with mana) GetSpellCritChanceFromStat for Intellect, plus spell crit.
--   Armor           the item's armor and Bonus Armor, plus 2 for each Agility (the sheet's ARMOR_PER_AGILITY).
--   Dodge Chance    "about": the game gives only the dodge all of today's Agility makes
--                   (GetDodgeChanceFromAttribute), so each point is that over today's Agility;
--                   plus the item's dodge.
--   Mana Every 5 Seconds  "about" the same way, from GetManaRegenFromSpirit over today's Spirit;
--                   plus the item's mana every 5 seconds. Now: GetManaRegen's out-of-casting regen.
-- Now is the sheet's number as it is (buffs and all); With It is Now plus the change. A row shows
-- only when a stat the spec gives points to moves it; its change then counts every stat that feeds
-- it (the item's own armor in Armor, used or not). Only rows that change show,
-- and a row whose numbers the game doesn't give (a call missing, or kept secret in a fight) is left
-- out, never shown as 0. A pair of weapons is one table: ex.lines are both hands' together.
-- Returns nil while the game doesn't know the character's stats yet (no health).
local STAT_INDEX = {
	STR = rawget(_G, "LE_UNIT_STAT_STRENGTH") or 1, AGI = rawget(_G, "LE_UNIT_STAT_AGILITY") or 2,
	STA = rawget(_G, "LE_UNIT_STAT_STAMINA") or 3, INT = rawget(_G, "LE_UNIT_STAT_INTELLECT") or 4,
	SPI = rawget(_G, "LE_UNIT_STAT_SPIRIT") or 5,
}
Advisor.STAT_INDEX = STAT_INDEX
local ARMOR_PER_AGILITY = 2   -- (a local of the sheet's own: PaperDollFrameStats.lua:6)
local function const(name, fallback)
	local v = rawget(_G, name)
	return type(v) == "number" and v or fallback
end
local function first20(value, each, cut)
	return math.min(cut, value) + math.max(0, value - cut) * each
end

-- -> rows { { label, now, with, change (numbers), pct (a percent), about } } in the sheet's order,
-- or nil (no stats yet).
function Advisor.Effects(ex)
	local G = Game
	local function call(name, ...)
		local f = type(G) == "table" and G[name]
		if type(f) ~= "function" then return nil end
		local ok, v = pcall(f, ...)
		if ok and type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge then return v end
		return nil
	end
	local health = call("Sheet", "health")
	if not health or health <= 0 then return nil end
	-- d: every stat's change, used or not (an Armor row adds the item's own armor even when the
	-- spec weighs only Agility); used: the stats the spec gives points to, which decide the rows.
	local d, used = {}, {}
	for _, l in ipairs(ex and ex.lines or {}) do
		d[l.stat] = (d[l.stat] or 0) + (l.delta or 0)
		if l.weight ~= 0 then used[l.stat] = true end
	end
	local function moved(key) return (d[key] or 0) ~= 0 end
	local function has(key) return used[key] == true and moved(key) end
	-- What a stat's change does by one of the sheet's ForStat sums: 0 with no change, nil unknown.
	local function by(kind, key)
		if not moved(key) then return 0 end
		local cur = call("PlayerStat", STAT_INDEX[key])
		if not cur then return nil end
		local a = call("SheetFor", kind, STAT_INDEX[key], cur)
		local b = call("SheetFor", kind, STAT_INDEX[key], math.max(0, cur + d[key]))
		return a and b and (b - a) or nil
	end
	-- A part scaled from what all of today's stat gives (the "about" rows).
	local function scaled(total, key)
		if not moved(key) then return 0 end
		local cur = call("PlayerStat", STAT_INDEX[key])
		if not (total and cur and cur > 0) then return nil end
		return total / cur * d[key]
	end
	local rows = {}
	-- (key: which sheet number it is, for the looks' colors: "health", "mana", "ap", "rap", "crit",
	-- "spellCrit", "armor", "dodge", "regen".)
	local function row(label, now, change, pct, about, key)
		if not (now and change) then return end
		-- (A change too small to read is no change.)
		if (pct and math.abs(change) < 0.005) or (not pct and math.abs(change) < 0.5) then return end
		rows[#rows + 1] = { label = label, now = now, with = now + change, change = change, pct = pct, about = about, key = key }
	end
	local mana = call("Sheet", "mana")
	local caster = mana ~= nil and mana > 0
	-- Health.
	if has("STA") or has("HEALTH") then
		local change = d.HEALTH or 0
		if has("STA") then
			local cur, each = call("PlayerStat", STAT_INDEX.STA), call("Sheet", "hpPerStamina")
			local cut = const("STAMINA_BREAK", 20)
			change = cur and each and change + first20(math.max(0, cur + d.STA), each, cut) - first20(cur, each, cut) or nil
		end
		local mod = change and call("Sheet", "healthMod")
		row(L["Health"], health, mod and change * mod, nil, nil, "health")
	end
	-- Mana.
	if caster and (has("INT") or has("MANA")) then
		local change = d.MANA or 0
		if has("INT") then
			local cur = call("PlayerStat", STAT_INDEX.INT)
			local each, cut = const("MANA_PER_INTELLECT", 15), const("INTELLECT_BREAK", 20)
			change = cur and change + first20(math.max(0, cur + d.INT), each, cut) - first20(cur, each, cut) or nil
		end
		row(L["Mana"], mana, change, nil, nil, "mana")
	end
	-- Attack power, melee and ranged.
	if has("STR") or has("AGI") or has("AP") then
		local s, a = by("ap", "STR"), by("ap", "AGI")
		row(L["Attack Power"], call("Sheet", "ap"), s and a and s + a + (d.AP or 0), nil, nil, "ap")
	end
	if has("AGI") or has("RAP") then
		local a = by("rap", "AGI")
		row(L["Ranged Attack Power"], call("Sheet", "rap"), a and a + (d.RAP or 0), nil, nil, "rap")
	end
	-- Crit chance, melee and (a class with mana) spells.
	if has("AGI") or has("CRIT") then
		local a = by("crit", "AGI")
		row(L["Melee Crit Chance"], call("Sheet", "crit"), a and a * 100 + (d.CRIT or 0), true, nil, "crit")
	end
	if caster and (has("INT") or has("SPELL_CRIT")) then
		local i = by("spellCrit", "INT")
		row(L["Spell Crit Chance"], call("Sheet", "spellCrit"), i and i * 100 + (d.SPELL_CRIT or 0), true, nil, "spellCrit")
	end
	-- Armor.
	if has("ARMOR") or has("BONUS_ARMOR") or has("AGI") then
		row(L["Armor"], call("Sheet", "armor"), (d.ARMOR or 0) + (d.BONUS_ARMOR or 0) + (d.AGI or 0) * ARMOR_PER_AGILITY, nil, nil, "armor")
	end
	-- Dodge, and mana every 5 seconds: "about" when a stat's share is scaled.
	if has("AGI") or has("DODGE") then
		local from = moved("AGI") and call("Sheet", "dodgeFromAgility") or nil
		local a = scaled(from and from * 100, "AGI")
		row(L["Dodge Chance"], call("Sheet", "dodge"), a and a + (d.DODGE or 0), true, moved("AGI"), "dodge")
	end
	if caster and (has("SPI") or has("MP5")) then
		local from = moved("SPI") and call("Sheet", "regenFromSpirit") or nil
		local regen = call("Sheet", "regen")
		local sp = scaled(from and from * 5, "SPI")
		row(L["Mana Every 5 Seconds"], regen and regen * 5, sp and sp + (d.MP5 or 0), false, moved("SPI"), "regen")
	end
	return rows
end

-- A sheet number as the table writes it: whole numbers grouped as the game groups them
-- ("1,180"), percents with two decimals ("6.20%"). signed: with its sign; about: "about +0.10%".
local function Grouped(n)
	local f = rawget(_G, "BreakUpLargeNumbers")   -- (DOC LocalizationDocumentation.lua:42)
	if type(f) == "function" then
		local ok, text = pcall(f, n)
		if ok and type(text) == "string" then return text end
	end
	return ("%d"):format(n)
end
function Advisor.SheetText(r, n, signed, about)
	local text
	if r.pct then
		text = ("%.2f"):format(math.abs(n)) .. "%"
		if text == "0.00%" then n = 0 end
	else
		local whole = math.floor(math.abs(n) + 0.5)
		if whole == 0 then n = 0 end
		text = Grouped(whole)
	end
	if n < 0 then text = "-" .. text elseif signed and n > 0 then text = "+" .. text end
	if about then text = L["about %s"]:format(text) end
	return text
end

-- The picks in the order the list shows them: slot by slot (Compare.GROUPS, the weapon pair after
-- the off hand), in a slot what is owned or offered first (the bags, the quest), then what is for
-- sale; then the bigger gain.
local GROUP_RANK = {}
for i, g in ipairs(Compare.GROUPS) do GROUP_RANK[g] = i end
GROUP_RANK.WEAPONS = (GROUP_RANK.OFFHAND or 14) + 0.5
local KIND_RANK = { bags = 1, quest = 2, sale = 3, set = 4 }
local function pickOrder(a, b)
	local ga, gb = GROUP_RANK[a.group] or 99, GROUP_RANK[b.group] or 99
	if ga ~= gb then return ga < gb end
	local ka, kb = KIND_RANK[a.kind] or 9, KIND_RANK[b.kind] or 9
	if ka ~= kb then return ka < kb end
	if a.gain ~= b.gain then return (a.gain or 0) > (b.gain or 0) end
	return tostring(a.key) < tostring(b.key)
end
function Advisor.Sort(list)
	table.sort(list, pickOrder)
	return list
end

-- A pick's id in the list: the same item in the same role keeps its row selected across paints.
function Advisor.Id(e) return tostring(e.kind) .. ":" .. tostring(e.key) end

-- Whether pick e is the one asked for: want = { set } (the weapon pair), { key, kind } (that item in
-- that role: a copy in the bags is not the one for sale) or { group } (that slot's first).
function Advisor.Wanted(e, want)
	if want.set then return e.kind == "set" end
	if want.key then return e.key == want.key and (want.kind == nil or e.kind == want.kind) end
	return want.group ~= nil and e.group == want.group
end
-- The selection when what was asked for is not in the list (the detail says so).
Advisor.MISSING = "missing"

-- =============================================================================================
-- What it shows (the game and the engine)
-- =============================================================================================
local function slotName(group)
	if group == "WEAPONS" then return L["Weapons"] end
	if group == "TWOHAND" then return ns.GameText and ns.GameText("INVTYPE_2HWEAPON", "Two-Hand") or "Two-Hand" end
	local M = ns.Marks
	return type(M) == "table" and type(M.SlotName) == "function" and M.SlotName(group) or tostring(group)
end
Advisor.SlotName = slotName

local function upgrade(v, minGain)
	return v and v.usable and not v.poor and (tonumber(v.gain) or 0) > 0 and (v.empty or v.pct == nil or v.pct >= minGain)
end

local bagBuf = {}
local function gearID(id)
	local loc = Game.ItemInstant(id)
	return loc == nil or Stats.GEAR[loc] ~= nil
end

local function saleEntry(group, row)
	return { kind = "sale", group = group, twoHand = row.twoHand, key = row.key, link = row.link, name = row.name,
		quality = row.quality, gain = row.gain, pct = row.pct, far = row.far, empty = row.empty,
		price = row.price, replaces = row.replaces, checkedAt = row.checkedAt }
end

-- While a tour card shows its sample (Sample.lua) the list is the sample's rows for sale alone.
local function Sampling()
	local s = ns.Sample
	return s and s.Active() and s or nil
end
-- Who the picks are scored for, and against what: the sample's while it is up.
function Advisor.Who()
	local s = Sampling()
	if s then return s.Who() end
	return ns.Who and ns.Who()
end
function Advisor.Context()
	local s = Sampling()
	if s then return s.Context() end
	return ns.Context and ns.Context()
end

-- Every pick, sorted. Each: { kind = "sale" | "set" | "bags" | "quest", group, key, link, name,
-- quality, gain, pct, far, empty, price (copper; sale and set), replaces (a record), set (a pair) }.
-- extra (optional) = { group, key }: a row of the Upgrades for Sale list that is not its slot's
-- pick (one of the alternatives a right-click asked for), listed too while it is for sale there.
-- Returns the list and whether extra is in it.
function Advisor.Collect(extra)
	local list = {}
	if ns.Get("enabled") == false then return list, false end
	local view, set
	local W = ns.Window
	if type(W) == "table" and type(W.Picks) == "function" then view, set = W.Picks() end
	local found = false
	for _, group in ipairs(Compare.GROUPS) do
		local rows = view and view.groups and view.groups[group]
		local row = rows and rows[1]
		if row and not row.gone then
			list[#list + 1] = saleEntry(group, row)
			if extra and extra.key == row.key then found = true end
		end
		if extra and not found and extra.group == group then
			for i = 2, rows and #rows or 0 do
				local alt = rows[i]
				if alt.key == extra.key and not alt.gone then
					list[#list + 1] = saleEntry(group, alt)
					found = true
					break
				end
			end
		end
	end
	if type(set) == "table" and set.main and set.off then
		list[#list + 1] = { kind = "set", group = "WEAPONS", key = tostring(set.main.key) .. "+" .. tostring(set.off.key),
			link = set.main.link, name = L["Both Together"], quality = set.main.quality, gain = set.gain, pct = set.pct,
			far = set.far, empty = set.empty, price = set.price, set = set }
	end
	if Sampling() then return Advisor.Sort(list), found end
	local minGain = tonumber(ns.Get("minGain")) or 0
	-- What is in the bags already (each item's own copies left out of what it is weighed against).
	for i = #bagBuf, 1, -1 do bagBuf[i] = nil end
	Game.BagLinks(bagBuf, gearID)
	local seen = {}
	for _, link in ipairs(bagBuf) do
		local key = Stats.Key(link)
		if key and not seen[key] then
			seen[key] = true
			local v = ns.Verdict(link, true)
			if upgrade(v, minGain) then
				local rec = Stats.Of(link)
				list[#list + 1] = { kind = "bags", group = v.group, twoHand = v.twoHand, key = key, link = link, name = rec and rec.name,
					quality = rec and rec.quality, gain = v.gain, pct = v.pct, far = v.far, empty = v.empty,
					replaces = v.replaces }
			end
		end
	end
	-- The best reward of the quest page that is open.
	local qkey = ns.Quest and ns.Quest.Best and ns.Quest.Best()
	if type(qkey) == "string" then
		local link = "item:" .. qkey
		local v = ns.Verdict(link)
		if upgrade(v, minGain) then
			local rec = Stats.Of(link)
			list[#list + 1] = { kind = "quest", group = v.group, twoHand = v.twoHand, key = qkey, link = rec and rec.link or link,
				name = rec and rec.name, quality = rec and rec.quality, gain = v.gain, pct = v.pct, far = v.far,
				empty = v.empty, replaces = v.replaces }
		end
	end
	return Advisor.Sort(list), found
end

-- A main hand and an off hand bought together, weighed afresh on what is owned now as Rank.Set
-- weighs them (Compare.PairScore against Compare.SetValue): a verdict's numbers, or nil when the
-- two can't be held together any more.
function Advisor.PairVerdict(ctx, m, o, empty)
	local mainValue = Compare.HandScores(m, ctx)
	local _, offValue = Compare.HandScores(o, ctx)
	if not (mainValue and offValue) then return nil end
	local pair = Compare.PairScore(ctx, m, mainValue, o, offValue)
	if not pair then return nil end
	local now = Compare.SetValue(ctx)
	local v = { score = pair, base = now, gain = pair - now, empty = empty, far = false, group = "WEAPONS" }
	if v.gain > -1e-9 and v.gain < 1e-9 then v.gain = 0 end
	local over = math.max(now, (ctx.typical or 0) / 2)
	if over > 0 then
		v.pct = v.gain / over * 100
		v.far = v.pct > Compare.FAR
	end
	return v
end

-- An item still loading: its data is waited for (GloweyLib's Items.lua, one wait per item, the game
-- asked to load it) and the advisor paints again when it comes (only while on screen: else stale).
local WAIT = "GloweyGearAdvisor"
local function Arrived() Advisor.Dirty() end
function Advisor.Await(link)
	local I, id = ns.Items, link and Stats.ItemID(link)
	if not id or type(I) ~= "table" or type(I.Want) ~= "function" then return false end
	I.Want(id, WAIT, Arrived)
	return true
end
local function Of(link)
	local rec, why = Stats.Of(link)
	if not rec and why == "pending" then Advisor.Await(link) end
	return rec
end

-- The explanation of one pick, worked out afresh on what is owned now: ex (Advisor.Explain), or nil
-- and why ("busy": a fight with nothing kept, "pending": the item is still loading).
function Advisor.Detail(e)
	local ctx = Advisor.Context()
	if not ctx then return nil, "busy" end
	local c = { kind = e.kind, price = e.price, weights = ctx.weights, level = ctx.level, typical = ctx.typical, ctx = ctx }
	if e.kind == "set" then
		local s = e.set
		local m, o = Of(s.main.link), Of(s.off.link)
		if not (m and o) then return nil, "pending" end
		c.rec = m
		c.ins = { { rec = m, off = false, new = true }, { rec = o, off = true, new = true } }
		c.outs = Compare.HandPieces(ctx)
		c.v = Advisor.PairVerdict(ctx, m, o, #c.outs == 0) or { gain = s.gain, score = s.score, base = s.base, pct = s.pct,
			far = s.far, empty = #c.outs == 0, group = "WEAPONS" }
	else
		local rec = Of(e.link)
		if not rec then return nil, "pending" end
		local opts = e.kind == "bags" and { exclude = rec.key } or nil
		local v = Compare.Evaluate(rec, ctx, opts, {})
		c.rec, c.v = rec, v
		c.ins, c.outs = Compare.Pieces(rec, ctx, v, opts)
	end
	local ex = Advisor.Explain(c)
	ex.entry = e
	return ex
end

-- The game's own words for how an item binds (already in the player's language).
local BIND = { [1] = { "ITEM_BIND_ON_PICKUP", "Binds when picked up" }, [2] = { "ITEM_BIND_ON_EQUIP", "Binds when equipped" },
	[3] = { "ITEM_BIND_ON_USE", "Binds when used" }, [4] = { "ITEM_BIND_QUEST", "Quest Item" } }
local function bindText(bind)
	local b = BIND[bind]
	if not b then return nil end
	if ns.GameText then return ns.GameText(b[1], b[2]) end
	return b[2]
end

local function Percent(pct)
	local M = ns.Marks
	if type(M) == "table" and type(M.Percent) == "function" then return M.Percent(pct) end
	return ("%d"):format(math.floor((tonumber(pct) or 0) + 0.5))
end

-- The words for one explanation, from the game (the spec's name, the slot's, money, item levels).
-- Whether the Auction House list the prices come from is 24 hours old or more (Window.Outdated, the
-- same rule as Upgrades for Sale's "Prices Outdated").
function Advisor.Outdated()
	local W, M = ns.Window, ns.Market
	if Sampling() then return false end
	if not (W and type(W.Outdated) == "function" and M and type(M.Age) == "function") then return false end
	local ok, age = pcall(M.Age)
	return ok and W.Outdated(age) == true
end

function Advisor.WordsFor(ex)
	local who = Advisor.Who()
	local w = { spec = who and (ns.SpecValues[who.spec] or who.spec) or "",
		custom = who and who.spec == ns.Spec.CUSTOM or nil, slot = slotName(ex.entry and ex.entry.group or ex.group),
		pct = ex.pct and Percent(ex.pct) or nil, percent = Percent, money = ns.Money or (ns.Text and ns.Text.Money),
		offHand = who and who.offHand or nil }
	-- (A price a search confirmed since the list was read is not from an old scan.)
	local W = ns.Window
	local entry = ex.entry
	w.outdated = Advisor.Outdated() and not (entry and W and W.Confirmed
		and W.Confirmed(entry.kind == "set" and entry.set or entry)) or false
	local new = ex.added[1]
	if new then
		w.level, w.bind = Game.ItemFacts(new.rec.link)
		w.bind = bindText(w.bind)
	end
	local old = ex.gone[1]
	if old and w.level then w.oldLevel = Game.ItemFacts(old.rec.link) end
	-- (A pair bought together: both hands' levels, and their binding when it is the same.)
	if ex.kind == "set" and ex.added[2] then
		local second, bind2 = Game.ItemFacts(ex.added[2].rec.link)
		if w.level and second then
			w.levels, w.oldLevels = { w.level, second }, {}
			for i = 1, math.min(2, #ex.gone) do
				local lv = Game.ItemFacts(ex.gone[i].rec.link)
				if lv then w.oldLevels[#w.oldLevels + 1] = lv end
			end
		end
		if bindText(bind2) ~= w.bind then w.bind = nil end
	end
	return Advisor.Words(ex, w), w
end

-- =============================================================================================
-- The frames
-- =============================================================================================
local S = { list = {}, sel = nil, want = nil, stale = true, mode = nil, painted = nil }
Advisor.S = S
local V = {}   -- the view (one set of frames, put in whichever window holds the advisor)

local EDGE, GAP = 14, 12
local STAT_MIN, TIGHT_GAP = 70, 6   -- the stat table's narrowest name column, and its gaps when tight
local LIST_MIN, LIST_MAX = 230, 330
local PANEL_W, PANEL_H = 720, 484
-- Narrower than this (the game's character window with its details folded is 398: characterframe-
-- constants.lua:8), the list goes above the detail instead of beside it.
local STACK_W = 560
local STACK_LIST_MIN, STACK_LIST_MAX = 96, 200
local COMPARE_ROOM = 290

local function HostCall(name, ...)
	local H = ns.Host
	local fn = type(H) == "table" and H[name]
	if type(fn) ~= "function" then return false end
	return true, fn(...)
end
local function Pad() return type(ns.Pad) == "table" and ns.Pad or nil end

local function Colors()
	local ok, c = pcall(API.Colors)
	return ok and type(c) == "table" and c or {}
end
local function ink(fs, color, fallback)
	color = color or fallback
	if color then fs:SetTextColor(color[1], color[2], color[3]) end
end
local function QualityColor(quality)
	local all = ITEM_QUALITY_COLORS
	local c = type(all) == "table" and all[quality]
	if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
	return 1, 1, 1
end
local function Icon(link)
	local get = C_Item and C_Item.GetItemIconByID   -- DOC ItemDocumentation.lua:611
	local id = Stats.ItemID(link)
	if not get or not id then return 134400 end
	local ok, file = pcall(get, id)
	return ok and file or 134400
end

-- The window the advisor is in now (for tooltips: beside it, never over it).
local function HostFrame()
	if S.mode == "dui" and S.dui and S.dui.window then return S.dui.window end
	if S.mode == "game" and V.page and V.page:IsShown() then return V.page:GetParent() end
	return V.panel
end

-- An item's tooltip (the game's, so Daylight UI's card), beside the window, with Gear's comparison
-- beside it when `replaces` (a record) is given.
local function ItemTip(owner, link, replaces)
	if type(link) ~= "string" then return end
	GameTooltip:SetOwner(owner, "ANCHOR_NONE")
	if not pcall(GameTooltip.SetHyperlink, GameTooltip, link) then
		GameTooltip:Hide()
		return
	end
	-- (An item the game has not got yet: drawn again when it lands, Game.TipWhenLoaded.)
	Game.TipWhenLoaded(owner, link, function(o) ItemTip(o, link, replaces) end)
	GameTooltip:Show()
	local compare = type(replaces) == "table"
	if not HostCall("PlaceTip", GameTooltip, owner, { frame = HostFrame(), extra = compare and COMPARE_ROOM or 0 }) then
		GameTooltip:ClearAllPoints()
		GameTooltip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 0, 0)
	end
	if compare and ns.CompareTip then ns.CompareTip.Show(GameTooltip, { link = link, replaces = replaces }) end
end
local function TipLeave()
	if ns.CompareTip then ns.CompareTip.Hide() end
	GameTooltip:Hide()
end
local function TipUpdate()
	if GameTooltip:IsShown() and ns.CompareTip then ns.CompareTip.Place(GameTooltip) end
end
-- (For the looks, Looks.lua: the same tooltips, icons, quality colors and inks.)
Advisor.ItemTip, Advisor.TipLeave, Advisor.TipUpdate = ItemTip, TipLeave, TipUpdate
Advisor.Icon, Advisor.QualityColor, Advisor.Colors = Icon, QualityColor, Colors

-- ---------------------------------------------------------------------------------------------
-- The list's rows
-- ---------------------------------------------------------------------------------------------
local rows = {}
local function RowClick(self)
	local e = self.entry
	if not e then return end
	S.sel = Advisor.Id(e)
	-- (Another row picked: an alternative asked for earlier leaves the list.)
	if S.extra and not (e.kind == "sale" and e.key == S.extra.key) then S.extra = nil end
	S.aim = self
	Advisor.Dirty(true)
end
local function RowEnter(self)
	self.hover:Show()
	local e = self.entry
	if not e then return end
	if e.kind == "set" then
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		GameTooltip:SetText(L["Both Together"])
		GameTooltip:AddLine(L["Together: a bigger upgrade than either alone."], 1, 1, 1, true)
		GameTooltip:Show()
		HostCall("PlaceTip", GameTooltip, self, { frame = HostFrame() })
		return
	end
	ItemTip(self, e.link, e.replaces)
end
local function RowLeave(self)
	self.hover:Hide()
	TipLeave()
end

local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, V.frame.listChild)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetAllPoints(r)
	r.hover:SetColorTexture(1, 1, 1, 0.06)
	r.hover:Hide()
	r.pick = r:CreateTexture(nil, "BACKGROUND")
	r.pick:SetAllPoints(r)
	r.pick:SetColorTexture(1, 1, 1, 0.04)
	r.pick:Hide()
	r.mark = r:CreateTexture(nil, "ARTWORK")
	r.mark:SetWidth(2)
	r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -2)
	r.mark:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 2)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.icon:SetSize(28, 28)
	r.name = API.Text(r, "body", "LEFT")
	r.name:SetWordWrap(true)
	r.slot = API.Text(r, "small", "LEFT")
	r.slot:SetWordWrap(true)
	r.gain = API.Text(r, "body", "RIGHT")
	r.price = API.Text(r, "small", "RIGHT")
	r:SetScript("OnClick", RowClick)
	r:SetScript("OnEnter", RowEnter)
	r:SetScript("OnLeave", RowLeave)
	r.UpdateTooltip = TipUpdate
	rows[i] = r
	return r
end

local function SourceText(kind)
	if kind == "bags" then return L["In Bags"] end
	if kind == "quest" then return L["Quest Reward"] end
	if kind == "sale" or kind == "set" then return L["For Sale"] end
	return ""
end
Advisor.SourceText = SourceText

-- One row at `y` in a list `w` wide; returns its height. Nothing is cut: the right column takes the
-- width its two texts need, the name and the slot line wrap in what is left.
local function FillRow(r, e, y, w, C, picked)
	r.entry = e
	r.icon:SetTexture(Icon(e.link))
	local W = ns.Window
	r.gain:SetText(W and W.GainText and W.GainText(e) or "")
	ink(r.gain, C.GOOD, { 0.42, 0.86, 0.45 })
	if e.price then
		r.price:SetText(ns.Money and ns.Money(e.price) or tostring(e.price))
		ink(r.price, C.VALUE)
		r.price:Show()
	else
		r.price:SetText("")
		r.price:Hide()
	end
	local right = math.ceil(math.max(r.gain:GetStringWidth() or 0, e.price and (r.price:GetStringWidth() or 0) or 0))
	local textW = math.max(60, w - 8 - 28 - 8 - 8 - right - 8)
	r.name:SetWidth(textW)
	r.name:SetText(e.name or "")
	r.name:SetTextColor(QualityColor(e.quality))
	r.slot:SetWidth(textW)
	r.slot:SetText(L["%s, %s"]:format(slotName(e.twoHand and "TWOHAND" or e.group), SourceText(e.kind)))
	ink(r.slot, C.LABEL)
	local textH = (r.name:GetStringHeight() or 13) + 2 + (r.slot:GetStringHeight() or 12)
	local rightH = (r.gain:GetStringHeight() or 13) + (e.price and (2 + (r.price:GetStringHeight() or 12)) or 0)
	local h = math.ceil(math.max(28, textH, rightH)) + 8
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", V.frame.listChild, "TOPLEFT", 0, -y)
	r:SetSize(w, h)
	r.icon:ClearAllPoints()
	r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -4)
	r.name:ClearAllPoints()
	r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0)
	r.slot:ClearAllPoints()
	r.slot:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.gain:ClearAllPoints()
	r.gain:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -4)
	r.price:ClearAllPoints()
	r.price:SetPoint("TOPRIGHT", r.gain, "BOTTOMRIGHT", 0, -2)
	if picked then
		r.mark:SetColorTexture(API.Accent())
		r.mark:Show()
		r.pick:Show()
	else
		r.mark:Hide()
		r.pick:Hide()
	end
	-- (For sale from an old list: greyed out under "Prices Outdated"; what's in the bags or a quest
	-- reward has no Auction House price and stays as it is.)
	local W2 = ns.Window
	if W2 and W2.DimRow then
		W2.DimRow(r, S.outdated == true and (e.kind == "sale" or e.kind == "set")
			and not (W2.Confirmed and W2.Confirmed(e.kind == "set" and e.set or e)))
	end
	r:Show()
	return h
end

-- ---------------------------------------------------------------------------------------------
-- The detail: pooled texts and item buttons, laid out top to bottom
-- ---------------------------------------------------------------------------------------------
local pools, used = { small = {}, body = {}, head = {} }, {}
Advisor.Texts = pools   -- (the detail's texts, for the tests: nothing is cut)
local function Fs(size, justify)
	used[size] = (used[size] or 0) + 1
	local list = pools[size]
	local fs = list[used[size]]
	if not fs then
		fs = API.Text(V.frame.detailChild, size, "LEFT")
		list[used[size]] = fs
	end
	fs:ClearAllPoints()
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(true)
	fs:SetText("")
	fs:Show()
	return fs
end
local items, usedItems = {}, 0
local function ItemButton(size)
	usedItems = usedItems + 1
	local b = items[usedItems]
	if not b then
		b = CreateFrame("Button", nil, V.frame.detailChild)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints(b)
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b:SetScript("OnEnter", function(self) ItemTip(self, self.link, self.replaces) end)
		b:SetScript("OnLeave", TipLeave)
		b.UpdateTooltip = TipUpdate
		items[usedItems] = b
	end
	b:SetSize(size, size)
	b:ClearAllPoints()
	b:Show()
	return b
end
local function EndDetail()
	for size, list in pairs(pools) do
		for i = (used[size] or 0) + 1, #list do list[i]:Hide() end
	end
	for i = usedItems + 1, #items do
		items[i].link, items[i].replaces = nil, nil
		items[i]:Hide()
	end
	used, usedItems = {}, 0
end

local function Heading(text, y, w, C)
	local fs = Fs("small")
	fs:SetWidth(w)
	fs:SetText(text)
	ink(fs, C.LABEL)
	fs:SetPoint("TOPLEFT", V.frame.detailChild, "TOPLEFT", 0, -y)
	return y + math.ceil(fs:GetStringHeight() or 12) + 4
end
local function Paragraph(text, y, w, C, role, size)
	local fs = Fs(size or "small")
	fs:SetWidth(w)
	fs:SetText(text)
	ink(fs, C[role or "TEXT"])
	fs:SetPoint("TOPLEFT", V.frame.detailChild, "TOPLEFT", 0, -y)
	return y + math.ceil(fs:GetStringHeight() or 12) + 6
end

-- A piece with its icon, its name, and under it the hand or slot it is in and where it is
-- ("Equipped", in the game's word; "In Bags"; "For Sale" for a pair's new pieces).
local function PieceLine(p, y, w, C)
	local b = ItemButton(24)
	b.link, b.replaces = p.rec.link, nil
	b.icon:SetTexture(Icon(p.rec.link))
	b:SetPoint("TOPLEFT", V.frame.detailChild, "TOPLEFT", 0, -y)
	local name = Fs("body")
	name:SetWidth(w - 32)
	name:SetText(p.rec.name or "")
	name:SetTextColor(QualityColor(p.rec.quality))
	name:SetPoint("TOPLEFT", b, "TOPRIGHT", 8, 0)
	local where = p.new and SourceText("sale") or (p.slot and EquippedWord() or L["In Bags"])
	local hand = p.off and slotName("OFFHAND") or slotName(Compare.GROUP_OF[p.rec.equipLoc] or "")
	local line = Fs("small")
	line:SetWidth(w - 32)
	line:SetText(L["%s, %s"]:format(hand, where))
	ink(line, C.LABEL)
	line:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
	return y + math.ceil(math.max(24, (name:GetStringHeight() or 13) + 2 + (line:GetStringHeight() or 12))) + 4
end

-- A table: a first column of names (heading `first`), then numeric columns (headings `cols`), the
-- rows, and under a rule the `tail` rows (none: no rule). A row is { name, n1, n2, ..., tones =
-- { [j] = color of numeric column j }, dim = true (the whole row in the dim color) }.
-- Numeric columns are as wide as their widest text; the name wraps in what is left.
-- (Measured first: each numeric column as wide as its widest text, each text in the font it's
-- drawn in: the headings small, the rows in the body font, a bit wider. Measured in the small
-- one alone, a row's "+0.35" or "0.5 per 100" came out cut short with room to spare.)
-- Each numeric column as wide as its values and its heading ("full"), or as its values and the
-- heading's longest word with the heading wrapped ("wrap"). The name's column gives way first
-- (down to STAT_MIN), then the headings wrap, then the gaps close up, and last the name goes on a
-- line of its own above its numbers: a value is never cut. shape: the key of Advisor.tableShape
-- the layout is kept in (for the tests); empty: the sentence said when there are no rows.
local function Grid(first, COLS, cells, tail, y, w, C, shape, empty)
	local full, wrap = {}, {}
	local small, body = Fs("small"), Fs("body")
	local function width(probe, text)
		probe:SetText(text)
		return math.ceil(probe:GetStringWidth() or 0) + 2
	end
	for j, head in ipairs(COLS) do
		local m = 0
		for _, row in ipairs(cells) do m = math.max(m, width(body, row[j + 1])) end
		for _, row in ipairs(tail) do m = math.max(m, width(body, row[j + 1])) end
		local word = 0
		for piece in tostring(head):gmatch("%S+") do word = math.max(word, width(small, piece)) end
		full[j], wrap[j] = math.max(m, width(small, head)), math.max(m, word)
	end
	small:Hide()
	body:Hide()
	local function across(ws, gap)
		local n = 0
		for j = 1, #COLS do n = n + ws[j] + gap end
		return n
	end
	local widths, gap, wrapHead, stacked = full, GAP, false, false
	if w - across(full, GAP) < STAT_MIN then
		widths, wrapHead = wrap, true
		if w - across(wrap, GAP) < STAT_MIN then
			gap = TIGHT_GAP
			if w - across(wrap, gap) < STAT_MIN then stacked = true end
		end
	end
	local numeric = across(widths, gap)
	Advisor[shape] = { wrap = wrapHead, gap = gap, stacked = stacked }
	local statW = stacked and w or math.max(STAT_MIN, w - numeric)
	local x0 = stacked and math.max(0, w - numeric) or statW
	local function place(texts, rowY, role, header)
		local h = 0
		local dim = texts.dim and C.OFF
		local name = Fs(header and "small" or "body")
		name:SetWidth(statW)
		name:SetText(texts[1])
		ink(name, header and C.LABEL or dim or C[role or "TEXT"])
		name:SetPoint("TOPLEFT", V.frame.detailChild, "TOPLEFT", 0, -rowY)
		h = math.max(h, name:GetStringHeight() or 13)
		-- (Stacked: the numbers on the line under the name, a little in.)
		local numY = rowY
		if stacked then
			numY = rowY + math.ceil(h) + 2
			h = 0
		end
		local x = x0
		for j = 1, #COLS do
			x = x + gap
			local fs = Fs(header and "small" or "body", "RIGHT")
			fs:SetWordWrap(header == true and wrapHead)
			fs:SetWidth(widths[j])
			fs:SetText(texts[j + 1])
			if header then
				ink(fs, C.LABEL)
			else
				ink(fs, dim or (texts.tones and texts.tones[j]) or C.VALUE)
			end
			fs:SetPoint("TOPLEFT", V.frame.detailChild, "TOPLEFT", x, -numY)
			h = math.max(h, fs:GetStringHeight() or 13)
			x = x + widths[j]
		end
		return numY + math.ceil(h) + 4
	end
	local header = { first }
	for _, head in ipairs(COLS) do header[#header + 1] = head end
	y = place(header, y, nil, true)
	if #cells == 0 and empty then y = Paragraph(empty, y, w, C, "OFF") end
	for _, row in ipairs(cells) do y = place(row, y, "TEXT") end
	if #tail > 0 then
		local rule = V.frame.tableRule
		rule:ClearAllPoints()
		rule:SetPoint("TOPLEFT", V.frame.detailChild, "TOPLEFT", 0, -(y + 1))
		rule:SetSize(w, 1)
		rule:Show()
		y = y + 4
		for _, row in ipairs(tail) do y = place(row, y, "VALUE") end
	end
	return y + 6
end

-- The table of stats: Stat | You Have | New | Change | Value Each | Adds, then the gain (and above
-- it, when the hit cap or a second weapon changes the sum, the stats' total and that share). A
-- stat the spec has no use for is dim, "No use to <spec>" in Value Each ("Custom weight 0" on
-- Custom: that weight is the player's own, not the spec's).
-- Advisor.StatRows(ex, spec, C, custom) -> cells, tail (Grid's rows; the tests read them).
function Advisor.StatRows(ex, spec, C, custom)
	local good, bad = C.GOOD or { 0.42, 0.86, 0.45 }, C.BAD or { 1, 0.38, 0.32 }
	local cells = {}
	for _, l in ipairs(ex.lines) do
		local tone = l.value > 0 and good or (l.value < 0 and bad or C.OFF)
		local none = l.weight == 0
		cells[#cells + 1] = { Advisor.StatName(l.stat, ex), Advisor.Amount(l.stat, l.now), Advisor.Amount(l.stat, l.new),
			Advisor.Amount(l.stat, l.delta, true),
			none and (custom and L["Custom weight 0"] or (spec and spec ~= "" and L["No use to %s"]:format(spec)))
				or Advisor.Weight(l.stat, l.weight),
			-- (A speed's change is good when it is worth points: slower for a main hand, faster for an off hand.)
			Advisor.Points(l.value, true), tones = { [3] = (SPEED_HAND[l.stat] and l.value > 0 or not SPEED_HAND[l.stat] and l.delta > 0)
				and good or bad, [5] = tone }, dim = none }
	end
	local tail = {}
	-- (Total said the same number as Gain but for these: then it shows, with what makes the gap.)
	if ex.cap ~= 0 or (ex.dual and ex.dual ~= 0) then
		tail[#tail + 1] = { L["Total"], "", "", "", "", Advisor.Points(ex.sum, true), tones = { [5] = C.VALUE } }
		if ex.cap ~= 0 then
			tail[#tail + 1] = { L["Too Much Hit"], "", "", "", "", Advisor.Points(ex.cap, true), tones = { [5] = ex.cap > 0 and good or bad } }
		end
		if ex.dual and ex.dual ~= 0 then
			tail[#tail + 1] = { ex.dualOn and L["Two Weapons"] or L["One Weapon"], "", "", "", "", Advisor.Points(ex.dual, true),
				tones = { [5] = ex.dual > 0 and good or bad } }
		end
	end
	tail[#tail + 1] = { L["Gain"], "", "", "", "", Advisor.Points(ex.gain, true), tones = { [5] = ex.gain > 0 and good or bad } }
	return cells, tail
end
local function StatTable(ex, y, w, C, spec, custom)
	local COLS = { EquippedWord(), L["New"], L["Change"], L["Value Each"], L["Adds"] }
	local cells, tail = Advisor.StatRows(ex, spec, C, custom)
	return Grid(L["Stat"], COLS, cells, tail, y, w, C, "tableShape",
		custom and L["No stat with a Custom weight changes."] or L["No stat this spec uses changes."])
end

-- Character Sheet: the character sheet's numbers now and with the item on (Advisor.Effects).
-- Nothing when no row changes or the game doesn't know the stats yet (then it waits for them:
-- WaitForStats).
local WaitForStats
local function EffectsTable(ex, y, w, C)
	local sheet = Advisor.Effects(ex)
	if not sheet then
		WaitForStats()
		return y
	end
	if #sheet == 0 then return y end
	local good, bad = C.GOOD or { 0.42, 0.86, 0.45 }, C.BAD or { 1, 0.38, 0.32 }
	local cells = {}
	for _, r in ipairs(sheet) do
		cells[#cells + 1] = { r.label, Advisor.SheetText(r, r.now), Advisor.SheetText(r, r.with, false, r.about),
			Advisor.SheetText(r, r.change, true, r.about), tones = { [3] = r.change > 0 and good or bad } }
	end
	-- (The heading and the Now / With It columns say what it is: no sentence under it. The table sits
	-- under the heading as What It Changes' does: the 2 px pulled back up once followed that sentence.)
	y = Heading(L["Character Sheet"], y, w, C)
	return Grid("", { L["Now"], L["With It"], L["Change"] }, cells, {}, y, w, C, "effectsShape")
end

local function PaintDetail(ex, why, w, C)
	local y = 0
	local child = V.frame.detailChild
	if not ex then
		V.frame.tableRule:Hide()
		if V.frame.back then V.frame.back:Hide() end
		local text = why == "busy" and L["No gear checks in combat. The list fills after the fight."]
			or why == "missing" and L["No longer for sale. Pick another item."]
			or L["Item still loading."]
		y = Paragraph(text, y, w, C, "TEXT", "body")
		EndDetail()
		return y
	end
	local e = ex.entry
	-- Stats for Nerds from one of the looks (Looks.lua): the way back to it, first.
	local back = V.frame.back
	if S.math then
		if not back then
			back = API.Button(child, "", 22)
			back:SetScript("OnClick", function() Advisor.ShowMath(false) end)
			V.frame.back = back
		end
		back.text:SetText(L["Back to %s"]:format(Advisor.LookName(Advisor.Look())))
		if back.FitWidth then back.FitWidth(90) end
		back:ClearAllPoints()
		back:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
		back:Show()
		y = y + math.ceil(back:GetHeight() or 22) + 10
	elseif back then
		back:Hide()
	end
	-- The item (or the pair), large, with what it is.
	local b = ItemButton(36)
	b.link, b.replaces = e.link, e.replaces
	b.icon:SetTexture(Icon(e.link))
	b:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
	local name = Fs("head")
	name:SetWidth(w - 46)
	name:SetText(e.name or "")
	name:SetTextColor(QualityColor(e.quality))
	name:SetPoint("TOPLEFT", b, "TOPRIGHT", 10, 0)
	local sub = Fs("small")
	sub:SetWidth(w - 46)
	local W = ns.Window
	sub:SetText(L["%s, %s"]:format(slotName(e.twoHand and "TWOHAND" or e.group), SourceText(e.kind)) .. "   " .. (W and W.GainText and W.GainText(e) or ""))
	ink(sub, C.LABEL)
	sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
	y = y + math.ceil(math.max(36, (name:GetStringHeight() or 15) + 3 + (sub:GetStringHeight() or 12))) + 10
	-- What comes off, what stays, what goes on with it.
	y = Heading(L["Replaces"], y, w, C)
	if #ex.gone == 0 then
		y = Paragraph(L["Empty Slot"], y, w, C, "VALUE", "body")
	else
		for _, p in ipairs(ex.gone) do y = PieceLine(p, y, w, C) end
	end
	local extra = {}
	for _, p in ipairs(ex.added) do if not p.new or e.kind == "set" then extra[#extra + 1] = p end end
	if #extra > 0 then
		y = Heading(e.kind == "set" and L["Goes On"] or L["Goes On With It"], y + 2, w, C)
		for _, p in ipairs(extra) do y = PieceLine(p, y, w, C) end
	end
	if #ex.kept > 0 then
		y = Heading(L["Stays On"], y + 2, w, C)
		for _, p in ipairs(ex.kept) do y = PieceLine(p, y, w, C) end
	end
	y = y + 10
	local words, said = Advisor.WordsFor(ex)
	local by = {}
	for _, s in ipairs(words) do by[s.id] = s.text end
	y = Heading(L["What It Changes"], y, w, C)
	y = StatTable(ex, y, w, C, said.spec, said.custom)
	y = EffectsTable(ex, y, w, C)
	-- How it's worked out: the highest contributor, the total, the off-hand talent when it counts,
	-- what replacing gives and takes, and (dim) how points are made.
	y = Heading(L["How It's Worked Out"], y, w, C)
	for _, id in ipairs({ "why", "score", "percent", "cap", "dual", "offhand", "replace", "how" }) do
		if by[id] then y = Paragraph(by[id], y, w, C, id == "how" and "OFF" or nil) end
	end
	local facts = {}
	for _, id in ipairs({ "price", "source", "level", "bind" }) do if by[id] then facts[#facts + 1] = by[id] end end
	if #facts > 0 then
		y = Heading(e.kind == "set" and L["About These Items"] or L["About This Item"], y + 2, w, C)
		for _, text in ipairs(facts) do y = Paragraph(text, y, w, C) end
	end
	EndDetail()
	return y
end

-- ---------------------------------------------------------------------------------------------
-- Scrolling: the mouse wheel, a thin thumb that can be dragged (Host.Grip), the right stick
-- ---------------------------------------------------------------------------------------------
local function Thumb(scroll)
	local range = scroll.range or 0
	local h = scroll:GetHeight() or 0
	local t = scroll.thumb
	local H = ns.Host
	if range <= 0 or h <= 0 then
		t:Hide()
		if H and H.ScrollArt then H.ScrollArt(t, scroll, 4) end
		if H and H.Grip then H.Grip(t, scroll, scroll.ctl, -3) end
		return
	end
	local size = math.max(16, h * h / (h + range))
	local at = math.max(0, math.min(range, scroll:GetVerticalScroll() or 0)) / range * (h - size)
	t:SetColorTexture(1, 1, 1, 0.18)
	t:SetHeight(size)
	t:ClearAllPoints()
	t:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -1, -at)
	t:Show()
	if H and H.ScrollArt and H.ScrollArt(t, scroll, 4) then t:SetAlpha(0) else t:SetAlpha(1) end
	if H and H.Grip then H.Grip(t, scroll, scroll.ctl, -3) end
end

local function Scroller(parent)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(1, 1)
	scroll:SetScrollChild(child)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		self:SetVerticalScroll(math.max(0, math.min(self.range or 0, (self:GetVerticalScroll() or 0) - delta * 44)))
		Thumb(self)
	end)
	scroll:SetScript("OnVerticalScroll", function(self) Thumb(self) end)
	scroll.thumb = parent:CreateTexture(nil, "OVERLAY")
	scroll.thumb:SetWidth(2)
	scroll.thumb:Hide()
	scroll.ctl = {
		range = function() return scroll.range or 0 end,
		at = function() return scroll:GetVerticalScroll() or 0 end,
		set = function(v)
			scroll:SetVerticalScroll(math.max(0, math.min(scroll.range or 0, v)))
			Thumb(scroll)
		end,
	}
	return scroll, child
end

local function Fit(scroll, contentH)
	local h = scroll:GetHeight() or 0
	local range = math.max(0, contentH - h)
	scroll.range = range
	if (scroll:GetVerticalScroll() or 0) > range then scroll:SetVerticalScroll(range) end
	Thumb(scroll)
end

local function BuildView()
	if V.frame then return V.frame end
	for _, name in ipairs({ "Text", "Button", "Colors", "Accent" }) do
		if type(API[name]) ~= "function" then return nil end
	end
	local f = CreateFrame("Frame", "GloweyGearAdvisorView", UIParent)
	f:Hide()
	f.title = API.Text(f, "head", "LEFT")
	f.title:SetText(L["Gear Advisor"])
	f.sub = API.Text(f, "small", "LEFT")
	f.sub:SetWordWrap(true)
	f.list, f.listChild = Scroller(f)
	f.detail, f.detailChild = Scroller(f)
	-- (The look picker: Advisor.PickLook.)
	f.lookButton = API.Button(f, "", 22)
	f.lookButton:SetScript("OnClick", function(self) Advisor.PickLook(self) end)
	f.lookButton:SetScript("OnEnter", function(self)
		local text = L["How a pick shows. Every number: Stats for Nerds, on each pick."]
		if HostCall("Tip", self, L["Advisor Look"], text, nil, "ANCHOR_TOP") then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(L["Advisor Look"], 1, 1, 1)
		GameTooltip:AddLine(text, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	f.lookButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.empty = API.Text(f.listChild, "body", "LEFT")
	f.empty:SetWordWrap(true)
	-- (Prices Outdated: a line of its own above the list, covering nothing.)
	f.staleNote = API.Text(f, "small", "LEFT")
	f.staleNote:SetWordWrap(true)
	f.staleNote:Hide()
	f.rule = f:CreateTexture(nil, "ARTWORK")
	f.rule:SetColorTexture(1, 1, 1, 0.06)
	f.rule:SetWidth(1)
	f.tableRule = f.detailChild:CreateTexture(nil, "ARTWORK")
	f.tableRule:SetColorTexture(1, 1, 1, 0.1)
	f.tableRule:Hide()
	f:SetScript("OnShow", function() Advisor.OnShow() end)
	-- (Laid out by the client a frame after it is put in a window, and again when that window
	-- changes size: painted again then, once.)
	f:SetScript("OnSizeChanged", function() Advisor.Dirty() end)
	f:SetScript("OnHide", function()
		TipLeave()
	end)
	-- (The right stick scrolls the explanation: Guide.lua's ns.Pad.)
	local P = Pad()
	if P and P.Stick then pcall(P.Stick, f, f.detail) end
	V.frame = f
	return f
end

-- ---------------------------------------------------------------------------------------------
-- Painting
-- ---------------------------------------------------------------------------------------------
function Advisor.Wants()
	local f = V.frame
	return f ~= nil and f:IsVisible() == true
end

-- The Upgrades for Sale window's empty states (Window.EmptyState) that hold for the bags too.
Advisor.NO_BAGS = { loading = true, off = true, noweights = true, notready = true, fight = true }

local function Facts()
	local W = ns.Window
	return W and W.Facts and W.Facts() or nil
end

local function PaintNow()
	local f = V.frame
	if not f or not f:IsVisible() then return end
	local W, H = f:GetWidth() or 0, f:GetHeight() or 0
	-- (Before the client has laid it out, the window it fills gives the size.)
	if W < 100 or H < 100 then
		local parent = f:GetParent()
		if parent then W, H = parent:GetWidth() or 0, parent:GetHeight() or 0 end
	end
	if W < 100 or H < 100 then return end
	S.stale = false
	local C = Colors()
	local stacked = W < STACK_W
	S.stacked = stacked
	local listW = stacked and (W - 2 * EDGE) or math.max(LIST_MIN, math.min(LIST_MAX, math.floor(W * 0.36)))
	-- The header: the title (in our own window only: Daylight UI's tab and the game's title bar
	-- already say it), and who is scored for.
	local top = 10
	if S.mode ~= "dui" and S.mode ~= "game" then
		f.title:ClearAllPoints()
		f.title:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -top)
		f.title:SetWidth(W - 2 * EDGE - 30)
		ink(f.title, C.TITLE)
		f.title:Show()
		top = top + math.ceil(f.title:GetStringHeight() or 15) + 4
	else
		f.title:Hide()
	end
	local who, sample = Advisor.Who(), Sampling()
	-- The look picker on the right of the line under the title ("Look: Trading Cards"): the same
	-- choice as Advisor Look in the options.
	local lb = f.lookButton
	lb.text:SetText(L["Look: %s"]:format(Advisor.LookName(Advisor.Look())))
	if lb.FitWidth then lb.FitWidth(90) end
	lb:ClearAllPoints()
	lb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -EDGE, -top)
	lb:Show()
	local lbW = math.ceil(lb:GetWidth() or 120)
	f.sub:ClearAllPoints()
	f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -top)
	f.sub:SetWidth(math.max(60, W - 2 * EDGE - lbW - 10))
	f.sub:SetText(sample and sample.Note() or who and (who.spec == ns.Spec.CUSTOM
		and L["Upgrades by Custom weights, level %d. Click one to see why."]:format(who.level)
		or L["Upgrades for %s, level %d. Click one to see why."]:format(ns.SpecValues[who.spec] or who.spec, who.level))
		or "")
	ink(f.sub, C.LABEL)
	top = top + math.ceil(math.max(f.sub:GetStringHeight() or 12, lb:GetHeight() or 22)) + 10
	S.outdated = Advisor.Outdated()

	-- The list.
	-- (A row of the Upgrades for Sale list asked for that is not its slot's pick is listed too,
	-- while it is for sale there.)
	local want = S.want
	S.want = nil
	if want and want.key and not want.set and want.kind == "sale" then S.extra = { group = want.group, key = want.key } end
	local list, found = Advisor.Collect(S.extra)
	if not found then S.extra = nil end
	S.list = list
	if want then
		S.sel = Advisor.MISSING
		for _, e in ipairs(list) do
			if Advisor.Wanted(e, want) then
				S.sel = Advisor.Id(e)
				break
			end
		end
	end
	local picked
	for _, e in ipairs(list) do if Advisor.Id(e) == S.sel then picked = e end end
	-- (What was asked for is not there to show: said so, never another item in its place.)
	if not picked and list[1] and S.sel ~= Advisor.MISSING then
		picked = list[1]
		S.sel = Advisor.Id(picked)
	end
	-- ("Prices Outdated" on a line above the list while any of its rows is for sale from an old
	-- list, in the warning ink: never laid over the rows.)
	local listTop = top
	local stale = false
	if S.outdated then
		for _, e in ipairs(list) do if e.kind == "sale" or e.kind == "set" then stale = true end end
	end
	if stale then
		f.staleNote:ClearAllPoints()
		f.staleNote:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -top)
		f.staleNote:SetWidth(listW - 12)
		f.staleNote:SetText(L["%s: %s"]:format(L["Prices Outdated"], L["Scan the Auction House again."]))
		ink(f.staleNote, C.WARN or { 1, 0.76, 0.28 })
		f.staleNote:Show()
		listTop = top + math.ceil(f.staleNote:GetStringHeight() or 12) + 6
	else
		f.staleNote:Hide()
	end
	-- (Stacked: the list a band at the top, about 2/5 of what is left, the detail under it.)
	local listH = H - listTop - EDGE
	if stacked then listH = math.max(STACK_LIST_MIN, math.min(STACK_LIST_MAX, math.floor((H - listTop) * 0.4))) end
	f.list:ClearAllPoints()
	f.list:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE - 6, -listTop)
	f.list:SetSize(listW, listH)
	f.listChild:SetWidth(listW)
	local y, first, aimed = 0, nil, nil
	if #list == 0 then
		for i = 1, #rows do
			rows[i].entry = nil
			rows[i]:Hide()
		end
		local facts = Facts()
		local key, text
		if facts and ns.Window and ns.Window.EmptyState then key, text = ns.Window.EmptyState(facts) end
		-- (The bags are looked at too, unless nothing is: Gear Advice off, no weights, no character
		-- yet, a fight.)
		if text and not Advisor.NO_BAGS[key] then text = text .. " " .. L["Bag upgrades show here too."] end
		f.empty:ClearAllPoints()
		f.empty:SetPoint("TOPLEFT", f.listChild, "TOPLEFT", 6, 0)
		f.empty:SetWidth(listW - 12)
		f.empty:SetText(text or L["No upgrades: the equipped and bag gear is the best known."])
		ink(f.empty, C.TEXT)
		f.empty:Show()
		y = math.ceil(f.empty:GetStringHeight() or 13) + 8
	else
		f.empty:Hide()
		for i, e in ipairs(list) do
			local r = Row(i)
			y = y + FillRow(r, e, y, listW, C, e == picked)
			first = first or r
			if e == picked then aimed = r end
		end
		for i = #list + 1, #rows do
			rows[i].entry = nil
			rows[i]:Hide()
		end
	end
	f.listChild:SetHeight(math.max(1, y))
	Fit(f.list, y)
	f.first = first
	-- (An overlay over the list from before: never shown here any more.)
	if f.list.outdatedOver then f.list.outdatedOver:Hide() end

	-- The rule between, and the detail.
	f.rule:ClearAllPoints()
	local dx, dtop
	if stacked then
		local ry = listTop + listH + math.floor(GAP / 2)
		f.rule:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -ry)
		f.rule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -EDGE, -ry)
		f.rule:SetHeight(1)
		dx, dtop = EDGE, listTop + listH + GAP
	else
		f.rule:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE + listW, -top)
		f.rule:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", EDGE + listW, EDGE)
		f.rule:SetWidth(1)
		dx, dtop = EDGE + listW + GAP, top
	end
	local dw = W - dx - EDGE - 6
	f.detail:ClearAllPoints()
	f.detail:SetPoint("TOPLEFT", f, "TOPLEFT", dx, -dtop)
	f.detail:SetSize(dw + 6, H - dtop - EDGE)
	f.detailChild:SetWidth(dw)
	local dh = 0
	local Lk = ns.Looks
	S.picked = picked
	if picked or S.sel == Advisor.MISSING then
		local ex, why
		if picked then ex, why = Advisor.Detail(picked) else why = "missing" end
		if S.shownId ~= S.sel then
			-- (Another pick: its look first, at the top. Stats for Nerds is for the one it was asked on.)
			S.shownId, S.math = S.sel, sample ~= nil and sample.math == true
			f.detail:SetVerticalScroll(0)
		end
		-- The look the player picked (Advisor Look), or the full details: that setting, or Stats for Nerds.
		local look = Advisor.Look()
		S.shown = (ex and not S.math and Lk and Lk.Paint) and look or "full"
		if S.shown ~= "full" then
			used, usedItems = {}, 0
			EndDetail()
			f.tableRule:Hide()
			if f.back then f.back:Hide() end
			dh = Lk.Paint(look, ex, f.detailChild, dw, C)
		else
			if Lk and Lk.Hide then Lk.Hide() end
			dh = PaintDetail(ex, why, dw, C)
		end
		f.detail:Show()
	else
		for _, list2 in pairs(pools) do for _, fs in ipairs(list2) do fs:Hide() end end
		for _, b in ipairs(items) do b:Hide() end
		f.tableRule:Hide()
		if f.back then f.back:Hide() end
		if Lk and Lk.Hide then Lk.Hide() end
		S.shown = nil
		f.detail:Hide()
	end
	f.detailChild:SetHeight(math.max(1, dh))
	Fit(f.detail, dh)

	-- A controller: the game finds the rows again when they changed, the cursor on the row picked.
	local shape = #list .. ":" .. tostring(S.sel) .. ":" .. tostring(S.shown)
	if shape ~= S.shape then
		S.shape = shape
		local P = Pad()
		if P and P.On and P.On() and P.Settle then P.Settle(S.aim or aimed) end
	end
	S.aim = nil
end

local painting, soon = false, false
local function Paint()
	if painting then return end
	painting = true
	local ok, err = pcall(PaintNow)
	painting = false
	if not ok then geterrorhandler()(err) end
end
Advisor.Paint = Paint

-- Paints again on the next frame (once however many asked), and only while it is on screen;
-- otherwise when it shows. now: at once (a click).
function Advisor.Dirty(now)
	S.stale = true
	if not Advisor.Wants() then return end
	if now then return Paint() end
	if soon then return end
	soon = true
	C_Timer.After(0, function()
		soon = false
		if S.stale and Advisor.Wants() then Paint() end
	end)
end

-- The game doesn't give the character's stats: the first moments after logging in (What It Does
-- for You waits for one UNIT_STATS for the player, DOC UnitDocumentation.lua:4859) or a fight that
-- keeps them secret (it waits for the fight's end, PLAYER_REGEN_ENABLED). Then it paints again,
-- and nothing listens once that has come.
local statsWait
local WAITS = { "UNIT_STATS", "PLAYER_REGEN_ENABLED" }
function WaitForStats()
	if not statsWait then
		statsWait = CreateFrame("Frame")
		statsWait:SetScript("OnEvent", function(self, event, unit)
			if event == "UNIT_STATS" and unit ~= "player" then return end
			for _, e in ipairs(WAITS) do pcall(self.UnregisterEvent, self, e) end
			Advisor.Dirty()
		end)
	end
	pcall(statsWait.RegisterEvent, statsWait, Game.InCombat() and "PLAYER_REGEN_ENABLED" or "UNIT_STATS")
end

Advisor.WaitForStats = function() WaitForStats() end

-- ---------------------------------------------------------------------------------------------
-- The looks (Looks.lua), Stats for Nerds, and what the controller's keys do
-- ---------------------------------------------------------------------------------------------
-- Advisor Look (Gear Advice page): how a pick is shown. "cards" (Trading Cards), "chips" (Stat
-- Chips), "rpg" (Classic RPG), each with a Stats for Nerds button: every number (the stat table and
-- every sentence; S.shown "full"), with Back to the look picked at its top. A saved "full" (the old
-- Full Details look) reads as Trading Cards.
Advisor.LOOKS = { "cards", "chips", "rpg" }
local LOOK_OK = { cards = true, chips = true, rpg = true }
function Advisor.Look()
	-- (A tour card on one look: shown on the sample, the setting as it is.)
	local sample = Sampling()
	if sample and LOOK_OK[sample.look] then return sample.look end
	local look = ns.Get("advisorLook")
	return LOOK_OK[look] and look or "cards"
end
function Advisor.LookNames()
	return { cards = L["Trading Cards"], chips = L["Stat Chips"], rpg = L["Classic RPG"] }
end
function Advisor.LookName(look) return Advisor.LookNames()[look] or tostring(look) end

-- The look picker in the Advisor's header: a menu of the three looks (API.Menu, Daylight UI's or
-- Host.lua's) with a mouse; with the controller, or without a menu, each press is the next look.
-- The pick is the Advisor Look setting itself (it repaints on its change).
function Advisor.NextLook()
	local now, list = Advisor.Look(), Advisor.LOOKS
	for i, k in ipairs(list) do
		if k == now then return list[i % #list + 1] end
	end
	return list[1]
end
function Advisor.PickLook(owner)
	if Sampling() then return end
	local P = Pad()
	local pad = P and P.On and P.On()
	if not pad and type(API.Menu) == "function" and owner then
		local ok = pcall(API.Menu, owner, Advisor.LOOKS, Advisor.LookNames(), Advisor.Look(), function(key)
			ns.SetSetting("advisorLook", key)
		end, math.max(140, math.ceil(owner:GetWidth() or 0)))
		if ok then return end
	end
	ns.SetSetting("advisorLook", Advisor.NextLook())
end

-- Stats for Nerds: the full details of the pick shown, in place of its look (on = false: back to it).
function Advisor.ShowMath(on)
	S.math = on and true or false
	if V.frame then V.frame.detail:SetVerticalScroll(0) end
	Advisor.Dirty(true)
end
function Advisor.ToggleMath() Advisor.ShowMath(not S.math) end
-- (There is a look to go back to, and a pick to show the math of.)
function Advisor.MathAvailable() return S.picked ~= nil end

-- Search Auction House, as Upgrades for Sale's Search does (Window.Search): for an item for sale
-- (a pair's own pick has none, as there: its two hands each have theirs).
local function SearchRow(e)
	if type(e) ~= "table" or e.kind ~= "sale" then return nil end
	return { name = e.name, link = e.link, key = e.key }
end
function Advisor.Searchable(e) return SearchRow(e or S.picked) ~= nil end
function Advisor.CanSearch(e)
	local row, W = SearchRow(e or S.picked), ns.Window
	if not row or type(W) ~= "table" or type(W.CanSearch) ~= "function" then return false end
	local ok, can = pcall(W.CanSearch, { row = row })
	return ok and can == true
end
function Advisor.Search(e)
	local row, W = SearchRow(e or S.picked), ns.Window
	if not row or not Advisor.CanSearch(e) then return false end
	return W.Search(row) == true
end

-- The choices for the slot of the pick shown, in the list's order: what is in the list for that
-- slot (the bags, a quest reward, the one for sale) and every other choice Upgrades for Sale has
-- for it (its alternatives, still for sale). Each { key, kind, group, set }, for Advisor.Open.
function Advisor.Choices()
	local e = S.picked
	if not e then return {} end
	local out, seen = {}, {}
	local function add(c)
		local id = tostring(c.kind) .. ":" .. tostring(c.key)
		if seen[id] then return end
		seen[id] = true
		out[#out + 1] = c
	end
	for _, x in ipairs(S.list or {}) do
		if x.group == e.group then add({ key = x.key, kind = x.kind, group = x.group, set = x.kind == "set" or nil }) end
	end
	local W = ns.Window
	if e.kind == "sale" and type(W) == "table" and type(W.Picks) == "function" then
		local ok, view = pcall(W.Picks)
		local alts = ok and type(view) == "table" and view.groups and view.groups[e.group] or nil
		for _, row in ipairs(alts or {}) do
			if not row.gone then add({ key = row.key, kind = "sale", group = e.group }) end
		end
	end
	return out
end
local function Want(c)
	S.want = c.set and { set = true, group = c.group } or { key = c.key, kind = c.kind, group = c.group }
	Advisor.Dirty(true)
end
-- LB / RB: the previous or next choice for the slot (round), shown at once. False with one.
function Advisor.Step(dir)
	local list, e = Advisor.Choices(), S.picked
	if #list < 2 or not e then return false end
	local at = 1
	for i, c in ipairs(list) do if c.kind == e.kind and c.key == e.key then at = i end end
	Want(list[(at - 1 + (dir < 0 and -1 or 1)) % #list + 1])
	return true
end
-- The controller kit's LB / RB list: one stand-in tab per choice (Pad.StepTab clicks the next).
function Advisor.ChoiceTabs()
	local list, e, at = Advisor.Choices(), S.picked, 1
	local tabs = {}
	for i, c in ipairs(list) do
		if e and c.kind == e.kind and c.key == e.key then at = i end
		tabs[i] = { Click = function() Want(c) end }
	end
	return tabs, at
end

-- A tour's sample comes (on: the pick, its scroll and Stats for Nerds put aside) or goes (as they were).
local KEEP = { "sel", "want", "extra", "math", "shownId" }
function Advisor.SampleSet(on)
	local f = V.frame
	if on then
		local was = { list = f and f.list:GetVerticalScroll() or 0, detail = f and f.detail:GetVerticalScroll() or 0 }
		for _, k in ipairs(KEEP) do
			was[k] = S[k]
			S[k] = nil
		end
		S.beforeSample = was
		if f then f.list:SetVerticalScroll(0) end
		return
	end
	local was = S.beforeSample
	S.beforeSample = nil
	if not was then return end
	for _, k in ipairs(KEEP) do S[k] = was[k] end
	if Advisor.Wants() then Paint() end
	if f then
		f.list:SetVerticalScroll(math.min(f.list.range or 0, was.list))
		f.detail:SetVerticalScroll(math.min(f.detail.range or 0, was.detail))
	end
end

function Advisor.OnShow()
	-- (The list is Window.lua's: scored now that something shows it.)
	local W = ns.Window
	if W and W.Wake then W.Wake(false) end
	Paint()
end

ns.On("UpgradesChanged", function() Advisor.Dirty() end)
ns.On("OwnedChanged", function() Advisor.Dirty() end)
ns.On("WhoChanged", function() Advisor.Dirty() end)
ns.On("QuestChanged", function() Advisor.Dirty() end)
ns.On("ItemsArrived", function() if Advisor.Wants() then Advisor.Dirty() end end)

-- =============================================================================================
-- Where it is
-- =============================================================================================
-- Whether the advisor gets a tab of its own on the character window (the option, and Gear Advice on).
function Advisor.TabWanted()
	return ns.Get("advisorTab") ~= false and ns.Get("enabled") ~= false
end

-- Daylight UI's version from its .toc as numbers; true when it is at least `want` (a copy from
-- source, with no numbers, counts as the newest).
local function DuiAtLeast(want)
	local get = C_AddOns and C_AddOns.GetAddOnMetadata
	if type(get) ~= "function" then return false end
	local ok, version = pcall(get, "DaylightUI", "Version")
	if not ok or type(version) ~= "string" then return false end
	local have = {}
	for n in version:gmatch("%d+") do have[#have + 1] = tonumber(n) end
	if #have == 0 then return true end
	for i = 1, #want do
		local h = have[i] or 0
		if h ~= want[i] then return h > want[i] end
	end
	return true
end
Advisor.DuiAtLeast = DuiAtLeast

-- Daylight UI's character window, when it is the one in use and reads as it did in 2.4.3: its
-- namespace and the core, else nil. (Read only; every call through it is pcall'd.)
local function DuiChar()
	if ns.standalone then return nil end
	local D = rawget(_G, "DaylightUI")
	if type(D) ~= "table" then return nil end
	local C = rawget(D, "Char")
	if type(C) ~= "table" then return nil end
	local Wn, F, f = C.Window, C.Follow, C.window
	if type(Wn) ~= "table" or type(F) ~= "table" or type(f) ~= "table" then return nil end
	for _, k in ipairs({ "Register", "PageInfo", "ShowPage", "LayoutTabs", "PaintTabs", "IsOpen" }) do
		if type(Wn[k]) ~= "function" then return nil end
	end
	for _, k in ipairs({ "Select", "OpenAlone", "Ready", "Want" }) do
		if type(F[k]) ~= "function" then return nil end
	end
	if type(Wn.PAGES) ~= "table" or type(f.tabs) ~= "table" or type(f.host) ~= "table" then return nil end
	-- (The player picked the game's own window with the swap icon: that one is in use.)
	if F.given == true then return nil end
	local W = type(D.Widgets) == "table" and D.Widgets or nil
	if not W or type(W.Tab) ~= "function" then return nil end
	if not DuiAtLeast(Advisor.DUI_KNOWN) then return nil end
	return C, D
end
Advisor.DuiChar = DuiChar

-- (Window.PAGES is made again on a language change: the entry goes back in whenever it is missing.)
local function PageEntry(C)
	for _, p in ipairs(C.Window.PAGES) do if p.id == Advisor.PAGE then return end end
	table.insert(C.Window.PAGES, { id = Advisor.PAGE, label = L["Gear Advisor"] })
end

-- The view in a frame that holds it (Daylight UI's page, or our own window): its whole area.
local function Hold(parent, inset)
	local f = BuildView()
	if not f then return nil end
	if f:GetParent() ~= parent then f:SetParent(parent) end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", parent, "TOPLEFT", inset and inset.l or 0, -(inset and inset.t or 0))
	f:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -(inset and inset.r or 0), inset and inset.b or 0)
	f:SetFrameLevel((parent:GetFrameLevel() or 0) + 1)
	f:Show()
	return f
end

-- Daylight UI's page: built on first use, the view put in it whenever it opens.
local PAGE = {
	Build = function(page) page.gloweyGear = true end,
	Place = function() Advisor.Dirty() end,
	Open = function(page)
		S.mode = "dui"
		if V.panel and V.panel:IsShown() then Advisor.Close() end
		-- (Coming on screen runs the view's OnShow: Advisor.OnShow. Already there: painted again.)
		Hold(page)
		Advisor.Dirty(true)
	end,
	Refresh = function() Advisor.Dirty() end,
	Available = function() return Advisor.TabWanted() end,
}
Advisor.PAGE_DEF = PAGE

-- A text's whole width as the client measures it (squeezed or not), or 0.
local function TextW(fs)
	if type(fs) ~= "table" then return 0 end
	local most = 0
	for _, name in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
		local get = fs[name]
		if type(get) == "function" then
			local ok, n = pcall(get, fs)
			if ok and tonumber(n) and n > most then most = n end
		end
	end
	return most
end
local function Num(frame, name)
	local fn = type(frame) == "table" and frame[name]
	if type(fn) ~= "function" then return nil end
	local ok, n = pcall(fn, frame)
	if not ok then return nil end
	-- (A secret number, as a secret-anchored frame's edges are on this client: none. Asked first.)
	local isSecret = rawget(_G, "issecretvalue")
	if isSecret and isSecret(n) then return nil end
	return tonumber(n)
end

-- The tab's label: "Gear Advisor" when the header has room for it beside the name and level line,
-- the X (and the swap icon) and every other tab shown (Window.LayoutTabs lays them out right to
-- left from the X: Window.lua:117-135), else "Advisor" (780 wide with the tabs' icons, a long
-- name, a long language). Measured, never cut. True when the label changed.
function Advisor.FitTab(C, D, b)
	local f = C.window
	if type(b) ~= "table" or type(b.text) ~= "table" or type(b.text.SetText) ~= "function" or type(b.FitWidth) ~= "function" then
		return false
	end
	local Win = type(D) == "table" and type(D.Win) == "table" and D.Win or {}
	local gap = tonumber(Win.TAB_GAP) or 14
	local min = tonumber(C.Window.TAB_MIN) or 30
	local width = type(C.Window.Width) == "function" and tonumber((select(2, pcall(C.Window.Width)))) or Num(f, "GetWidth") or 0
	-- What the header holds besides our tab, from the left: the title's inset and the longer of the
	-- name and the level line, then the other tabs shown, then the X and the icons beside it.
	local fl = Num(f, "GetLeft")
	local left = (fl and Num(f.title, "GetLeft")) and (Num(f.title, "GetLeft") - fl) or (tonumber(Win.EDGE) or 16)
	local need = left + math.max(TextW(f.title), TextW(f.sub)) + gap
	for _, t in ipairs(f.tabs) do
		local on = t ~= b and type(t.IsShown) == "function" and t:IsShown()
		if t ~= b and type(C.Window.TabShown) == "function" then
			local ok, shown = pcall(C.Window.TabShown, t.id)
			if ok then on = shown == true end
		end
		if on then need = need + (Num(t, "GetWidth") or min) + gap end
	end
	local right = f.headerRight or f.close
	local fr, rl = Num(f, "GetRight"), Num(right, "GetLeft")
	need = need + ((fr and rl) and (fr - rl) or 40 + (f.swap and 30 or 0)) + gap
	local full, short = L["Gear Advisor"], L["Advisor"]
	local was = b.label
	b.text:SetText(full)
	b.FitWidth(4, min)
	local label = full
	if width > 0 and need + (Num(b, "GetWidth") or 0) > width then
		label = short
		b.text:SetText(short)
		b.FitWidth(4, min)
	end
	b.label = label
	return was ~= nil and was ~= label
end

-- Daylight UI's own functions are followed through its plugin API's hook (me.Hook, API 1.3: after
-- Daylight UI's function, on its own tables only, never hooksecurefunc). True when it's in.
local function DuiHook(tbl, name, fn)
	local hook = ns.me and ns.me.Hook
	if type(hook) ~= "function" or type(tbl) ~= "table" or type(tbl[name]) ~= "function" then return false end
	local ok, h = pcall(hook, tbl, name, fn)
	return ok and h and true or false
end

-- (Daylight UI paints the name and level line as its window opens: the room is measured again
-- then, and the tabs laid out again when the label changed. A hook put in once per window.)
local function FitHook(C, D)
	local Wn = C.Window
	if S.fitHooked == Wn or type(Wn.PaintHeader) ~= "function" then return end
	if DuiHook(Wn, "PaintHeader", function()
		local b = S.duiTab
		if not b or S.duiWindow ~= C.window then return end
		local ok, changed = pcall(Advisor.FitTab, C, D, b)
		if ok and changed then pcall(Wn.LayoutTabs) end
	end) then S.fitHooked = Wn end
end

-- Puts the tab in Daylight UI's character window (once per window); true when it is there. (Our tab
-- is looked for in the window's tabs first, so a try that failed partway never leaves two.)
function Advisor.AttachDui()
	local C, D = DuiChar()
	if not C then return false end
	local f = C.window
	local have
	for _, t in ipairs(f.tabs) do if type(t) == "table" and t.id == Advisor.PAGE then have = t end end
	if S.duiWindow == f and have then
		pcall(PageEntry, C)
		return true
	end
	local ok = pcall(function()
		C.Window.Register(Advisor.PAGE, PAGE)
		PageEntry(C)
		local b = have or (S.duiWindow == f and S.duiTab) or nil
		if not b then
			local size = type(D.Win) == "table" and D.Win.TAB_SIZE or nil
			b = D.Widgets.Tab(f, L["Gear Advisor"], { size = size, paintLine = function(t)
				if type(C.Colors) == "table" and type(C.Colors.Tab) == "function" then C.Colors.Tab(t, 1) end
			end })
			b.id = Advisor.PAGE
			b:SetScript("OnClick", function(self)
				PageEntry(C)
				C.Follow.Select(self.id)
			end)
		end
		if not have then f.tabs[#f.tabs + 1] = b end
		S.duiWindow, S.dui, S.duiTab = f, C, b
		C.Window.LayoutTabs()
		Advisor.FitTab(C, D, b)
		C.Window.LayoutTabs()
		C.Window.PaintTabs()
		FitHook(C, D)
	end)
	return ok or S.duiWindow == f
end

-- ---------------------------------------------------------------------------------------------
-- Our own window: docked against the game's character window, or on its own
-- ---------------------------------------------------------------------------------------------
local function GameChar()
	local cf = rawget(_G, "CharacterFrame")
	if type(cf) ~= "table" or type(cf.HookScript) ~= "function" or type(cf.IsVisible) ~= "function" then return nil end
	return cf
end
Advisor.GameChar = GameChar

-- Whether the game's CharacterFrame is out of sight under someone's window: Daylight UI's character
-- window parks it under a hidden frame (Follow.lua: Follow.parked, Follow.Covers) whatever its
-- version, and any other addon that does the same leaves it under a parent that is not shown. Then
-- opening the game's window opens theirs, and ours can't dock beside it.
local function GameCovered()
	local D = rawget(_G, "DaylightUI")
	local C = type(D) == "table" and rawget(D, "Char") or nil
	local F = type(C) == "table" and C.Follow or nil
	if type(F) == "table" then
		if type(F.Covers) == "function" then
			local ok, on = pcall(F.Covers, F)
			if ok and on == true then return true end
		end
		if F.parked == true and F.given ~= true then return true end
	end
	local cf = GameChar()
	local parent = cf and type(cf.GetParent) == "function" and cf:GetParent() or nil
	return parent ~= nil and parent ~= UIParent and type(parent.IsShown) == "function" and parent:IsShown() ~= true
end
Advisor.GameCovered = GameCovered

-- A controller (Daylight UI's, through Guide.lua's ns.Pad; mouse only without it): the D-pad walks
-- the rows and the items, A picks a row, B closes. (X: Stats for Nerds, or back to the look; Y:
-- Search Auction House, as Y is Search in Upgrades for Sale; LB / RB: the choices for the slot shown.
-- A presses the button or picks the row under the cursor. In Daylight UI's character window that
-- window's own keys stay: its tabs.) The same on our own window and on the page in the game's
-- character window.
local function PadWire(frame, close)
	frame.padFirst = function() return V.frame and V.frame.first or close end
	frame.padKeys = {
		{ key = "X", label = function() return S.math and L["Back"] or L["Stats for Nerds"] end,
		  run = function() Advisor.ToggleMath() end, when = function() return Advisor.MathAvailable() end },
		{ key = "Y", label = L["Search Auction House"],
		  run = function() Advisor.Search() end, when = function() return Advisor.CanSearch() end },
	}
	frame.padTabs = function() return Advisor.ChoiceTabs() end
	frame.padTabsLabel = L["Choices"]
	local P = Pad()
	if P and P.Follow then P.Follow(frame, function() Advisor.Close() end) end
end

-- Whether our own window takes part in Daylight UI's window room (Host.Window's room()): with
-- Window Placement on Snap, as Upgrades for Sale on its own; on Floating it stays where dragged.
function Advisor.InRoom() return ns.Snaps() end

local function BuildPanel()
	if V.panel then return V.panel end
	if type(API.Skin) ~= "function" or type(API.Close) ~= "function" then return nil end
	local p = CreateFrame("Frame", "GloweyGearAdvisor", UIParent)
	p:SetSize(PANEL_W, PANEL_H)
	p:SetFrameStrata("MEDIUM")
	p:SetToplevel(true)
	p:SetClampedToScreen(true)
	p:EnableMouse(true)
	p:SetMovable(true)
	p:RegisterForDrag("LeftButton")
	p:Hide()
	API.Skin(p, { window = true })
	p.close = API.Close(p, function() Advisor.Close() end)
	p.close:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, -8)
	-- (Blizzard Style without Daylight UI: a titled window, the X up in its title bar.)
	if ns.Host and ns.Host.Chrome then ns.Host.Chrome(p, { title = "Glowey's Gear", close = p.close }) end
	p:SetScript("OnDragStart", function(self) self:StartMoving() end)
	p:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		-- (Rule 2: where the player put it.)
		S.moved = true
		HostCall("Moved", self)
	end)
	p:SetScript("OnHide", function() Advisor.PaintSideTab() end)
	PadWire(p, p.close)
	-- Escape, the open and close sounds and fade, and Daylight UI's window room.
	-- (Window Placement: Floating keeps it out of the room, where dragged, as Upgrades for Sale.)
	HostCall("Window", p, { close = function() Advisor.Close() end, room = Advisor.InRoom })
	-- (Daylight UI's global scale, as its own windows take it.)
	HostCall("Scaled", p, { own = 1, docked = function() return false end })
	V.panel = p
	return p
end

-- WHERE OUR OWN WINDOW GOES: only where no character window can hold the advisor (the Gear Advisor
-- Tab switched off, the game's window out of sight under another addon's, or shut in a fight or with
-- the controller UI on, when addon code may not open it). One rule, tried in this order:
--   1. Where the player dragged it, if they did.
--   2. Else the first of these spots that is on the screen and covers no open window: the middle of
--      the screen; flush right of an open window, tops level, the windows taken left to right; flush
--      left of one, the same way (FreeSpot).
--   3. None of them: the middle of the screen.
-- "Open windows" (OpenWindows): the game's panels (GetUIPanel left, center, right, double-wide),
-- Upgrades for Sale (GloweyGearWindow, the /gear window) and every shown window named in
-- UISpecialFrames (the windows Escape closes: most addons' windows), each at least 100 by 100.
-- Looked at again a frame later (Replaced) when a game panel or Upgrades for Sale opens or closes, or
-- the screen's scale changes: not dragged, it moves to rule 2's spot when it now covers a window.
local function Rect(f)
	local l, b, w, h = Num(f, "GetLeft"), Num(f, "GetBottom"), Num(f, "GetWidth"), Num(f, "GetHeight")
	if not (l and b and w and h) or w < 100 or h < 100 then return nil end
	local k = (Num(f, "GetEffectiveScale") or 1) / (Num(UIParent, "GetEffectiveScale") or 1)
	return { l * k, b * k, (l + w) * k, (b + h) * k }
end

local function OpenWindows(skip)
	local out, seen = {}, {}
	local function add(f)
		if type(f) ~= "table" or seen[f] or f == V.panel or f == skip then return end
		seen[f] = true
		if type(f.IsVisible) ~= "function" then return end
		local ok, on = pcall(f.IsVisible, f)
		if not ok or on ~= true then return end
		local r = Rect(f)
		if r then out[#out + 1] = r end
	end
	local get = rawget(_G, "GetUIPanel")
	if type(get) == "function" then
		for _, key in ipairs({ "left", "center", "right", "doublewide" }) do
			local ok, other = pcall(get, key)
			if ok then add(other) end
		end
	end
	add(rawget(_G, "GloweyGearWindow"))
	local list = rawget(_G, "UISpecialFrames")
	if type(list) == "table" then
		for _, name in ipairs(list) do
			if type(name) == "string" then add(rawget(_G, name)) end
		end
	end
	return out
end
Advisor.OpenWindows = OpenWindows

local function Covers(r, list)
	for _, o in ipairs(list) do
		if r[1] < o[3] - 1 and r[3] > o[1] + 1 and r[2] < o[4] - 1 and r[4] > o[2] + 1 then return true end
	end
	return false
end

local function OnScreen(r)
	local sw, sh = Num(UIParent, "GetWidth"), Num(UIParent, "GetHeight")
	if not (sw and sh) then return true end
	return r[1] >= -0.5 and r[2] >= -0.5 and r[3] <= sw + 0.5 and r[4] <= sh + 0.5
end

-- Rule 2: the first free spot, as { left, bottom } in UIParent's units, or nil (rule 3).
local function FreeSpot(p)
	local sw, sh = Num(UIParent, "GetWidth"), Num(UIParent, "GetHeight")
	if not (sw and sh) then return nil end
	local kp = (Num(p, "GetEffectiveScale") or 1) / (Num(UIParent, "GetEffectiveScale") or 1)
	local w, h = PANEL_W * kp, PANEL_H * kp
	local wins = OpenWindows()
	table.sort(wins, function(a, b) return a[1] < b[1] end)
	local spots = { { (sw - w) / 2, (sh - h) / 2 + 40 * kp, middle = true } }
	for _, o in ipairs(wins) do spots[#spots + 1] = { o[3], o[4] - h } end
	for _, o in ipairs(wins) do spots[#spots + 1] = { o[1] - w, o[4] - h } end
	for _, c in ipairs(spots) do
		local r = { c[1], c[2], c[1] + w, c[2] + h }
		if OnScreen(r) and not Covers(r, wins) then return c, kp end
	end
	return nil
end

local function PlaceFree(p)
	p:SetSize(PANEL_W, PANEL_H)
	local c, kp = FreeSpot(p)
	p:ClearAllPoints()
	if not c or c.middle then
		p:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	else
		p:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", c[1] / kp, c[2] / kp)
	end
end
Advisor.PlaceFree = PlaceFree

-- THE GEAR ADVISOR TAB OF THE GAME'S CHARACTER WINDOW (no Daylight UI, its Character module off, or
-- the game's window picked with its swap icon). The owner, 2026-12-08: "replace the character window
-- with a full blizzard ui themed style for gear advisor", as the other side tabs do. The game swaps a
-- tab's page in with CharacterFrame:ShowSubFrame (Camelot\CharacterFrame.lua:106-121: every frame of
-- CHARACTERFRAME_SUBFRAMES hidden but the asked one, characterframeconstants.lua:1) from its mode
-- tab's click (OnModeTabClicked -> ToggleCharacter(tab.frameName, true): :219-230, :3-30). Calling
-- those, or adding our page to that list or our tab to ModeTabs.Tabs, would run the game's panel code
-- (UpdateSize, SetUIPanelAttribute: :248-314) from addon code and taint it. So our page swaps itself:
--   * The page (GloweyGearAdvisorCharPage) is our own frame, a child of CharacterFrame (a plain
--     frame, not protected: shown, hidden and anchored in a fight too), over its whole content area,
--     under the title bar, inside its border, above everything the frame draws there (its panes'
--     divider is frame level 505 and the collapse button 510, CharacterFrame.xml:430-460; the page
--     takes the higher of those and the title bar's level, plus 5), clear of the portrait's corner
--     (62 x 62 at -5, 7: SharedUIPanelTemplates.xml:574-585). Opaque: the game's page under it stays
--     shown, out of sight and out of reach of the mouse. Its back is the character window's own art
--     (atlas UI-Character-Info-General-BG, CharacterFrame.xml:404-412).
--   * While it shows, the title bar says "Gear Advisor" in the game's title font and color (the
--     tabs' own titles are NORMAL_FONT_COLOR: characterframeconstants.lua:13-33): our own text over
--     the game's, whose words are hidden (alpha) and given back as the page hides. The game's lit
--     tab is unlit the same way (its SelectedTexture's alpha; the game's SetChecked shows and hides
--     it, SharedUIPanelTemplates.lua:391-401) and ours is lit.
--   * Our tab (LargeSideTabButtonTemplate, the template CharacterFrameModeSideTabTemplate inherits:
--     CharacterFrame.xml:394-401) under the game's last shown mode tab shows the page. Any mode tab's
--     own click (its OnMouseUp, HookScript), another page of the game's coming up (each subframe's
--     OnShow, HookScript: a key binding or another addon), and the window shutting (OnHide) hide it.
--     Opened again, the window shows the page the game asks for, as with every other tab.
-- Nothing of the game's is called or changed but those alphas: HookScript only, never hooksecurefunc.
-- The page's size follows the window (631 wide, 398 with its details folded: characterframeconstants.
-- lua:4-8): the view lays out side by side, or stacked when narrow (PaintNow).
local PAGE_TOP = 22                         -- under the title bar (20 tall at -1: SharedUIPanelTemplates.xml:600-605)
local PAGE_IN = { l = 3, r = 3, b = 3 }     -- inside the frame's border
local PORTRAIT_R, PORTRAIT_B = 58, 56       -- the portrait's corner: right 57, bottom -55
local PAGE_LIFT = 5                         -- frame levels above the highest the frame draws there

-- Another addon's dressers for the parts made here on the game's character window, from the game's
-- template and art (GloweyGearAPI.OnDress, version 5: Marks.lua). Each is fn(part, kind, ...), pcall'd:
--   "sideTab"  (tab, lastTab, characterFrame)  each time the tab is placed (lastTab: the game's last
--              shown mode tab, or nil). A dresser returning true has placed it; Gear's own anchor is
--              then left out.
--   "page"     (page, characterFrame)           each time the Advisor's page shows.
--   "gameTabs" (characterFrame, unlit)          after the game's mode tabs were unlit (true: our page
--              shows) or lit again (false) by GameLook below.
-- Nothing is called while no dresser is registered: Gear's own look is unchanged.
local dressers = {}
local function Dress(part, kind, ...)
	local placed = false
	for _, fn in ipairs(dressers) do
		local ok, done = pcall(fn, part, kind, ...)
		if ok and done == true then placed = true end
	end
	return placed
end
-- (Registered after the parts were made: the page and tab handed over again at their next use.)
function Advisor.OnDress(fn)
	if type(fn) ~= "function" then return false end
	dressers[#dressers + 1] = fn
	return true
end

local function GameTitle(cf)
	local tc = type(cf) == "table" and cf.TitleContainer or nil
	return type(tc) == "table" and type(tc.TitleText) == "table" and tc.TitleText or nil, tc
end

local function ModeTabs(cf)
	local list = type(cf) == "table" and type(cf.ModeTabs) == "table" and cf.ModeTabs.Tabs or nil
	return type(list) == "table" and list or {}
end

-- The game's words and lit tab hidden while our page shows (on true), given back (false).
local function GameLook(cf, on)
	local a = on and 0 or 1
	local text = GameTitle(cf)
	if text and type(text.SetAlpha) == "function" then pcall(text.SetAlpha, text, a) end
	for _, t in ipairs(ModeTabs(cf)) do
		local sel = type(t) == "table" and t.SelectedTexture or nil
		if type(sel) == "table" and type(sel.SetAlpha) == "function" then pcall(sel.SetAlpha, sel, a) end
	end
	if dressers[1] then Dress(cf, "gameTabs", on and true or false) end
end

local function PageLevel(cf)
	local most = (Num(cf, "GetFrameLevel") or 0) + 510
	local _, tc = GameTitle(cf)
	-- (The level line, "Level 16 Hunter", and the pet's: HIGH strata, level 520, PaperDollFrame.xml:575, :592.)
	local seen = { cf.RightPaneToggleButton or false, tc or false, cf.NineSlice or false,
		rawget(_G, "PaperDollLevelInfo") or false, rawget(_G, "PaperDollPetLevelInfo") or false }
	for _, f in ipairs(seen) do
		local n = Num(f, "GetFrameLevel")
		if n and n > most then most = n end
	end
	return most + PAGE_LIFT
end

-- The game's pages put their lists, scroll bars and side panes in the HIGH strata whatever the window's
-- (ReputationFrame.xml:205, SkillsFrame.xml:123, StatisticsFrame.xml:119, Blizzard_TokenUI.xml:162,
-- CharacterFrame.xml:317): over a page in the window's own strata, whatever its level, and first to the
-- mouse. Ours goes in HIGH too, over them by its level; with the window higher still, in the window's.
local ABOVE_HIGH = { DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true, TOOLTIP = true }
local function PageStrata(cf)
	local ok, strata = pcall(cf.GetFrameStrata, cf)
	local isSecret = rawget(_G, "issecretvalue")
	if not ok or (isSecret and isSecret(strata)) then return "HIGH" end
	return type(strata) == "string" and ABOVE_HIGH[strata] and strata or "HIGH"
end

-- The page over the window's content area, its title over the window's title words.
local function Seat(pg, cf)
	if pg:GetParent() ~= cf then pg:SetParent(cf) end
	pg:ClearAllPoints()
	pg:SetPoint("TOPLEFT", cf, "TOPLEFT", PAGE_IN.l, -PAGE_TOP)
	pg:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -PAGE_IN.r, PAGE_IN.b)
	if not pg.title then return end
	pg.title:ClearAllPoints()
	local text, tc = GameTitle(cf)
	if text then
		pg.title:SetAllPoints(text)
	elseif tc then
		pg.title:SetPoint("CENTER", tc, "CENTER", 0, 0)
	else
		pg.title:SetPoint("TOP", cf, "TOP", 0, -5)
	end
end

local function BuildPage(cf)
	if V.page then
		-- (The one CharacterFrame in the game; made anew only by a test's stand-in.)
		if V.page:GetParent() ~= cf then Seat(V.page, cf) end
		return V.page
	end
	local pg = CreateFrame("Frame", "GloweyGearAdvisorCharPage", cf)
	pg:Hide()
	pg:EnableMouse(true)
	-- (Its back in two parts, the portrait's corner left open: a band right of it, the rest below.)
	local band = PORTRAIT_B - PAGE_TOP
	local function back(level)
		local t = pg:CreateTexture(nil, "BACKGROUND", nil, level)
		return t
	end
	pg.bgBand, pg.bgMain = back(-8), back(-8)
	pg.artBand, pg.artMain = back(-7), back(-7)
	pg.bgBand:SetPoint("TOPLEFT", pg, "TOPLEFT", PORTRAIT_R - PAGE_IN.l, 0)
	pg.bgBand:SetPoint("BOTTOMRIGHT", pg, "TOPRIGHT", 0, -band)
	pg.bgMain:SetPoint("TOPLEFT", pg, "TOPLEFT", 0, -band)
	pg.bgMain:SetPoint("BOTTOMRIGHT", pg, "BOTTOMRIGHT", 0, 0)
	pg.artBand:SetAllPoints(pg.bgBand)
	pg.artMain:SetAllPoints(pg.bgMain)
	for _, t in ipairs({ pg.bgBand, pg.bgMain }) do t:SetColorTexture(0.05, 0.05, 0.05, 1) end
	for _, t in ipairs({ pg.artBand, pg.artMain }) do
		if not (type(t.SetAtlas) == "function" and pcall(t.SetAtlas, t, "UI-Character-Info-General-BG")) then t:Hide() end
	end
	-- (The title: our words in the game's title font where its words are.)
	pg.title = pg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	pg.title:SetText(L["Gear Advisor"])
	Seat(pg, cf)
	local nc = rawget(_G, "NORMAL_FONT_COLOR")
	if type(nc) == "table" and type(nc.r) == "number" then pg.title:SetTextColor(nc.r, nc.g, nc.b) end
	pg:SetScript("OnShow", function(self)
		local c = GameChar()
		if c then
			pcall(self.SetFrameStrata, self, PageStrata(c))
			pcall(self.SetFrameLevel, self, PageLevel(c))
			GameLook(c, true)
			if dressers[1] then Dress(self, "page", c) end
		end
		Advisor.PaintSideTab()
	end)
	pg:SetScript("OnHide", function()
		local c = GameChar()
		if c then GameLook(c, false) end
		Advisor.PaintSideTab()
	end)
	PadWire(pg, nil)
	V.page = pg
	return pg
end
Advisor.BuildPage = BuildPage

local HookModeTabs, HookPanels
-- The advisor on the page in the game's character window (it is open); false when it can't be.
local function ShowPage()
	local cf = GameChar()
	if not cf then return false end
	local pg = BuildPage(cf)
	if not pg then return false end
	if V.panel and V.panel:IsShown() then
		if not HostCall("Close", V.panel) then V.panel:Hide() end
	end
	HookModeTabs(cf)
	S.mode = "game"
	-- (The view fills the page below the portrait's corner.)
	Hold(pg, { l = 0, r = 0, t = PORTRAIT_B - PAGE_TOP, b = 0 })
	pg:Show()
	Advisor.PaintSideTab()
	Advisor.Dirty(true)
	return true
end
Advisor.ShowPage = ShowPage

local function HidePage()
	if V.page and V.page:IsShown() then V.page:Hide() end
end

-- Our own window (rule 1-3 above).
local function ShowPanel()
	local p = BuildPanel()
	if not p then return false end
	HookPanels()
	HidePage()
	S.mode = "free"
	if not p:IsShown() and not S.moved then PlaceFree(p) end
	Hold(p)
	if not HostCall("Open", p) then p:Show() end
	Advisor.PaintSideTab()
	Advisor.Dirty(true)
	return true
end

local panelWatch = CreateFrame("Frame")

-- The game placed its panels again (one opened or closed, the screen changed): our own window, not
-- dragged, out from over a window that opened under it, a frame later (once the game placed them).
local function Replaced()
	if S.replaceSoon then return end
	S.replaceSoon = true
	C_Timer.After(0, function()
		S.replaceSoon = false
		local p = V.panel
		if not (p and p:IsShown()) or S.mode ~= "free" or S.moved then return end
		local r = Rect(p)
		if r and Covers(r, OpenWindows()) then PlaceFree(p) end
	end)
end
Advisor.Replaced = Replaced

function Advisor.Close()
	local p = V.panel
	if p and p:IsShown() and not HostCall("Close", p) then p:Hide() end
	HidePage()
	Advisor.PaintSideTab()
end

-- The side tab on the game's character window: shown while that window is (and the option is on),
-- under the game's last shown mode tab, lit while our page is up.
function Advisor.PaintSideTab()
	local tab, cf = V.sideTab, GameChar()
	if not tab then return end
	local on = cf ~= nil and cf:IsVisible() == true and Advisor.TabWanted() and not DuiChar()
	if not on then
		tab:Hide()
		return
	end
	local last
	for _, t in ipairs(ModeTabs(cf)) do
		if type(t) == "table" and t.IsShown and t:IsShown() then last = t end
	end
	tab:SetScale((Num(cf, "GetEffectiveScale") or 1) / (Num(UIParent, "GetEffectiveScale") or 1))
	if not (dressers[1] and Dress(tab, "sideTab", last, cf)) then
		tab:ClearAllPoints()
		if last then
			tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2)
		else
			tab:SetPoint("TOPLEFT", cf, "TOPRIGHT", 0, -30)
		end
	end
	-- (The strata can be secret on this client: a plain one, else MEDIUM.)
	local ok, strata = pcall(cf.GetFrameStrata, cf)
	local isSecret = rawget(_G, "issecretvalue")
	if not ok or type(strata) ~= "string" or (isSecret and isSecret(strata)) then strata = "MEDIUM" end
	tab:SetFrameStrata(strata)
	tab:SetFrameLevel((Num(cf, "GetFrameLevel") or 0) + 10)
	local open = V.page ~= nil and V.page:IsShown() == true
	if tab.SetChecked then pcall(tab.SetChecked, tab, open) end
	tab:Show()
end

-- (As the game's tabs do: the page shown, and clicking the tab of the page shown changes nothing.)
local function SideTabClick()
	if V.page and V.page:IsShown() then return end
	ShowPage()
end
Advisor.SideTabClick = SideTabClick

-- (A protected frame takes no script hook in a fight; it is hooked once the fight is over.)
local function Locked(f)
	if not Game.InCombat() then return false end
	if type(f.IsProtected) ~= "function" then return true end
	local ok, p, explicit = pcall(f.IsProtected, f)
	if not ok then return true end
	local isSecret = rawget(_G, "issecretvalue")
	if isSecret and (isSecret(p) or isSecret(explicit)) then return true end
	return p == true or explicit == true
end

-- The game's mode tabs come and go (the Statistics tab shows as its addon loads, the PvP tab as a
-- rank comes: Blizzard_Statistics\Camelot\StatisticsFrame.lua:93-94, Blizzard_UIPanels_Game\
-- Camelot\PVPRankFrame.lua:31-32, each then laid out again by CharacterFrameMixin:UpdateTabLayout,
-- CharacterFrame.lua:185-203, which anchors only the shown ones, each under the one before). Each
-- tab's own OnShow / OnHide (HookScript, once each) puts ours under the last shown one again: it is
-- anchored to that tab, so the layout that follows moves it along. Its OnMouseUp (the game's own
-- click: SidePanelTabButtonMixin:OnMouseUp, SharedUIPanelTemplates.lua:361-371) hides our page, and
-- each of the game's pages (CHARACTERFRAME_SUBFRAMES) coming up hides it too (OnShow).
local tabHooked = setmetatable({}, { __mode = "k" })
local laterHooks = false
local function PaintTabSoon() pcall(Advisor.PaintSideTab) end
local function TabUp(self, button, inside)
	if button ~= "LeftButton" then return end
	if inside == false then return end
	if inside == nil and type(self.IsMouseOver) == "function" and self:IsMouseOver() ~= true then return end
	HidePage()
end
local function HookOnce(f, scripts)
	if type(f) ~= "table" or tabHooked[f] or type(f.HookScript) ~= "function" then return end
	if Locked(f) then
		laterHooks = true
		return
	end
	tabHooked[f] = true
	for script, fn in pairs(scripts) do pcall(f.HookScript, f, script, fn) end
end
function HookModeTabs(cf)
	for _, t in ipairs(ModeTabs(cf)) do
		HookOnce(t, { OnShow = PaintTabSoon, OnHide = PaintTabSoon, OnMouseUp = TabUp })
	end
	local subs = rawget(_G, "CHARACTERFRAME_SUBFRAMES")
	for _, name in ipairs(type(subs) == "table" and subs or {}) do
		local f = type(name) == "string" and rawget(_G, name) or nil
		HookOnce(f, { OnShow = HidePage })
	end
end

-- The game's other panels (UIPanelWindows: UIParentPanelManager.lua:79-97 SetFrameAttributes, every
-- panel the game lays out beside another). Each opens through SetUIPanel, which shows it once the
-- panels are placed (UIParentPanelManager.lua:434-500, frame:Show() after UpdateUIPanelPositions):
-- its own OnShow / OnHide (HookScript, once each) is heard after the game placed it, and Replaced
-- looks a frame later whether our own window now covers it. Load-on-demand panels are hooked as
-- their addon loads (ADDON_LOADED); a protected one once the fight is over.
local panelHooked = setmetatable({}, { __mode = "k" })
function HookPanels()
	-- (Upgrades for Sale, the /gear window: opening or closing it is looked at too.)
	local gw = rawget(_G, "GloweyGearWindow")
	if type(gw) == "table" and not panelHooked[gw] and type(gw.HookScript) == "function" then
		panelHooked[gw] = true
		pcall(gw.HookScript, gw, "OnShow", Replaced)
		pcall(gw.HookScript, gw, "OnHide", Replaced)
	end
	local list = rawget(_G, "UIPanelWindows")
	if type(list) ~= "table" then return end
	for name in pairs(list) do
		local f = type(name) == "string" and rawget(_G, name) or nil
		if type(f) == "table" and f ~= V.panel and not panelHooked[f] and type(f.HookScript) == "function" then
			if Locked(f) then
				laterHooks = true
			else
				panelHooked[f] = true
				pcall(f.HookScript, f, "OnShow", Replaced)
				pcall(f.HookScript, f, "OnHide", Replaced)
			end
		end
	end
end

panelWatch:SetScript("OnEvent", function(self, event)
	if event == "ADDON_LOADED" then
		HookPanels()
		HookModeTabs(GameChar())
	elseif event == "PLAYER_REGEN_ENABLED" then
		self:UnregisterEvent("PLAYER_REGEN_ENABLED")
		laterHooks = false
		HookPanels()
		HookModeTabs(GameChar())
	else
		-- (UI_SCALE_CHANGED, DISPLAY_SIZE_CHANGED: the game lays its panels out again.)
		Replaced()
	end
	if laterHooks then pcall(self.RegisterEvent, self, "PLAYER_REGEN_ENABLED") end
end)

-- Our tab on the game's window and the scripts that follow it; true when it is there.
function Advisor.AttachGame()
	if V.sideTab then return true end
	local cf = GameChar()
	if not cf then return false end
	local ok, tab = pcall(CreateFrame, "Frame", "GloweyGearAdvisorSideTab", UIParent, "LargeSideTabButtonTemplate")
	if ok and tab and type(tab.SetCustomOnMouseUpHandler) == "function" and type(tab.Icon) == "table" then
		tab.tooltipText = L["Gear Advisor"]
		tab.Icon:SetTexture(ICON)
		if type(tab.SetFillToInterior) == "function" then pcall(tab.SetFillToInterior, tab, true) end
		tab:SetCustomOnMouseUpHandler(function(_, button, inside)
			if button == "LeftButton" and inside then SideTabClick() end
		end)
	else
		-- (A client without the template: a plain square button with the same icon and tooltip.)
		tab = CreateFrame("Button", "GloweyGearAdvisorSideTab", UIParent)
		tab:SetSize(44, 44)
		tab.Icon = tab:CreateTexture(nil, "ARTWORK")
		tab.Icon:SetAllPoints(tab)
		tab.Icon:SetTexture(ICON)
		tab:SetScript("OnClick", SideTabClick)
		tab:SetScript("OnEnter", function(self)
			if HostCall("Tip", self, L["Gear Advisor"], nil, nil, "ANCHOR_RIGHT") then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(L["Gear Advisor"])
			GameTooltip:Show()
		end)
		tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	tab:Hide()
	V.sideTab = tab
	cf:HookScript("OnShow", function() Advisor.GameShown() end)
	cf:HookScript("OnHide", function() Advisor.GameHidden() end)
	HookModeTabs(cf)
	HookPanels()
	pcall(panelWatch.RegisterEvent, panelWatch, "ADDON_LOADED")
	pcall(panelWatch.RegisterEvent, panelWatch, "UI_SCALE_CHANGED")
	pcall(panelWatch.RegisterEvent, panelWatch, "DISPLAY_SIZE_CHANGED")
	if cf:IsVisible() then Advisor.GameShown() end
	return true
end

-- The game's character window came on screen: our tab with it, and our page if the window was opened
-- for it (Advisor.Open).
function Advisor.GameShown()
	HookModeTabs(GameChar())
	Advisor.PaintSideTab()
	if S.openOnGame and Advisor.TabWanted() and not DuiChar() and not GameCovered() then
		S.openOnGame = false
		ShowPage()
	end
end
-- (Shut: the page with it. Opened again, the window shows the page the game asks for.)
function Advisor.GameHidden()
	if V.sideTab then V.sideTab:Hide() end
	HidePage()
end

-- Whether the game's controller UI is on (opening the game's window from addon code then taints it).
local function GamepadUI()
	local IU = rawget(_G, "InputUtil")
	if type(IU) ~= "table" or type(IU.IsGamepadUIEnabled) ~= "function" then return false end
	local ok, on = pcall(IU.IsGamepadUIEnabled)
	return ok and on == true
end

-- Where the advisor opens now: "dui" (a tab in Daylight UI's character window), "game" (beside the
-- game's) or "free" (our own window on its own: also when the game's window is out of sight under
-- a Daylight UI too old or changed to take our tab).
function Advisor.Mode()
	if not Advisor.TabWanted() then return "free" end
	if Advisor.AttachDui() then return "dui" end
	if GameCovered() then return "free" end
	if Advisor.AttachGame() then return "game" end
	return "free"
end

-- (The game's window shown already, out of sight or closing: ToggleCharacter would shut it.)
local function GameShownNow()
	local cf = GameChar()
	return cf ~= nil and type(cf.IsShown) == "function" and cf:IsShown() == true
end

-- Our page shown as Daylight UI's character window opens next (its Window.Open, a frame after the
-- game's window opens: Follow.Tick), once: a one-shot flag on a hook put in once, let go after half
-- a second if the window never opened. False when there is no Window.Open to follow.
local function OpenSoon(C)
	local Wn = C.Window
	if S.openHooked ~= Wn then
		if not DuiHook(Wn, "Open", function()
			if not S.openPage then return end
			S.openPage = nil
			pcall(Wn.ShowPage, Advisor.PAGE)
		end) then return false end
		S.openHooked = Wn
	end
	S.openPage = true
	S.openAsk = (S.openAsk or 0) + 1
	local ask = S.openAsk
	C_Timer.After(0.5, function() if S.openAsk == ask then S.openPage = nil end end)
	return true
end

-- The character window on the Gear Advisor tab. pick (optional) = { group, key, set }: that item is
-- selected. True when it opened.
function Advisor.Open(pick)
	-- (Opened with no pick after one that was missing: the first pick again.)
	if type(pick) == "table" then S.want = pick elseif S.sel == Advisor.MISSING then S.sel = nil end
	local mode = Advisor.Mode()
	if mode == "dui" then
		local C = S.dui
		local pad, fight = GamepadUI(), Game.InCombat()
		local ok = pcall(function()
			PageEntry(C)
			if C.Window.IsOpen() then
				C.Window.ShowPage(Advisor.PAGE)
			elseif fight then
				-- (In a fight the game refuses to open its window from addon code: Daylight UI's opens
				-- now and the game's after the fight, Follow.ToggleInFight, which calls ToggleCharacter
				-- then; with the controller UI on that taints the game's gamepad code, so our own
				-- window instead. Our page as Daylight UI's opens: OpenSoon.)
				if pad or type(C.Follow.ToggleInFight) ~= "function" then error("no") end
				local hooked = OpenSoon(C)
				if not C.Follow.ToggleInFight() then
					S.openPage = nil
					error("no")
				end
				if not hooked then
					C_Timer.After(0.1, function()
						if C.Window.IsOpen() then pcall(C.Window.ShowPage, Advisor.PAGE) end
					end)
				end
			elseif not pad and type(ToggleCharacter) == "function" and C.Follow.Ready() and not GameShownNow() and OpenSoon(C) then
				-- (With a mouse: the game's window opened as the game opens it, ToggleCharacter as
				-- Follow.Select calls it, so Escape and the character key close it as always; Daylight
				-- UI's window follows it a frame later, and our page with it.)
				ToggleCharacter("PaperDollFrame")
				if C.Window.IsOpen() and S.openPage then
					S.openPage = nil
					C.Window.ShowPage(Advisor.PAGE)
				end
			elseif not (C.Follow.Ready() and C.Follow.OpenAlone(Advisor.PAGE)) then
				-- (The controller UI: Daylight UI's window alone, the game's left shut, as Daylight UI
				-- does itself for the controller.)
				error("no")
			end
		end)
		if ok then
			if S.mode == "dui" and Advisor.Wants() then Advisor.Dirty(true) end
			return true
		end
		S.openPage = nil
		return ShowPanel()
	end
	if mode == "game" then
		-- (Open: our page in it at once, in a fight too. Shut: the game opens it as its key does, out
		-- of a fight and without the controller UI, and its OnShow puts our page up: GameShown.)
		local cf = GameChar()
		if cf:IsVisible() then
			if V.page and V.page:IsShown() then
				Advisor.Dirty(true)
				return true
			end
			return ShowPage() or ShowPanel()
		end
		if not Game.InCombat() and not GamepadUI() and type(ToggleCharacter) == "function" then
			S.openOnGame = true
			pcall(ToggleCharacter, "PaperDollFrame")
			S.openOnGame = false
			if cf:IsVisible() then
				if V.page and V.page:IsShown() then return true end
				return ShowPage() or ShowPanel()
			end
		end
		return ShowPanel()
	end
	return ShowPanel()
end

-- A setting of ours: the tab comes or goes (Daylight UI lays its tabs out again; a page that is no
-- longer wanted goes back to Character), and what is shown follows.
local function TabChanged()
	local C = S.dui
	if C and S.duiWindow then
		pcall(function()
			C.Window.LayoutTabs()
			if not Advisor.TabWanted() and C.window.current == Advisor.PAGE then C.Window.ShowPage("character") end
		end)
	end
	if not Advisor.TabWanted() and S.mode == "game" then Advisor.Close() end
	Advisor.PaintSideTab()
end
ns.On("Setting", function(path)
	if path == "advisorTab" or path == "enabled" then TabChanged() end
	-- (Window Placement switched: its own window joins or leaves Daylight UI's window room now.)
	if path == "winPlace" and V.panel and V.panel:IsShown() then HostCall("Moved", V.panel) end
	Advisor.Dirty()
end)

-- At login, the tab goes in wherever the character window is; again a frame after Daylight UI's
-- character window is switched on or off (its swap icon, its options), which builds or lets go of it.
-- In a fight Daylight UI trades the two windows only after it (Win.Swap's Apply waits for the fight
-- to end, then Follow.Release or Follow.Reclaim): a hook on those two (put in once) and, for a
-- Daylight UI without them, once more as the fight ends (PLAYER_REGEN_ENABLED, heard only then).
local Attach
local function AttachSoon() C_Timer.After(0, function() pcall(Attach) end) end
local function HookFollow()
	local D = rawget(_G, "DaylightUI")
	local C = type(D) == "table" and rawget(D, "Char") or nil
	local F = type(C) == "table" and C.Follow or nil
	if type(F) ~= "table" or S.followHooked == F then return end
	S.followHooked = F
	for _, name in ipairs({ "Release", "Reclaim" }) do DuiHook(F, name, AttachSoon) end
end
function Attach()
	HookFollow()
	if not Advisor.AttachDui() then Advisor.AttachGame() end
	Advisor.PaintSideTab()
end
local fightEnd
local function AttachAfterFight()
	if not fightEnd then
		fightEnd = CreateFrame("Frame")
		fightEnd:SetScript("OnEvent", function(self)
			self:UnregisterEvent("PLAYER_REGEN_ENABLED")
			AttachSoon()
		end)
	end
	fightEnd:RegisterEvent("PLAYER_REGEN_ENABLED")
end
ns.me.On("Login", function()
	local ok, err = pcall(Attach)
	if not ok then geterrorhandler()(err) end
end)
pcall(ns.me.On, "SettingChanged", function(scope, path)
	if scope == "Character" and path == "enabled" then
		AttachSoon()
		if Game.InCombat() then AttachAfterFight() end
	end
end)
pcall(ns.me.On, "StyleChanged", function() Advisor.Dirty() end)
