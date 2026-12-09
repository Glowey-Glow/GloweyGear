-- Glowey's Gear: what an item is worth to a spec, and whether the character can wear it.
--
--   Score.Value(stats, weights)        -> number
--   Score.SpeedWorth(stats, weights, hand) -> what the weapon speed preference adds ("MH" or "OH")
--   Score.CanDualWield(who)            -> boolean
--   Score.Usable(rec, who, opts)       -> usable, reason, atLevel
--        who  = { class = "WARRIOR", level = 23 }
--        opts = { bestArmor = true }   only the heaviest armor type the class wears now
--        reason: nil when usable, else "level" (wearable at atLevel), "class" (the item is for
--                other classes or races: Data/Limits.lua), "armor", "weapon", "skill"
--                (a weapon type the class can train but the character has not), "dualwield",
--                "tool" (a fishing pole, a mining pick: never advice), "lighter" (bestArmor)
--
-- Pure Lua apart from ns.Game.KnowsSkill, ns.Game.KnowsSpell and ns.Game.RaceID.

local _, ns = ...

local Score = {}
ns.Score = Score

-- ---------------------------------------------------------------------------------------------
-- The score
-- ---------------------------------------------------------------------------------------------
-- score = the sum over the item's stats of (amount x the spec's weight for that stat), plus the
-- weapon speed preference below. A stat the spec has no weight for adds nothing; a negative weight
-- takes away. Nothing else is derived, capped or scaled here: the weights say everything
-- (design/data-format.md, rule 5). The number has no unit of its own; only differences and ratios
-- between two scores made with the same weights mean anything, which is all Compare and Rank use.
--
-- WEAPON SPEED. DPS is the measure of a weapon; speed only tips the balance, inside a weapon type.
-- The weights MH_SPEED and OH_SPEED are not "per second" weights but a preference, in percent of
-- the hand's DPS worth per second:
--   MH_SPEED  a main-hand one-hander that is s seconds SLOWER than usual for its type adds
--             MH_DPS x weight(MH_DPS) x MH_SPEED / 100 x s       (faster: s < 0, it takes away)
--   OH_SPEED  an off-hand one-hander that is s seconds FASTER than usual adds
--             OH_DPS x weight(OH_DPS) x OH_SPEED / 100 x s
-- "Usual" is the median speed of the client's one-hand weapons of that type (Data/Speeds.lua:
-- daggers 1.6, one-handed swords and axes 2.1, maces 2.2, fist weapons 2.0 in build 71309), read
-- by Stats as MH_SLOW / OH_SLOW. Measuring inside the type keeps a dagger spec on daggers: a slow
-- dagger beats a fast one, a sword never beats a dagger for being slower. Two-handers and ranged
-- weapons have no preference (RANGED_SPEED counts for nothing).
-- Why the directions (from the client's own spell data; Spec.lua SPEED_PREF says which spec has
-- which): a special attack that adds "normal weapon damage" (Sinister Strike, Backstab, Ambush,
-- Hemorrhage, Whirlwind, Overpower; SpellEffect 121 / 31) adds the weapon's own damage roll, and
-- that roll is DPS x speed (ItemDamage x ItemDelay), so at the same DPS a slower main hand hits
-- harder with every special while its white damage per second is the same. Sinister Strike,
-- Backstab, Ambush and Hemorrhage strike with the main hand, so a rogue's off hand mostly swings,
-- and a poison's "Each strike has a chance" is a roll per hit: at the same DPS a faster off hand
-- lands more of them.
local PREF = { MH_SPEED = true, OH_SPEED = true, RANGED_SPEED = true }
Score.PREF = PREF

function Score.SpeedWorth(stats, weights, hand)
	if not stats or not weights then return 0 end
	if hand == "OH" then
		local p, slow = weights.OH_SPEED, stats.OH_SLOW
		if not p or p == 0 or not slow then return 0 end
		return (stats.OH_DPS or 0) * (weights.OH_DPS or 0) * p / 100 * -slow
	end
	local p, slow = weights.MH_SPEED, stats.MH_SLOW
	if not p or p == 0 or not slow then return 0 end
	return (stats.MH_DPS or 0) * (weights.MH_DPS or 0) * p / 100 * slow
end

function Score.Value(stats, weights)
	local total = 0
	if not stats or not weights then return total end
	for key, amount in pairs(stats) do
		local w = weights[key]
		if w and not PREF[key] then total = total + amount * w end
	end
	if weights.MH_SPEED or weights.OH_SPEED then
		total = total + Score.SpeedWorth(stats, weights, "MH") + Score.SpeedWorth(stats, weights, "OH")
	end
	return total
end

-- ---------------------------------------------------------------------------------------------
-- Who can wear what
-- ---------------------------------------------------------------------------------------------
-- Item class and subclass numbers are the game's own enums (DOC ItemConstantsDocumentation /
-- Enum.ItemArmorSubclass, Enum.ItemWeaponSubclass): armor 1 cloth, 2 leather, 3 mail, 4 plate,
-- 6 shield, 7 libram, 8 idol, 9 totem; weapons as named below.
local WEAPON, ARMOR = 2, 4

local AXE, AXE2, BOW, GUN, MACE, MACE2, POLEARM, SWORD, SWORD2 = 0, 1, 2, 3, 4, 5, 6, 7, 8
-- (14 is the client's Miscellaneous weapon subclass, Enum.ItemWeaponSubclass.Generic: mining picks,
-- skinning knives, hammers, held props; never advice.)
local STAFF, FIST, TOOL, DAGGER, THROWN, CROSSBOW, WAND, FISHING = 10, 13, 14, 15, 16, 18, 19, 20

local function set(...)
	local t = {}
	for i = 1, select("#", ...) do t[(select(i, ...))] = true end
	return t
end

-- What each class can ever wear and wield, as the client's own tables say (build 71309, checked
-- 2026-12-08 against the local export):
--   armor, shield, relic  ChrClasses.ArmorTypeMask (bit n = armor subclass n): warrior 127 (to
--              plate, shield), paladin 2303 (plate, shield, libram), hunter 47 (mail), rogue 39
--              (leather), priest, mage, warlock 35 (cloth), shaman 2671 (mail, shield, totem),
--              druid 2343 (leather, idol);
--   armor40    SkillRaceClassInfo MinLevel 40: Plate Mail (293) for warrior and paladin, Mail
--              (413) for hunter and shaman;
--   weapons    SkillLineAbility ClassMask of each weapon skill's spell (One-Handed Axes 196,
--              Two-Handed Axes 197, Maces 198, Two-Handed Maces 199, Polearms 200, Swords 201,
--              Two-Handed Swords 202, Staves 227, Bows 264, Guns 266, Daggers 1180, Thrown 2567,
--              Wands 5009, Crossbows 5011, Fist Weapons 15590), matching SkillRaceClassInfo;
--   dual       Dual Wield (674): SkillRaceClassInfo MinLevel 10 for rogues, 20 for warriors and
--              hunters. Shamans also have the skill line (SkillLineAbility acquire method 3; no
--              talent of the client teaches it): Score.CanDualWield then asks whether 674 is known.
--   armor      the heaviest armor type from level 1
--   armor40    the heavier type the class learns at level 40, when it has one
--   shield     can use shields
--   relic      the armor subclass of its relic (libram, idol, totem), when it has one
--   weapons    the weapon types it can train
--   dual       the level it can hold a weapon in the off hand from, when it can
local CAN = {
	WARRIOR = { armor = 3, armor40 = 4, shield = true, dual = 20,
		weapons = set(AXE, AXE2, BOW, GUN, MACE, MACE2, POLEARM, SWORD, SWORD2, STAFF, FIST, DAGGER, THROWN, CROSSBOW) },
	PALADIN = { armor = 3, armor40 = 4, shield = true, relic = 7,
		weapons = set(AXE, AXE2, MACE, MACE2, POLEARM, SWORD, SWORD2) },
	HUNTER = { armor = 2, armor40 = 3, dual = 20,
		weapons = set(AXE, AXE2, BOW, GUN, POLEARM, SWORD, SWORD2, STAFF, FIST, DAGGER, THROWN, CROSSBOW) },
	ROGUE = { armor = 2, dual = 10,
		weapons = set(AXE, BOW, GUN, MACE, SWORD, FIST, DAGGER, THROWN, CROSSBOW) },
	PRIEST = { armor = 1, weapons = set(MACE, STAFF, DAGGER, WAND) },
	SHAMAN = { armor = 2, armor40 = 3, shield = true, relic = 9,
		weapons = set(AXE, AXE2, MACE, MACE2, STAFF, FIST, DAGGER) },
	MAGE = { armor = 1, weapons = set(SWORD, STAFF, DAGGER, WAND) },
	WARLOCK = { armor = 1, weapons = set(SWORD, STAFF, DAGGER, WAND) },
	DRUID = { armor = 2, relic = 8, weapons = set(MACE, MACE2, POLEARM, STAFF, FIST, DAGGER) },
}
Score.CAN = CAN

-- Weapon types learned only from a level on: Polearms, SkillRaceClassInfo MinLevel 20 for every
-- class that has it (warrior, paladin, hunter, druid).
local WEAPON_LEVEL = { [POLEARM] = 20 }
Score.WEAPON_LEVEL = WEAPON_LEVEL

-- The level a weapon master can first teach this weapon type's skill to the character, when that
-- is above the character's level; nil when it can be trained now (or it is not a weapon type).
-- Polearms is the only weapon skill line with a SkillRaceClassInfo MinLevel (20) in build 71309.
function Score.TrainLevel(subclassID, level)
	local from = subclassID and WEAPON_LEVEL[subclassID]
	if from and (tonumber(level) or 1) < from then return from end
	return nil
end

-- Weapon subclass -> the skill line the character must have learned to wield it now. The
-- numbers are the client's own: its character sheet maps each weapon subclass to the skill it
-- shows for it (FX Blizzard_UIPanels_Game\Camelot\PaperDollFrameStats.lua:22-38,
-- WEAPON_SUBCLASS_TO_SKILL_ID; the same IDs by name in PaperDollFrameConstants.lua:1-16). Note
-- that it files the fist-weapon subclass under Unarmed (162), which every character has, and
-- not under Fist Weapons (473). A class can often train a type it has not learned yet (a weapon
-- master teaches it): such a weapon is not advice until it is learned.
local SKILL = {
	[SWORD] = 43, [AXE] = 44, [BOW] = 45, [GUN] = 46, [MACE] = 54, [SWORD2] = 55,
	[STAFF] = 136, [MACE2] = 160, [FIST] = 162, [AXE2] = 172, [DAGGER] = 173,
	[THROWN] = 176, [CROSSBOW] = 226, [WAND] = 228, [POLEARM] = 229,
}
Score.SKILL = SKILL

local DUAL_WIELD = 674   -- the Dual Wield spell, for a character taught it some other way

-- Armor pieces whose armor type says nothing about who can wear them.
local ANY_ARMOR = { INVTYPE_CLOAK = true, INVTYPE_NECK = true, INVTYPE_FINGER = true,
	INVTYPE_TRINKET = true, INVTYPE_HOLDABLE = true }

-- Whether any weapon skill can be read at all: every character has at least one, so when the
-- game shows none the answer is "cannot say" and the class table alone decides. Asked once per
-- evaluation pass (Score.Fresh() starts a new one).
local skills
local ranks = {}          -- profession skill line -> Game.SkillRank's answer (UNSAID for "cannot say")
local UNSAID = -1
function Score.Fresh()
	skills = nil
	for line in pairs(ranks) do ranks[line] = nil end
end

-- The profession skill an item asks for and the character lacks: line, rank needed, rank held
-- (false: the profession is not learned); nothing when the item asks for none, the character has
-- it, or the game cannot say what the character has (then the item is not held back). The items
-- are the client's own list (Data/Requirements.lua: ns.ItemSkill, itemID -> { line, rank }).
function Score.NeedsProfession(itemID)
	local need = itemID and ns.ItemSkill and ns.ItemSkill[itemID]
	if not need then return nil end
	local line, rank = need[1], need[2] or 0
	local have = ranks[line]
	if have == nil then
		have = ns.Game.SkillRank and ns.Game.SkillRank(line)
		if have == nil then have = UNSAID end
		ranks[line] = have
	end
	if have == UNSAID then return nil end
	if have == false or have < rank then return line, rank, have end
	return nil
end

local function knows(line)
	if skills == nil then
		skills = false
		local any, known = false, {}
		for _, id in pairs(SKILL) do
			local has = ns.Game.KnowsSkill(id)
			if has == true then any, known[id] = true, true end
		end
		if any then skills = known end
	end
	return not skills or skills[line] == true
end

-- Whether the character can hold a weapon in the off hand now: the class's level for it, or
-- the Dual Wield spell learned some other way.
function Score.CanDualWield(who)
	local can = CAN[who.class]
	if not can then return false end
	if can.dual and (who.level or 1) >= can.dual then return true end
	return ns.Game.KnowsSpell(DUAL_WIELD) and true or false
end

-- Whether the item's own class or race limit leaves the character out (the client's
-- ItemSparse.AllowableClass / AllowableRace, Data/Limits.lua: the game says it only in tooltip
-- text, "Classes: Druid"). An unknown race (the game would not say) holds nothing back.
function Score.Barred(itemID, class)
	if not itemID then return false end
	local mask = ns.ItemClass and ns.ItemClass[itemID]
	if mask then
		local bit = ns.ClassBit and ns.ClassBit[class]
		if not bit or mask % (bit * 2) < bit then return true end
	end
	local races = ns.ItemRace and ns.ItemRace[itemID]
	if races then
		local race = ns.Game.RaceID and ns.Game.RaceID()
		if race then
			for i = 1, #races do
				if races[i] == race then return false end
			end
			return true
		end
	end
	return false
end

function Score.Usable(rec, who, opts)
	local can = CAN[who.class]
	local level = who.level or 1
	local atLevel = rec.minLevel or 0
	if not can then return false, "armor", atLevel end
	-- (First: a level or a profession never makes another class's item wearable.)
	if Score.Barred(rec.id, who.class) then return false, "class", atLevel end
	local sub = rec.subclassID

	if rec.classID == ARMOR and not ANY_ARMOR[rec.equipLoc] and sub then
		if sub >= 1 and sub <= 4 then
			if sub > can.armor then
				if not (can.armor40 and sub <= can.armor40) then return false, "armor", atLevel end
				if atLevel < 40 then atLevel = 40 end
			end
			if opts and opts.bestArmor then
				-- The heaviest type the character wears today; lighter pieces are left out.
				local best = (can.armor40 and level >= 40) and can.armor40 or can.armor
				if sub < best then return false, "lighter", atLevel end
			end
		elseif sub == 6 then
			if not can.shield then return false, "armor", atLevel end
		elseif sub >= 7 and sub <= 11 then
			if can.relic ~= sub then return false, "armor", atLevel end
		end
	elseif rec.classID == WEAPON and sub then
		if sub == TOOL or sub == FISHING then return false, "tool", atLevel end
		if not can.weapons[sub] then return false, "weapon", atLevel end
		if WEAPON_LEVEL[sub] and atLevel < WEAPON_LEVEL[sub] then atLevel = WEAPON_LEVEL[sub] end
		if rec.equipLoc == "INVTYPE_WEAPONOFFHAND" and not Score.CanDualWield(who) then
			local from = can.dual
			if not from then return false, "dualwield", atLevel end
			if atLevel < from then atLevel = from end
		end
		if SKILL[sub] and not knows(SKILL[sub]) then return false, "skill", atLevel end
	end

	-- A profession the item asks for (engineering goggles, a fishing hat): said before the level,
	-- since a level comes by itself and a profession does not.
	if Score.NeedsProfession(rec.id) then return false, "profession", atLevel end

	if atLevel > level then return false, "level", atLevel end
	return true, nil, atLevel
end
