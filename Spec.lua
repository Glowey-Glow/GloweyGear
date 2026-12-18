-- Glowey's Gear: who the player is for scoring: class, spec and level, and the weights for them.
--
--   Spec.Load(data)                       -> problems (a list of sentences; empty when all is well)
--   Spec.HasClass(class)                  -> boolean
--   Spec.List(class)                      -> { "ARMS", "FURY", ... } in picker order (may be empty)
--   Spec.Info(class, key)                 -> the spec's table from the data, or nil
--   Spec.Detect(class, trees, last)       -> key, how      how: "talents" | "default" | "last"
--   Spec.Resolve(class, choice, trees, last) -> key, how   how also: "chosen"; nil when no weights
--                                            (choice "CUSTOM" gives Spec.CUSTOM, "chosen")
--   Spec.Weights(class, key, level)       -> { STR = 1, ... } | nil   (Glowey's recommendation)
--   Spec.Effective(class, key, level)     -> weights, custom count    (the player's own on top)
--   Spec.Touched()                        -> the player's own weights changed: build again
--   Spec.CustomBase(class, trees, last)   -> the spec Custom's untouched stats follow, or nil
--   Spec.CustomWeights(class, level, trees, last) -> weights, count set, base   (Custom: see below)
--   Spec.OffHandFactor(class, key, level, rank) -> what the off-hand weight is multiplied by for
--                                            that rank of the class's off-hand talent, or nil
--   Spec.OffHand(class, key, level, weights) -> weights, info   (the talent read through ns.Game)
--   Spec.Current()                        -> who | nil, why
--        who = { class, spec, level, weights, how, custom, offHand };  why: "noclass" | "noweights" | "nolevel"
--        offHand = Spec.OffHand's info, or nil (see "The off hand" below)
--
-- The data is Data/Weights.lua (ns.WeightData), a pure table whose shape is the contract in
-- design/data-format.md. This file checks it (a broken spec is left out, never an error) and
-- never changes it.
--
-- How a spec is told from talents (design/data-format.md, section 4): the client keeps classic's
-- three trees, read by ns.Game.Trees(); the tree with the most points is the spec.

local _, ns = ...

local Spec = {}
ns.Spec = Spec

local CLASSES = {
	WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true,
	SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true,
}
Spec.CLASSES = CLASSES

local ROLES = { melee = true, ranged = true, caster = true, healer = true, tank = true }
local CONFIDENCE = { low = true, medium = true, high = true }
local MAX_LEVEL = 60
Spec.MAX_LEVEL = MAX_LEVEL

local data = {}          -- class -> { default, order = { keys }, specs = { key -> spec } } (checked)
local merged = {}        -- "CLASS:SPEC:level" -> weights for that level
local anchored = {}      -- spec -> its level anchors (see Spec.Weights)
local offAnchors = {}    -- spec -> { { level, oh, oh0 }, ... }: the off-hand weight and its no-talent value (Spec.OffHandFactor)

local NONE = {}

local function finite(n)
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- A weights table with only known keys and finite numbers, or nil and what is wrong.
local function checkWeights(w, where)
	if type(w) ~= "table" then return nil, where .. " is not a table" end
	for key, value in pairs(w) do
		if not ns.Stats.KEYS[key] then return nil, where .. " has an unknown stat key: " .. tostring(key) end
		if not finite(value) then return nil, where .. "." .. key .. " is not a number" end
	end
	return w
end

-- The key of the player's own Custom weights in every place a spec key goes (the Spec picker,
-- who.spec, the editor). Reserved: data can never name a spec so.
local CUSTOM = "CUSTOM"
Spec.CUSTOM = CUSTOM

local function checkSpec(class, key, s)
	local at = class .. "." .. tostring(key)
	if type(key) ~= "string" or not key:match("^[A-Z_]+$") then return at .. ": the spec key must be upper-case letters and _" end
	if key == CUSTOM then return at .. ": CUSTOM is the player's own weights, not a spec" end
	if type(s) ~= "table" then return at .. " is not a table" end
	if s.tab ~= 1 and s.tab ~= 2 and s.tab ~= 3 then return at .. ": tab must be 1, 2 or 3" end
	if s.role ~= nil and not ROLES[s.role] then return at .. ": unknown role" end
	if s.source ~= "wowsims" and s.source ~= "authored" then return at .. ": source must be \"wowsims\" or \"authored\"" end
	if s.source == "wowsims" and (type(s.sourcePath) ~= "string" or type(s.sourceCommit) ~= "string") then
		return at .. ": a wowsims spec needs sourcePath and sourceCommit"
	end
	if not CONFIDENCE[s.confidence] then return at .. ": confidence must be low, medium or high" end
	local _, bad = checkWeights(s.weights, at .. ".weights")
	if bad then return bad end
	if s.brackets ~= nil then
		if type(s.brackets) ~= "table" then return at .. ".brackets is not a list" end
		local before = 0
		for i, b in ipairs(s.brackets) do
			if type(b) ~= "table" or type(b.upTo) ~= "number" or b.upTo <= before then
				return at .. ".brackets[" .. i .. "]: upTo must rise from one bracket to the next"
			end
			before = b.upTo
			local _, wrong = checkWeights(b.weights, at .. ".brackets[" .. i .. "].weights")
			if wrong then return wrong end
		end
	end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- Weapon speed: Glowey's preference for the dual-wield specs
-- ---------------------------------------------------------------------------------------------
-- What the MH_SPEED / OH_SPEED weights mean is in Score.lua (WEAPON SPEED): percent of the hand's
-- DPS worth per second slower (main hand) or faster (off hand) than usual for the weapon's type.
-- Added to a spec's recommendation at every level unless the data names the key itself; a player
-- sets either to 0 on the Stat Weights page to turn it off (Custom has the same two boxes).
--
-- DERIVED from the client's own data (build 71309, the local export):
--   * slower main hand: the specials these specs press add the main hand's "normal weapon damage"
--     (spell text and SpellEffect 121/31): Sinister Strike 1752, Backstab 53 and Ambush 8676 ("Requires
--     a dagger in the main hand"), Hemorrhage 16511, Whirlwind 1680, Overpower 7384. A weapon's
--     damage roll is DPS x speed (ItemDamage x ItemDelay), so at equal DPS the slower one adds more
--     with each special; white damage per second does not change with speed.
--   * faster off hand for rogues: rogue poisons roll per hit (Instant Poison 8679: "Each strike has
--     a ... chance"), so at equal DPS a faster off hand lands more of them.
-- CHOSEN (design, not in the client):
--   * the sizes: 10 for a rogue's main hand (Sinister Strike costs 45 energy, SpellPower; energy
--     comes back at a server-side rate, so how often it lands is an estimate), 6 for a warrior's
--     (Whirlwind's 10-second cooldown, SpellCooldowns, is the main weapon-damage special next to
--     Bloodthirst, which scales with attack power only), 5 for a rogue's off hand. At these sizes a
--     sword 0.5 seconds slower than usual is worth 5% more of its DPS: DPS stays the measure;
--   * no off-hand preference for Assassination (its Mutilate, spell 1329, "attacks with both weapons",
--     which favors a slow off hand, against poisons, which favor a fast one) or for Fury (Whirlwind
--     hits with both weapons against per-hit rage and Flurry);
--   * no preference for two-handers, ranged weapons or other specs. Enhancement shamans: the client's
--     Stormstrike 17364 adds weapon damage too, but no talent of the client teaches a shaman Dual
--     Wield and their usual weapon is a two-hander.
Spec.SPEED_PREF = {
	ROGUE = {
		ASSASSINATION = { MH_SPEED = 10 },
		COMBAT = { MH_SPEED = 10, OH_SPEED = 5 },
		SUBTLETY = { MH_SPEED = 10, OH_SPEED = 5 },
		LEVELING = { MH_SPEED = 10, OH_SPEED = 5 },
	},
	WARRIOR = {
		FURY = { MH_SPEED = 6 },
		LEVELING = { MH_SPEED = 6 },
	},
}

-- The spec as the data has it, or a copy whose level 60 weights (and so every bracket's: Spec.Weights
-- lays a bracket over them) carry the speed preference. The data table itself is never changed.
local function withSpeed(class, key, s)
	local pref = Spec.SPEED_PREF[class] and Spec.SPEED_PREF[class][key]
	if not pref then return s end
	local copy, weights = {}, {}
	for k, v in pairs(s) do copy[k] = v end
	for k, v in pairs(s.weights) do weights[k] = v end
	for k, v in pairs(pref) do
		if weights[k] == nil then weights[k] = v end
	end
	copy.weights = weights
	return copy
end

-- Bonus Armor follows Armor. The stat call gives an item's armor with its Bonus Armor inside
-- (Stats.SplitArmor takes it back out), so a weights table that weighs ARMOR and does not name
-- BONUS_ARMOR weighs the bonus as it always did: as armor. Only a number set for Bonus Armor
-- (in the data, or by the player) gives it a weight of its own.
-- Spec.FollowArmor(w, own): after `own` (the player's numbers) was laid over w, w's BONUS_ARMOR
-- is w.ARMOR again when own set Armor but not Bonus Armor, or when w has none yet. Changes w in place.
function Spec.FollowArmor(w, own)
	if type(w) ~= "table" then return w end
	own = type(own) == "table" and own or NONE
	if finite(own.BONUS_ARMOR) and own.BONUS_ARMOR >= 0 then return w end
	if own.ARMOR ~= nil or w.BONUS_ARMOR == nil then w.BONUS_ARMOR = w.ARMOR end
	return w
end

-- The spec with Bonus Armor following Armor in its level 60 weights and each bracket that weighs
-- Armor (a copy when anything changes: the data table itself is never changed).
local function withBonusArmor(s)
	local function follows(w) return w.ARMOR ~= nil and w.BONUS_ARMOR == nil end
	-- (A spec that sets its own Bonus Armor at 60 keeps it in every bracket that doesn't say.)
	if s.weights.BONUS_ARMOR ~= nil then return s end
	local any = follows(s.weights)
	for _, b in ipairs(s.brackets or NONE) do any = any or follows(b.weights) end
	if not any then return s end
	local copy, weights = {}, {}
	for k, v in pairs(s) do copy[k] = v end
	for k, v in pairs(s.weights) do weights[k] = v end
	if follows(weights) then weights.BONUS_ARMOR = weights.ARMOR end
	copy.weights = weights
	if s.brackets then
		copy.brackets = {}
		for i, b in ipairs(s.brackets) do
			if follows(b.weights) then
				local bc, bw = {}, {}
				for k, v in pairs(b) do bc[k] = v end
				for k, v in pairs(b.weights) do bw[k] = v end
				bw.BONUS_ARMOR = bw.ARMOR
				bc.weights = bw
				copy.brackets[i] = bc
			else
				copy.brackets[i] = b
			end
		end
	end
	return copy
end

-- Takes the data in. Returns what was left out and why, for the debug command and the tests.
function Spec.Load(raw)
	data, merged, anchored, offAnchors = {}, {}, {}, {}
	Spec.Touched()
	local problems = {}
	if type(raw) ~= "table" then return problems end
	for class, c in pairs(raw) do
		if CLASSES[class] and type(c) == "table" and type(c.specs) == "table" and type(c.order) == "table" then
			local specs, order = {}, {}
			for _, key in ipairs(c.order) do
				local s = c.specs[key]
				local bad = (s == nil and (class .. "." .. tostring(key) .. " is in order but not in specs"))
					or checkSpec(class, key, s)
				if bad then
					problems[#problems + 1] = bad
				elseif not specs[key] then
					specs[key] = withBonusArmor(withSpeed(class, key, s))
					order[#order + 1] = key
				end
			end
			if #order > 0 then
				local default = c.default
				if not specs[default] then
					if default ~= nil then problems[#problems + 1] = class .. ": default is not a listed spec" end
					default = order[1]
				end
				data[class] = { default = default, order = order, specs = specs }
			end
		elseif class ~= "format" and not CLASSES[class] then
			problems[#problems + 1] = "unknown class key: " .. tostring(class)
		elseif CLASSES[class] then
			problems[#problems + 1] = class .. " needs order and specs"
		end
	end
	return problems
end

function Spec.HasClass(class) return data[class] ~= nil end

function Spec.List(class)
	return data[class] and data[class].order or NONE
end

function Spec.Info(class, key)
	local c = data[class]
	return c and c.specs[key] or nil
end

-- The spec Auto picks for a talent tree position: the first in order on that tab that is not
-- marked manual.
local function forTab(c, tab)
	for _, key in ipairs(c.order) do
		local s = c.specs[key]
		if s.tab == tab and not s.manual then return key end
	end
	return nil
end

-- The spec from points spent.
--   * The tree with the most points wins.
--   * A tie stays with the tree of the last answer when that tree is one of the tied ones, so
--     the answer does not flip back and forth while points are spent evenly; else the leftmost.
--   * No points anywhere (below level 10, or after a reset): the class's default spec.
--   * No tree data yet (the first moments after login): the last answer, else the default.
function Spec.Detect(class, trees, last)
	local c = data[class]
	if not c then return nil end
	if last ~= nil and not c.specs[last] then last = nil end
	if type(trees) ~= "table" or #trees == 0 then
		if last then return last, "last" end
		return c.default, "default"
	end
	local most = 0
	for i = 1, math.min(#trees, 3) do
		local spent = tonumber(trees[i].spent) or 0
		if spent > most then most = spent end
	end
	if most <= 0 then return c.default, "default" end
	local lastTab = last and c.specs[last].tab
	local pick
	for i = 1, math.min(#trees, 3) do
		if (tonumber(trees[i].spent) or 0) == most then
			if i == lastTab then
				pick = i
				break
			end
			pick = pick or i
		end
	end
	-- (Staying on a tied tree keeps the very spec the player had there, variant included.)
	if pick == lastTab and last and not c.specs[last].manual then return last, "talents" end
	local key = forTab(c, pick)
	if key then return key, "talents" end
	return c.default, "default"
end

-- The spec in use: the player's own choice when it names a spec of the class, else Detect.
function Spec.Resolve(class, choice, trees, last)
	local c = data[class]
	if not c then return nil end
	if type(choice) == "string" and c.specs[choice] then return choice, "chosen" end
	if choice == CUSTOM then return CUSTOM, "chosen" end
	return Spec.Detect(class, trees, last)
end

-- The weights for a level.
--
-- The spec's base table is the level 60 table. Each bracket is a table for a span of levels
-- (from one past the bracket before it, up to its upTo), written as the keys that differ from
-- the base. A bracket's table is taken to describe the MIDDLE of its span, and between two
-- middles the weights slide in a straight line, key by key:
--
--   levels:   1 ......... 19 | 20 ........ 39 | 40 ........ 59 | 60
--   anchors:       10             29.5             49.5          60 (the base)
--
--   at or below the first anchor: the first bracket as written;
--   between two anchors:          w = A + (B - A) x (level - levelA) / (levelB - levelA);
--   at 60:                        the base as written.
--
-- Why not simply "the first bracket whose upTo covers the level": the tables differ a great deal
-- (a stat can be worth four times as much at 60 as at 59), and a character's advice would flip
-- on the level-up that crosses a bracket's edge. Sliding between the middles removes every such
-- step, including the one at 60, and leaves the data's meaning alone: at the middle of a
-- bracket the weights are exactly what the data says.
--
-- Built once per level and kept; callers must not change the table.
local function whole(s, bracket)
	local w = {}
	for k, v in pairs(s.weights) do w[k] = v end
	for k, v in pairs(bracket.weights) do w[k] = v end
	return w
end

-- { { level = 10, weights = {...} }, ..., { level = 60, weights = base } }
local function anchorsOf(s)
	local list, from = {}, 1
	for _, b in ipairs(s.brackets or NONE) do
		local to = math.min(b.upTo, MAX_LEVEL - 1)
		if to >= from then
			list[#list + 1] = { level = (from + to) / 2, weights = whole(s, b) }
			from = to + 1
		end
	end
	list[#list + 1] = { level = MAX_LEVEL, weights = s.weights }
	return list
end

function Spec.Weights(class, key, level)
	local s = Spec.Info(class, key)
	if not s then return nil end
	level = math.floor(tonumber(level) or MAX_LEVEL)
	if level >= MAX_LEVEL or not s.brackets or #s.brackets == 0 then return s.weights end
	if level < 1 then level = 1 end
	local id = class .. ":" .. key .. ":" .. level
	local w = merged[id]
	if w then return w end

	local anchors = anchored[s]
	if not anchors then
		anchors = anchorsOf(s)
		anchored[s] = anchors
	end
	local below, above
	for i = 1, #anchors do
		if anchors[i].level <= level then below = anchors[i] else above = above or anchors[i] end
	end
	if not below then
		w = anchors[1].weights
	elseif not above then
		w = below.weights
	else
		local t = (level - below.level) / (above.level - below.level)
		w = {}
		for k, v in pairs(below.weights) do w[k] = v + ((above.weights[k] or 0) - v) * t end
		for k, v in pairs(above.weights) do
			if below.weights[k] == nil then w[k] = v * t end
		end
	end
	merged[id] = w
	return w
end

-- ---------------------------------------------------------------------------------------------
-- The player's own weights
-- ---------------------------------------------------------------------------------------------
-- Spec.GetCustom(class, key) gives the player's own weights for a spec: a sparse table of only
-- the stats they set ({ STR = 1.2, HIT = 0 }), or nil. Core.lua points it at GloweyGearDB; left
-- alone there are none. Each number the player set replaces Glowey's recommendation for that
-- stat at EVERY level (a weight set by hand does not slide with the brackets); every stat they
-- did not touch keeps following the shipped data, so a weight correction in a later version
-- still reaches it. A 0 is a real choice ("worth nothing"), not the same as unset.
Spec.GetCustom = function(_class, _key) return nil end

local effective = {}   -- the recommendation's table -> { custom = table, rev = n, w = table, n = count }
local rev = 0
local customKept       -- (Custom, below)

-- The player's weights changed somewhere: the next Effective builds its tables again.
function Spec.Touched()
	rev = rev + 1
	effective = {}
	customKept = {}
end

-- The weights scoring uses: the recommendation for the level with the player's own on top, and
-- how many of the player's own there are. Kept until Spec.Touched (the same table comes back, so
-- "the weights changed" stays a plain table comparison); callers must not change it.
function Spec.Effective(class, key, level)
	local base = Spec.Weights(class, key, level)
	if not base then return nil, 0 end
	local custom = Spec.GetCustom(class, key)
	if type(custom) ~= "table" or next(custom) == nil then return base, 0 end
	local kept = effective[base]
	if kept and kept.custom == custom and kept.rev == rev then return kept.w, kept.n end
	local w, n = {}, 0
	for k, v in pairs(base) do w[k] = v end
	for k, v in pairs(custom) do
		if ns.Stats.KEYS[k] and finite(v) and v >= 0 then
			w[k] = v
			n = n + 1
		end
	end
	if n == 0 then w = base else Spec.FollowArmor(w, custom) end
	effective[base] = { custom = custom, rev = rev, w = w, n = n }
	return w, n
end

-- ---------------------------------------------------------------------------------------------
-- Custom
-- ---------------------------------------------------------------------------------------------
-- The player's own full weights table, one per class (account-wide), picked in the Spec picker as
-- "Custom" and edited on the Stat Weights page, where every stat Stats.KEYS reads has a box
-- whatever the spec. Spec.GetProfile(class) (MyWeights.lua points it at GloweyGearDB.custom)
-- gives { base = "auto" | "none" | <spec key>, weights = { [<stat>] = number } } or nil:
--   weights  the numbers the player set; used as set at every level (never slid, never scaled
--            for the off-hand talent: Spec.OffHand leaves a set OH_DPS alone);
--   base     what every stat the player did not set follows: "none" = 0, a spec = that spec's
--            weights for the level with the player's edits of it (Spec.Effective), "auto" (also a
--            profile never saved) = the spec Auto finds from the talents. So picking Custom with
--            nothing set scores as Auto does, and each number typed changes only its own stat.
Spec.GetProfile = function(_class) return nil end
Spec.BASE_AUTO, Spec.BASE_NONE = "auto", "none"

customKept = {}   -- class -> { rev, level, base, w, n }

function Spec.CustomBase(class, trees, last)
	local c = data[class]
	if not c then return nil end
	local p = Spec.GetProfile(class)
	local base = type(p) == "table" and p.base or Spec.BASE_AUTO
	if base == Spec.BASE_NONE then return nil end
	if type(base) == "string" and c.specs[base] then return base end
	return (Spec.Detect(class, trees, last))
end

function Spec.CustomWeights(class, level, trees, last)
	if not data[class] then return nil, 0 end
	local base = Spec.CustomBase(class, trees, last)
	level = math.floor(tonumber(level) or MAX_LEVEL)
	local kept = customKept[class]
	if kept and kept.rev == rev and kept.level == level and kept.base == base then return kept.w, kept.n, base end
	local w, n = {}, 0
	if base then
		for k, v in pairs((Spec.Effective(class, base, level)) or NONE) do w[k] = v end
	end
	local p = Spec.GetProfile(class)
	local own = type(p) == "table" and type(p.weights) == "table" and p.weights or NONE
	for k, v in pairs(own) do
		if ns.Stats.KEYS[k] and finite(v) and v >= 0 then
			w[k] = v
			n = n + 1
		end
	end
	Spec.FollowArmor(w, own)
	customKept[class] = { rev = rev, level = level, base = base, w = w, n = n }
	return w, n, base
end

-- Every stat key a spec's recommendation names, at any level (the level 60 table and every
-- bracket): the stats the weights editor lists. Custom names every stat.
function Spec.Named(class, key)
	local out = {}
	if key == CUSTOM then
		for k in pairs(ns.Stats.KEYS) do out[k] = true end
		return out
	end
	local s = Spec.Info(class, key)
	if not s then return out end
	for k in pairs(s.weights) do out[k] = true end
	for _, b in ipairs(s.brackets or NONE) do
		for k in pairs(b.weights) do out[k] = true end
	end
	return out
end

-- A spec's name for the player, in English (Core.lua passes ours through the locale table):
-- our own word for a variant, else the game's name of the talent tree, else nil (the caller
-- then shows the key). Second return: true when the word is ours and needs translating.
Spec.VARIANTS = { LEVELING = "Leveling", FERAL_BEAR = "Bear" }
function Spec.Label(class, key, trees)
	if key == CUSTOM then return "Custom", true end
	local s = Spec.Info(class, key)
	if not s then return nil end
	if Spec.VARIANTS[key] then return Spec.VARIANTS[key], true end
	local tree = type(trees) == "table" and trees[s.tab]
	if tree and type(tree.name) == "string" and tree.name ~= "" then return tree.name, false end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- The off hand and the talents that make it hit harder
-- ---------------------------------------------------------------------------------------------
-- An off-hand weapon hits for half damage; three talents on this client raise that, as a percent
-- of the off hand's damage per rank. Facts from the wowsims/forever simulator at the commit the
-- weights cite (Data/README.md; MIT), which reads them from the client's own spell data:
--   WARRIOR  Dual Wield Specialization, Fury tree, 5 ranks, +5% a rank   spell 23584, trait
--            definition 135464 (sim/core/spelldata/spells_auto_gen.go: the spell's effect is
--            A_MOD_OFFHAND_DAMAGE_PCT with ranks 5, 10, 15, 20, 25; proto/warrior.proto:38;
--            ui/sim/talents/trees/warrior.json)
--   ROGUE    Dual Wield Specialization, Combat tree, 2 ranks, +50% a rank  spell 13715, trait
--            definition 145965. NOT the simulator's 25 / 50: the client's own tables win. Trait
--            definition 145965 -> TraitDefinitionEffectPoints CurveID 128136 -> CurvePoint
--            (1, 50), (2, 100); TraitNodeEntry 141297 MaxRanks 2 (client 1.60.1.71542). Players'
--            own talent tooltips (EG Link talent_scan, entry 141297) read 50% and 100%.
--   HUNTER   Predator's Edge, Survival tree, 5 ranks, +10% a rank   spell 1310627, trait
--            definition 142607 (its second effect: ranks 10 to 50; proto/hunter.proto:57)
-- The simulator multiplies the off hand's half damage by (1 + the bonus) (sim/core/attack.go:174-
-- 179 and the A_MOD_OFFHAND_DAMAGE_PCT rule in sim/core/spelldata/parse_effects_table.go, applied
-- as a multiplier in sim/core/spell_mod.go:876-878). No class can take up a second weapon through
-- a talent on this client (the simulator lets only hunters, rogues and warriors dual wield), so
-- Score.CanDualWield stays as it is.
--
-- THE WEIGHT. OH_DPS says what a point of off-hand DPS is worth for a character with the rank of
-- the talent the weight was made with (the "assumed" rank). A character with another rank gets
--     OH_DPS x (1 + bonus x rank) / (1 + bonus x assumed)
-- (the half damage is on both sides and cancels). Assumed ranks, from the talent strings of the
-- simulator presets the level 60 weights came from (ui/specs/*/presets.ts at that commit):
--   Fury 5 (FuryTalents, the Fury build of PreBiSFuryEpWeights, and the Dragonkin/Giant build: 5
--   of 5 in both), Combat 2 (Combat SS and Combat Venom, both EP_PRESET_COMBAT_SINISTER: 2 of 2),
--   Assassination 0 (Asn Muti), Subtlety 0 (Sub Hemo, Hemo Seal Fate), Arms 0 (and no off-hand
--   weight at 60), Protection Warrior 0 (Balanced). Hunters: 0 everywhere (the Turret preset has no
--   off-hand weight; the authored ones assume nothing).
-- Below 60 (Data/README.md, "Leveling"): each bracket is (1 - a) x the class leveling profile
-- + a x the spec's level 60 table, a = 0.15, 0.45, 0.75. The profile's off-hand weight is the
-- level 60 one of the class's dual wield tree (README point 4: warrior 1.2 = Fury's 1.21, rogue
-- 1.5 = Combat's 1.49), so it is taken to assume that tree's rank: warrior 5, rogue 2. A hunter's
-- profile (0.1) says nothing of the talent: 0. So a bracket's assumption is the mix of the two
-- parts, each part with its own (Spec.OffHandFactor works it out per bracket); a profile or spec
-- with no off-hand weight adds nothing to the mix.
-- The player's own OH_DPS weight (Stat Weights page) is used as they set it: never scaled.
Spec.OFFHAND = {
	WARRIOR = { spell = 23584, definition = 135464, bonus = 0.05, max = 5, assumed = { FURY = 5, LEVELING = 5 } },
	ROGUE = { spell = 13715, definition = 145965, bonus = 0.50, max = 2, assumed = { COMBAT = 2, LEVELING = 2 } },
	HUNTER = { spell = 1310627, definition = 142607, bonus = 0.10, max = 5, assumed = {} },
}
Spec.BLEND = { 0.15, 0.45, 0.75 }   -- a, bracket by bracket (Data/README.md, "Leveling", point 6)
local PROFILE = "LEVELING"

-- The off-hand weight at each anchor of a spec, and what it would be with no rank of the talent.
local function offAnchorsOf(class, key, s, t)
	local list = offAnchors[s]
	if list then return list end
	local function mult(rank) return 1 + t.bonus * (rank or 0) end
	local ms = mult(t.assumed[key])
	local mp = mult(t.assumed[PROFILE])
	local p = Spec.Info(class, PROFILE)
	local P = p and p.weights.OH_DPS or 0
	local S = s.weights.OH_DPS or 0
	list = {}
	local anchors = anchorsOf(s)
	for i, a in ipairs(anchors) do
		local oh = a.weights.OH_DPS or 0
		local m = ms
		if i < #anchors then
			-- (A bracket: the mix of the profile's and the spec's parts.)
			local blend = Spec.BLEND[i]
			if key == PROFILE then
				m = mp
			elseif blend then
				local mixed = (1 - blend) * P + blend * S
				local none = (1 - blend) * P / mp + blend * S / ms
				m = none > 0 and mixed / none or 1
			end
		end
		list[i] = { level = a.level, oh = oh, oh0 = oh / m }
	end
	offAnchors[s] = list
	return list
end

-- What the spec's off-hand weight is multiplied by for a character with `rank` of the class's
-- off-hand talent at `level`: nil when the class has no such talent or the spec no off-hand weight.
function Spec.OffHandFactor(class, key, level, rank)
	local t = Spec.OFFHAND[class]
	local s = Spec.Info(class, key)
	if not t or not s or type(rank) ~= "number" then return nil end
	local list = offAnchorsOf(class, key, s, t)
	level = math.floor(tonumber(level) or MAX_LEVEL)
	local oh, oh0
	if level >= MAX_LEVEL then
		oh, oh0 = list[#list].oh, list[#list].oh0
	else
		-- (The same slide between anchors as Spec.Weights.)
		local below, above
		for i = 1, #list do
			if list[i].level <= level then below = list[i] else above = above or list[i] end
		end
		if not below then
			oh, oh0 = list[1].oh, list[1].oh0
		elseif not above then
			oh, oh0 = below.oh, below.oh0
		else
			local f = (level - below.level) / (above.level - below.level)
			oh = below.oh + (above.oh - below.oh) * f
			oh0 = below.oh0 + (above.oh0 - below.oh0) * f
		end
	end
	if oh <= 0 then return nil end
	return oh0 * (1 + t.bonus * rank) / oh
end

-- The weights with the off-hand weight set for the character's talent, and what the Gear Advisor
-- says of it: { rank, max, bonus (0.15 = 15% more), name (the game's, or nil), factor }, or the
-- weights unchanged and nil (no such talent, no off-hand weight, the player's own weight for it,
-- or the game cannot say the rank). The same table comes back for the same weights and factor.
local scaled = setmetatable({}, { __mode = "k" })   -- weights -> { factor, w }
function Spec.OffHand(class, key, level, weights)
	local t = Spec.OFFHAND[class]
	if not t or type(weights) ~= "table" or (weights.OH_DPS or 0) <= 0 then return weights, nil end
	local custom = Spec.GetCustom(class, key)
	if type(custom) == "table" and custom.OH_DPS ~= nil then return weights, nil end
	if not Spec.Info(class, key) then return weights, nil end
	local G = ns.Game
	local rank, max, name
	if G.TalentRank then rank, max, name = G.TalentRank(t.spell, t.definition) end
	if type(rank) ~= "number" then return weights, nil end
	local factor = Spec.OffHandFactor(class, key, level, rank)
	if not factor then return weights, nil end
	local info = { rank = rank, max = type(max) == "number" and max > 0 and max or t.max, bonus = t.bonus * rank,
		name = name, factor = factor }
	if math.abs(factor - 1) < 1e-9 then return weights, info end
	local kept = scaled[weights]
	if kept and math.abs(kept.factor - factor) < 1e-12 then return kept.w, info end
	local w = {}
	for k, v in pairs(weights) do w[k] = v end
	w.OH_DPS = weights.OH_DPS * factor
	scaled[weights] = { factor = factor, w = w }
	return w, info
end

-- ---------------------------------------------------------------------------------------------
-- The player
-- ---------------------------------------------------------------------------------------------
-- Core.lua sets these three to read and write the character's saved choice; left alone (the
-- tests, or before the saved variables load) the choice is "auto" and nothing is remembered.
Spec.GetChoice = function() return "auto" end
Spec.GetLast = function() return nil end
Spec.SetLast = function(_key) end

function Spec.Current()
	local G = ns.Game
	local class = G.Class()
	if not class then return nil, "noclass" end
	if not data[class] then return nil, "noweights" end
	local level = G.Level()
	if not level then return nil, "nolevel" end
	local last = Spec.GetLast()
	local trees = G.Trees()
	local key, how = Spec.Resolve(class, Spec.GetChoice(), trees, last)
	if not key then return nil, "noweights" end
	if how == "talents" and key ~= last then Spec.SetLast(key) end
	local weights, custom, offHand
	if key == CUSTOM then
		-- (The off-hand talent scales the base spec's OH_DPS only while the player has not set one.)
		local base, own
		weights, custom, base = Spec.CustomWeights(class, level, trees, last)
		local p = Spec.GetProfile(class)
		own = type(p) == "table" and type(p.weights) == "table" and p.weights or NONE
		if base and own.OH_DPS == nil then weights, offHand = Spec.OffHand(class, base, level, weights) end
		return { class = class, spec = key, level = level, how = how, weights = weights, custom = custom,
			offHand = offHand, base = base }
	end
	weights, custom = Spec.Effective(class, key, level)
	weights, offHand = Spec.OffHand(class, key, level, weights)
	return { class = class, spec = key, level = level, how = how, weights = weights, custom = custom, offHand = offHand }
end
