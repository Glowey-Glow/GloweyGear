-- Weapon speed (Score.lua, WEAPON SPEED; Spec.lua SPEED_PREF): DPS stays the measure, and for the
-- dual-wield specs a main hand slower than usual for its type, or a rogue's off hand faster than
-- usual, is worth a little more. The verdicts here are what a tooltip and the Gear Advisor show
-- (Compare.Evaluate's gain and percent). Before 2026-12-08 every check of a gain from speed failed:
-- speed was never read (Game.ItemSpeed answered nil) and no spec had a speed preference.
local Spec, Stats, Compare, Score = NS.Spec, NS.Stats, NS.Compare, NS.Score

-- The real weights, as the game loads them.
local handle = assert(io.open(ADDON_ROOT .. "/Data/Weights.lua", "r"))
local source = handle:read("*a")
handle:close()
assert(loadstring(source, "@Data/Weights.lua"))("GloweyGear", NS)

local SWORD, DAGGER, MACE, AXE2 = 7, 15, 4, 1
local COMBAT = { { name = "Assassination", spent = 0 }, { name = "Combat", spent = 31 }, { name = "Subtlety", spent = 0 } }
local ASSASSINATION = { { name = "Assassination", spent = 31 }, { name = "Combat", spent = 0 }, { name = "Subtlety", spent = 0 } }
local FURY = { { name = "Arms", spent = 0 }, { name = "Fury", spent = 31 }, { name = "Protection", spent = 0 } }
local ARMS = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 0 }, { name = "Protection", spent = 0 } }

-- The client's usual one-hand speeds (Data/Speeds.lua, build 71309).
local USUAL = { [SWORD] = 2.1, [DAGGER] = 1.6, [MACE] = 2.2 }

local function weapon(loc, sub, dps, speed)
	local link = T.item({ equipLoc = loc, classID = 2, subclassID = sub, raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps } })
	WORLD.speed[T_ident(link)] = speed
	return link
end
local function start(class, trees)
	T.reset()
	T.eq(#Spec.Load(NS.WeightData), 0, "the real data loads")
	for k, v in pairs(USUAL) do WORLD.usual[k] = v end
	WORLD.class, WORLD.level, WORLD.trees = class, 60, trees
end
local function verdict(link)
	local who = Spec.Current()
	return Compare.Evaluate(Stats.Of(link), Compare.FromGame(who), nil, {}), who.weights
end

T.case("the preferences each spec gets, and the ones it does not", function()
	start("ROGUE", COMBAT)
	local function w(class, key, level) return Spec.Weights(class, key, level or 60) end
	T.eq(w("ROGUE", "COMBAT").MH_SPEED, 10, "Combat: main hand 10"); T.eq(w("ROGUE", "COMBAT").OH_SPEED, 5, "off hand 5")
	T.eq(w("ROGUE", "COMBAT", 25).MH_SPEED, 10, "the same below 60 (every bracket)")
	T.eq(w("ROGUE", "ASSASSINATION").MH_SPEED, 10, "Assassination: main hand"); T.eq(w("ROGUE", "ASSASSINATION").OH_SPEED, nil, "no off hand")
	T.eq(w("ROGUE", "SUBTLETY").OH_SPEED, 5, "Subtlety: off hand 5")
	T.eq(w("WARRIOR", "FURY").MH_SPEED, 6, "Fury: main hand 6"); T.eq(w("WARRIOR", "FURY").OH_SPEED, nil, "no off hand")
	for _, s in ipairs({ { "WARRIOR", "ARMS" }, { "WARRIOR", "PROTECTION" }, { "SHAMAN", "ENHANCEMENT" }, { "HUNTER", "SURVIVAL" },
		{ "PALADIN", "RETRIBUTION" }, { "MAGE", "FIRE" } }) do
		T.eq(w(s[1], s[2]).MH_SPEED, nil, s[1] .. " " .. s[2] .. ": none")
	end
	T.eq(NS.WeightData.ROGUE.specs.COMBAT.weights.MH_SPEED, nil, "the shipped data table itself is not changed")
	T.check(Spec.Named("ROGUE", "COMBAT").MH_SPEED, "the Stat Weights page lists it for Combat")
end)

T.case("Combat rogue: a slower main hand of the same DPS is an upgrade; a faster one is not", function()
	start("ROGUE", COMBAT)
	WORLD.worn = { [16] = weapon("INVTYPE_WEAPON", SWORD, 40, 2.1), [17] = weapon("INVTYPE_WEAPON", SWORD, 40, 2.1) }
	local v, wt = verdict(weapon("INVTYPE_WEAPON", SWORD, 40, 2.7))
	T.near(v.gain, 40 * wt.MH_DPS * 0.10 * 0.6, "0.6 s slower: 10% of its DPS worth per second, 6% in all")
	T.check(v.gain > 0 and (v.pct or 0) > 0, "shown as better (" .. tostring(v.pct) .. "%)")
	T.eq(v.group, "MAINHAND", "as the main hand")
	v = verdict(weapon("INVTYPE_WEAPONMAINHAND", SWORD, 40, 1.5))
	T.check(v.gain < 0, "a main-hand-only sword 0.6 s faster: not an upgrade")
	v = verdict(weapon("INVTYPE_WEAPON", SWORD, 40, 1.5))
	T.eq(v.group, "OFFHAND", "a one-hand sword 0.6 s faster goes to the off hand")
	T.near(v.gain, 40 * wt.OH_DPS * 0.05 * 0.6, "where faster is the preference")
	-- DPS still decides: 2 DPS more on a faster sword beats the speed.
	v = verdict(weapon("INVTYPE_WEAPON", SWORD, 42, 1.8))
	T.check(v.gain > 0, "a faster sword with more DPS is still an upgrade")
end)

T.case("Combat rogue: a faster off hand of the same DPS is an upgrade", function()
	start("ROGUE", COMBAT)
	WORLD.worn = { [16] = weapon("INVTYPE_WEAPON", SWORD, 40, 2.1), [17] = weapon("INVTYPE_WEAPON", SWORD, 30, 2.1) }
	local v, wt = verdict(weapon("INVTYPE_WEAPONOFFHAND", SWORD, 30, 1.5))
	T.near(v.gain, 30 * wt.OH_DPS * 0.05 * 0.6, "0.6 s faster: 5% of its DPS worth per second")
	T.eq(v.group, "OFFHAND", "as the off hand")
	-- a one-hander that fits either hand, judged as the off hand (Compare's offScore)
	v = verdict(weapon("INVTYPE_WEAPON", SWORD, 30, 1.5))
	T.eq(v.group, "OFFHAND", "a one-hand sword of 30 DPS goes to the off hand")
	T.near(v.gain, 30 * wt.OH_DPS * 0.05 * 0.6, "with the off hand's preference, not the main hand's")
end)

T.case("speed counts inside a weapon type only: a usual dagger and a usual sword are even", function()
	start("ROGUE", ASSASSINATION)
	WORLD.worn = { [16] = weapon("INVTYPE_WEAPON", DAGGER, 40, 1.6), [17] = weapon("INVTYPE_WEAPON", DAGGER, 40, 1.6) }
	local v = verdict(weapon("INVTYPE_WEAPON", SWORD, 40, 2.1))
	T.near(v.gain, 0, "a sword is not better for being slower than a dagger")
	local slow, wt = verdict(weapon("INVTYPE_WEAPON", DAGGER, 40, 1.9))
	T.near(slow.gain, 40 * wt.MH_DPS * 0.10 * 0.3, "a slow dagger beats a usual one (Backstab, Ambush)")
end)

T.case("Fury: main hand only; Arms (a two-hander): none", function()
	start("WARRIOR", FURY)
	WORLD.worn = { [16] = weapon("INVTYPE_WEAPON", MACE, 40, 2.2), [17] = weapon("INVTYPE_WEAPONOFFHAND", MACE, 40, 2.2) }
	local v, wt = verdict(weapon("INVTYPE_WEAPON", MACE, 40, 2.8))
	T.near(v.gain, 40 * wt.MH_DPS * 0.06 * 0.6, "a slower main hand: 6% per second")
	v = verdict(weapon("INVTYPE_WEAPONOFFHAND", MACE, 40, 1.6))
	T.near(v.gain, 0, "a faster off hand: no preference")
	start("WARRIOR", ARMS)
	WORLD.worn = { [16] = weapon("INVTYPE_2HWEAPON", AXE2, 50, 3.3) }
	v = verdict(weapon("INVTYPE_2HWEAPON", AXE2, 50, 3.8))
	T.near(v.gain, 0, "two-handers: DPS only")
end)

T.case("set to 0 on the Stat Weights page, the preference is off", function()
	start("ROGUE", COMBAT)
	local old = Spec.GetCustom
	Spec.GetCustom = function(class, key) if class == "ROGUE" and key == "COMBAT" then return { MH_SPEED = 0 } end end
	Spec.Touched()
	WORLD.worn = { [16] = weapon("INVTYPE_WEAPON", SWORD, 40, 2.1), [17] = weapon("INVTYPE_WEAPON", SWORD, 40, 2.1) }
	T.near(verdict(weapon("INVTYPE_WEAPON", SWORD, 40, 2.7)).gain, 0, "no gain from speed")
	Spec.GetCustom = old
	Spec.Touched()
end)

T.case("Custom: Main Hand Speed and Off Hand Speed boxes score as set", function()
	start("MAGE", nil)
	WORLD.class = "MAGE"
	local oldChoice, oldProfile = Spec.GetChoice, Spec.GetProfile
	Spec.GetChoice = function() return Spec.CUSTOM end
	Spec.GetProfile = function() return { base = Spec.BASE_NONE, weights = { MH_DPS = 1, MH_SPEED = 20 } } end
	Spec.Touched()
	WORLD.worn = { [16] = weapon("INVTYPE_WEAPON", SWORD, 20, 2.1) }
	T.near(verdict(weapon("INVTYPE_WEAPON", SWORD, 20, 2.6)).gain, 20 * 1 * 0.20 * 0.5, "20% per second, 0.5 s slower")
	Spec.GetChoice, Spec.GetProfile = oldChoice, oldProfile
	Spec.Touched()
end)

T.case("no speed known (an item the client did not have): DPS alone, as before", function()
	start("ROGUE", COMBAT)
	WORLD.worn = { [16] = weapon("INVTYPE_WEAPON", SWORD, 40, 2.1), [17] = weapon("INVTYPE_WEAPON", SWORD, 40, 2.1) }
	local link = T.item({ equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = SWORD, raw = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40 } })
	T.near(verdict(link).gain, 0, "even")
	T.eq(Stats.Of(link).stats.MH_SLOW, nil, "no speed, nothing to prefer")
	-- the speed itself is never scored per second
	T.near(Score.Value({ MH_SPEED = 2.6, MH_DPS = 10 }, { MH_DPS = 1, MH_SPEED = 10 }), 10, "MH_SPEED is a preference, not a per-second weight")
end)

return T.done()
