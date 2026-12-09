-- Glowey's Gear: where each weapon skill is taught, learned at the weapon masters' own windows.
--
--   Trainers.Read()          reads the open trainer window; true when what is kept changed
--   Trainers.City(subclass)  -> the city to train a weapon type's skill in, and its fee; or nil
--   Trainers.LineOf(sub)     -> the skill line a weapon master teaches for a weapon subclass
--   Trainers.SEED, Trainers.CITY, Trainers.LINE_OF, Trainers.CAPITAL   (for the tests)
--
-- WHY IT IS LEARNED IN GAME. Which master teaches which weapon is server data: the client's
-- tables have no trainer lists (E:\daylight\tools\gamedata\README.md, "Not in the client"), and
-- Creature holds 179 rows only. So each time a trainer window opens or changes, the weapon skills
-- it offers are read from the game and kept for the whole account (GloweyGearDB.trainers). One
-- class sees only part of a master's list (the window lists what that character can still learn),
-- so the lists of every visit are joined: the more classes visit, the fuller each one gets.
--
-- THE GAME'S SIDE (client Interface export, build 1.60.1.71309; the same as wow-ui-source "forever"):
--   * TRAINER_SHOW, TRAINER_UPDATE, TRAINER_CLOSED: Blizzard_APIDocumentationGenerated/
--     TrainerDocumentation.lua.
--   * GetNumTrainerServices(), GetTrainerServiceInfo(i) -> name, type ("header" | "available" |
--     "unavailable" | "used"): Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI.lua:469, :618.
--   * The service's spell: C_TooltipInfo.GetTrainerService(i).id (TooltipInfoDocumentation.lua:
--     1148); else the service's name against the game's own name of each weapon skill spell
--     (C_Spell.GetSpellName), so any client language matches.
--   * IsTradeskillTrainer(): Blizzard_TrainerUI.lua:871 (a profession trainer is skipped).
--   * The trainer: its NPC id from UnitGUID("npc") (UnitDocumentation.lua:1241, secret when the
--     unit's identity is restricted: then nothing is read), its name from UnitName("npc").
--   * Where: C_Map.GetBestMapForUnit("player") (MapDocumentation.lua:49) and C_Map.GetMapInfo
--     (:312, UiMapDetails mapType / parentMapID / name), walked up past Dungeon/Micro/Orphan maps
--     (Enum.UIMapType 4-6, MapConstantsDocumentation.lua:90-104) to the city, and on to the
--     Continent (2). GetRealZoneText() names it when the map has no answer.
--   * The faction: UnitFactionGroup("npc") (UnitDocumentation.lua:1207), else the player's.
--   * Every value goes through issecretvalue (Plain). Nothing is read in a fight (a trainer window
--     cannot be open in one anyway); the next TRAINER_UPDATE reads it again.
--
-- WHICH CITY THE TOOLTIP NAMES, when several recorded masters of the player's faction teach the
-- skill: one on the continent the player is on first (no boat or zeppelin ride), then the
-- capital of the player's race (the city the character starts near and most likely has the flight
-- path and hearth of), then the first by name, so the answer never flips between two looks. A
-- straight-line distance would need the player's position read again as they move; the continent
-- changes only with a loading screen (PLAYER_ENTERING_WORLD), so the tooltip answers stay kept.
local _, ns = ...
-- luacheck: read globals GetNumTrainerServices GetTrainerServiceInfo IsTradeskillTrainer C_TooltipInfo
-- luacheck: read globals C_Spell GetSpellInfo UnitGUID UnitName UnitFactionGroup C_Map GetRealZoneText
-- luacheck: read globals InCombatLockdown issecretvalue geterrorhandler time UnitReaction GetTrainerServiceCost
-- luacheck: read globals CreateFrame C_Timer

local Trainers = {}
ns.Trainers = Trainers

local secret = rawget(_G, "issecretvalue")
local function Plain(v)
	if v == nil or (secret and secret(v)) then return nil end
	return v
end

-- Weapon skill spell -> the skill line it teaches (SkillLineAbility, build 71309: Spell -> SkillLine).
local LINE_OF = {
	[196] = 44,     -- One-Handed Axes
	[197] = 172,    -- Two-Handed Axes
	[198] = 54,     -- One-Handed Maces
	[199] = 160,    -- Two-Handed Maces
	[200] = 229,    -- Polearms
	[201] = 43,     -- One-Handed Swords
	[202] = 55,     -- Two-Handed Swords
	[227] = 136,    -- Staves
	[264] = 45,     -- Bows
	[266] = 46,     -- Guns
	[1180] = 173,   -- Daggers
	[2567] = 176,   -- Thrown
	[5009] = 228,   -- Wands
	[5011] = 226,   -- Crossbows
	[15590] = 473,  -- Fist Weapons
}
Trainers.LINE_OF = LINE_OF

-- Weapon subclass -> the line a master teaches for it: the character sheet's line (Score.SKILL),
-- except fist weapons, which the sheet files under Unarmed (162) and a master teaches as Fist
-- Weapons (473, spell 15590).
local FIST = 13
function Trainers.LineOf(sub)
	if sub == FIST then return 473 end
	local skill = ns.Score and ns.Score.SKILL
	return skill and sub and skill[sub] or nil
end

-- Race (ChrRaces.ID) -> its capital's map (UiMap.ID, build 71309): Human Stormwind City 1453, Orc
-- and Troll Orgrimmar 1454, Dwarf and Gnome Ironforge 1455, Night Elf Darnassus 1457, Undead
-- Undercity 1458, Tauren Thunder Bluff 1456.
local CAPITAL = { [1] = 1453, [2] = 1454, [3] = 1455, [4] = 1457, [5] = 1458, [6] = 1456, [7] = 1455, [8] = 1454 }
Trainers.CAPITAL = CAPITAL

-- THE SEED: owner-supplied, 2026-12-08 (the owner's table of every weapon master, from a
-- screenshot; Ansekhwa's part of it also seen in game by a Rogue that day). Plain facts the owner
-- gave: which city's master teaches which weapon skill to which faction, and the fee (10s each,
-- Polearms 1g). Kept by skill line, then faction, then city (UiMap.ID, build 71309: Stormwind City
-- 1453, Ironforge 1455 and Undercity 1458 on Eastern Kingdoms 1415; Orgrimmar 1454, Thunder Bluff
-- 1456 and Darnassus 1457 on Kalimdor 1414). The masters' names are kept for the record only; their
-- NPC ids come from visits. A recorded visit is laid over this and wins where they differ.
local CITY = {
	[1453] = { "Stormwind City", 1415, { "Woo Ping" } },
	[1455] = { "Ironforge", 1415, { "Bixi Wobblebonk", "Buliwyf Stonehand" } },
	[1457] = { "Darnassus", 1414, { "Ilyenia Moonfire" } },
	[1454] = { "Orgrimmar", 1414, { "Hanashi", "Sayoc" } },
	[1456] = { "Thunder Bluff", 1414, { "Ansekhwa" } },
	[1458] = { "Undercity", 1415, { "Archibald" } },
}
Trainers.CITY = CITY
local FEE, POLEARM_FEE = 1000, 10000   -- 10s; Polearms 1g (copper)
local TAUGHT = {   -- skill line -> { Alliance = { maps }, Horde = { maps } }
	[45] = { Alliance = { 1457 }, Horde = { 1454 } },                      -- Bows
	[226] = { Alliance = { 1455, 1453 }, Horde = { 1458 } },               -- Crossbows
	[173] = { Alliance = { 1457, 1455, 1453 }, Horde = { 1454, 1458 } },   -- Daggers
	[473] = { Alliance = { 1457, 1455 }, Horde = { 1454 } },               -- Fist Weapons
	[46] = { Alliance = { 1455 }, Horde = { 1456 } },                      -- Guns
	[44] = { Alliance = { 1455 }, Horde = { 1454 } },                      -- One-Handed Axes
	[54] = { Alliance = { 1455 }, Horde = { 1456 } },                      -- One-Handed Maces
	[43] = { Alliance = { 1453 }, Horde = { 1458 } },                      -- One-Handed Swords
	[229] = { Alliance = { 1453 }, Horde = { 1458 } },                     -- Polearms
	[136] = { Alliance = { 1457, 1453 }, Horde = { 1454, 1456 } },         -- Staves
	[176] = { Alliance = { 1457, 1455 }, Horde = { 1454 } },               -- Thrown
	[172] = { Alliance = { 1455 }, Horde = { 1454 } },                     -- Two-Handed Axes
	[160] = { Alliance = { 1455 }, Horde = { 1456 } },                     -- Two-Handed Maces
	[55] = { Alliance = { 1453 }, Horde = { 1458 } },                      -- Two-Handed Swords
}
local SEED = {}   -- skill line -> faction -> { { map, city, continent, names, cost }, ... }
for line, sides in pairs(TAUGHT) do
	SEED[line] = {}
	for faction, maps in pairs(sides) do
		local list = {}
		for i, map in ipairs(maps) do
			local c = CITY[map]
			list[i] = { map = map, city = c[1], continent = c[2], names = c[3],
				cost = line == 229 and POLEARM_FEE or FEE }
		end
		SEED[line][faction] = list
	end
end
Trainers.SEED = SEED

-- The account's book: npc id -> { name, map, city, continent, faction, lines = { [line] = true }, at }.
local function Book()
	local db = ns.DB and ns.DB()
	if type(db) ~= "table" then return nil end
	if type(db.trainers) ~= "table" then db.trainers = {} end
	return db.trainers
end

-- ---------------------------------------------------------------------------------------------
-- Reading the open trainer
-- ---------------------------------------------------------------------------------------------
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then return nil end
	return Plain(a), Plain(b)
end

local function TrainerNpc()
	local guid = call(UnitGUID, "npc")
	if type(guid) ~= "string" then return nil end
	local kind, npc = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
	if kind ~= "Creature" then return nil end
	return tonumber(npc)
end

-- The game's name of each weapon skill spell -> spell, made once (the fallback match).
local byName
local function SpellOf(index, name)
	if type(C_TooltipInfo) == "table" and type(C_TooltipInfo.GetTrainerService) == "function" then
		local ok, data = pcall(C_TooltipInfo.GetTrainerService, index)
		local id = ok and type(data) == "table" and Plain(data.id) or nil
		if type(id) == "number" and LINE_OF[id] then return id end
	end
	if type(name) ~= "string" then return nil end
	if not byName then
		byName = {}
		for spell in pairs(LINE_OF) do
			local n
			if type(C_Spell) == "table" then n = call(C_Spell.GetSpellName, spell) end
			if not n then n = call(GetSpellInfo, spell) end
			if type(n) == "string" and n ~= "" then byName[n] = spell end
		end
	end
	return byName[name]
end

local function MapInfo(id)
	if type(C_Map) ~= "table" or type(id) ~= "number" then return nil end
	local ok, info = pcall(C_Map.GetMapInfo, id)
	if not ok or type(info) ~= "table" then return nil end
	return info
end

-- The player's map, walked up: the city (the first Zone, 3) and the continent (2). Either may be nil:
-- with no zone found the city stays empty (never the continent: no "Train at Kalimdor"), and a later
-- visit fills it in.
local function Where()
	local here = type(C_Map) == "table" and call(C_Map.GetBestMapForUnit, "player") or nil
	local city, continent
	local id, guard = here, 0
	while type(id) == "number" and id > 0 and guard < 10 do
		guard = guard + 1
		local info = MapInfo(id)
		if not info then break end
		local kind = Plain(info.mapType)
		if not city and kind == 3 then city = info end
		if kind == 2 then continent = id break end
		id = Plain(info.parentMapID)
	end
	if not city then return nil, nil, continent end
	local cityName = Plain(city.name)
	if type(cityName) ~= "string" or cityName == "" then cityName = call(GetRealZoneText) end
	if cityName == "" then cityName = nil end
	return Plain(city.mapID) or here, cityName, continent
end
Trainers.Where = Where

-- Whether GetTrainerServiceCost is the full price here: UnitReaction("npc", "player")
-- (UnitDocumentation.lua) Neutral or Friendly, 4 or 5; from Honored on, the game takes a
-- reputation discount off (the same rule as Glowey's Recipes' trainer fees).
local function FullPrice()
	local reaction = call(UnitReaction, "npc", "player")
	return reaction == 4 or reaction == 5
end

-- Reads every service of the open trainer. True when what is kept changed.
function Trainers.Read()
	if InCombatLockdown and InCombatLockdown() then return false end
	if type(GetNumTrainerServices) ~= "function" or type(GetTrainerServiceInfo) ~= "function" then return false end
	if type(IsTradeskillTrainer) == "function" and call(IsTradeskillTrainer) then return false end
	local npc = TrainerNpc()
	if not npc then return false end
	local lines, costs, any = {}, {}, false
	local full = FullPrice()
	for i = 1, tonumber((call(GetNumTrainerServices))) or 0 do
		local name, kind = call(GetTrainerServiceInfo, i)
		if type(name) == "string" and kind ~= "header" then
			local spell = SpellOf(i, name)
			if spell then
				local line = LINE_OF[spell]
				lines[line], any = true, true
				-- (The fee: only a full price, of a service still to learn: the window shows no fee
				-- for a known one, Blizzard_TrainerUI.lua:676-678.)
				if full and kind ~= "used" then
					local copper = call(GetTrainerServiceCost, i)
					if type(copper) == "number" and copper >= 0 then costs[line] = copper end
				end
			end
		end
	end
	if not any then return false end   -- (not a weapon master)
	local book = Book()
	if not book then return false end
	local map, city, continent = Where()
	local faction = call(UnitFactionGroup, "npc")
	if faction ~= "Alliance" and faction ~= "Horde" then faction = ns.Game and ns.Game.Faction() or nil end
	local rec = book[npc]
	local changed = false
	if type(rec) ~= "table" then
		rec, changed = { lines = {} }, true
		book[npc] = rec
	end
	if type(rec.lines) ~= "table" then rec.lines = {} end
	for line in pairs(lines) do
		if not rec.lines[line] then rec.lines[line], changed = true, true end
	end
	if next(costs) then
		if type(rec.costs) ~= "table" then rec.costs = {} end
		for line, copper in pairs(costs) do
			if rec.costs[line] ~= copper then rec.costs[line], changed = copper, true end
		end
	end
	local name = call(UnitName, "npc")
	local fresh = { name = type(name) == "string" and name or nil, map = map, city = city, continent = continent,
		faction = faction }
	for key, value in pairs(fresh) do
		if value ~= nil and rec[key] ~= value then rec[key], changed = value, true end
	end
	rec.at = time and time() or nil
	if changed then ns.Fire("TrainersChanged") end
	return changed
end

-- ---------------------------------------------------------------------------------------------
-- Using it
-- ---------------------------------------------------------------------------------------------
local continentNow   -- the player's continent, read at each loading screen and zone change

local function CityName(rec)
	local info = MapInfo(rec.map)
	-- (A continent or the world kept as the city by 1.8.0: no city, until a visit records one.)
	local kind = info and Plain(info.mapType)
	if type(kind) == "number" and kind < 3 then return nil end
	local name = info and Plain(info.name)
	if type(name) == "string" and name ~= "" then return name end
	return type(rec.city) == "string" and rec.city ~= "" and rec.city or nil
end

-- Where a master of the player's faction teaches this weapon subclass's skill: the city's name
-- (the client's own, in its language) and the fee in copper (nil when not known); nil when no
-- master is known. The seed first, then the recorded visits laid over it by city (a visit wins:
-- its fee, and a city the seed lacks). Which city: the header.
function Trainers.City(sub)
	local line = Trainers.LineOf(sub)
	if not line then return nil end
	local faction = ns.Game and ns.Game.Faction() or nil
	if faction ~= "Alliance" and faction ~= "Horde" then return nil end
	local byMap = {}
	local seed = SEED[line] and SEED[line][faction]
	for _, rec in ipairs(seed or {}) do
		byMap[rec.map] = { map = rec.map, city = rec.city, continent = rec.continent, cost = rec.cost }
	end
	local extra = 0
	for _, rec in pairs(Book() or {}) do
		if type(rec) == "table" and rec.faction == faction and type(rec.lines) == "table" and rec.lines[line] then
			local key = rec.map
			if key == nil then extra = extra + 1; key = "?" .. extra end
			local e = byMap[key] or {}
			e.map = rec.map or e.map
			e.city = rec.city or e.city
			e.continent = rec.continent or e.continent
			local cost = type(rec.costs) == "table" and rec.costs[line] or nil
			if type(cost) == "number" then e.cost = cost end
			byMap[key] = e
		end
	end
	local race = ns.Game.RaceID and ns.Game.RaceID() or nil
	local capital = race and CAPITAL[race]
	local best, bestRank, bestName
	for _, e in pairs(byMap) do
		local name = CityName(e)
		if name then
			local rank = (continentNow and e.continent == continentNow and 2 or 0) + (capital and e.map == capital and 1 or 0)
			if not best or rank > bestRank or (rank == bestRank and name < bestName) then
				best, bestRank, bestName = e, rank, name
			end
		end
	end
	if not best then return nil end
	return bestName, best.cost
end

-- ---------------------------------------------------------------------------------------------
-- Events: a trainer read once per burst (TRAINER_UPDATE comes on every learn and filter change);
-- the continent at each loading screen or new area, the kept tooltip answers dropped when it moves
-- (after a fight, when it moved during one: nothing is worked out in a fight).
-- ---------------------------------------------------------------------------------------------
local pending, open, afterFight = false, false, false
local f = CreateFrame("Frame")
for _, e in ipairs({ "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED", "PLAYER_ENTERING_WORLD",
	"ZONE_CHANGED_NEW_AREA" }) do
	pcall(f.RegisterEvent, f, e)
end

local function Continent()
	local _, _, continent = Where()
	if continent == continentNow then return end
	local first = continentNow == nil
	continentNow = continent
	if first then return end
	if InCombatLockdown and InCombatLockdown() then
		afterFight = true
		pcall(f.RegisterEvent, f, "PLAYER_REGEN_ENABLED")
		return
	end
	ns.Fire("TrainersChanged")
end
Trainers.Continent = Continent

f:SetScript("OnEvent", function(_, event)
	if event == "TRAINER_CLOSED" then
		open = false
		return
	end
	if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
		Continent()
		return
	end
	if event == "PLAYER_REGEN_ENABLED" then
		pcall(f.UnregisterEvent, f, "PLAYER_REGEN_ENABLED")
		if afterFight then
			afterFight = false
			ns.Fire("TrainersChanged")
		end
		return
	end
	if event == "TRAINER_SHOW" then open = true end
	if not open or pending then return end
	pending = true
	C_Timer.After(0, function()
		pending = false
		if not open then return end
		local ok, err = pcall(Trainers.Read)
		if not ok then geterrorhandler()(err) end
	end)
end)
