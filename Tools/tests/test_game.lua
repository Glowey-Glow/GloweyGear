-- Game.lua, the one file that talks to the game: it must never raise, whatever the client has
-- or lacks, and its talent reader must follow the client's own steps. This test loads the real
-- file over a stand-in for the calls it makes (the other tests never load it).
setmetatable(_G, nil)   -- this file is allowed to see the game's globals: here, the ones set below

local function load()
	local handle = assert(io.open(ADDON_ROOT .. "/Game.lua", "r"))
	local source = handle:read("*a")
	handle:close()
	local ns = {}
	-- (Game.Guid is GloweyLib's Text.Guid.)
	local handle2 = assert(io.open(ADDON_ROOT .. "/Libs/GloweyLib/Text.lua", "r"))
	assert(loadstring(handle2:read("*a"), "@Text.lua"))("GloweyGear", ns)
	handle2:close()
	assert(loadstring(source, "@Game.lua"))("GloweyGear", ns)
	return ns.Game
end

T.case("with nothing of the game there, every call answers quietly", function()
	local G = load()
	T.eq(G.ItemStats("item:1"), nil, "ItemStats"); T.eq(G.ItemInstant("item:1"), nil, "ItemInstant")
	T.eq(G.ItemInfo("item:1"), nil, "ItemInfo"); T.eq(G.ItemSpeed("item:1"), nil, "ItemSpeed")
	T.eq(G.ItemUnique("item:1"), false, "ItemUnique"); G.RequestItem(1)
	T.eq(G.Class(), nil, "Class"); T.eq(G.Level(), nil, "Level"); T.eq(G.Trees(), nil, "Trees")
	T.eq(G.TalentRank(23584, 135464), nil, "TalentRank")
	T.eq(G.KnowsSkill(43), nil, "KnowsSkill cannot say"); T.eq(G.KnowsSpell(674), false, "KnowsSpell")
	T.eq(G.WornLink(1), nil, "WornLink"); T.eq(#G.BagLinks(), 0, "BagLinks"); T.eq(G.InCombat(), false, "InCombat")
	T.eq(G.Clock(), 0, "Clock")
end)

T.case("calls that raise are swallowed", function()
	local boom = function() error("boom") end
	C_Item = { GetItemStats = boom, GetItemInfoInstant = boom, GetItemInfo = boom, GetItemUniquenessByID = boom, RequestLoadItemDataByID = boom }
	C_Traits = { GetConfigInfo = boom, GetGroupDisplayInfoByTreeID = boom, GetGroupCurrencyInfo = boom }
	C_SpecializationInfo = { GetActiveSpecGroup = boom, GetCombatConfigIDForSpecGroup = boom }
	C_SkillInfo = { GetSkillLineInfoByID = boom }
	C_SpellBook = { IsSpellKnown = boom }
	C_Container = { GetContainerNumSlots = boom, GetContainerItemLink = boom }
	GetInventoryItemLink, UnitClass, UnitLevel = boom, boom, boom
	local G = load()
	T.eq(G.ItemStats("item:1"), nil, "ItemStats"); T.eq(G.ItemInstant("item:1"), nil, "ItemInstant")
	T.eq(G.ItemInfo("item:1"), nil, "ItemInfo"); T.eq(G.ItemUnique("item:1"), false, "ItemUnique"); G.RequestItem(1)
	T.eq(G.Class(), nil, "Class"); T.eq(G.Level(), nil, "Level"); T.eq(G.Trees(), nil, "Trees")
	T.eq(G.KnowsSkill(43), nil, "KnowsSkill"); T.eq(G.KnowsSpell(674), false, "KnowsSpell")
	T.eq(G.WornLink(1), nil, "WornLink"); T.eq(#G.BagLinks(), 0, "BagLinks")
end)

T.case("items, as the game answers", function()
	C_Item = {
		GetItemStats = function(link) if link == "item:1" then return { ITEM_MOD_STAMINA_SHORT = 3 } end end,
		GetItemInfoInstant = function() return 1, "Armor", "Cloth", "INVTYPE_HEAD", 133, 4, 1 end,
		GetItemInfo = function(link)
			if link ~= "item:1" then return nil end
			return "Hat", "|Hitem:1|h[Hat]|h", 2, 20, 15, "Armor", "Cloth", 1, "INVTYPE_HEAD", 133, 250, 4, 1
		end,
		GetItemUniquenessByID = function() return true end,
	}
	local G = load()
	T.eq(G.ItemStats("item:1").ITEM_MOD_STAMINA_SHORT, 3, "the stat table"); T.eq(G.ItemStats("item:2"), nil, "nothing yet")
	local loc, class, sub = G.ItemInstant("item:1")
	T.eq(loc, "INVTYPE_HEAD", "equipLoc"); T.eq(class, 4, "classID"); T.eq(sub, 1, "subclassID")
	local name, quality, minLevel, sell = G.ItemInfo("item:1")
	T.eq(name, "Hat", "name"); T.eq(quality, 2, "quality"); T.eq(minLevel, 15, "minLevel"); T.eq(sell, 250, "sellPrice")
	T.eq(G.ItemInfo("item:2"), nil, "not cached"); T.eq(G.ItemUnique("item:1"), true, "unique")
end)

T.case("talent trees: the client's own steps, matched by ID and sorted left to right", function()
	local asked = {}
	C_SpecializationInfo = {
		GetActiveSpecGroup = function() return 2 end,
		GetCombatConfigIDForSpecGroup = function(group) asked.group = group return 777 end,
	}
	C_Traits = {
		GetConfigInfo = function(id) asked.config = id return { treeIDs = { 55 } } end,
		GetGroupDisplayInfoByTreeID = function(tree)
			asked.tree = tree
			-- out of order on purpose
			return { { groupID = 13, orderIndex = 2, displayName = "Protection" }, { groupID = 11, orderIndex = 0, displayName = "Arms" },
				{ groupID = 12, orderIndex = 1, displayName = "Fury" } }
		end,
		GetGroupCurrencyInfo = function(config, ids)
			asked.ids = table.concat(ids, ",")
			-- answered in another order, one group missing
			return { { traitNodeGroupID = 12, currencyInfos = { { spent = 31 } } }, { traitNodeGroupID = 11, currencyInfos = { { spent = 20 } } } }
		end,
	}
	local G = load()
	local t = G.Trees()
	T.eq(asked.group, 2, "the active build's config"); T.eq(asked.config, 777, "its config info"); T.eq(asked.tree, 55, "its first tree")
	T.eq(asked.ids, "13,11,12", "every group asked in one call")
	T.eq(#t, 3, "three trees"); T.eq(t[1].name, "Arms", "leftmost first"); T.eq(t[2].name, "Fury", "then"); T.eq(t[3].name, "Protection", "last")
	T.eq(t[1].spent, 20, "points by group ID"); T.eq(t[2].spent, 31, "points by group ID"); T.eq(t[3].spent, 0, "a group with no answer reads 0")
	C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function() return nil end
	T.eq(load().Trees(), nil, "no config yet: nil, not an error")
	C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function() return 777 end
	C_Traits.GetGroupDisplayInfoByTreeID = function() return {} end
	T.eq(load().Trees(), nil, "no groups: nil")
end)

T.case("a talent's rank: the tree walked once by spell or definition ID, then one node read", function()
	local nodeCalls, walks = 0, 0
	local ranks = { [101] = { activeRank = 0, ranksPurchased = 0, maxRanks = 3 }, [102] = { activeRank = 3, ranksPurchased = 3, maxRanks = 5 },
		[103] = { ranksPurchased = 1, maxRanks = 2 } }
	C_SpecializationInfo = { GetActiveSpecGroup = function() return 1 end, GetCombatConfigIDForSpecGroup = function() return 777 end }
	C_Traits = {
		GetConfigInfo = function() return { treeIDs = { 55 } } end,
		GetTreeNodes = function(tree) walks = walks + 1 return tree == 55 and { 101, 102, 103 } or {} end,
		GetNodeInfo = function(config, node)
			nodeCalls = nodeCalls + 1
			local r = ranks[node]
			return { ID = node, entryIDs = { node * 10 }, activeRank = r.activeRank, ranksPurchased = r.ranksPurchased, maxRanks = r.maxRanks }
		end,
		GetEntryInfo = function(config, entry) return { definitionID = entry * 10, maxRanks = 5 } end,
		GetDefinitionInfo = function(def)
			if def == 10200 then return { spellID = 23584 } end
			if def == 10300 then return { spellID = 13715, overrideName = "Beidhändigkeit" } end
			return { spellID = 1 }
		end,
	}
	C_Spell = { GetSpellName = function(id) if id == 23584 then return "Dual Wield Specialization" end end }
	local G = load()
	local rank, max, name = G.TalentRank(23584, 999)
	T.eq(rank, 3, "activeRank"); T.eq(max, 5, "maxRanks"); T.eq(name, "Dual Wield Specialization", "the game's spell name")
	T.eq(walks, 1, "one walk of the tree")
	ranks[102].activeRank = 4
	nodeCalls = 0
	T.eq(G.TalentRank(23584, 999), 4, "read again: the new rank"); T.eq(walks, 1, "the node is kept: no walk again")
	T.eq(nodeCalls, 1, "one node read")
	-- matched by its definition ID alone; ranksPurchased when activeRank is missing; overrideName first
	rank, max, name = G.TalentRank(5, 10300)
	T.eq(rank, 1, "by definition ID, ranksPurchased"); T.eq(max, 2, "max"); T.eq(name, "Beidhändigkeit", "the definition's name")
	-- not in the tree: rank 0, and no walk next time
	T.eq(G.TalentRank(1310627, 142607), 0, "no such talent in this tree: 0")
	local before = walks
	T.eq(G.TalentRank(1310627, 142607), 0, "still 0"); T.eq(walks, before, "not walked again")
	-- the game cannot say
	C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function() return nil end
	T.eq(load().TalentRank(23584, 999), nil, "no config: nil")
	C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function() error("boom") end
	T.eq(load().TalentRank(23584, 999), nil, "raises: nil")
	C_Traits.GetTreeNodes = nil
	T.eq(load().TalentRank(23584, 999), nil, "no such call: nil")
	C_Spell = nil
end)

T.case("class, level, skills, spells, worn and carried", function()
	UnitClass = function() return "Krieger", "WARRIOR", 1 end
	UnitLevel = function() return 42 end
	C_SkillInfo = { GetSkillLineInfoByID = function(id) if id == 43 then return { skillID = 43, rank = 200 } end end }
	C_SpellBook = { IsSpellKnown = function(id) return id == 674 end }
	GetInventoryItemLink = function(unit, slot) if unit == "player" and slot == 16 then return "item:9" end end
	C_Container = {
		GetContainerNumSlots = function(bag) return bag == 0 and 3 or (bag == 2 and 1 or 0) end,
		GetContainerItemLink = function(bag, slot) if slot ~= 2 then return "item:" .. bag .. slot end end,
		GetContainerItemID = function(bag, slot) if slot ~= 2 then return bag * 10 + slot end end,
	}
	NUM_BAG_SLOTS = 4
	InCombatLockdown = function() return true end
	debugprofilestop = function() return 12.5 end
	local G = load()
	T.eq(G.Class(), "WARRIOR", "the class token, not the shown name"); T.eq(G.Level(), 42, "level")
	T.eq(G.KnowsSkill(43), true, "a skill the character has"); T.eq(G.KnowsSkill(54), false, "one it has not")
	T.eq(G.KnowsSpell(674), true, "a known spell"); T.eq(G.KnowsSpell(1), false, "an unknown one")
	T.eq(G.WornLink(16), "item:9", "worn"); T.eq(G.WornLink(1), nil, "an empty slot")
	T.eq(table.concat(G.BagLinks(), " "), "item:01 item:03 item:21", "every bag, empty slots skipped")
	local into = { "kept" }
	T.eq(#G.BagLinks(into), 4, "appends to the table given")
	T.eq(table.concat(G.BagLinks({}, function(id) return id ~= 3 end), " "), "item:01 item:21",
		"a slot the test turns down is passed over")
	T.eq(G.InCombat(), true, "in combat"); T.eq(G.Clock(), 12.5, "clock")
	UnitLevel = function() return 0 end
	T.eq(load().Level(), nil, "a level of 0 is 'not known yet'")
end)

T.case("a profession's skill", function()
	-- luacheck: globals GetProfessions GetProfessionInfo C_SkillInfo C_TradeSkillUI
	local old = { GetProfessions, GetProfessionInfo, C_SkillInfo, C_TradeSkillUI }
	GetProfessions, GetProfessionInfo, C_SkillInfo, C_TradeSkillUI = nil, nil, nil, nil
	T.eq(load().SkillRank(202), nil, "no call at all: cannot say")
	-- The profession list, as the game's own book reads it: index -> name, icon, rank, max,
	-- spells, offset, skill line, modifier. A slot with no profession is nil.
	GetProfessions = function() return 5, nil, 9, nil, 7 end
	GetProfessionInfo = function(index)
		if index == 5 then return "Engineering", 1, 140, 150, 3, 0, 202, 15 end
		if index == 9 then return "First Aid", 1, 75, 150, 3, 0, 129, 0 end
		if index == 7 then return "Cooking", 1, 1, 75, 3, 0, 185, 0 end
	end
	local G = load()
	T.eq(G.SkillRank(202), 155, "rank plus its modifier"); T.eq(G.SkillRank(129), 75, "a secondary one")
	T.eq(G.SkillRank(197), false, "the list was read and it is not in it")
	-- A line the list does not hold, asked of the skill info.
	C_SkillInfo = { GetSkillLineInfoByID = function(line) if line == 182 then return { rank = 100, modifier = 0 } end end }
	G = load()
	T.eq(G.SkillRank(182), 100, "from the skill info"); T.eq(G.SkillRank(171), false, "not there either")
	T.eq(G.SkillName(202), nil, "no name call")
	C_TradeSkillUI = { GetTradeSkillDisplayName = function(line) return line == 202 and "Engineering" or "" end }
	G = load()
	T.eq(G.SkillName(202), "Engineering", "the game's name"); T.eq(G.SkillName(1), nil, "an empty name is none")
	GetProfessions, GetProfessionInfo, C_SkillInfo, C_TradeSkillUI = old[1], old[2], old[3], old[4]
end)

T.case("a secret value is never used", function()
	local SECRET = {}
	issecretvalue = function(v) return v == SECRET end
	UnitClass = function() return "x", SECRET, 1 end
	UnitLevel = function() return SECRET end
	GetInventoryItemLink = function() return SECRET end
	C_SpellBook = { IsSpellKnown = function() return SECRET end }
	C_Item = { GetItemInfo = function() return SECRET end, GetItemUniquenessByID = function() return SECRET end }
	local G = load()
	T.eq(G.Class(), nil, "class"); T.eq(G.Level(), nil, "level"); T.eq(G.WornLink(1), nil, "worn link")
	T.eq(G.KnowsSpell(1), false, "spell"); T.eq(G.ItemInfo("item:1"), nil, "item info"); T.eq(G.ItemUnique("item:1"), false, "unique")
end)

T.case("a stat table holding anything unreadable is 'not there yet' (the audit's L1)", function()
	local SECRET = {}
	issecretvalue = function(v) return v == SECRET end
	C_Item = {
		GetItemStats = function(link)
			if link == "item:1" then return { ITEM_MOD_STAMINA_SHORT = 3, ITEM_MOD_STRENGTH_SHORT = SECRET } end
			if link == "item:2" then return { [SECRET] = 3 } end
			return { ITEM_MOD_STAMINA_SHORT = 3 }
		end,
		GetItemInfo = function() return "Hat", "link", SECRET, 20, SECRET, "Armor", "Cloth", 1, "INVTYPE_HEAD", 133, SECRET, 4, 1 end,
	}
	C_Container = { GetContainerNumSlots = function() return SECRET end, GetContainerItemLink = function() return "item:5" end }
	local G = load()
	T.eq(G.ItemStats("item:1"), nil, "a secret value"); T.eq(G.ItemStats("item:2"), nil, "a secret key")
	T.eq(G.ItemStats("item:3").ITEM_MOD_STAMINA_SHORT, 3, "a plain table passes")
	local name, quality, minLevel, sell = G.ItemInfo("item:1")
	T.eq(name, "Hat", "the name"); T.eq(quality, nil, "quality"); T.eq(minLevel, nil, "level"); T.eq(sell, nil, "price: none is used")
	T.eq(#G.BagLinks(), 0, "a bag whose size cannot be read is not walked")
	issecretvalue = nil
end)

T.case("effect lines are counted by their type, never by their text", function()
	Enum = { TooltipDataLineType = { ItemSpellTriggerOnUse = 44, ItemSpellTriggerOnEquip = 45, ItemSpellTriggerOnProc = 46, ItemName = 22 } }
	local asked
	C_TooltipInfo = { GetHyperlink = function(link)
		asked = link
		if link == "item:9" then return nil end
		return { lines = { { type = 22, leftText = "Equip: not this one" }, { type = 45, leftText = "x" }, { type = 45 }, { type = 44 },
			{ type = 46 }, { type = 46 }, { type = 46 }, { leftText = "no type" }, "junk" } }
	end }
	local G = load()
	local equip, use, proc = G.ItemEffects("item:1")
	T.eq(asked, "item:1", "the link is asked for as tooltip data")
	T.eq(table.concat(G.ItemEffectFields("item:1"), ","), "leftText,type", "debug can name the fields an effect line carries")
	T.eq(G.ItemEffectFields("item:9"), nil, "or nothing")
	T.eq(equip, 2, "equip lines"); T.eq(use, 1, "use lines"); T.eq(proc, 3, "proc lines")
	T.eq(G.ItemEffects("item:9"), nil, "no tooltip data: cannot say")
	Enum.TooltipDataLineType.ItemSpellTriggerOnProc = nil
	T.eq(load().ItemEffects("item:1"), nil, "a client without the line types: cannot say")
	Enum = nil
	T.eq(load().ItemEffects("item:1"), nil, "no enum at all")
	C_TooltipInfo = { GetHyperlink = function() error("boom") end }
	Enum = { TooltipDataLineType = { ItemSpellTriggerOnUse = 44, ItemSpellTriggerOnEquip = 45, ItemSpellTriggerOnProc = 46 } }
	T.eq(load().ItemEffects("item:1"), nil, "a call that raises")
end)

T.case("who the character is when the realm has no name", function()
	UnitGUID = function() return "Player-4407-00ABCDEF" end
	UnitName = function() return "Tester" end
	GetRealmName = function() return "" end
	UnitFactionGroup = function() return "Horde", "Horde" end
	GetRealmID = nil
	local G = load()
	T.eq(G.Guid(), "Player-4407-00ABCDEF", "the GUID"); T.eq(G.Name(), "Tester", "the name")
	T.eq(G.Realm(), nil, "an empty realm name is no name"); T.eq(G.Faction(), "Horde", "the faction")
	T.eq(G.RealmID(), 4407, "the realm's number is the GUID's middle part")
	GetRealmID = function() return 0 end
	T.eq(load().RealmID(), 4407, "a realm number of 0 from the game is not one")
	GetRealmID = function() return 77 end
	T.eq(load().RealmID(), 77, "the game's own number when it gives one")
	GetRealmName = function() return "Some Realm" end
	T.eq(load().Realm(), "Some Realm", "a name when there is one")
	UnitGUID = function() return nil end
	GetRealmID = nil
	G = load()
	T.eq(G.Guid(), nil, "no GUID yet"); T.eq(G.RealmID(), nil, "and no number")
	UnitGUID = function() error("boom") end
	T.eq(load().Guid(), nil, "a call that raises")
end)

T.case("the clock is one nobody else can reset", function()
	GetTimePreciseSec = function() return 12.5 end
	debugprofilestop = function() return 3 end
	T.eq(load().Clock(), 12500, "milliseconds from the precise clock (the audit's L20)")
	GetTimePreciseSec = nil
	T.eq(load().Clock(), 3, "the profiling timer only as a stand-by")
end)

T.case("whether the game has an item, asked without making it fetch the item", function()
	local asked
	C_Item = { IsItemDataCachedByID = function(what) asked = what return what == "item:1" end,
		GetItemInfo = function() error("must not be called to learn whether an item is cached") end }
	local G = load()
	T.eq(G.ItemCached("item:1"), true, "cached"); T.eq(asked, "item:1", "asked by the link")
	T.eq(G.ItemCached("item:2"), false, "not cached")
	C_Item.IsItemDataCachedByID = function() error("boom") end
	T.eq(load().ItemCached("item:1"), nil, "a call that raises: cannot say")
	C_Item.IsItemDataCachedByID = function() return "yes" end
	T.eq(load().ItemCached("item:1"), nil, "an answer that is no yes or no: cannot say")
	C_Item = {}
	T.eq(load().ItemCached("item:1"), nil, "a client without the call: cannot say")
	GetTime = function() return 123.5 end
	T.eq(load().Time(), 123.5, "the frame's time"); GetTime = nil
	T.eq(load().Time(), 0, "or 0 without it")
end)

T.case("hit that is not from ratings: the three calls, secret values, and a client without them", function()
	GetHitModifier, GetRangedHitModifier, GetSpellHitModifier = nil, nil, nil
	issecretvalue = nil
	local G = load()
	T.eq(G.HitModifiers(), nil, "without the calls: nothing")
	GetHitModifier = function() return 3 end
	GetSpellHitModifier = function() return 0 end
	G = load()
	local melee, ranged, spell = G.HitModifiers()
	T.eq(melee, 3, "melee"); T.eq(ranged, 3, "no ranged call: the melee figure stands in"); T.eq(spell, 0, "spell")
	GetRangedHitModifier = function() return 5 end
	G = load()
	_, ranged = G.HitModifiers()
	T.eq(ranged, 5, "the ranged figure")
	-- secret in a fight
	local secret = {}
	issecretvalue = function(v) return v == secret end
	GetHitModifier = function() return secret end
	G = load()
	T.eq(G.HitModifiers(), nil, "a secret value: nothing, and nothing is compared or added")
	GetHitModifier = function() error("boom") end
	G = load()
	T.eq(G.HitModifiers(), nil, "a call that raises: nothing")
	GetHitModifier = function() return "3" end
	G = load()
	T.eq(G.HitModifiers(), nil, "not a number: nothing")
	GetHitModifier, GetRangedHitModifier, GetSpellHitModifier, issecretvalue = nil, nil, nil, nil
end)

T.case("a quest's choices: count, link and stack size, as the game's own frame asks for them", function()
	GetNumQuestChoices, GetQuestItemLink, GetQuestItemInfo = nil, nil, nil
	local G = load()
	local out = {}
	T.eq(G.QuestChoices(out), 0, "without the calls: none")
	local asked = {}
	GetNumQuestChoices = function() return 3 end
	GetQuestItemLink = function(kind, i)
		asked[#asked + 1] = kind .. i
		if i == 2 then return nil end
		if i == 3 then return "" end
		return "|Hitem:" .. i .. "|h[x]|h"
	end
	-- name, texture, count, quality, usable, itemID
	GetQuestItemInfo = function(kind, i) return "x", 1, i == 1 and 5 or 0, 2, true, i end
	G = load()
	T.eq(G.QuestChoices(out), 3, "three choices")
	T.eq(table.concat(asked, ","), "choice1,choice2,choice3", "asked as \"choice\", from 1")
	T.eq(out[1].link, "|Hitem:1|h[x]|h", "a link"); T.eq(out[1].count, 5, "the third answer is the stack size")
	T.eq(out[2].link, nil, "no link yet"); T.eq(out[3].link, nil, "an empty link is no link"); T.eq(out[2].count, 1, "a count of 0 reads as one")
	GetNumQuestChoices = function() error("boom") end
	G = load()
	T.eq(G.QuestChoices({}), 0, "a call that raises: none")
	GetNumQuestChoices = function() return 2 end
	GetQuestItemLink = function() error("boom") end
	GetQuestItemInfo = function() error("boom") end
	G = load()
	out = {}
	T.eq(G.QuestChoices(out), 2, "links that raise: the count stands"); T.eq(out[1].link, nil, "and no link"); T.eq(out[1].count, 1, "one of it")
	GetNumQuestChoices, GetQuestItemLink, GetQuestItemInfo = nil, nil, nil
end)

T.case("item level and bind type (the Gear Advisor's facts)", function()
	local SECRET = {}
	C_Item = {
		GetDetailedItemLevelInfo = function(link) if link == "item:1" then return 24, false, 20 end end,
		GetItemInfo = function(link)
			if link == "item:3" then return nil end
			return "Hat", "link", 2, 20, 15, "Armor", "Cloth", 1, "INVTYPE_HEAD", 133, 250, 4, 1, link == "item:4" and SECRET or 2
		end,
	}
	issecretvalue = function(v) return v == SECRET end
	local G = load()
	local level, bind = G.ItemFacts("item:1")
	T.eq(level, 24, "the actual level first"); T.eq(bind, 2, "binds when equipped")
	level, bind = G.ItemFacts("item:2")
	T.eq(level, 20, "else GetItemInfo's level"); T.eq(bind, 2, "and its bind type")
	level, bind = G.ItemFacts("item:3")
	T.eq(level, nil, "not cached: no level"); T.eq(bind, nil, "no bind type")
	bind = select(2, G.ItemFacts("item:4"))
	T.eq(bind, nil, "a secret bind type is not used")
	C_Item = { GetDetailedItemLevelInfo = function() error("boom") end, GetItemInfo = function() error("boom") end }
	G = load()
	T.eq(G.ItemFacts("item:1"), nil, "calls that raise are swallowed")
	C_Item, issecretvalue = nil, nil
	T.eq(load().ItemFacts("item:1"), nil, "no C_Item at all")
end)

T.case("the character sheet (the Gear Advisor's What It Does for You): each call, secret, missing, raising", function()
	issecretvalue = nil
	local G = load()
	for _, name in ipairs({ "health", "mana", "ap", "rap", "crit", "spellCrit", "armor", "dodge", "regen", "hpPerStamina",
		"healthMod", "dodgeFromAgility", "regenFromSpirit" }) do
		T.eq(G.Sheet(name), nil, "nothing there: " .. name)
	end
	T.eq(G.Sheet("nonsense"), nil, "a name it doesn't know"); T.eq(G.PlayerStat(1), nil, "UnitStat missing")
	T.eq(G.SheetFor("ap", 1, 10), nil, "GetAttackPowerForStat missing"); T.eq(G.SheetFor("nonsense", 1, 10), nil, "a kind it doesn't know")
	local asked = {}
	UnitHealthMax = function(unit) asked.health = unit; return 1180 end
	UnitPowerMax = function(unit, kind) asked.mana = kind; return 900 end
	UnitAttackPower = function() return 300, 20, -8 end
	UnitRangedAttackPower = function() return 100, 0, 0 end
	UnitArmor = function() return 1000, 1050, 1050, 0 end
	GetCritChance, GetSpellCritChance, GetDodgeChance = function() return 6.2 end, function() return 1.5 end, function() return 5.1 end
	GetManaRegen = function() return 3, 1 end
	UnitHPPerStamina, GetUnitMaxHealthModifier = function() return 10 end, function() return 1 end
	GetDodgeChanceFromAttribute, GetManaRegenFromSpirit = function() return 0.012 end, function() return 2, 0.5 end
	UnitStat = function(_, i) return 50 + i, 60 + i, 0, 0 end
	GetAttackPowerForStat = function(i, v) return i * 100 + v end
	GetRangedAttackPowerForStat = function(_, v) return v end
	GetCritChanceFromStat = function(_, v) return v / 2000 end
	GetSpellCritChanceFromStat = function(_, v) return v / 6000 end
	G = load()
	T.eq(G.Sheet("health"), 1180, "UnitHealthMax"); T.eq(asked.health, "player", "for the player")
	T.eq(G.Sheet("mana"), 900, "UnitPowerMax"); T.eq(asked.mana, 0, "mana: power type 0 with no Enum")
	Enum = { PowerType = { Mana = 0 } }
	T.eq(load().Sheet("mana"), 900, "and Enum.PowerType.Mana with it")
	Enum = nil
	T.eq(G.Sheet("ap"), 312, "attack power: base and buffs, as the sheet adds them"); T.eq(G.Sheet("rap"), 100, "ranged")
	T.eq(G.Sheet("armor"), 1050, "the effective armor (UnitArmor's second)")
	T.eq(G.Sheet("crit"), 6.2, "crit"); T.eq(G.Sheet("spellCrit"), 1.5, "spell crit"); T.eq(G.Sheet("dodge"), 5.1, "dodge")
	T.eq(G.Sheet("regen"), 3, "mana regen out of casting (GetManaRegen's first)")
	T.eq(G.Sheet("hpPerStamina"), 10, "health per Stamina"); T.eq(G.Sheet("healthMod"), 1, "the max health modifier")
	T.eq(G.Sheet("dodgeFromAgility"), 0.012, "dodge from Agility"); T.eq(G.Sheet("regenFromSpirit"), 2, "regen from Spirit")
	T.eq(G.PlayerStat(2), 62, "the effective stat (UnitStat's second)")
	T.eq(G.SheetFor("ap", 1, 40), 140, "GetAttackPowerForStat(stat, value)"); T.eq(G.SheetFor("rap", 2, 40), 40, "ranged")
	T.eq(G.SheetFor("crit", 2, 40), 0.02, "crit from a stat"); T.near(G.SheetFor("spellCrit", 4, 60), 0.01, "spell crit from a stat")
	-- secret in a fight: nil, never the value
	local SECRET = {}
	issecretvalue = function(v) return v == SECRET end
	UnitAttackPower = function() return SECRET, 0, 0 end
	GetCritChance = function() return SECRET end
	UnitStat = function() return SECRET, SECRET, 0, 0 end
	GetAttackPowerForStat = function() return SECRET end
	G = load()
	T.eq(G.Sheet("ap"), nil, "a secret base: no attack power"); T.eq(G.Sheet("crit"), nil, "secret crit")
	T.eq(G.PlayerStat(1), nil, "a secret stat"); T.eq(G.SheetFor("ap", 1, 10), nil, "a secret sum")
	T.eq(G.Sheet("health"), 1180, "what isn't secret still reads")
	-- raising: nil
	local boom = function() error("boom") end
	UnitHealthMax, GetDodgeChance, GetCritChanceFromStat = boom, boom, boom
	G = load()
	T.eq(G.Sheet("health"), nil, "raises: nil"); T.eq(G.Sheet("dodge"), nil, "raises: nil"); T.eq(G.SheetFor("crit", 2, 1), nil, "raises: nil")
	UnitHealthMax, UnitPowerMax, UnitAttackPower, UnitRangedAttackPower, UnitArmor = nil, nil, nil, nil, nil
	GetCritChance, GetSpellCritChance, GetDodgeChance, GetManaRegen, UnitHPPerStamina = nil, nil, nil, nil, nil
	GetUnitMaxHealthModifier, GetDodgeChanceFromAttribute, GetManaRegenFromSpirit, UnitStat = nil, nil, nil, nil
	GetAttackPowerForStat, GetRangedAttackPowerForStat, GetCritChanceFromStat, GetSpellCritChanceFromStat = nil, nil, nil, nil
	issecretvalue = nil
end)

-- Weapon speed is the client's own (ItemSparse.ItemDelay, shipped as Data/Speeds.lua): the real
-- file, read by the real Game.ItemSpeed. Expected values from the local export of build 71309
-- (tools/gamedata/gd.py item <id>). Before 2026-12-08 Game.ItemSpeed always answered nil.
T.case("weapon speed from the client's item table", function()
	local handle = assert(io.open(ADDON_ROOT .. "/Game.lua", "r"))
	local source = handle:read("*a")
	handle:close()
	local ns = {}
	local text = assert(io.open(ADDON_ROOT .. "/Libs/GloweyLib/Text.lua", "r"))
	assert(loadstring(text:read("*a"), "@Text.lua"))("GloweyGear", ns)
	text:close()
	local data = assert(io.open(ADDON_ROOT .. "/Data/Speeds.lua", "r"))
	assert(loadstring(data:read("*a"), "@Speeds.lua"))("GloweyGear", ns)
	data:close()
	assert(loadstring(source, "@Game.lua"))("GloweyGear", ns)
	local G = ns.Game
	local s, usual = G.ItemSpeed("|cffa335ee|Hitem:12784::::::::60:::::|h[Arcanite Reaper]|h|r", 1)
	T.near(s, 3.8, "Arcanite Reaper: 3.80 (ItemDelay 3800)"); T.eq(usual, nil, "a two-hander's type has no usual one-hand speed")
	s, usual = G.ItemSpeed("item:2163", 15)
	T.near(s, 1.8, "Shadowblade, a dagger: 1.80"); T.near(usual, 1.6, "daggers: 1.60 usual")
	s, usual = G.ItemSpeed("item:19019:::::::::::1:1234", 7)
	T.near(s, 1.9, "Thunderfury, with a bonus ID in its link: 1.90"); T.near(usual, 2.1, "one-handed swords: 2.10 usual")
	T.near((G.ItemSpeed(12590)), 1.7, "Felstriker by item ID: 1.70")
	T.eq(G.ItemSpeed("item:2589"), nil, "not a weapon: nil")
	T.eq(G.ItemSpeed("item:99999999"), nil, "an item the client did not have: nil")
	T.eq(ns.WeaponSpeed.usual[4], 2.2, "one-handed maces: 2.20"); T.eq(ns.WeaponSpeed.usual[0], 2.1, "axes: 2.10")
	T.eq(ns.WeaponSpeed.usual[13], 2.0, "fist weapons: 2.00")
end)

-- Bonus Armor is the client's own (ItemSparse stat 50 x RandPropPoints, shipped as Data/BonusArmor.lua):
-- the real file, read by the real Game.ItemBonusArmor. 3844 = 120 matches the game (2026-12-08: its
-- armor figure 358 = 238 base + 120); the others are the formula's (tools/gamedata/gd.py item <id>).
T.case("Bonus Armor from the client's item table", function()
	local ns = {}
	local text = assert(io.open(ADDON_ROOT .. "/Libs/GloweyLib/Text.lua", "r"))
	assert(loadstring(text:read("*a"), "@Text.lua"))("GloweyGear", ns)
	text:close()
	local data = assert(io.open(ADDON_ROOT .. "/Data/BonusArmor.lua", "r"))
	assert(loadstring(data:read("*a"), "@BonusArmor.lua"))("GloweyGear", ns)
	data:close()
	local handle = assert(io.open(ADDON_ROOT .. "/Game.lua", "r"))
	assert(loadstring(handle:read("*a"), "@Game.lua"))("GloweyGear", ns)
	handle:close()
	local G = ns.Game
	T.eq(G.ItemBonusArmor("|cff0070dd|Hitem:3844::::::::36:::::|h[Green Iron Hauberk]|h|r"), 120, "Green Iron Hauberk: 120")
	T.eq(G.ItemBonusArmor("item:5459"), 10, "Defender Axe (Uncommon one-hand, item level 13): 10")
	T.eq(G.ItemBonusArmor(943), 260, "Warden Staff (Epic two-hand, item level 48): 260")
	T.eq(G.ItemBonusArmor("item:868"), 100, "Ardent Custodian (Epic main hand, item level 43): 100")
	T.eq(G.ItemBonusArmor("item:252457"), 58, "Defender's Leather Kilt: 57.88 rounds to 58")
	T.eq(G.ItemBonusArmor("item:2589"), nil, "no Bonus Armor: nil")
	local n = 0
	for _ in pairs(ns.BonusArmor) do n = n + 1 end
	T.eq(n, 419, "every item of build 71309 with stat 50")
end)

T.case("the race ID (for an item's race limit)", function()
	UnitRace = function(unit) if unit == "player" then return "Taure", "Tauren", 6 end end
	T.eq(load().RaceID(), 6, "UnitRace's third return")
	UnitRace = function() return "x", "x", {} end
	issecretvalue = function(v) return type(v) == "table" end
	T.eq(load().RaceID(), nil, "a secret: nothing")
	UnitRace = function() error("boom") end
	T.eq(load().RaceID(), nil, "a raise: nothing")
	issecretvalue = nil
end)

-- A row's item tooltip shown before the game had the item: the game redraws it only for an owner
-- without UpdateTooltip, and Gear's rows have one, so "Retrieving item information" stayed (owner,
-- 2026-12-15). Game.TipWhenLoaded asks for the item and redraws once when it lands, still hovered.
T.case("an item tooltip shown before the item was in: drawn again once it lands", function()
	local cached, asked, frames = false, {}, {}
	C_Item = { IsItemDataCachedByID = function() return cached end,
		RequestLoadItemDataByID = function(id) asked[#asked + 1] = id end }
	CreateFrame = function()
		local f = { events = {} }
		function f:RegisterEvent(e) self.events[e] = true end
		function f:UnregisterEvent(e) self.events[e] = nil end
		function f:SetScript(_, fn) self.onEvent = fn end
		frames[#frames + 1] = f
		return f
	end
	local owner, other = {}, {}
	local tipOwner, shown = owner, true
	GameTooltip = { IsShown = function() return shown end, GetOwner = function() return tipOwner end }
	local G = load()
	if type(G.TipWhenLoaded) ~= "function" then return T.check(false, "Game.TipWhenLoaded is there") end
	local drawn = 0
	G.TipWhenLoaded(owner, "|cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r", function(o) drawn = drawn + 1; T.eq(o, owner, "redrawn for its owner") end)
	T.eq(asked[1], 2589, "the item is asked for")
	local f = frames[1]
	T.check(f and f.events.ITEM_DATA_LOAD_RESULT, "listening while it waits")
	f.onEvent(f, "ITEM_DATA_LOAD_RESULT", 999, true)
	T.eq(drawn, 0, "another item landing: nothing")
	f.onEvent(f, "ITEM_DATA_LOAD_RESULT", 2589, true)
	T.eq(drawn, 1, "it landed while hovered: drawn again")
	T.check(not f.events.ITEM_DATA_LOAD_RESULT, "and no longer listening")
	f.onEvent(f, "ITEM_DATA_LOAD_RESULT", 2589, true)
	T.eq(drawn, 1, "only once")
	-- (The mouse moved on before it landed: nothing drawn over the other row's tooltip.)
	G.TipWhenLoaded(owner, "item:4306", function() drawn = drawn + 1 end)
	tipOwner = other
	f.onEvent(f, "ITEM_DATA_LOAD_RESULT", 4306, true)
	T.eq(drawn, 1, "left before it landed: not drawn")
	-- (An item the game already has: nothing asked.)
	cached = true
	local n = #asked
	G.TipWhenLoaded(owner, "item:4306", function() drawn = drawn + 1 end)
	T.eq(#asked, n, "already in: not asked for")
	C_Item, CreateFrame, GameTooltip = nil, nil, nil
end)

return T.done()
