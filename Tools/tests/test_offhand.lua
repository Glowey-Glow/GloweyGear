-- Spec.lua, "The off hand": the talents that make an off-hand weapon hit harder (Dual Wield
-- Specialization for warriors and rogues, Predator's Edge for hunters) scale the off-hand weight
-- by the character's rank against the rank the weights were made with; and through it the
-- verdict between a two-hander and two weapons.
local Spec, Stats, Compare = NS.Spec, NS.Stats, NS.Compare

local function spec(tab, weights, brackets, more)
	local s = { tab = tab, role = "melee", source = "authored", confidence = "low", weights = weights, brackets = brackets }
	for k, v in pairs(more or {}) do s[k] = v end
	return s
end
local function upTo(level, w) return { upTo = level, weights = w } end

-- Stand-in data, made the way Data/README.md says the real brackets are: (1 - a) x the profile
-- + a x the spec's level 60 table, a = 0.15, 0.45, 0.75.
local function data()
	return {
		format = 1,
		WARRIOR = {
			default = "LEVELING", order = { "ARMS", "FURY", "LEVELING" },
			specs = {
				ARMS = spec(1, { STR = 1, MH_DPS = 2 }, { upTo(19, { OH_DPS = 1.02 }) }),
				FURY = spec(2, { STR = 1, MH_DPS = 2, OH_DPS = 1.25 },
					{ upTo(19, { OH_DPS = 1.2075 }), upTo(39, { OH_DPS = 1.2225 }), upTo(59, { OH_DPS = 1.2375 }) }),
				LEVELING = spec(3, { STR = 1, MH_DPS = 2, OH_DPS = 1.2 }, { upTo(19, {}), upTo(39, {}), upTo(59, {}) },
					{ manual = true }),
			},
		},
		ROGUE = {
			default = "COMBAT", order = { "ASSASSINATION", "COMBAT", "LEVELING" },
			specs = {
				ASSASSINATION = spec(1, { AGI = 1, MH_DPS = 2, OH_DPS = 2 }, { upTo(19, { OH_DPS = 1.575 }) }),
				COMBAT = spec(2, { AGI = 1, MH_DPS = 2, OH_DPS = 1.5 }),
				LEVELING = spec(3, { AGI = 1, MH_DPS = 2, OH_DPS = 1.5 }, nil, { manual = true }),
			},
		},
		HUNTER = { default = "SURVIVAL", order = { "SURVIVAL" }, specs = { SURVIVAL = spec(3, { AGI = 1, OH_DPS = 0.5 }) } },
		PALADIN = { default = "RETRIBUTION", order = { "RETRIBUTION" },
			specs = { RETRIBUTION = spec(3, { STR = 1, MH_DPS = 2, OH_DPS = 1 }) } },
	}
end

local DWS_WARRIOR, DWS_ROGUE, PREDATORS_EDGE = 23584, 13715, 1310627
local FURY_TREES = { { name = "Arms", spent = 0 }, { name = "Fury", spent = 21 }, { name = "Protection", spent = 0 } }

T.case("the talents: spell IDs, bonus per rank, ranks, what each preset assumed", function()
	local O = Spec.OFFHAND
	T.eq(O.WARRIOR.spell, DWS_WARRIOR, "warrior spell"); T.near(O.WARRIOR.bonus, 0.05, "+5% a rank"); T.eq(O.WARRIOR.max, 5, "5 ranks")
	T.eq(O.ROGUE.spell, DWS_ROGUE, "rogue spell"); T.near(O.ROGUE.bonus, 0.50, "+50% a rank (client curve 128136: 50, 100)"); T.eq(O.ROGUE.max, 2, "2 ranks")
	T.eq(O.HUNTER.spell, PREDATORS_EDGE, "hunter spell"); T.near(O.HUNTER.bonus, 0.10, "+10% a rank"); T.eq(O.HUNTER.max, 5, "5 ranks")
	T.eq(O.WARRIOR.assumed.FURY, 5, "Fury preset: 5 of 5"); T.eq(O.ROGUE.assumed.COMBAT, 2, "Combat preset: 2 of 2")
	T.eq(O.ROGUE.assumed.ASSASSINATION, nil, "Assassination preset: none"); T.eq(O.ROGUE.assumed.SUBTLETY, nil, "Subtlety: none")
	for _, class in ipairs({ "PALADIN", "SHAMAN", "DRUID", "PRIEST", "MAGE", "WARLOCK" }) do
		T.eq(O[class], nil, class .. " has no off-hand talent")
	end
end)

T.case("weight scaling at 60: no rank, part, all, and the rank the weights assume", function()
	T.reset()
	T.eq(#Spec.Load(data()), 0, "stand-in data loads")
	T.near(Spec.OffHandFactor("WARRIOR", "FURY", 60, 5), 1, "Fury with 5 of 5: as the preset")
	T.near(Spec.OffHandFactor("WARRIOR", "FURY", 60, 0), 1 / 1.25, "Fury with none: 1 / 1.25")
	T.near(Spec.OffHandFactor("WARRIOR", "FURY", 60, 3), 1.15 / 1.25, "Fury with 3: 1.15 / 1.25")
	T.near(Spec.OffHandFactor("ROGUE", "COMBAT", 60, 0), 1 / 2, "Combat with none: 1 / 2")
	T.near(Spec.OffHandFactor("ROGUE", "COMBAT", 60, 1), 1.5 / 2, "Combat with 1 of 2: 1.5 / 2")
	T.near(Spec.OffHandFactor("ROGUE", "ASSASSINATION", 60, 2), 2, "Assassination preset had none: 2 of 2 is 2 (+100%)")
	T.near(Spec.OffHandFactor("HUNTER", "SURVIVAL", 60, 3), 1.3, "Predator's Edge 3: +30%")
	T.near(Spec.OffHandFactor("HUNTER", "SURVIVAL", 60, 0), 1, "no rank, none assumed: unchanged")
	T.eq(Spec.OffHandFactor("WARRIOR", "ARMS", 60, 5), nil, "Arms at 60 has no off-hand weight: nothing to scale")
	T.eq(Spec.OffHandFactor("PALADIN", "RETRIBUTION", 60, 5), nil, "a class with no such talent")
	T.eq(Spec.OffHandFactor("WARRIOR", "FURY", 60, nil), nil, "a rank the game cannot say")
end)

T.case("weight scaling below 60: each bracket's assumption is the mix of the profile's and the spec's", function()
	Spec.Load(data())
	-- warrior: profile and Fury both assume 5, so every level reads 1 / 1.25 with none
	for _, level in ipairs({ 5, 10, 25, 45, 55, 59 }) do
		T.near(Spec.OffHandFactor("WARRIOR", "FURY", level, 0), 0.8, "Fury with none at " .. level)
		T.near(Spec.OffHandFactor("WARRIOR", "FURY", level, 2), 1.1 / 1.25, "Fury with 2 at " .. level)
	end
	T.near(Spec.OffHandFactor("WARRIOR", "ARMS", 10, 0), 0.8, "Arms' low-level off-hand weight is the profile's: 5 assumed")
	T.near(Spec.OffHandFactor("WARRIOR", "LEVELING", 30, 5), 1, "the profile itself assumes 5")
	-- rogue Assassination at its first bracket: 0.85 x 1.5 (profile, 2 assumed: x 2) + 0.15 x 2 (preset, none)
	local none = 0.85 * 1.5 / 2 + 0.15 * 2
	T.near(Spec.OffHandFactor("ROGUE", "ASSASSINATION", 10, 0), none / 1.575, "Assassination at 10, none")
	T.near(Spec.OffHandFactor("ROGUE", "ASSASSINATION", 10, 2), none * 2 / 1.575, "Assassination at 10, 2 of 2")
	-- between its anchors (10 and 60) the off-hand weight and its no-talent value slide in a line
	local t = (35 - 10) / 50
	local oh, oh0 = 1.575 + (2 - 1.575) * t, none + (2 - none) * t
	T.near(Spec.OffHandFactor("ROGUE", "ASSASSINATION", 35, 0), oh0 / oh, "Assassination at 35, none")
	T.near(Spec.Weights("ROGUE", "ASSASSINATION", 35).OH_DPS, oh, "the same slide as Spec.Weights")
end)

T.case("the talent rank read from the game sets the weights who is scored with", function()
	T.reset()
	Spec.Load(data())
	WORLD.class, WORLD.level, WORLD.trees = "WARRIOR", 60, FURY_TREES
	local plain = Spec.Effective("WARRIOR", "FURY", 60)
	WORLD.talents = { [DWS_WARRIOR] = { 3, 5, "Dual Wield Specialization" } }
	local who = Spec.Current()
	T.eq(who.spec, "FURY", "Fury")
	T.near(who.weights.OH_DPS, 1.25 * 1.15 / 1.25, "off-hand weight for 3 of 5")
	T.near(who.weights.MH_DPS, 2, "nothing else changes"); T.near(who.weights.STR, 1, "nothing else changes")
	T.near(plain.OH_DPS, 1.25, "the recommendation itself is left alone")
	T.eq(who.offHand.rank, 3, "rank"); T.eq(who.offHand.max, 5, "max"); T.near(who.offHand.bonus, 0.15, "15% more")
	T.eq(who.offHand.name, "Dual Wield Specialization", "the game's name")
	T.eq(Spec.Current().weights, who.weights, "the same talent: the same table (no WhoChanged for nothing)")
	WORLD.talents = { [DWS_WARRIOR] = { 5, 5 } }
	who = Spec.Current()
	T.eq(who.weights, plain, "5 of 5, as the preset: the recommendation's own table")
	T.eq(who.offHand.rank, 5, "still said")
	WORLD.talents = {}
	who = Spec.Current()
	T.near(who.weights.OH_DPS, 1, "the talent not taken: 0 ranks"); T.eq(who.offHand.rank, 0, "rank 0")
	WORLD.talents = nil
	who = Spec.Current()
	T.eq(who.weights, plain, "the game cannot say: unchanged"); T.eq(who.offHand, nil, "and nothing said")
	-- the player's own off-hand weight is theirs
	WORLD.talents = { [DWS_WARRIOR] = { 0, 5 } }
	local before = Spec.GetCustom
	Spec.GetCustom = function() return { OH_DPS = 3 } end
	Spec.Touched()
	who = Spec.Current()
	T.near(who.weights.OH_DPS, 3, "the player's own weight is used as set"); T.eq(who.offHand, nil, "not said")
	Spec.GetCustom = before
	Spec.Touched()
	-- no such talent for the class
	WORLD.class = "PALADIN"
	WORLD.trees = { { name = "Holy", spent = 0 }, { name = "Protection", spent = 0 }, { name = "Retribution", spent = 9 } }
	who = Spec.Current()
	T.near(who.weights.OH_DPS, 1, "a paladin: unchanged"); T.eq(who.offHand, nil, "nothing said")
	T.eq(WORLD.calls.TalentRank and WORLD.calls.TalentRank > 0, true, "the rank is asked of the game")
end)

local function arm(loc, dps, raw, sub)
	raw = raw or {}
	raw.ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps
	return T.item({ equipLoc = loc, classID = 2, subclassID = sub or ((loc == "INVTYPE_2HWEAPON") and 1 or 7), raw = raw })
end

T.case("a two-hander against two weapons: the verdict flips with the talent", function()
	T.reset()
	Spec.Load(data())
	WORLD.class, WORLD.level, WORLD.trees = "WARRIOR", 60, FURY_TREES
	local main, off = arm("INVTYPE_WEAPON", 20), arm("INVTYPE_WEAPON", 20)
	WORLD.worn = { [16] = main, [17] = off }
	local axe = Stats.Of(arm("INVTYPE_2HWEAPON", 31.5))
	local function gain(rank)
		WORLD.talents = { [DWS_WARRIOR] = { rank, 5 } }
		local c = Compare.FromGame(Spec.Current())
		return Compare.Evaluate(axe, c, nil, {}).gain
	end
	-- the pair: 20 x 2 main hand + 20 x off-hand weight; the axe: 31.5 x 2 = 63
	T.near(gain(5), 63 - (40 + 20 * 1.25), "5 of 5: the pair (65) beats the axe")
	T.near(gain(0), 63 - (40 + 20 * 1.0), "none: the axe beats the pair (60)")
	T.check(gain(5) < 0 and gain(0) > 0, "no upgrade with the talent, an upgrade without it")
	-- and the other way: holding the axe, the second weapon of a pair
	WORLD.worn = { [16] = T.link(axe.id, nil, axe.name) }
	WORLD.bags = { main }
	local offRec = Stats.Of(off)
	local function offGain(rank)
		WORLD.talents = { [DWS_WARRIOR] = { rank, 5 } }
		local c = Compare.FromGame(Spec.Current())
		return Compare.Evaluate(offRec, c, nil, {}).gain
	end
	local g5 = offGain(5)
	T.near(g5, (40 + 25) - 63, "5 of 5: the pair is an upgrade over the axe")
	T.check(offGain(0) < 0, "none: it is not")
end)

T.case("no talent to read: verdicts as before", function()
	T.reset()
	Spec.Load(data())
	WORLD.class, WORLD.level, WORLD.trees = "WARRIOR", 60, FURY_TREES
	WORLD.worn = { [16] = arm("INVTYPE_WEAPON", 20), [17] = arm("INVTYPE_WEAPON", 20) }
	local axe = Stats.Of(arm("INVTYPE_2HWEAPON", 31.5))
	local who = Spec.Current()
	T.eq(who.weights, Spec.Effective("WARRIOR", "FURY", 60), "the recommendation as it is")
	T.near(Compare.Evaluate(axe, Compare.FromGame(who), nil, {}).gain, -2, "the gain the weights give")
end)

T.case("the real weights: Fury at 25, a two-hand axe against a sabre and a hammer", function()
	T.reset()
	local handle = assert(io.open(ADDON_ROOT .. "/Data/Weights.lua", "r"))
	local source = handle:read("*a")
	handle:close()
	assert(loadstring(source, "@Data/Weights.lua"))("GloweyGear", NS)
	T.eq(#Spec.Load(NS.WeightData), 0, "the real data loads")
	-- (Every warrior anchor assumes 5 of 5, so none is 1 / 1.25 at every level; same for Combat.)
	for _, level in ipairs({ 1, 10, 25, 40, 59, 60 }) do
		T.near(Spec.OffHandFactor("WARRIOR", "FURY", level, 0), 0.8, "Fury, none, level " .. level)
		T.near(Spec.OffHandFactor("WARRIOR", "ARMS", level < 60 and level or 59, 0), 0.8, "Arms, none, level " .. level)
		T.near(Spec.OffHandFactor("ROGUE", "COMBAT", level, 0), 1 / 2, "Combat, none, level " .. level)
	end
	T.near(Spec.OffHandFactor("ROGUE", "SUBTLETY", 60, 2), 2, "Subtlety preset had none")
	WORLD.class, WORLD.level, WORLD.trees = "WARRIOR", 25, FURY_TREES
	local sabre = arm("INVTYPE_WEAPON", 16.7, { ITEM_MOD_STAMINA_SHORT = 2, ITEM_MOD_SPIRIT_SHORT = 5 }, 7)
	local hammer = arm("INVTYPE_WEAPON", 16.2, {}, 4)
	WORLD.worn = { [16] = sabre, [17] = hammer }
	local axe = Stats.Of(arm("INVTYPE_2HWEAPON", 20.3, { ITEM_MOD_STRENGTH_SHORT = 7, ITEM_MOD_AGILITY_SHORT = 7 }, 1))
	local oh25 = Spec.Weights("WARRIOR", "FURY", 25).OH_DPS
	local function gain(rank)
		WORLD.talents = { [DWS_WARRIOR] = { rank, 5 } }
		return Compare.Evaluate(axe, Compare.FromGame(Spec.Current()), nil, {}).gain
	end
	local g0, g5 = gain(0), gain(5)
	T.near(g0 - g5, 16.2 * oh25 * 0.2, "with none the hammer is worth a fifth less, and the axe gains that much more")
	T.check(g0 > 0 and g5 > 0, "the axe wins either way here (" .. g0 .. " / " .. g5 .. ")")
end)

return T.done()
