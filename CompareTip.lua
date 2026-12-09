-- Glowey's Gear: the comparison beside an item of the Upgrades for Sale list. Hovering a row shows
-- the game's tooltip for the item for sale (Window.lua); this file stands a second tooltip beside
-- it with the piece Gear says it replaces (the row's `replaces`, Compare.Evaluate: the best you
-- own for that place, worn or in your bags; for rings and trinkets the weaker of the two), headed
-- "Equipped" or "In Bags" as the game heads its own, with the game's own list of the stat
-- changes the swap makes. A row that fills an empty slot has nothing to compare and shows none.
--
--   CompareTip.Show(main, row)   main = GameTooltip, already showing the row's item
--   CompareTip.Place(main)       stands it beside main again (the row's UpdateTooltip, 5 times a second)
--   CompareTip.Hide()
--
-- With Daylight UI loaded it fills the game's own comparison tooltips (main.shoppingTooltips,
-- ShoppingTooltip1 / 2): Daylight UI dresses only those as its Rich card
-- (DaylightUI_Tooltip/Rich/Rich.lua:20-21) and has no way to enroll a tooltip of ours. Holding
-- Shift (or "Always Compare Items") the game fills them with ITS comparison:
--   the game's shows the very piece ours would       ours shows nothing until the game's goes
--                                                    (the game's reads the worn item itself)
--   the game's shows a different piece               ours takes ShoppingTooltip2 while the game
--                                                    leaves it hidden, on the other side
--   the game's takes both (two rings, both others)   ours on our own tooltip, the other side
-- Each change is heard as the game makes it (an addon's post-call on the item's tooltip runs after
-- the game's own compare or clear, below: HookFills), so ours is filled again in the same frame:
-- no timer, no flicker, no hook on the game's manager.
-- Without Daylight UI (or beside a tooltip with no shoppingTooltips) ours is our own tooltip,
-- GloweyGearCompareTip, of the same template; it stays up and steps aside (alpha 0) while the
-- game's shows the same piece.
-- Its side: away from the game's comparison while that shows; else away from the window the item's
-- tooltip stands beside (main.gloweySide, set by Host.PlaceTip); else the side with more room.
-- Source read (Gethe/wow-ui-source, branch forever):
--   Blizzard_GameTooltip/Mainline/GameTooltip.xml:109-146  ShoppingTooltipTemplate: CompareHeader
--     (its Label), hidden again by OnTooltipCleared; no supportsItemComparison (only GameTooltip,
--     :251), so a tooltip of this template never starts a comparison of its own
--     (Blizzard_SharedXMLGame/Tooltip/TooltipDataRules.lua:168-175); GameTooltip.xml:239-240,301
--     ShoppingTooltip1 / 2 and GameTooltip's shoppingTooltips
--   Blizzard_SharedXMLGame/Tooltip/TooltipComparisonManager.lua:219-260  how the game fills its
--     own: header EQUIPPED (width = label + 30), the item, a blank line, ITEM_DELTA_DESCRIPTION,
--     then C_TooltipComparison.GetItemComparisonDelta(new, old) lines in the highlight color;
--     :48-145 its placement: beside the item's tooltip, tops level, on the side with room
--   TooltipComparisonManager.lua:31-45  Clear: hides both, only when it was comparing for that
--     tooltip; TooltipDataRules.lua:168-175 calls it on every item fill without Shift
--   Blizzard_APIDocumentationGenerated/TooltipComparisonDocumentation.lua:24-40
--     GetItemComparisonDelta(comparisonItem, equippedItem [, pairedItem, addPairedStats]) -> lines;
--     an item is { hyperlink = link } (TooltipComparisonManager.lua:11-21)
--   Blizzard_GameTooltip/Mainline/GameTooltip.lua:451-463  the tooltip calls its owner's
--     UpdateTooltip every TOOLTIP_UPDATE_TIME while it shows.
--   Blizzard_SharedXMLGame/Tooltip/TooltipComparisonManager.lua:148-260  moving from item to item
--     with Shift held, the game fills ShoppingTooltip1 / 2 again where they stand (CompareItem ->
--     RefreshItems), without hiding them: no OnShow to hear. Its compareInfo.item (and
--     additionalItems, the second ring) is the piece shown, by guid for a worn one.

-- luacheck: read globals CreateFrame UIParent geterrorhandler

local _, ns = ...
local L = ns.L

local Tip = {}
ns.CompareTip = Tip

local HEADER_PAD = 30      -- TooltipComparisonManager.lua: COMPARE_HEADER_PADDING
local own, made = nil, false   -- our own tooltip (the fallback)
local shownFor            -- the main tooltip ours stands beside
local shownOwner          -- what owned that tooltip when ours was asked for
local shownRow            -- { link, rep }: the item and the piece it replaces
local shownKey            -- the piece ours shows (its Stats.Key)
local mine                -- the tooltip ours is in now: one of the game's two, or `own`
local gameSeen = false    -- the game's comparison was up beside shownFor (so its Clear counts)
local placed = setmetatable({}, { __mode = "k" })   -- [tooltip] = { side, main } as last anchored

-- A frame's number, or nil when it has none or it is secret (an edge of a tooltip anchored to a
-- secret-anchored frame is secret on this client: comparing it errors). Asked before tonumber.
local function Num(frame, name)
	local fn = type(frame) == "table" and frame[name]
	if type(fn) ~= "function" then return nil end
	local ok, n = pcall(fn, frame)
	if not ok then return nil end
	local isSecret = rawget(_G, "issecretvalue")
	if isSecret and isSecret(n) then return nil end
	return tonumber(n)
end
local hooked = setmetatable({}, { __mode = "k" })   -- the tooltips whose OnHide we hooked
local busy = false

local function Make()
	if made then return own end
	made = true
	local ok, f = pcall(CreateFrame, "GameTooltip", "GloweyGearCompareTip", UIParent, "ShoppingTooltipTemplate")
	if not ok or not f then
		ok, f = pcall(CreateFrame, "GameTooltip", "GloweyGearCompareTip", UIParent, "GameTooltipTemplate")
	end
	if not ok or not f then return nil end
	f:SetFrameStrata("TOOLTIP")
	f:SetClampedToScreen(true)
	own = f
	return f
end

-- Whether that piece is worn now (else it is in the bags).
local function Worn(link)
	local G, Stats = ns.Game, ns.Stats
	if not (G and G.WornLink and Stats and Stats.Key) then return true end
	local key = Stats.Key(link)
	for slot = 1, 18 do
		local worn = G.WornLink(slot)
		if worn and Stats.Key(worn) == key then return true end
	end
	return false
end

local function Delta(newLink, oldLink)
	local C = rawget(_G, "C_TooltipComparison")
	if type(C) ~= "table" or type(C.GetItemComparisonDelta) ~= "function" then return nil end
	local ok, lines = pcall(C.GetItemComparisonDelta, { hyperlink = newLink }, { hyperlink = oldLink })
	if ok and type(lines) == "table" and #lines > 0 then return lines end
	return nil
end

-- The game's two comparison tooltips of `main`, when ours goes in them: Daylight UI is loaded (its
-- Rich card dresses them) and the tooltip has them (GameTooltip.xml:301).
local function Shops(main)
	local D = rawget(_G, "DaylightUI")
	if type(D) ~= "table" or type(D.API) ~= "table" then return nil end
	local s = main.shoppingTooltips
	if type(s) ~= "table" then return nil end
	for i = 1, 2 do
		local t = s[i]
		if type(t) ~= "table" or type(t.SetHyperlink) ~= "function" or type(t.SetOwner) ~= "function" then return nil end
	end
	return s
end

local function Manager()
	local M = rawget(_G, "TooltipComparisonManager")
	return type(M) == "table" and M or nil
end

-- The game's comparison tooltips beside `main` (its own list, else the two named ones).
local function Theirs(main)
	local s = main.shoppingTooltips
	if type(s) == "table" then return s[1], s[2] end
	return rawget(_G, "ShoppingTooltip1"), rawget(_G, "ShoppingTooltip2")
end

-- The game's comparison, when it is showing beside `main` (and isn't ours): the side it took.
local function SideOf(s, main)
	if type(s) == "table" and s ~= mine and s.IsShown and s:IsShown() and s.GetOwner and s:GetOwner() == main then
		local sl, ml = Num(s, "GetLeft"), Num(main, "GetLeft")
		if sl and ml then return sl < ml and "left" or "right" end
	end
	return nil
end
local function TheirSide(main)
	local a, b = Theirs(main)
	return SideOf(a, main) or SideOf(b, main)
end

local function KeyOf(link)
	if type(link) ~= "string" then return nil end
	local Stats = ns.Stats
	if Stats and Stats.Key then
		local ok, k = pcall(Stats.Key, link)
		if ok and k then return k end
	end
	return link:match("item:(%d+)")
end

-- A piece the game's comparison shows, as its link: { hyperlink } or { guid } (a worn one).
local function LinkOf(item)
	if type(item) ~= "table" then return nil end
	if type(item.hyperlink) == "string" then return item.hyperlink end
	local C = rawget(_G, "C_Item")
	if item.guid and type(C) == "table" and type(C.GetItemLinkByGUID) == "function" then
		local ok, link = pcall(C.GetItemLinkByGUID, item.guid)
		if ok then return link end
	end
	return nil
end

-- Whether the game's comparison beside `main` shows the piece ours does (either of its two, for
-- rings and trinkets): read from its manager (what it filled them with), else the tooltips.
local function TheyShowIt(main)
	if not shownKey or not TheirSide(main) then return false end
	local M = Manager()
	local info = M and M.tooltip == main and M.compareInfo or nil
	if type(info) == "table" then
		if KeyOf(LinkOf(info.item)) == shownKey then return true end
		for _, more in ipairs(type(info.additionalItems) == "table" and info.additionalItems or {}) do
			if KeyOf(LinkOf(more)) == shownKey then return true end
		end
	end
	for _, t in ipairs({ Theirs(main) }) do
		if SideOf(t, main) and type(t.GetItem) == "function" then
			local ok, _, link = pcall(t.GetItem, t)
			if ok and KeyOf(link) == shownKey then return true end
		end
	end
	return false
end

-- The game's comparison is up beside `main` (its manager filled it for this tooltip).
local function GameActive(main)
	local M = Manager()
	return M ~= nil and M.tooltip == main and M.compareInfo ~= nil and TheirSide(main) ~= nil
end

-- The side ours goes: away from the game's comparison; else away from the window the item's
-- tooltip stands beside (Host.PlaceTip's gloweySide, while it is still that owner's tooltip);
-- else the side with more room, as the game picks for its own.
local function SideFor(main)
	local theirs = TheirSide(main)
	if theirs then return theirs == "left" and "right" or "left" end
	local p, side = main.gloweyPlaced, main.gloweySide
	if type(p) == "table" and (side == "left" or side == "right") and main.GetOwner and p.owner == main:GetOwner() then
		return side
	end
	-- (An edge it can't read, or a secret one: the default side, right.)
	local left, right = Num(main, "GetLeft"), Num(main, "GetRight")
	local screen = rawget(_G, "GetScreenWidth")
	local width = screen and tonumber(screen()) or 0
	if left and right then
		local scale = (Num(main, "GetEffectiveScale") or 1) / (Num(UIParent, "GetEffectiveScale") or 1)
		return (width - right * scale) >= left * scale and "right" or "left"
	end
	return "right"
end

local function Anchor(f, main)
	local side = SideFor(main)
	local last = placed[f]
	if last and last[1] == side and last[2] == main then return end
	placed[f] = { side, main }
	f:ClearAllPoints()
	if side == "left" then
		f:SetPoint("TOPRIGHT", main, "TOPLEFT", 0, 0)
	else
		f:SetPoint("TOPLEFT", main, "TOPRIGHT", 0, 0)
	end
end

-- Fills `f` with the piece the row replaces, as the game fills its own: the header, the item, the
-- stat changes; and shows it.
local function Fill(f, main)
	local row = shownRow
	f:SetOwner(main, "ANCHOR_NONE")
	placed[f] = nil
	-- Placed before it is filled: owned with ANCHOR_NONE and no point, a tooltip of another name
	-- than the game's is what Daylight UI takes for an addon's hidden scanner (DaylightUI/Tips.lua
	-- Tips.Scanner, 2.5.4: anchor "ANCHOR_NONE" and GetNumPoints() == 0) and leaves its lines and
	-- look out of every fill (Tips.OnFill). Without Daylight UI it changes nothing.
	Anchor(f, main)
	if not pcall(f.SetHyperlink, f, row.rep) then return false end
	-- (After SetHyperlink: clearing the tooltip hides the header, OnTooltipCleared.)
	local header = Worn(row.rep) and (rawget(_G, "EQUIPPED") or "Equipped") or L["In Bags"]
	local h = f.CompareHeader
	if type(h) == "table" and h.Label then
		h.Label:SetText(header)
		h:SetWidth((Num(h.Label, "GetWidth") or 60) + HEADER_PAD)
		h:Show()
	end
	local lines = Delta(row.link, row.rep)
	if lines then
		f:AddLine(" ")
		f:AddLine(rawget(_G, "ITEM_DELTA_DESCRIPTION") or "If you replace this item, the following stat changes will occur:", 1, 0.82, 0, true)
		for _, line in ipairs(lines) do f:AddLine(line, 1, 1, 1, true) end
	end
	f:Show()
	return true
end

-- Ours out of sight, leaving the game's comparison alone.
local function Release()
	local f = mine
	mine = nil
	if f and f:IsShown() and (f == own or f:GetOwner() == shownFor) then f:Hide() end
end

-- Ours on our own tooltip (no Daylight UI, no shoppingTooltips, or the game took both of them).
local function ShowOwn(main, force)
	local f = Make()
	if not f then return Release() end
	if mine ~= f then
		Release()
		force = true
	end
	if force or not f:IsShown() then
		if not Fill(f, main) then return Release() end
	end
	mine = f
	f:SetAlpha(TheyShowIt(main) and 0 or 1)
	Anchor(f, main)
end

-- In one of the game's two: the first, or the second while the game's comparison holds the first.
local function ShowIn(t, main, force)
	if mine ~= t then
		Release()
		force = true
	end
	if force or not t:IsShown() or t:GetOwner() ~= main then
		if not Fill(t, main) then return Release() end
	end
	mine = t
	Anchor(t, main)
end

-- Where ours is now, as the game's comparison stands: filled again only when `force` (a new row,
-- or the game just filled or emptied its own) or when what it was in went away.
local function Refresh(main, force)
	if busy or shownFor ~= main or not main:IsShown() then return end   -- (going: its OnHide takes ours)
	if main.GetOwner and main:GetOwner() ~= shownOwner then return Tip.Hide() end
	busy = true
	local ok, err = pcall(function()
		local shops = Shops(main)
		if not shops then return ShowOwn(main, force) end
		if not GameActive(main) then return ShowIn(shops[1], main, force) end
		gameSeen = true
		if TheyShowIt(main) then return Release() end
		if shops[2] ~= mine and shops[2]:IsShown() then return ShowOwn(main, force) end
		ShowIn(shops[2], main, force)
	end)
	busy = false
	if not ok then error(err, 0) end
end

-- (Gone with the item's tooltip, whatever hid it: a hook on that tooltip's OnHide, once each.)
local function HookMain(main)
	if hooked[main] or type(main.HookScript) ~= "function" then return end
	hooked[main] = true
	main:HookScript("OnHide", function(self)
		if shownFor == self then Tip.Hide() end
	end)
end

-- The game's comparison filled (Shift, "Always Compare Items", item to item with Shift held: it
-- fills them again where they stand without hiding them, TooltipComparisonManager.lua:148-176)
-- or emptied (its Clear, :31-45: Shift let go and the item's tooltip filled again). Both happen
-- while the item's tooltip is filled: the game's own rule for an item, FinalizeItemTooltip
-- (TooltipDataRules.lua:168-175, a secure post-call), compares or clears there. An addon's
-- post-call (TooltipDataProcessor.AddTooltipPostCall, the game's own way in: TooltipDataHandler.lua:
-- 199) runs after every secure one (TooltipDataHandler.lua:141-150): so ours, on the item's tooltip,
-- runs once the game's comparison is filled or gone, in the same frame. No hook on the manager.
-- (Only its CycleItem, a key that steps the comparison through a second ring, fills the comparison
-- tooltips without the item's own: heard as they fill, and looked at once a frame later.)
local shopSoon = false
local function AfterFill(tip)
	local main = shownFor
	if not main or busy then return end
	local M = Manager()
	if tip == main then
		shopSoon = false
		if M and M.tooltip == main then
			-- (It wrote over what it filled: ours goes wherever Refresh puts it now.)
			if mine ~= own then mine = nil end
			gameSeen = true
			Refresh(main, true)
		elseif gameSeen then
			gameSeen = false
			if mine ~= own then mine = nil end
			Refresh(main, true)
		end
		return
	end
	local s = main.shoppingTooltips
	if shopSoon or not (M and M.tooltip == main) or type(s) ~= "table" or (tip ~= s[1] and tip ~= s[2]) then return end
	shopSoon = true
	local T = rawget(_G, "C_Timer")
	if type(T) ~= "table" or type(T.After) ~= "function" then return end
	T.After(0, function()
		if not shopSoon then return end
		shopSoon = false
		local now = shownFor
		local N = Manager()
		if not (now and N and N.tooltip == now) then return end
		if mine ~= own then mine = nil end
		gameSeen = true
		Refresh(now, true)
	end)
end

local posted = false
local function HookFills()
	if posted then return end
	local TDP = rawget(_G, "TooltipDataProcessor")
	local E = rawget(_G, "Enum")
	local kinds = type(E) == "table" and E.TooltipDataType or nil
	if type(TDP) ~= "table" or type(TDP.AddTooltipPostCall) ~= "function" or type(kinds) ~= "table" or kinds.Item == nil then
		return
	end
	posted = true
	TDP.AddTooltipPostCall(kinds.Item, function(tip)
		if not shownFor then return end   -- (every item tooltip of the game comes here: nothing of ours up)
		local ok, err = pcall(AfterFill, tip)
		if not ok then geterrorhandler()(err) end
	end)
end

function Tip.Place(main)
	if not main or shownFor ~= main or not mine or not mine:IsShown() then return end
	if mine == own then mine:SetAlpha(TheyShowIt(main) and 0 or 1) end
	Anchor(mine, main)
end

function Tip.Show(main, row)
	local rep = type(row) == "table" and row.replaces or nil
	if type(main) ~= "table" or type(rep) ~= "table" or type(rep.link) ~= "string" or type(row.link) ~= "string" then
		return Tip.Hide()
	end
	if shownFor and shownFor ~= main then Tip.Hide() end
	shownFor = main
	shownOwner = main.GetOwner and main:GetOwner() or nil
	shownRow = { link = row.link, rep = rep.link }
	shownKey = KeyOf(rep.link)
	gameSeen = GameActive(main)
	HookMain(main)
	HookFills()
	Refresh(main, true)
end

function Tip.Hide()
	if busy then return end
	Release()
	if own and own:IsShown() then own:Hide() end
	shownFor, shownOwner, shownRow, shownKey, gameSeen = nil, nil, nil, nil, false
end
