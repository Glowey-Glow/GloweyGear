-- Glowey's Gear: what a candidate item would replace, and how much better it is.
--
--   Compare.Context(who, worn, carried, opts) -> ctx
--        who     = { class, level, weights }            (Spec.Current() gives exactly this)
--        worn    = { [slot] = link }                     slots 1 to 18
--        carried = { link, link, ... }                   what is in the bags
--        opts    = { bestArmor = bool, includePoor = bool, bought = { key, ... } }
--                  includePoor: Include Poor Items (off: a carried Poor item is not an option,
--                  and a verdict on one says out.poor)
--                  bought: items bought at the Auction House and not owned yet (in the mailbox):
--                  counted as carried; ctx.bought = { [key] = true } of those, and
--                  ctx.arrived = { key, ... } of those already worn or in the bags (drop them)
--        ctx.pending = how many owned links the game had not loaded yet (build it again later)
--        ctx.waiting = those links
--        ctx.typical = what a worn piece is worth on average (see THE PERCENT below)
--        ctx.dual    = the character can hold a weapon in the off hand
--   Compare.FromGame(who, opts)               -> ctx    (worn and carried read through ns.Game)
--        ctx.print   = Compare.OwnedPrint() as it read when the context was built
--   Compare.OwnedPrint()                      -> a string naming every worn and carried piece
--                                                of gear: the same string, the same context
--   Compare.Arrived(ctx)                      -> true when an owned link ctx was waiting for
--                                                reads now
--   Compare.Evaluate(rec, ctx, opts, out)     -> out
--        opts = { exclude = key }   leave every carried copy of this item out of what is owned:
--                                   for a verdict on an item that is itself in the bags (one of
--                                   five is worth what a single one is, never "no better" than
--                                   its own copies); a worn copy still counts
--               { wornOnly = true } compare with what is worn, ignoring the bags
--        out  = { usable, reason, atLevel, group, slot, score, base, gain, pct, far, empty,
--                 replaces (a record or nil), twoHand, offHand,
--                 needLine, needRank, needName (reason "profession": the skill line it asks
--                 for, the rank, the profession's name or nil),
--                 trainLevel (reason "skill": the level the skill can first be trained at,
--                 when above the character's; Score.TrainLevel), trainSub (reason "skill":
--                 the weapon subclass, for Trainers.City),
--                 poor (a Poor-quality item while Include Poor Items is off: never suggested;
--                 the tooltip row still compares it, but no list, chat line or bag mark offers it) }
--   Compare.Pieces(rec, ctx, v, opts)         -> ins, outs: the pieces Evaluate weighed (what
--                                                goes on, what comes off), for the Gear Advisor
--   Compare.HandPieces(ctx)                   -> the hands held today, as outs (a weapon pair)
--   Compare.GROUPS                            -> the slot groups in display order
--   Compare.FAR                               -> the percent above which "far" is set
--
-- THE RULE. The item to beat is the best the character already has for that place, worn or in
-- the bags, so the plugin never suggests buying something worse than what is already owned.
-- Carried items count only when the character can wear them now.
--
--   One-slot places (head, chest, ...): gain = candidate - best owned.
--   Rings and trinkets (two slots): the candidate takes the place of the weaker of the best two
--     owned, so gain = candidate - second best owned (an empty second slot counts as 0).
--     A unique-equipped candidate the character already has among those two can only replace
--     its own copy: gain = candidate - that copy.
--   Weapons. The hands are judged as a set. The set the character can make today is worth
--         W = the larger of (best two-hander) and (best main hand + best off hand),
--     where the pair is two different items. The candidate is tried in the hand it can go in
--     and the new set compared with W:
--         a two-hander:            new set = candidate
--         in the main hand:        new set = candidate + best owned off hand
--         in the off hand:         new set = best owned main hand + candidate
--     A one-hand weapon (INVTYPE_WEAPON) goes in the main hand; for a character who can dual
--     wield it is tried in BOTH hands and the better answer stands (in the off hand its damage
--     counts with the off-hand weight, OH_DPS, in place of MH_DPS). Owned one-handers likewise
--     count as possible off hands for a dual wielder. Shields and held items only ever go in
--     the off hand. The verdict's group says which hand won ("MAINHAND" or "OFFHAND").
--     A unique-equipped candidate is never set beside an owned copy of itself: the partner
--     is then the best owned item for the other hand that is another item.
--     Pairs across the Auction House (a main hand and an off hand that are only an upgrade
--     when bought together) are Rank.Set's work; Compare.SetValue and Compare.PairScore give
--     it the numbers. The ranged slot is a one-slot place of its own.
--
-- THE HIT CAP (stage 2). Hit beyond what is needed never to miss is worth nothing, so it is
-- not scored. The figures are the client's own, from the text of its Hit Chance tooltip
-- (CR_DEFAULT_HIT_CAP_TOOLTIP and CR_ROGUE_HIT_CAP_TOOLTIP in the GlobalStrings database, file
-- 1394440, read with Tools\client_facts.py's reader): against raid bosses 8% melee and ranged,
-- 17% spells, 27% dual wielding; against targets of the character's own level 5%, 4% and 24%.
-- The second reference is the client's Lua: FX Blizzard_UIPanels_Game\Camelot\
-- PaperDollFrameStats.lua:460-461 has 5.0 and 4.0 at the same level and 17.0 for spells three
-- levels up (its 9.0 for melee three levels up is in a table that function never reads: the
-- tooltip's 8% stands).
--   * Which cap: at level 60 the raid boss figures (the level 60 weights are made for raids);
--     below 60 the same-level figures. The leveling brackets of the weights already make a
--     point of hit worth less; the cap is about HOW MUCH hit counts, so the two do not clash.
--   * THREE KINDS OF ATTACK, each with its own cap and its own total. The weights have two
--     hit stats: HIT (melee and ranged) and SPELL_HIT. For a hunter HIT is ranged hit (the
--     ranged share of who.hitMod, 8% / 5%, and never a dual wield figure: ranged attacks do
--     not dual wield); for every other class it is melee hit. Which of them matter is the
--     weights' business: a stat with no weight is not looked at.
--   * DUAL WIELDING (an off-hand WEAPON is held, melee only). The tooltip's 27% (24%) is for
--     NORMAL swings; special attacks never miss from 8% (5%) on. The client names the two
--     kinds itself (STAT_HIT_NORMAL_ATTACKS "Normal Attacks", STAT_HIT_SPECIAL_ATTACKS
--     "Special Attacks", same database), and its rogue tooltip lists "8.00% Melee/Ranged"
--     beside "27.00% Dual Wielding": those are the two references for the rule. So up to 8%
--     hit counts in full, and from there to 27% it counts for Compare.DUAL_SHARE of its
--     weight: the share of a dual wielder's damage that normal swings do. That share is OUR
--     OWN ESTIMATE, one half, for every class: the weights' upstream presets hold a single
--     hit weight and no value for hit past the cap (Tools\data\upstream.json: only
--     StatHitRating), and no table of damage shares ships. Past 27% hit counts for nothing.
--   * What the character has: the hit on every worn item (from their links) plus who.hitMod =
--     { melee, spell }, the part that does not come from ratings (talents, mostly), which
--     Core.lua reads out of a fight and keeps (see there). No call is made in a fight.
--   * THE OUTFIT IS VALUED AS A WHOLE. A verdict compares two outfits: the one the character
--     can make today (the best owned piece or pieces in the place in question) and the one
--     with the candidate in. Each is worth the plain scores of the pieces with their hit
--     taken out, plus what the outfit's TOTAL hit is worth under the caps that outfit has
--     (a two-hander in place of two weapons ends dual wielding, and the other way round). So
--     one item, a pair and a two-hander are all measured the same way, and an item identical
--     to the one it replaces gains exactly nothing.
--     out.score and out.base are the candidate's and the replaced piece's worth in that
--     outfit (each measured from the outfit with the place left empty), so gain = score - base.
--   * Limits: a buff that gives hit at the moment Core.lua reads the game counts as the
--     character's own until the next read; hit from an enchant on a worn item (a scope) and
--     from set bonuses is not on a link and is not counted; talents that lower one spell
--     school's resist chance are likely not in the spell figure the game gives.
--
-- THE PERCENT. gain is in score points and is what ranking uses. The percent is only for
-- reading, and a bare gain / base misleads when the replaced item is worth next to nothing to
-- the spec: a +15 Strength neck over a +5 health neck is "+19900%". So:
--   * pct = gain / max(base, floor) x 100, where floor = half of ctx.typical, and ctx.typical is
--     the average score of the worn pieces that score anything. A replaced item is never
--     counted as worth less than half a typical piece of the character's own gear, so the
--     percent answers "how much better than a piece like the ones I wear" when the baseline is
--     tiny. With a normal baseline the floor does nothing.
--   * Above Compare.FAR (200) the number stops meaning anything a player can use: `far` is set
--     and the surfaces say "far better" in words instead of a figure.
--   * pct is nil only when there is nothing to measure against at all (nothing worn scores, so
--     there is no typical piece). `empty` is true only when nothing is replaced: a slot that
--     holds an item that scores 0 is not empty.

local _, ns = ...

local Compare = {}
ns.Compare = Compare

Compare.FAR = 200

-- equip location -> group. The game's slot numbers (INVSLOT_*, FX Blizzard_FrameXMLBase\
-- Constants.lua:136-153): 1 head, 2 neck, 3 shoulder, 5 chest, 6 waist, 7 legs, 8 feet, 9 wrist,
-- 10 hands, 11-12 fingers, 13-14 trinkets, 15 back, 16 main hand, 17 off hand, 18 ranged.
local GROUP_OF = {
	INVTYPE_HEAD = "HEAD", INVTYPE_NECK = "NECK", INVTYPE_SHOULDER = "SHOULDER",
	INVTYPE_CLOAK = "BACK", INVTYPE_CHEST = "CHEST", INVTYPE_ROBE = "CHEST",
	INVTYPE_WRIST = "WRIST", INVTYPE_HAND = "HANDS", INVTYPE_WAIST = "WAIST",
	INVTYPE_LEGS = "LEGS", INVTYPE_FEET = "FEET",
	INVTYPE_FINGER = "FINGER", INVTYPE_TRINKET = "TRINKET",
	INVTYPE_WEAPON = "MAINHAND", INVTYPE_WEAPONMAINHAND = "MAINHAND",
	INVTYPE_2HWEAPON = "TWOHAND",
	INVTYPE_WEAPONOFFHAND = "OFFHAND", INVTYPE_SHIELD = "OFFHAND", INVTYPE_HOLDABLE = "OFFHAND",
	INVTYPE_RANGED = "RANGED", INVTYPE_RANGEDRIGHT = "RANGED", INVTYPE_THROWN = "RANGED",
	INVTYPE_RELIC = "RANGED",
}
Compare.GROUP_OF = GROUP_OF

-- The groups a list shows, in order. A two-hander is listed with the main hand.
Compare.GROUPS = { "HEAD", "NECK", "SHOULDER", "BACK", "CHEST", "WRIST", "HANDS", "WAIST", "LEGS",
	"FEET", "FINGER", "TRINKET", "MAINHAND", "OFFHAND", "RANGED" }

-- group -> the slot (or first slot) it fills, for the window's slot name and icon.
Compare.SLOT_OF = { HEAD = 1, NECK = 2, SHOULDER = 3, BACK = 15, CHEST = 5, WRIST = 9, HANDS = 10,
	WAIST = 6, LEGS = 7, FEET = 8, FINGER = 11, TRINKET = 13, MAINHAND = 16, TWOHAND = 16,
	OFFHAND = 17, RANGED = 18 }

-- Hit needed never to miss, against raid bosses and against targets of the character's own
-- level: HIT for melee special attacks and for ranged attacks, DUAL for a dual wielder's
-- normal swings, SPELL_HIT for spells (see THE HIT CAP in the header for where they are from).
Compare.HIT_CAP = { boss = { HIT = 8, SPELL_HIT = 17, DUAL = 27 }, level = { HIT = 5, SPELL_HIT = 4, DUAL = 24 } }
Compare.TOP_LEVEL = 60
-- What a percent of hit between HIT and DUAL is worth to a dual wielder, as a share of the
-- weight: our own estimate of the part of the damage that normal swings do (see the header).
Compare.DUAL_SHARE = 0.5

-- The caps for a character's level: { HIT = , SPELL_HIT = , DUAL = }.
function Compare.HitCap(level)
	local row = (level or 1) >= Compare.TOP_LEVEL and Compare.HIT_CAP.boss or Compare.HIT_CAP.level
	return { HIT = row.HIT, SPELL_HIT = row.SPELL_HIT, DUAL = row.DUAL }
end

local PAIR = { FINGER = true, TRINKET = true }
local WEAPONS = { MAINHAND = true, TWOHAND = true, OFFHAND = true }
local ONE_HAND = "INVTYPE_WEAPON"
local POOR = 0   -- Enum.ItemQuality.Poor (ItemQualitiesDocumentation.lua, build 71309)

-- A one-hand weapon's score when it is held in the off hand: the same stats, with its damage
-- per second (and its speed against the usual for its type, Score.SpeedWorth) counted by the
-- off-hand weights instead of the main-hand ones.
local function offScore(rec, weights, mainScore)
	local s = rec.stats
	local dps = s.MH_DPS or 0
	local off = dps * (weights.OH_DPS or 0)
	local p, slow = weights.OH_SPEED, s.MH_SLOW
	if p and p ~= 0 and slow then off = off + dps * (weights.OH_DPS or 0) * p / 100 * -slow end
	return mainScore - dps * (weights.MH_DPS or 0) - ns.Score.SpeedWorth(s, weights, "MH") + off
end

-- What an outfit's total hit is worth: `hit` percent of melee or ranged hit and `spell`
-- percent of spell hit, `dual` when it dual wields (melee only).
local function hitValue(ctx, hit, spell, dual)
	local cap, w = ctx.hit.cap, ctx.weights
	local v = 0
	local wh, ws = w.HIT or 0, w.SPELL_HIT or 0
	if wh > 0 and hit > 0 then
		v = (hit < cap.HIT and hit or cap.HIT) * wh
		if dual and hit > cap.HIT then
			v = v + ((hit < cap.DUAL and hit or cap.DUAL) - cap.HIT) * wh * Compare.DUAL_SHARE
		end
	end
	if ws > 0 and spell > 0 then v = v + (spell < cap.SPELL_HIT and spell or cap.SPELL_HIT) * ws end
	return v
end
Compare.HitValue = hitValue

-- Whether holding `rec` in the off hand makes the character dual wield, for melee hit.
local function isDual(ctx, rec)
	local h = ctx.hit
	return h ~= nil and rec ~= nil and rec.classID == 2 and not h.ranged
end

-- What the pieces r1 and r2 (plain scores s1 and s2; any may be nil) are worth in the outfit
-- once the worn pieces l1 and l2 (either may be nil) are off and they are on: their scores
-- without their hit, plus what the whole outfit's hit is then worth. `dual`: the outfit dual
-- wields. With no pieces it is what the rest of the outfit's hit is worth with the place empty.
local function outfit(ctx, l1, l2, dual, r1, s1, r2, s2)
	local sum = (r1 and s1 or 0) + (r2 and s2 or 0)
	local h = ctx.hit
	if not h then return sum end
	local w = ctx.weights
	local wh, ws = w.HIT or 0, w.SPELL_HIT or 0
	local hit, spell = h.have.HIT, h.have.SPELL_HIT
	if l1 then hit, spell = hit - (l1.stats.HIT or 0), spell - (l1.stats.SPELL_HIT or 0) end
	if l2 and l2 ~= l1 then hit, spell = hit - (l2.stats.HIT or 0), spell - (l2.stats.SPELL_HIT or 0) end
	if r1 then
		local a, b = r1.stats.HIT or 0, r1.stats.SPELL_HIT or 0
		hit, spell, sum = hit + a, spell + b, sum - a * wh - b * ws
	end
	if r2 then
		local a, b = r2.stats.HIT or 0, r2.stats.SPELL_HIT or 0
		hit, spell, sum = hit + a, spell + b, sum - a * wh - b * ws
	end
	return sum + hitValue(ctx, hit, spell, dual)
end

-- The worn record(s) of a group's place.
local function wornOf(ctx, group)
	local w = ctx.wornRec
	if WEAPONS[group] then return w[16], w[17] end
	if group == "FINGER" then return w[11], w[12] end
	if group == "TRINKET" then return w[13], w[14] end
	return w[Compare.SLOT_OF[group]]
end

-- ---------------------------------------------------------------------------------------------
-- What is owned
-- ---------------------------------------------------------------------------------------------
local function byScore(a, b)
	if a.score ~= b.score then return a.score > b.score end
	-- (Worn before carried, then by key: the same answer every time.)
	if (a.slot ~= nil) ~= (b.slot ~= nil) then return a.slot ~= nil end
	return a.rec.key < b.rec.key
end

function Compare.Context(who, worn, carried, opts)
	local Stats, Score = ns.Stats, ns.Score
	Score.Fresh()
	local ctx = { class = who.class, level = who.level, weights = who.weights,
		bestArmor = opts and opts.bestArmor or false, includePoor = opts and opts.includePoor or false,
		pools = {}, pending = 0, waiting = {}, typical = 0, wornRec = {} }
	ctx.dual = Score.CanDualWield(ctx)
	local pools = ctx.pools
	local wornSum, wornCount, items = 0, 0, 0
	local function into(group, entry)
		local pool = pools[group]
		if not pool then
			pool = {}
			pools[group] = pool
		end
		pool[#pool + 1] = entry
	end
	local function own(link, slot)
		local rec, why = Stats.Of(link)
		if not rec then
			if why == "pending" then
				ctx.pending = ctx.pending + 1
				ctx.waiting[ctx.pending] = link
			end
			return
		end
		local group = GROUP_OF[rec.equipLoc]
		if not group then return end
		-- (What is worn is wearable by definition; what is carried must pass the same test a
		-- candidate does, except the "best armor only" preference, which is about buying.)
		if not slot and not Score.Usable(rec, ctx) then return end
		-- (A carried Poor item is never suggested, so it is no option to measure against either;
		-- a worn one is still what is worn. Include Poor Items brings them back.)
		if not slot and rec.quality == POOR and not ctx.includePoor then return end
		local score = Score.Value(rec.stats, ctx.weights)
		if slot then ctx.wornRec[slot] = rec end
		items = items + 1
		-- (`item` tells two entries of one physical item apart from two copies of it.)
		into(group, { rec = rec, score = score, raw = score, slot = slot, item = items })
		if rec.equipLoc == ONE_HAND and ctx.dual then
			-- The same weapon as a possible off hand.
			local asOff = offScore(rec, ctx.weights, score)
			into("OFFHAND", { rec = rec, score = asOff, raw = asOff, slot = slot, item = items })
		end
	end
	for slot = 1, 18 do
		if worn and worn[slot] then own(worn[slot], slot) end
	end
	for i = 1, carried and #carried or 0 do own(carried[i], nil) end
	-- Bought and on its way by mail: owned already, so nothing for its slot is offered that is no
	-- better than it (the other ring or trinket slot still is). Once worn or in the bags, the real
	-- copy counts and this one is dropped (ctx.arrived), or a pair slot would count it twice.
	ctx.bought = {}
	local list = opts and opts.bought
	if type(list) == "table" and #list > 0 then
		local have = {}
		for slot = 1, 18 do
			local key = worn and worn[slot] and Stats.Key(worn[slot])
			if key then have[key] = true end
		end
		for i = 1, carried and #carried or 0 do
			local key = Stats.Key(carried[i])
			if key then have[key] = true end
		end
		for _, key in ipairs(list) do
			if have[key] then
				ctx.arrived = ctx.arrived or {}
				ctx.arrived[#ctx.arrived + 1] = key
			elseif not ctx.bought[key] then
				ctx.bought[key] = true
				own("item:" .. key, nil)
			end
		end
	end

	-- The hit cap: only for a spec whose weights value hit at all.
	local w = ctx.weights
	if (w.HIT or 0) > 0 or (w.SPELL_HIT or 0) > 0 then
		local mod = who.hitMod
		local have = { HIT = mod and tonumber(mod.melee) or 0, SPELL_HIT = mod and tonumber(mod.spell) or 0 }
		for slot = 1, 18 do
			local rec = ctx.wornRec[slot]
			if rec then
				have.HIT = have.HIT + (rec.stats.HIT or 0)
				have.SPELL_HIT = have.SPELL_HIT + (rec.stats.SPELL_HIT or 0)
			end
		end
		-- (A hunter's HIT is ranged hit: Core.lua gives the ranged share, and no dual wield figure applies.)
		ctx.hit = { have = have, cap = Compare.HitCap(ctx.level), ranged = ctx.class == "HUNTER",
			mod = { HIT = mod and tonumber(mod.melee) or 0, SPELL_HIT = mod and tonumber(mod.spell) or 0 } }
		local dualNow = isDual(ctx, ctx.wornRec[17])
		ctx.hit.dual = dualNow
		-- Every owned piece gets the worth it has in the outfit worn now (a worn piece: what the
		-- outfit loses without it; a carried one: what it adds in the place of the worn piece),
		-- which is what the pools are ordered by. Verdicts value whole outfits (Evaluate).
		for group, pool in pairs(pools) do
			for _, e in ipairs(pool) do
				if e.slot then
					local without = dualNow and e.slot ~= 17
					e.score = outfit(ctx, e.rec, nil, dualNow, e.rec, e.raw) - outfit(ctx, e.rec, nil, without)
				else
					local l1, l2 = wornOf(ctx, group)
					if PAIR[group] then l2 = nil end
					if group == "MAINHAND" then l2 = nil elseif group == "OFFHAND" then l1 = l2 l2 = nil end
					local dual = dualNow
					if group == "OFFHAND" then dual = isDual(ctx, e.rec) elseif group == "TWOHAND" then dual = false end
					e.score = outfit(ctx, l1, l2, dual, e.rec, e.raw) - outfit(ctx, l1, l2, dual and group ~= "OFFHAND")
				end
			end
		end
	end
	for _, pool in pairs(pools) do
		table.sort(pool, byScore)
		for _, e in ipairs(pool) do
			-- (A one-hander is in two pools: counted once, as the main hand.)
			local twice = e.rec.equipLoc == ONE_HAND
				and ((pool == pools.OFFHAND and e.slot == 16) or (pool == pools.MAINHAND and e.slot == 17))
			if e.slot and e.score > 0 and not twice then
				wornSum, wornCount = wornSum + e.score, wornCount + 1
			end
		end
	end
	if wornCount > 0 then ctx.typical = wornSum / wornCount end
	return ctx
end

-- What is worn and carried, read into the two buffers. Only gear is taken from the bags: an item
-- whose kind the game knows at once (Game.ItemInstant by item ID, no wait on the server) and is
-- not gear is passed over before its link is made, so a bag of reagents costs one call a slot.
-- (An item of unknown kind is taken: Stats.Of decides, as it always did.)
local wornBuf, bagBuf, printBuf = {}, {}, {}
local function carriedGear(itemID)
	local equipLoc = ns.Game.ItemInstant(itemID)
	return equipLoc == nil or ns.Stats.GEAR[equipLoc] ~= nil
end
local function ReadOwned()
	local G = ns.Game
	for slot = 1, 18 do wornBuf[slot] = G.WornLink(slot) end
	for i = #bagBuf, 1, -1 do bagBuf[i] = nil end
	G.BagLinks(bagBuf, carriedGear)
end
local function Print()
	local n = 0
	for slot = 1, 18 do
		n = n + 1
		printBuf[n] = wornBuf[slot] or ""
	end
	for i = 1, #bagBuf do
		n = n + 1
		printBuf[n] = bagBuf[i]
	end
	return table.concat(printBuf, ",", 1, n)
end

-- A burst of bag events (a vendor run, loot, a stack split) mostly moves things that are not
-- gear: Core.lua builds the context again only when this string changed.
function Compare.OwnedPrint()
	ReadOwned()
	return Print()
end

-- (Read, not kept: a link still waiting costs a few calls and nothing is cached for it.)
function Compare.Arrived(ctx)
	local waiting = ctx and ctx.waiting
	for i = 1, waiting and #waiting or 0 do
		local rec, why = ns.Stats.Read(waiting[i])
		if rec or why ~= "pending" then return true end
	end
	return false
end

function Compare.FromGame(who, opts)
	ReadOwned()
	local ctx = Compare.Context(who, wornBuf, bagBuf, opts)
	ctx.print = Print()
	return ctx
end

-- The nth best owned entry of a group (pools are sorted best first), passing over every carried
-- copy of `exclude` (an item's key; a worn copy stays: it is what is worn), everything that is not
-- worn when wornOnly is set, and the item ID `notID`.
local function nth(ctx, group, n, exclude, wornOnly, notID)
	local pool = ctx.pools[group]
	if not pool then return nil end
	for i = 1, #pool do
		local e = pool[i]
		local skip = (wornOnly and not e.slot) or (notID and e.rec.id == notID)
			or (exclude and not e.slot and e.rec.key == exclude)
		if not skip then
			n = n - 1
			if n == 0 then return e end
		end
	end
	return nil
end

-- Whether two entries can be worn together: not one physical item twice, nor two copies of one
-- unique-equipped item.
local function apart(a, b)
	if not (a and b) then return true end
	return a.item ~= b.item and not (a.rec.id == b.rec.id and (a.rec.unique or b.rec.unique))
end

-- The best two owned entries of a group, the second never another copy of a unique-equipped first.
local function bestTwo(ctx, group, exclude, wornOnly)
	local first = nth(ctx, group, 1, exclude, wornOnly)
	if first and first.rec.unique then return first, nth(ctx, group, 1, exclude, wornOnly, first.rec.id) end
	return first, nth(ctx, group, 2, exclude, wornOnly)
end

-- What a main hand and an off hand (entries; either may be nil) are worth held together.
local function pairWorth(ctx, m, o)
	local w = ctx.wornRec
	return outfit(ctx, w[16], w[17], isDual(ctx, o and o.rec), m and m.rec, m and m.raw, o and o.rec, o and o.raw)
end

-- The best main hand and off hand that are two different items: main, off (either may be nil),
-- and what they are worth together.
local function bestPair(ctx, wornOnly, exclude)
	local best, bestMain, bestOff = nil, nil, nil
	local m1, m2 = bestTwo(ctx, "MAINHAND", exclude, wornOnly)
	local o1, o2 = bestTwo(ctx, "OFFHAND", exclude, wornOnly)
	for i = 1, 2 do
		local m = i == 1 and m1 or i == 2 and m2 or nil
		for j = 1, 2 do
			local o = j == 1 and o1 or j == 2 and o2 or nil
			if apart(m, o) and (m or o) then
				local sum = pairWorth(ctx, m, o)
				if best == nil or sum > best then best, bestMain, bestOff = sum, m, o end
			end
		end
	end
	return bestMain, bestOff, best
end

-- The hands: what the character can make of them today. Returns the set's worth in the outfit
-- (the larger of the best two-hander and the best pair), the pair's entries, the two-hander's
-- entry, whether the two-hander is the set in use, and the worth of the outfit with both hands
-- empty (what is left of the hit's worth), which every weapon verdict measures from.
local function handsNow(ctx, wornOnly, exclude)
	local w = ctx.wornRec
	local empty = outfit(ctx, w[16], w[17], false)
	local two = nth(ctx, "TWOHAND", 1, exclude, wornOnly)
	local main, off, pair = bestPair(ctx, wornOnly, exclude)
	local twoWorth = two and outfit(ctx, w[16], w[17], false, two.rec, two.raw) or nil
	local usingTwo = twoWorth ~= nil and (pair == nil or twoWorth >= pair)
	local set = usingTwo and twoWorth or pair or empty
	return set, main, off, two, usingTwo, empty
end

-- What the hands are worth today (measured from both hands empty), and the entries: the
-- pair's main and off, the two-hander's, and whether the two-hander is the set in use.
function Compare.SetValue(ctx)
	local set, main, off, two, usingTwo, empty = handsNow(ctx)
	return set - empty, main, off, two, usingTwo
end

-- What a main hand and an off hand that are BOTH new are worth together, measured the same
-- way (from both hands empty, the hit of the whole outfit counted under the caps the pair
-- makes: an off-hand weapon means dual wielding). mainValue and offValue are their plain
-- scores for those hands (Compare.HandScores); nil when the two cannot be held together (one
-- unique-equipped item twice).
function Compare.PairScore(ctx, mainRec, mainValue, offRec, offValue)
	if mainRec.id == offRec.id and (mainRec.unique or offRec.unique) then return nil end
	local w = ctx.wornRec
	return outfit(ctx, w[16], w[17], isDual(ctx, offRec), mainRec, mainValue, offRec, offValue)
		- outfit(ctx, w[16], w[17], false)
end

-- A usable weapon's raw scores for the hands it can go in: main, off, two (each nil when it
-- cannot go there). A one-hander can be an off hand only for a dual wielder.
function Compare.HandScores(rec, ctx)
	local group = GROUP_OF[rec.equipLoc]
	if not WEAPONS[group] then return nil end
	local score = ns.Score.Value(rec.stats, ctx.weights)
	if group == "TWOHAND" then return nil, nil, score end
	if group == "OFFHAND" then return nil, score, nil end
	if rec.equipLoc == ONE_HAND and ctx.dual then return score, offScore(rec, ctx.weights, score), nil end
	return score, nil, nil
end

-- ---------------------------------------------------------------------------------------------
-- The verdict
-- ---------------------------------------------------------------------------------------------
function Compare.Evaluate(rec, ctx, opts, out)
	out = out or {}
	local Score = ns.Score
	local exclude, wornOnly = opts and opts.exclude, opts and opts.wornOnly

	local group = GROUP_OF[rec.equipLoc]
	out.group = (group == "TWOHAND") and "MAINHAND" or group
	out.twoHand = group == "TWOHAND"
	out.offHand = group == "OFFHAND"
	out.slot = group and Compare.SLOT_OF[group] or nil
	out.score, out.base, out.gain, out.pct, out.far, out.empty, out.replaces = 0, 0, 0, nil, false, false, nil
	-- (What it's measured against, when that isn't its own group: "TWOHAND" while a two-hander is
	-- worn, "WEAPONS" for a two-hander against a main hand and an off hand. Marks.YourName.)
	out.against = nil

	local usable, reason, atLevel = false, "armor", rec.minLevel or 0
	if group then usable, reason, atLevel = Score.Usable(rec, ctx, ctx) end
	out.usable, out.reason, out.atLevel = usable, reason, atLevel
	-- (A profession the item asks for: which, how much, and its name when the game gives one.)
	out.needLine, out.needRank, out.needName = nil, nil, nil
	if reason == "profession" then
		local line, rank = Score.NeedsProfession(rec.id)
		out.needLine, out.needRank = line, rank
		out.needName = line and ns.Game.SkillName and ns.Game.SkillName(line) or nil
	end
	-- (An untrained weapon skill: the level a weapon master first teaches it, when still ahead.)
	out.trainLevel = reason == "skill" and Score.TrainLevel(rec.subclassID, ctx.level) or nil
	-- (And which weapon type it is, for where it is taught: Trainers.City.)
	out.trainSub = reason == "skill" and rec.subclassID or nil
	-- (Poor quality, while Include Poor Items is off: compared, never suggested.)
	out.poor = rec.quality == POOR and not ctx.includePoor
	if not group then return out end

	local raw = Score.Value(rec.stats, ctx.weights)
	local score, base, replaces
	-- (Every branch values two outfits, with and without the candidate, both measured from
	-- the outfit with the place left empty: see THE HIT CAP in the header.)
	local dualNow = ctx.hit ~= nil and ctx.hit.dual or false

	if PAIR[group] then
		local first, second = bestTwo(ctx, group, exclude, wornOnly)
		replaces = second
		if rec.unique then
			-- Only one may be worn: a copy among the best two is the one it would replace.
			if first and first.rec.id == rec.id then
				replaces = first
			elseif second and second.rec.id == rec.id then
				replaces = second
			end
		end
		local kept = (replaces ~= nil and replaces == first) and second or first
		local l1, l2 = wornOf(ctx, group)
		local empty = outfit(ctx, l1, l2, dualNow, kept and kept.rec, kept and kept.raw)
		score = outfit(ctx, l1, l2, dualNow, kept and kept.rec, kept and kept.raw, rec, raw) - empty
		base = replaces and (outfit(ctx, l1, l2, dualNow, kept and kept.rec, kept and kept.raw, replaces.rec, replaces.raw) - empty) or 0
	elseif WEAPONS[group] then
		local set, pairMain, pairOff, two, usingTwo = handsNow(ctx, wornOnly, exclude)
		if usingTwo then
			out.against = "TWOHAND"
		elseif group == "TWOHAND" then
			out.against = (pairMain and pairOff) and "WEAPONS" or "MAINHAND"
		end
		local w16, w17 = ctx.wornRec[16], ctx.wornRec[17]
		-- (A unique-equipped candidate is never set beside an owned copy of itself.)
		local notID = rec.unique and rec.id or nil
		if group == "TWOHAND" then
			local empty = outfit(ctx, w16, w17, false)
			score, base = outfit(ctx, w16, w17, false, rec, raw) - empty, set - empty
			replaces = usingTwo and two or pairMain
		else
			-- The candidate beside the best owned item for the other hand (a new item: any owned
			-- one may stand beside it), in the hand it can go in; a dual wielder's one-hander in
			-- both, and the hand it gains more in stands (the main hand on a tie).
			local mainScore, mainBase, offValue, offBase
			if group == "MAINHAND" then
				local p = nth(ctx, "OFFHAND", 1, exclude, wornOnly, notID)
				local dual = isDual(ctx, p and p.rec)
				local empty = outfit(ctx, w16, w17, dual, nil, nil, p and p.rec, p and p.raw)
				mainScore = outfit(ctx, w16, w17, dual, rec, raw, p and p.rec, p and p.raw) - empty
				mainBase = set - empty
			end
			if group == "OFFHAND" or (rec.equipLoc == ONE_HAND and ctx.dual) then
				local asOff = group == "MAINHAND" and offScore(rec, ctx.weights, raw) or raw
				local p = nth(ctx, "MAINHAND", 1, exclude, wornOnly, notID)
				local empty = outfit(ctx, w16, w17, false, p and p.rec, p and p.raw)
				offValue = outfit(ctx, w16, w17, isDual(ctx, rec), p and p.rec, p and p.raw, rec, asOff) - empty
				offBase = set - empty
			end
			if mainScore and offValue and (offValue - offBase) > (mainScore - mainBase) then mainScore = nil end
			if mainScore then
				score, base = mainScore, mainBase
				replaces = usingTwo and two or pairMain
			else
				score, base = offValue, offBase
				replaces = usingTwo and two or pairOff
				out.group, out.slot, out.offHand = "OFFHAND", Compare.SLOT_OF.OFFHAND, true
			end
		end
	else
		replaces = nth(ctx, group, 1, exclude, wornOnly)
		local l1 = wornOf(ctx, group)
		local empty = outfit(ctx, l1, nil, dualNow)
		score = outfit(ctx, l1, nil, dualNow, rec, raw) - empty
		base = replaces and (outfit(ctx, l1, nil, dualNow, replaces.rec, replaces.raw) - empty) or 0
	end

	out.score, out.base, out.replaces = score, base, replaces and replaces.rec or nil
	out.gain = score - base
	-- (Two outfits that are the same must differ by exactly nothing: the sums above can leave
	-- a remainder in the fifteenth digit, and "+0%" must not be listed as an upgrade.)
	if out.gain > -1e-9 and out.gain < 1e-9 then out.gain = 0 end
	out.empty = replaces == nil
	local floor = (ctx.typical or 0) / 2
	local over = math.max(base, floor)
	if over > 0 then
		out.pct = out.gain / over * 100
		out.far = out.pct > Compare.FAR
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- The pieces a verdict weighed (the Gear Advisor's "what comes off, what goes on")
-- ---------------------------------------------------------------------------------------------
-- Compare.Pieces(rec, ctx, v, opts) -> ins, outs, for the verdict `v` that Compare.Evaluate gave
-- for `rec` under the same ctx and opts. Each is a list of { rec, off, slot, new }: `off` when the
-- piece is held in the off hand (a one-hander there counts its damage with the off-hand weights),
-- `slot` the worn slot of an owned piece (nil: in the bags), `new` for the candidate itself.
--   outs  what the outfit loses: the piece replaced, or for the hands the whole set held today
--         (the two-hander, or the main hand and the off hand)
--   ins   what it gains: the candidate, and for a weapon in one hand the best owned item for the
--         other hand that is set beside it (the same entries Evaluate chose)
-- A piece that is in both (the off hand kept beside a new main hand) is the same entry twice;
-- the stats of ins minus outs, each counted by ctx.weights, add up to v.gain apart from the hit
-- cap (THE HIT CAP above), which values the whole outfit's hit instead.
local function piece(list, e, off, new)
	if e then list[#list + 1] = { rec = e.rec or e, off = off and true or false, slot = e.slot, new = new or nil } end
end

-- The hands as they are held today, as outs: the two-hander, or the pair's main and off hand.
local function handsOut(ctx, wornOnly, exclude)
	local outs = {}
	local _, pairMain, pairOff, two, usingTwo = handsNow(ctx, wornOnly, exclude)
	if usingTwo then
		piece(outs, two, false)
	else
		piece(outs, pairMain, false)
		piece(outs, pairOff, true)
	end
	return outs
end

function Compare.Pieces(rec, ctx, v, opts)
	local ins, outs = {}, {}
	local group = rec and GROUP_OF[rec.equipLoc]
	if not group or type(v) ~= "table" then return ins, outs end
	local exclude, wornOnly = opts and opts.exclude, opts and opts.wornOnly
	if PAIR[group] then
		local first, second = bestTwo(ctx, group, exclude, wornOnly)
		local replaces = second
		if rec.unique then
			if first and first.rec.id == rec.id then
				replaces = first
			elseif second and second.rec.id == rec.id then
				replaces = second
			end
		end
		piece(ins, rec, false, true)
		piece(outs, replaces, false)
	elseif WEAPONS[group] then
		outs = handsOut(ctx, wornOnly, exclude)
		local notID = rec.unique and rec.id or nil
		if group == "TWOHAND" then
			piece(ins, rec, false, true)
		elseif v.offHand then
			piece(ins, nth(ctx, "MAINHAND", 1, exclude, wornOnly, notID), false)
			piece(ins, rec, true, true)
		else
			piece(ins, rec, false, true)
			piece(ins, nth(ctx, "OFFHAND", 1, exclude, wornOnly, notID), true)
		end
	else
		piece(ins, rec, false, true)
		piece(outs, nth(ctx, group, 1, exclude, wornOnly), false)
	end
	return ins, outs
end

-- The hands held today, as Compare.Pieces' outs: what a main hand and an off hand bought
-- together (Rank.Set) take the place of.
function Compare.HandPieces(ctx)
	return handsOut(ctx)
end

-- ---------------------------------------------------------------------------------------------
-- The best set in the bags (BagBest.lua's list)
-- ---------------------------------------------------------------------------------------------
-- Compare.BagSet(ctx, minGain) -> a list in Compare.GROUPS order, one entry per carried item that
-- belongs on:
--   { group, slot, rec, key, link, name, quality, gain, pct, far, empty, replaces, together, twoHand }
-- slot: the worn slot it goes in. The choice is the whole place's, not each item's alone: the best
-- two rings (two good ones fill both fingers), the best trinkets, and for the hands the better of
-- the best two-hander and the best main hand with an off hand. What is worn stands on a tie.
-- Each gain is what that item adds in its turn, the bigger step first. together: a main hand and an
-- off hand that only beat what is held as a pair (each then carries the pair's gain).
-- Left out: Poor and unusable items (never in the pools), lighter armor under Best Armor Type Only,
-- gains under minGain percent, and what was bought and is still in the mail.
local TRIES = 5   -- the best so many of a pool are tried against each other, besides what is worn
local EPS = 1e-9

local function percent(ctx, gain, base)
	local over = math.max(base, (ctx.typical or 0) / 2)
	if over <= 0 then return nil, false end
	local pct = gain / over * 100
	return pct, pct > Compare.FAR
end

-- The pool's worn entries and its best few carried ones that may be put on.
local function choices(ctx, group)
	local out, carried, copies = {}, 0, {}
	for _, e in ipairs(ctx.pools[group] or {}) do
		local n = copies[e.rec.key] or 0
		if e.slot then
			out[#out + 1] = e
		-- (Two copies at most: a third can't be worn, and must not crowd out the next best.)
		elseif carried < TRIES and n < 2 and not (ctx.bought and ctx.bought[e.rec.key]) and ns.Score.Usable(e.rec, ctx, ctx) then
			carried, copies[e.rec.key] = carried + 1, n + 1
			out[#out + 1] = e
		end
	end
	return out
end

function Compare.BagSet(ctx, minGain)
	local out = {}
	if type(ctx) ~= "table" then return out end
	minGain = tonumber(minGain) or 0
	local w = ctx.wornRec
	local dualNow = ctx.hit ~= nil and ctx.hit.dual or false
	local function add(group, slot, e, gain, base, replaces, more)
		if gain <= EPS then return end
		local pct, far = percent(ctx, gain, base)
		if replaces and pct and pct < minGain then return end
		local r = { group = group, slot = slot, rec = e.rec, key = e.rec.key, link = e.rec.link, name = e.rec.name,
			quality = e.rec.quality, gain = gain, pct = pct, far = far, empty = replaces == nil,
			replaces = replaces and replaces.rec or nil }
		for k, v in pairs(more or {}) do r[k] = v end
		out[#out + 1] = r
	end

	local function one(group)
		local list, slot = choices(ctx, group), Compare.SLOT_OF[group]
		local worn, best
		for _, e in ipairs(list) do if e.slot then worn = e end end
		local l1 = w[slot]
		local function worth(e) return outfit(ctx, l1, nil, dualNow, e and e.rec, e and e.raw) end
		local empty = worth(nil)
		local base = worn and worth(worn) - empty or 0
		local top = worn and base or 0
		for _, e in ipairs(list) do
			if not e.slot and worth(e) - empty > top + EPS then best, top = e, worth(e) - empty end
		end
		if best then add(group, slot, best, top - base, base, worn) end
	end

	local function pair(group)
		local list, s1 = choices(ctx, group), Compare.SLOT_OF[group]
		local at = {}
		for _, e in ipairs(list) do if e.slot then at[e.slot] = e end end
		local l1, l2 = w[s1], w[s1 + 1]
		local function worth(a, b) return outfit(ctx, l1, l2, dualNow, a and a.rec, a and a.raw, b and b.rec, b and b.raw) end
		local held = { [s1] = at[s1], [s1 + 1] = at[s1 + 1] }
		local top, a, b = worth(held[s1], held[s1 + 1]), held[s1], held[s1 + 1]
		for i = 1, #list do
			-- (On its own too: with one finger's worth of rings owned, the other stays as it is.)
			if worth(list[i]) > top + EPS then top, a, b = worth(list[i]), list[i], nil end
			for j = i + 1, #list do
				if apart(list[i], list[j]) and worth(list[i], list[j]) > top + EPS then
					top, a, b = worth(list[i], list[j]), list[i], list[j]
				end
			end
		end
		local new = {}
		for _, e in ipairs({ a or false, b or false }) do if e and not e.slot then new[#new + 1] = e end end
		table.sort(new, byScore)
		for _, e in ipairs(new) do
			-- Where it goes: over a copy of itself (unique-equipped), an empty slot, or the weaker
			-- worn piece that is not staying.
			local to
			for slot = s1, s1 + 1 do
				local h = held[slot]
				if h and not apart(h, e) then to = slot break end
			end
			if not to then
				for slot = s1, s1 + 1 do
					local h = held[slot]
					if h == nil then
						if not (to and held[to] == nil) then to = slot end
					elseif h ~= a and h ~= b and (to == nil or (held[to] and h.score < held[to].score)) then
						to = slot
					end
				end
			end
			if to then
				local keep, off = held[to == s1 and s1 + 1 or s1], held[to]
				local none = worth(keep)
				local base = off and worth(keep, off) - none or 0
				add(group, to, e, worth(keep, e) - none - base, base, off)
				held[to] = e
			end
		end
	end

	local function hands()
		-- (What is worn counts in the hand it is in: a click puts one bag item on, it never moves a worn
		-- weapon to the other hand, so a pair that needs that move isn't one a row can give.)
		local function inHand(group, other)
			local list = choices(ctx, group)
			for i = #list, 1, -1 do if list[i].slot == other then table.remove(list, i) end end
			return list
		end
		local mains, offs, twos = inHand("MAINHAND", 17), inHand("OFFHAND", 16), choices(ctx, "TWOHAND")
		local l1, l2 = w[16], w[17]
		local heldMain, heldOff, heldTwo
		for _, e in ipairs(mains) do if e.slot == 16 then heldMain = e end end
		for _, e in ipairs(offs) do if e.slot == 17 then heldOff = e end end
		for _, e in ipairs(twos) do if e.slot == 16 then heldTwo = e end end
		local empty = outfit(ctx, l1, l2, false)
		local function two(e) return outfit(ctx, l1, l2, false, e.rec, e.raw) - empty end
		local function both(m, o) return pairWorth(ctx, m, o) - empty end
		local base = heldTwo and two(heldTwo) or both(heldMain, heldOff)
		local top, t, m, o = base, heldTwo, heldMain, heldOff
		for _, e in ipairs(twos) do
			if two(e) > top + EPS then top, t, m, o = two(e), e, nil, nil end
		end
		for i = 0, #mains do
			for j = 0, #offs do
				local a, b = mains[i], offs[j]
				if (a or b) and apart(a, b) and both(a, b) > top + EPS then top, t, m, o = both(a, b), nil, a, b end
			end
		end
		if t then
			if not t.slot then
				add("MAINHAND", 16, t, top - base, base, heldTwo or heldMain or heldOff, { twoHand = true })
			end
			return
		end
		local newMain, newOff = m and not m.slot and m or nil, o and not o.slot and o or nil
		if newMain and newOff then
			-- One at a time, when each step is a gain on its own.
			if not heldTwo then
				local step = both(newMain, heldOff)
				if step > base + EPS and top > step + EPS then
					add("MAINHAND", 16, newMain, step - base, base, heldMain)
					add("OFFHAND", 17, newOff, top - step, step, heldOff)
					return
				end
			end
			local was = heldTwo or heldMain
			local wasOff = heldTwo or heldOff
			-- (Nothing held at all: both fill empty hands. Else the pair's one gain, on both.)
			add("MAINHAND", 16, newMain, top - base, base, was or wasOff, { together = true })
			add("OFFHAND", 17, newOff, top - base, base, wasOff or was, { together = true })
		elseif newMain then
			add("MAINHAND", 16, newMain, top - base, base, heldTwo or heldMain)
		elseif newOff then
			add("OFFHAND", 17, newOff, top - base, base, heldTwo or heldOff)
		end
	end

	for _, group in ipairs(Compare.GROUPS) do
		if PAIR[group] then pair(group)
		elseif group == "MAINHAND" then hands()
		elseif group ~= "OFFHAND" then one(group) end
	end
	return out
end
