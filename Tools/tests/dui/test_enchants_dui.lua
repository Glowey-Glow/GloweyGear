-- mods: Tooltip,AuctionHouse
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Missing Enchants (Enchants.lua) on Daylight UI's REAL character window (DaylightUI\Character\
-- Window.lua, Follow.lua, Slots.lua): Daylight UI lends the game's slot buttons to its own slots
-- (Slots.DoLend: PaperDollItemsFrame onto its Character page, each button over its slot's icon, faded
-- to 0). Gear's marks, children of PaperDollItemsFrame anchored to the buttons, must then show on
-- Daylight UI's page (not faded with the buttons), and step aside while Daylight UI's own "Missing
-- enchants" is on. (Fails on the code before Missing Enchants: there was no ns.Enchants.)

-- The game's character window: CharacterFrame > PaperDollFrame > PaperDollItemsFrame > the slot buttons
-- (FX Blizzard_UIPanels_Game\Camelot\PaperDollFrame.xml:403, :777-876), made before the login as the
-- game makes them.
CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent)
CharacterFrame:Hide()
CharacterFrame.activeSubframe = "PaperDollFrame"
for _, n in ipairs({ "PaperDollFrame", "ReputationFrame", "SkillFrame" }) do CreateFrame("Frame", n, CharacterFrame) end
function ToggleCharacter(tab, onlyShow)
	local g = CharacterFrame
	if g:IsShown() and g.activeSubframe == tab and not onlyShow then g:Hide() return end
	g.activeSubframe = tab
	g:Show()
end
local items = CreateFrame("Frame", "PaperDollItemsFrame", PaperDollFrame)
items:SetAllPoints(PaperDollFrame)
items.EquipmentSlots, items.WeaponSlots = {}, {}
local IDS = { Head = 1, Neck = 2, Shoulder = 3, Shirt = 4, Chest = 5, Waist = 6, Legs = 7, Feet = 8, Wrist = 9,
	Hands = 10, Finger0 = 11, Finger1 = 12, Trinket0 = 13, Trinket1 = 14, Back = 15, Tabard = 19 }
local WEAPONS = { MainHand = 16, SecondaryHand = 17, Ranged = 18 }
local function slot(key, id, list)
	local b = CreateFrame("Button", "Character" .. key .. "Slot", items)
	b:SetID(id)
	b:SetSize(37, 37)
	b:SetPoint("TOPLEFT", items, "TOPLEFT", 10, -10 - 40 * #list)
	list[#list + 1] = b
end
for key, id in pairs(IDS) do slot(key, id, items.EquipmentSlots) end
-- (The slot ID by name, as Daylight UI's Gear.SlotId asks it: DOC PaperDollInfoDocumentation.lua:164.)
function GetInventorySlotInfo(name)
	local key = tostring(name):gsub("Slot$", "")
	return IDS[key] or ({ MainHand = 16, SecondaryHand = 17, Ranged = 18, Ammo = 0 })[key]
end
for key, id in pairs(WEAPONS) do slot(key, id, items.WeaponSlots) end

-- Worn: a chest with no enchant, bracers with one, a ring (never enchantable on Forever).
local LINK = {
	[5] = "|cff1eff00|Hitem:9001::::::::60:::::|h[Test Tunic]|h|r",
	[9] = "|cff1eff00|Hitem:9002:1886:::::::60:::::|h[Test Bracers]|h|r",
	[11] = "|cff1eff00|Hitem:9003::::::::60:::::|h[Test Ring]|h|r",
}
local INFO = { [9001] = { "INVTYPE_CHEST", 4, 2, 5 }, [9002] = { "INVTYPE_WRIST", 4, 2, 9 }, [9003] = { "INVTYPE_FINGER", 4, 0, 11 } }
function GetInventoryItemLink(unit, id) return unit == "player" and LINK[id] or nil end
-- (What Daylight UI's slot reader asks of each slot: DaylightUI\Character\Gear.lua Gear.Read.)
function GetInventoryItemTexture(unit, id) return unit == "player" and LINK[id] and 134400 or nil end
function GetInventoryItemQuality(unit, id) return unit == "player" and LINK[id] and 2 or nil end
function GetInventoryItemDurability() return nil end
function GetInventoryItemCount() return 0 end
function GetInventoryItemID(unit, id) return unit == "player" and LINK[id] and tonumber(LINK[id]:match("item:(%d+)")) or nil end
C_Item = C_Item or {}
local function info(link) return INFO[tonumber(tostring(link):match("item:(%d+)") or "")] end
C_Item.GetItemInfoInstant = function(link)
	local i = info(link)
	if not i then return nil end
	return tonumber(tostring(link):match("item:(%d+)")), "Armor", "Leather", i[1], 134400, i[2], i[3]
end
C_Item.GetItemInventoryTypeByID = function(link) local i = info(link) return i and i[4] or nil end

Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
DaylightUI.PlayerActor = function() return nil end
Advance(0.5)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
local D = DaylightUI
local ns = NSOF.GloweyGear
local E, C = ns.Enchants, D.Char
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function mark(key) return E and E.S.marks["Character" .. key .. "Slot"] end
local function shows(key)
	local m = mark(key)
	return m ~= nil and m:IsVisible() == true
end

check("Gear loaded on Daylight UI", ns.standalone == false and E ~= nil)
-- The switch: valid, on Gear Advice > Shows On, built by Daylight UI's options on a shown card.
do
	local problems, found = {}, nil
	local mod = D:GetModule("GloweyGear")
	for _, p in ipairs(ns.OptionsPages) do
		for _, g in ipairs(p.groups) do
			for _, e in ipairs(D.Options.Validate(g.items, mod and mod.defaults or {}, nil, "GloweyGear." .. p.id)) do
				problems[#problems + 1] = e
			end
			for _, item in ipairs(g.items) do
				if item.key == "enchantMarks" then found = { page = p.id, group = g.label, item = item } end
			end
		end
	end
	check("Daylight UI's Options.Validate passes every row", #problems == 0, table.concat(problems, "; "))
	check("on the Gear Advice page, in Shows On", found and found.page == "gear" and found.group == "Shows On",
		found and (found.page .. " / " .. found.group))
	check("labeled Missing Enchants, off by default", found and found.item.label == "Missing Enchants"
		and mod.defaults.enchantMarks == false)
	local P = D.OptionsPanel
	local ok, err = pcall(P.Show, "GloweyGear.gear")
	Advance(1)
	local pf = P.PageFrame and P.PageFrame()
	local card, row
	if pf and pf.Find then card, row = pf.Find("enchantMarks") end
	check("a row Daylight UI built for it, on a shown card", ok and type(row) == "table" and card and card:IsVisible() == true
		and (not row.IsVisible or row:IsVisible() == true), tostring(err) .. " " .. tostring(row))
	if P.IsShown() then P.Toggle() end
	Advance(0.5)
end
check("Missing Enchants off by default", ns.Get("enchantMarks") == false, tostring(ns.Get("enchantMarks")))
ns.SetSetting("enchantMarks", true)
Advance(0.2)

ToggleCharacter("PaperDollFrame")
Advance(0.5)
check("Daylight UI's character window is open", C.Window.IsOpen() == true, tostring(C.Window.IsOpen()))
check("it holds the game's slot buttons (lent)", C.Slots.lent == true and items:GetParent() ~= PaperDollFrame,
	tostring(C.Slots.lent))
check("the game's buttons are faded to nothing on it", CharacterChestSlot:GetAlpha() == 0, CharacterChestSlot:GetAlpha())
check("the chest (no enchant) is marked, on screen", shows("Chest"), mark("Chest") and tostring(mark("Chest"):IsShown()))
-- (Alpha from a frame up to Daylight UI's window, which fades as a whole when it opens: the harness
-- reads each frame's own alpha only.)
local function below(f)
	local a, win = 1, _G.DaylightUICharacter
	while f and f ~= win do a = a * (f:GetAlpha() or 1); f = f:GetParent() end
	return a
end
check("the mark is not faded with the button (as bright as Daylight UI's own chest icon)",
	mark("Chest") ~= nil and below(mark("Chest")) == 1 and below(C.Slots.frames.Chest.icon) == 1,
	mark("Chest") and below(mark("Chest")))
local rel = mark("Chest") and select(2, mark("Chest"):GetPoint(1))
check("the mark sits on the chest's button (over Daylight UI's chest icon)", rel == CharacterChestSlot)
local onIcon = select(2, CharacterChestSlot:GetPoint(1))
check("that button is on Daylight UI's own chest icon", C.Slots.frames.Chest ~= nil and onIcon == C.Slots.frames.Chest.icon,
	tostring(onIcon) .. " vs " .. tostring(C.Slots.frames.Chest and C.Slots.frames.Chest.icon))
check("the bracers (enchanted) are not", not shows("Wrist"))
check("the ring is not (no ring enchant on Forever)", not shows("Finger0"))

D:Set("Character", "missingEnchants", true)
Advance(0.2)
check("Daylight UI's own Missing enchants on: ours steps aside on its window", not shows("Chest"))
D:Set("Character", "missingEnchants", false)
Advance(0.2)
check("and back when it is off", shows("Chest"))

ToggleCharacter("PaperDollFrame")
Advance(0.5)
check("window shut: no mark on screen", not shows("Chest"))

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
