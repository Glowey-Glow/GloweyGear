-- Enchants.lua (Missing Enchants) on the stand-in world (mocks.lua, T.world) with the REAL rules from
-- the client's data (Data/Enchantable.lua): which character-window slots get a mark, what pointing at
-- it says, that it follows equipment changes only while the slots are out, that it is off by default
-- and that it steps aside for Daylight UI's own "Missing enchants" on Daylight UI's window.
-- (Fails on the code before Missing Enchants: Enchants.lua and Data/Enchantable.lua did not exist.)
-- luacheck: read globals CreateFrame

local w = T.world()
rawset(_G, "UIParent", w.widget(nil))

-- GameTooltip: what it was told to say, and by whom.
local tip = w.widget(nil)
tip.shown = false
tip.lines = {}
function tip:SetOwner(owner) self.owner, self.lines = owner, {} end
function tip:GetOwner() return self.owner end
function tip:SetText(text) self.lines = { text } end
function tip:AddLine(text) self.lines[#self.lines + 1] = text end
rawset(_G, "GameTooltip", tip)

-- The game's character window: PaperDollFrame > PaperDollItemsFrame > the slot buttons
-- (FX Blizzard_UIPanels_Game\Camelot\PaperDollFrame.xml:403, :777-871), each with its slot ID.
local paper = w.widget(nil)
local items = w.widget(paper)
rawset(_G, "PaperDollFrame", paper)
rawset(_G, "PaperDollItemsFrame", items)
local IDS = { Head = 1, Neck = 2, Shoulder = 3, Shirt = 4, Chest = 5, Waist = 6, Legs = 7, Feet = 8, Wrist = 9,
	Hands = 10, Finger0 = 11, Finger1 = 12, Trinket0 = 13, Trinket1 = 14, Back = 15, MainHand = 16,
	SecondaryHand = 17, Ranged = 18, Tabard = 19 }
for key, id in pairs(IDS) do
	local b = w.widget(items)
	b.GetID = function() return id end
	b.GetFrameLevel = function() return 101 end
	rawset(_G, "Character" .. key .. "Slot", b)
end

-- Frames the feature makes: their mouse settings are recorded (a mark lets clicks through).
local made = {}
local create = CreateFrame
rawset(_G, "CreateFrame", function(kind, name, parent)
	local f = create(kind, name, parent)
	function f:SetMouseClickEnabled(on) self.clicks = on end
	function f:SetMouseMotionEnabled(on) self.motion = on end
	function f:GetFrameLevel() return self.level or 0 end
	function f:SetFrameLevel(level) self.level = level end
	made[#made + 1] = f
	return f
end)

w.load("Data/Enchantable.lua")
w.load("Enchants.lua")
local E = NS.Enchants
w.dui("Login")

-- Items as the client describes them (class, subclass, equip slot; ItemSparse's own values).
local function gear(def, enchant)
	def.loaded = true
	def.enchant = enchant
	return T.item(def)
end
local function chest(e) return gear({ name = "Tunic", equipLoc = "INVTYPE_CHEST", classID = 4, subclassID = 2 }, e) end
local KIT = {
	Head = { equipLoc = "INVTYPE_HEAD", classID = 4, subclassID = 3 },
	Neck = { equipLoc = "INVTYPE_NECK", classID = 4, subclassID = 0 },
	Shoulder = { equipLoc = "INVTYPE_SHOULDER", classID = 4, subclassID = 3 },
	Shirt = { equipLoc = "INVTYPE_BODY", classID = 4, subclassID = 0 },
	Waist = { equipLoc = "INVTYPE_WAIST", classID = 4, subclassID = 3 },
	Legs = { equipLoc = "INVTYPE_LEGS", classID = 4, subclassID = 3 },
	Feet = { equipLoc = "INVTYPE_FEET", classID = 4, subclassID = 3 },
	Wrist = { equipLoc = "INVTYPE_WRIST", classID = 4, subclassID = 3 },
	Hands = { equipLoc = "INVTYPE_HAND", classID = 4, subclassID = 3 },
	Finger0 = { equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0 },
	Trinket0 = { equipLoc = "INVTYPE_TRINKET", classID = 4, subclassID = 0 },
	Back = { equipLoc = "INVTYPE_CLOAK", classID = 4, subclassID = 1 },
	MainHand = { equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 8 },
	Tabard = { equipLoc = "INVTYPE_TABARD", classID = 4, subclassID = 0 },
}
local function mark(key) return E.S.marks["Character" .. key .. "Slot"] end
local function marked(key)
	local m = mark(key)
	return m ~= nil and m:IsShown() == true
end
local function wear(set)
	WORLD.worn = {}
	for key, link in pairs(set) do WORLD.worn[IDS[key]] = link end
	-- (as the game tells of each slot that changed)
	for _, id in pairs(IDS) do w.fire("PLAYER_EQUIPMENT_CHANGED", id, WORLD.worn[id] ~= nil) end
end
local function paint() w.frames(2) end

T.reset()
WORLD.professions = {}
wear({ Chest = chest() })

T.case("off by default: no mark", function()
	T.eq(NS.DEFAULTS.enchantMarks, false, "the default")
	paint()
	T.check(not marked("Chest"), "an unenchanted chest is not marked while the switch is off")
end)

T.case("the switch is on the Gear Advice page, Shows On", function()
	local found
	for _, page in ipairs(NS.OptionsPages) do
		for _, group in ipairs(page.groups or {}) do
			for _, item in ipairs(group.items or {}) do
				if item.key == "enchantMarks" then found = { page = page.label, group = group.label, item = item } end
			end
		end
	end
	T.check(found ~= nil, "the Missing Enchants row exists")
	T.eq(found and found.page, "Gear Advice", "its page")
	T.eq(found and found.group, "Shows On", "its group")
	T.eq(found and found.item.label, "Missing Enchants", "its label")
	T.eq(found and found.item.type, "toggle", "a switch")
	T.check(found and found.item.hidden == nil, "shown with and without Daylight UI")
	T.check(found and #found.item.desc <= 70, "its line fits on one line")
end)

w.set("enchantMarks", true)

T.case("on: each slot the client's data says takes an enchant, and nothing else", function()
	local set = {}
	for key, def in pairs(KIT) do
		local copy = {}
		for k, v in pairs(def) do copy[k] = v end
		copy.name = key
		set[key] = gear(copy)
	end
	set.Chest = chest()
	wear(set)
	paint()
	for _, key in ipairs({ "Head", "Neck", "Shoulder", "Chest", "Legs", "Feet", "Wrist", "Hands", "Back", "MainHand" }) do
		T.check(marked(key), key .. " has no enchant and can take one: marked")
	end
	for _, key in ipairs({ "Finger0", "Trinket0", "Shirt", "Tabard" }) do
		T.check(not marked(key), key .. ": no permanent enchant fits it on Forever, never marked")
	end
	T.check(not marked("Waist"), "a belt: only the Engineering tinkers fit it, and this character is no Engineer")
end)

T.case("an enchanted item has no mark", function()
	wear({ Chest = chest(1891), Wrist = gear({ name = "Bracers", equipLoc = "INVTYPE_WRIST", classID = 4, subclassID = 2 }, 1886) })
	paint()
	T.check(not marked("Chest"), "the chest has enchant 1891")
	T.check(not marked("Wrist"), "the bracers have enchant 1886")
	T.check(E.Has("item:1:0:::::") == false, "enchant 0 is none")
end)

T.case("off hand and ranged: by item type", function()
	local function at(key, def) wear({ [key] = gear(def) }); paint(); return marked(key) end
	T.check(at("SecondaryHand", { name = "Orb", equipLoc = "INVTYPE_HOLDABLE", classID = 4, subclassID = 0 }),
		"a held-in-off-hand item takes the Off-Hand enchants")
	T.check(at("SecondaryHand", { name = "Shield", equipLoc = "INVTYPE_SHIELD", classID = 4, subclassID = 6 }), "a shield")
	T.check(at("SecondaryHand", { name = "Dagger", equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 15 }),
		"a one-hand weapon in the off hand")
	T.check(at("Ranged", { name = "Bow", equipLoc = "INVTYPE_RANGED", classID = 2, subclassID = 2 }), "a bow takes a scope")
	T.check(not at("Ranged", { name = "Wand", equipLoc = "INVTYPE_RANGEDRIGHT", classID = 2, subclassID = 19 }),
		"a wand takes nothing")
	T.check(not at("Ranged", { name = "Knives", equipLoc = "INVTYPE_THROWN", classID = 2, subclassID = 16 }),
		"a thrown weapon takes nothing")
end)

T.case("a belt: Engineering 250 and up (SpellItemEnchantment 7919-7921)", function()
	local belt = gear({ name = "Belt", equipLoc = "INVTYPE_WAIST", classID = 4, subclassID = 3 })
	wear({ Waist = belt })
	WORLD.professions = { [202] = 249 }
	paint()
	T.check(not marked("Waist"), "Engineering 249: not yet")
	WORLD.professions = { [202] = 250 }
	w.fire("SKILL_LINES_CHANGED")
	paint()
	T.check(marked("Waist"), "Engineering 250: the tinkers fit, marked")
	WORLD.professions = {}
end)

T.case("pointing at the mark says what is missing; clicks go through", function()
	wear({ Chest = chest() })
	paint()
	local m = mark("Chest")
	T.check(m ~= nil and m:IsShown(), "marked")
	T.eq(m.clicks, false, "the mark takes no clicks (the slot under it does)")
	T.eq(m.motion, true, "it takes the pointer")
	m.scripts.OnEnter(m)
	T.eq(tip.owner, m, "the tooltip is the mark's")
	T.eq(tip.lines[1], "Missing Enchant", "its title")
	T.eq(tip.lines[2], "Chest can take an enchant.", "its line names the slot")
	m.scripts.OnLeave(m)
	T.check(not tip:IsShown(), "gone when the pointer leaves")
end)

T.case("follows the gear while the slots are out, and only then", function()
	wear({ Chest = chest() })
	paint()
	T.check(marked("Chest"), "marked")
	WORLD.worn[IDS.Chest] = chest(1891)
	w.fire("PLAYER_EQUIPMENT_CHANGED", IDS.Chest, true)
	paint()
	T.check(not marked("Chest"), "enchanted: the mark goes at once")
	WORLD.worn[IDS.Chest] = chest()
	w.fire("UNIT_INVENTORY_CHANGED", "target")
	paint()
	T.check(not marked("Chest"), "another unit's change is not ours")
	w.fire("UNIT_INVENTORY_CHANGED", "player")
	paint()
	T.check(marked("Chest"), "the player's: painted again")
	E.S.holder:Hide()
	T.check(not E.S.holder.events.PLAYER_EQUIPMENT_CHANGED, "hidden: no longer listening")
	E.S.holder:Show()
	T.check(E.S.holder.events.PLAYER_EQUIPMENT_CHANGED == true, "shown: listening again")
end)

T.case("a new mark waits for the fight's end", function()
	wear({ Legs = gear({ name = "Legs", equipLoc = "INVTYPE_LEGS", classID = 4, subclassID = 3 }) })
	local old = mark("Legs")
	if old then old:Hide(); E.S.marks.CharacterLegsSlot = nil end   -- (as if never made)
	WORLD.combat = true
	w.fire("PLAYER_EQUIPMENT_CHANGED", IDS.Legs, true)
	paint()
	T.check(mark("Legs") == nil, "no mark is made in a fight")
	WORLD.combat = false
	w.fire("PLAYER_REGEN_ENABLED")
	paint()
	T.check(marked("Legs"), "made and shown after it")
end)

T.case("Daylight UI's window with its own Missing enchants on: steps aside", function()
	wear({ Chest = chest() })
	local dui = w.widget(nil)
	items:SetParent(dui)   -- (Daylight UI's window holds the slots: Slots.lua DoLend)
	w.settings.Character = { missingEnchants = true }
	w.dui("SettingChanged", "Character", "missingEnchants", true)
	paint()
	T.check(not marked("Chest"), "Daylight UI writes its own No enchant there")
	w.settings.Character.missingEnchants = false
	w.dui("SettingChanged", "Character", "missingEnchants", false)
	paint()
	T.check(marked("Chest"), "its own off: ours on its window")
	items:SetParent(paper)
	w.settings.Character.missingEnchants = true
	w.dui("SettingChanged", "Character", "missingEnchants", true)
	paint()
	T.check(marked("Chest"), "the game's window: ours, whatever Daylight UI's switch says")
end)

T.case("switched off: every mark goes", function()
	w.set("enchantMarks", false)
	paint()
	T.check(not marked("Chest"), "off")
end)

return T.done()
