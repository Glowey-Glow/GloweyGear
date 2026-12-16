-- Glowey's Gear: Missing Enchants (off until switched on: Gear Advice > Shows On > Missing Enchants).
-- A small mark in the corner of each equipment slot of the character window whose worn item can
-- take a permanent enchant and has none. Pointing at the mark says which slot and what is missing.
--
-- WHICH ITEMS CAN TAKE ONE comes from the client's own tables, not a Retail list: Data/Enchantable.lua
-- (Tools/data/enchantable.py) holds every target of a permanent enchant anyone can cast on Forever
-- (an Enchanting or Engineering recipe, or an item such as an armor kit, scope or arcanum): item
-- class, subclass bits and Enum.InventoryType bits, and the wearer's skill when the enchant asks one
-- (the belt tinkers: Engineering 250, SpellItemEnchantment 7919-7921). Rings, trinkets, shirts,
-- tabards, wands, thrown weapons and relics fit no rule on this client, so they are never marked.
-- No permanent enchant there has a level (SpellItemEnchantment.MinLevel is 0 on every one), so the
-- mark shows at every level while the switch is on.
--   An enchant on the item: field 2 of its link (item:itemID:enchantID:..., the client's own
--   description of the link: Blizzard_PTRFeedback\Blizzard_Reports.lua:391), anything but 0.
--
-- WHERE. The game's slot buttons (CharacterHeadSlot ..., all inside PaperDollItemsFrame: FX
-- Blizzard_UIPanels_Game\Camelot\PaperDollFrame.xml:777-876). The marks live in one frame of ours
-- inside PaperDollItemsFrame, each anchored to its slot's button, so they show with it:
--   the game's window     PaperDollItemsFrame is on PaperDollFrame; the marks sit on its slots.
--   Daylight UI's window  it lends the game's slot buttons to its own slots while its window is up:
--                         PaperDollItemsFrame goes onto its Character page and each button sits
--                         over its own slot's icon, faded to nothing (DUI:DaylightUI\Character\
--                         Slots.lua:460-494 DoLend, onIcon; :496-521 Return puts them back). The
--                         marks are children of PaperDollItemsFrame, not of the faded buttons, so
--                         they show on Daylight UI's icons. Nothing of Daylight UI's is hooked or
--                         touched; its tables are never read.
-- Daylight UI's own "Missing enchants" (Character page, Look; DUI:Character\Defaults.lua:12, off by
-- default) writes "No enchant" under its slots. When it is on and its window holds the slots, ours
-- steps aside there (the owner's rule: what Daylight UI already does is Daylight UI's).
--
-- THE MOUSE. A mark takes the pointer for its tooltip and lets clicks through to the slot under it,
-- the way the client's Cooldown Manager icons take tooltips only (FX Blizzard_CooldownViewer\
-- CooldownViewer.lua:326-329: SetMouseClickEnabled(false), SetMouseMotionEnabled(true); DOC
-- SimpleScriptRegionAPIDocumentation.lua:631-652). Set once, out of a fight, on our own frame.
--
-- NO POLLING. Painted when the slots come on screen (our frame's OnShow: a child is shown with its
-- parent, as the game's own slots register their events in their OnShow: PaperDollFrame.lua:2015-
-- 2024), and while they are on screen on the events the game's slots repaint on:
-- PLAYER_EQUIPMENT_CHANGED and UNIT_INVENTORY_CHANGED for the player (PaperDollFrame.lua:2003-2013,
-- :2050-2063; an enchant changes the link, not the slot). Events are dropped while hidden.
--
-- luacheck: read globals CreateFrame C_Timer GameTooltip geterrorhandler

local _, ns = ...
if ns.off or not ns.ok then return end

local L, API, Game = ns.L, ns.API, ns.Game

local Enchants = {}
ns.Enchants = Enchants

-- The game's slot buttons (PaperDollFrame.xml:779-871) and the game's word for each slot (GlobalStrings;
-- ours when missing). The slot ID is the button's own (button:GetID(), as PaperDollItemSlotButton_OnEvent
-- matches PLAYER_EQUIPMENT_CHANGED: PaperDollFrame.lua:2055-2058). The ammo slot takes no enchant.
Enchants.SLOTS = {
	{ "CharacterHeadSlot", "HEADSLOT", "Head" }, { "CharacterNeckSlot", "NECKSLOT", "Neck" },
	{ "CharacterShoulderSlot", "SHOULDERSLOT", "Shoulders" }, { "CharacterBackSlot", "BACKSLOT", "Back" },
	{ "CharacterChestSlot", "CHESTSLOT", "Chest" }, { "CharacterShirtSlot", "SHIRTSLOT", "Shirt" },
	{ "CharacterTabardSlot", "TABARDSLOT", "Tabard" }, { "CharacterWristSlot", "WRISTSLOT", "Wrist" },
	{ "CharacterHandsSlot", "HANDSSLOT", "Hands" }, { "CharacterWaistSlot", "WAISTSLOT", "Waist" },
	{ "CharacterLegsSlot", "LEGSSLOT", "Legs" }, { "CharacterFeetSlot", "FEETSLOT", "Feet" },
	{ "CharacterFinger0Slot", "FINGER0SLOT", "Ring" }, { "CharacterFinger1Slot", "FINGER1SLOT", "Ring" },
	{ "CharacterTrinket0Slot", "TRINKET0SLOT", "Trinket" }, { "CharacterTrinket1Slot", "TRINKET1SLOT", "Trinket" },
	{ "CharacterMainHandSlot", "MAINHANDSLOT", "Main Hand" },
	{ "CharacterSecondaryHandSlot", "SECONDARYHANDSLOT", "Off Hand" },
	{ "CharacterRangedSlot", "RANGEDSLOT", "Ranged" },
}

local MARK, DOT, EDGE = 12, 7, 1      -- the mark's mouse square, the dot in it, the dot's dark rim
local WARN = { 1.00, 0.76, 0.30 }     -- Daylight UI's WARN takes its place (API.Colors)

local S = { marks = {}, holder = nil }
Enchants.S = S

local function Wanted() return ns.Get("enabled") ~= false and ns.Get("enchantMarks") == true end
Enchants.Wanted = Wanted

-- ---------------------------------------------------------------------------------------------
-- The rule (pure but for Game's reads)
-- ---------------------------------------------------------------------------------------------
-- Bit n of a mask, with Lua 5.1's numbers (no bit library in the offline tests).
local function Bit(mask, n) return math.floor(mask / 2 ^ n) % 2 == 1 end
Enchants.Bit = Bit

-- Whether the link carries a permanent enchant: its second field, anything but empty or 0.
function Enchants.Has(link)
	local id = type(link) == "string" and link:match("item:%-?%d+:(%-?%d*)")
	return id ~= nil and id ~= "" and id ~= "0"
end

-- Whether an item could take a permanent enchant on this client for this character: a rule of
-- Data/Enchantable.lua fits its class, subclass and inventory type, and the character has the skill
-- that rule's enchant asks for. nil when the game cannot say what the item is yet.
function Enchants.Takes(link)
	local _, classID, subclassID = Game.ItemInstant(link)
	local inv = Game.ItemInvType(link)
	if type(classID) ~= "number" or type(subclassID) ~= "number" or type(inv) ~= "number" then return nil end
	for _, r in ipairs(ns.Enchantable or {}) do
		if (r.cls == -1 or r.cls == classID) and (r.sub == 0 or Bit(r.sub, subclassID))
			and (r.inv == 0 or Bit(r.inv, inv)) then
			if not r.skill then return true end
			local rank = Game.SkillRank(r.skill)
			if type(rank) == "number" and rank >= (r.rank or 0) then return true end
		end
	end
	return false
end

-- Whether the worn item (its link) is missing an enchant it could have.
function Enchants.Missing(link)
	if type(link) ~= "string" or Enchants.Has(link) then return false end
	return Enchants.Takes(link) == true
end

-- ---------------------------------------------------------------------------------------------
-- The marks
-- ---------------------------------------------------------------------------------------------
local function Colors()
	local ok, c = pcall(API.Colors)
	return ok and type(c) == "table" and c or {}
end

-- A keyword in the look's accent (text rule 6), as Window.lua's Pop.
local function Pop(text)
	local G = ns.Guide
	if type(G) == "table" and type(G.Pop) == "function" then
		local ok, out = pcall(G.Pop, text)
		if ok and type(out) == "string" then return out end
	end
	return tostring(text)
end

-- (The game's word in every language; the English only if the client has none, as Marks.SlotName.)
function Enchants.SlotName(def) return ns.GameText and ns.GameText(def[2], def[3]) or def[3] end

local function Enter(self)
	if not self.def then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local c = Colors()
	local title, text = c.TITLE or { 1, 1, 1 }, c.TEXT or { 0.9, 0.9, 0.9 }
	GameTooltip:SetText(L["Missing Enchant"], title[1], title[2], title[3])
	GameTooltip:AddLine(string.format(L["%s can take an enchant."], Pop(Enchants.SlotName(self.def))),
		text[1], text[2], text[3], true)
	GameTooltip:Show()
end
local function Leave(self)
	if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end

local function Make(def, holder)
	local m = CreateFrame("Frame", nil, holder)
	m.def = def
	m:SetSize(MARK, MARK)
	m.rim = m:CreateTexture(nil, "OVERLAY", nil, 6)
	m.rim:SetTexture("Interface\\Buttons\\WHITE8X8")
	m.rim:SetVertexColor(0, 0, 0, 0.9)
	m.rim:SetSize(DOT + 2 * EDGE, DOT + 2 * EDGE)
	m.rim:SetPoint("CENTER")
	m.dot = m:CreateTexture(nil, "OVERLAY", nil, 7)
	m.dot:SetTexture("Interface\\Buttons\\WHITE8X8")
	m.dot:SetSize(DOT, DOT)
	m.dot:SetPoint("CENTER")
	-- (Tooltips only: a click goes through to the slot under it.)
	pcall(m.SetMouseClickEnabled, m, false)
	pcall(m.SetMouseMotionEnabled, m, true)
	m:SetScript("OnEnter", Enter)
	m:SetScript("OnLeave", Leave)
	m:Hide()
	return m
end

-- Daylight UI's window holds the slots and draws its own "No enchant": ours steps aside.
function Enchants.Yields()
	if ns.standalone then return false end
	local items, paper = rawget(_G, "PaperDollItemsFrame"), rawget(_G, "PaperDollFrame")
	if type(items) ~= "table" or type(items.GetParent) ~= "function" or items:GetParent() == paper then return false end
	local ok, on = pcall(API.GetSetting, "Character", "missingEnchants")
	return ok and on == true
end

function Enchants.Paint()
	local holder = S.holder
	if not holder then return end
	local on = Wanted() and not Enchants.Yields()
	local warn = Colors().WARN or WARN
	for _, def in ipairs(Enchants.SLOTS) do
		local b = rawget(_G, def[1])
		local m = S.marks[def[1]]
		local id = type(b) == "table" and type(b.GetID) == "function" and b:GetID() or nil
		local show = on and type(id) == "number" and Enchants.Missing(Game.WornLink(id)) or false
		if show and not m then
			-- (A new mark waits for the fight's end: PLAYER_REGEN_ENABLED paints again.)
			if Game.InCombat() then show = false else
				m = Make(def, holder)
				S.marks[def[1]] = m
			end
		end
		if m then
			if show then
				m:ClearAllPoints()
				m:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 1, 1)
				m:SetFrameLevel((b:GetFrameLevel() or 0) + 5)
				m.dot:SetVertexColor(warn[1], warn[2], warn[3], 1)
			elseif GameTooltip:GetOwner() == m then
				GameTooltip:Hide()
			end
			m:SetShown(show)
		end
	end
end

-- Made once the game's character window is there (it loads with the interface; ADDON_LOADED
-- otherwise). A mark is made out of a fight (its mouse settings); shown and hidden in one too.
local EVENTS = { "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED" }
local soon = false
local function Soon()
	if soon then return end
	soon = true
	C_Timer.After(0, function()
		soon = false
		local ok, err = pcall(Enchants.Paint)
		if not ok then geterrorhandler()(err) end
	end)
end
Enchants.Soon = Soon

function Enchants.Attach()
	if S.holder then return true end
	local items = rawget(_G, "PaperDollItemsFrame")
	if type(items) ~= "table" then return false end
	local h = CreateFrame("Frame", nil, items)
	h:SetPoint("TOPLEFT", items, "TOPLEFT", 0, 0)
	h:SetSize(1, 1)
	h:SetScript("OnShow", function(self)
		for _, e in ipairs(EVENTS) do self:RegisterEvent(e) end
		Soon()
	end)
	h:SetScript("OnHide", function(self)
		for _, e in ipairs(EVENTS) do self:UnregisterEvent(e) end
		for _, m in pairs(S.marks) do
			if GameTooltip:GetOwner() == m then GameTooltip:Hide() end
		end
	end)
	h:SetScript("OnEvent", function(_, event, unit)
		if event == "UNIT_INVENTORY_CHANGED" and unit ~= "player" then return end
		Soon()
	end)
	S.holder = h
	if h:IsVisible() then
		for _, e in ipairs(EVENTS) do h:RegisterEvent(e) end
	end
	Soon()
	return true
end

-- ---------------------------------------------------------------------------------------------
-- When
-- ---------------------------------------------------------------------------------------------
local function Visible() return S.holder ~= nil and S.holder:IsVisible() == true end
local MINE = { enabled = true, enchantMarks = true }
ns.On("Setting", function(path)
	if path == nil or MINE[path] then Soon() end
end)
-- (An item's data landing, a fight's end, a profession's skill: only while the slots are out.)
for _, event in ipairs({ "ItemsArrived", "WhoChanged" }) do ns.On(event, function() if Visible() then Soon() end end) end
pcall(ns.me.On, "SettingChanged", function(scope, path)
	if scope == "Character" and (path == "missingEnchants" or path == "enabled") then Soon() end
end)
pcall(ns.me.On, "StyleChanged", function() if Visible() then Soon() end end)

local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" and name ~= "Blizzard_UIPanels_Game" then return end
	if Enchants.Attach() then self:UnregisterEvent("ADDON_LOADED") end
	if event == "PLAYER_REGEN_ENABLED" or event == "SKILL_LINES_CHANGED" then
		if Visible() then Soon() end
	end
end)
pcall(watch.RegisterEvent, watch, "ADDON_LOADED")
pcall(watch.RegisterEvent, watch, "PLAYER_REGEN_ENABLED")
pcall(watch.RegisterEvent, watch, "SKILL_LINES_CHANGED")
ns.me.On("Login", function()
	local ok, err = pcall(Enchants.Attach)
	if not ok then geterrorhandler()(err) end
end)
