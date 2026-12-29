-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- C_Item answering for the items of FIXTURE (a test's "-- fixture:" line, run.py): the client's own data, not
-- cached until asked for, then told by ITEM_DATA_LOAD_RESULT as the game does.
-- ITEMS.cached: the item IDs the game has; .slow: seconds an answer takes; .refuse: it says no.
ITEMS = { cached = {}, slow = 0.2, refuse = false }
local function ID(link) return tonumber(link) or tonumber(tostring(link):match("item:(%d+)")) end
local function Item(link, any) local id = ID(link) return id and (any or ITEMS.cached[id]) and FIXTURE[id] or nil, id end
C_Item.IsItemDataCachedByID = function(id) return ITEMS.cached[ID(id)] == true end
C_Item.DoesItemExistByID = function(id) return FIXTURE[ID(id)] ~= nil end
C_Item.RequestLoadItemDataByID = function(link)
	local id = ID(link)
	C_Timer.After(ITEMS.slow, function()
		if not ITEMS.refuse and FIXTURE[id] then ITEMS.cached[id] = true end
		Fire("ITEM_DATA_LOAD_RESULT", id, ITEMS.cached[id] == true)
	end)
end
C_Item.GetItemInfoInstant = function(link)
	local d, id = Item(link, true)
	if d then return id, "", "", d.equipLoc, 100000 + id, d.classID, d.subclassID end
end
C_Item.GetItemInfo = function(link)
	local d, id = Item(link)
	if d then return d.name, "|Hitem:" .. id .. "|h[" .. d.name .. "]|h", d.quality, d.ilvl, d.minLevel, "", "", 1, d.equipLoc, 100000 + id, d.sellPrice, d.classID, d.subclassID, d.bind end
end
C_Item.GetItemNameByID = function(link) local d = Item(link) return d and d.name end
C_Item.GetItemIconByID = function(link) return 100000 + (ID(link) or 0) end
C_Item.GetItemStats = function(link)
	local d = Item(link)
	if not d then return nil end
	local t = {}
	for k, v in pairs(d.raw) do t[k] = v end
	return t
end
C_Item.GetDetailedItemLevelInfo = function(link) local d = Item(link) return d and d.ilvl end
C_Item.GetItemUniquenessByID = function() return false end
