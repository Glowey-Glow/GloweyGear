-- A quest's gray reward while Include Poor Items is off (audit 2026-12-26, ruling 9): its tooltip never offers it, so the chat
-- line may not name it the best reward either, however big its numbers. Quest.lua copied the verdict without its `poor`.
-- Real: the engine, Core.lua, Marks.lua and Quest.lua; a reward page opens and closes by the game's events.
local w = T.world()
w.load("Marks.lua")
rawset(_G, "GetMoneyString", function(copper) return copper .. "c" end)
w.load("Quest.lua")
local Quest, Stats = NS.Quest, NS.Stats
NS.GameText = function(_, fallback) return fallback end   -- (the game's own words for the slots are not in this world)

local function vest(name, str, more)
	local def = { name = name, equipLoc = "INVTYPE_CHEST", subclassID = 4, raw = { ITEM_MOD_STRENGTH_SHORT = str } }
	for k, v in pairs(more or {}) do def[k] = v end
	return T.item(def)
end

-- A page with these rewards, a worn vest of 10 Strength: the lines the chat got, and the reward marked as the best.
local function page(rewards, settings)
	WORLD.class, WORLD.level = "WARRIOR", 60
	WORLD.trees = { { name = "Arms", spent = 31 }, { name = "Fury", spent = 20 }, { name = "Protection", spent = 0 } }
	WORLD.worn, WORLD.bags = { [5] = vest("Worn Vest", 10) }, {}
	w.settings.GloweyGear = settings or {}
	w.dui("SettingChanged", "GloweyGear", "enabled")
	w.dui("SettingChanged", "GloweyGear", "includePoor")
	w.dui("Login")
	Quest.Forget()
	WORLD.quest = rewards
	local before = #w.chat
	w.fire("QUEST_COMPLETE")
	w.advance(1)
	local best, said = Quest.Best(), {}
	for i = before + 1, #w.chat do said[#said + 1] = w.chat[i] end
	w.fire("QUEST_FINISHED")
	return table.concat(said, " / "), best
end

T.case("a gray reward with the biggest numbers, and a green one that is an upgrade", function()
	T.reset()
	local gray, green = vest("Gray Vest", 30, { quality = 0 }), vest("Green Vest", 14)
	local said, best = page({ { link = gray }, { link = green } })
	T.check(said:find("[Green Vest]", 1, true) ~= nil, "the chat names the green one: " .. said)
	T.check(not said:find("Gray Vest", 1, true), "and not the gray one: " .. said)
	T.eq(best, Stats.Key(green), "the green one is marked on its tooltip")
end)

T.case("a gray reward is the only upgrade", function()
	T.reset()
	local gray, worse = vest("Gray Vest", 30, { quality = 0 }), vest("Worse Vest", 2)
	local said, best = page({ { link = gray }, { link = worse } })
	T.eq(said, "", "nothing is said")
	T.eq(best, nil, "and nothing is marked")
end)

T.case("Include Poor Items on: the gray one is the best reward", function()
	T.reset()
	local gray, green = vest("Gray Vest", 30, { quality = 0 }), vest("Green Vest", 14)
	local said, best = page({ { link = gray }, { link = green } }, { includePoor = true })
	T.check(said:find("[Gray Vest]", 1, true) ~= nil, "the chat names it: " .. said)
	T.eq(best, Stats.Key(gray), "and it is marked")
end)

return T.done()
