-- Glowey's Gear: Best Gear, a small window on the side of the open bag (off until switched on: Gear
-- Advice > Shows On > Best Gear in Bags). One row per item in the bags that belongs on now, for the
-- whole set (Compare.BagSet: the best two rings, the better of a two-hander and a pair).
--   * Point at a row: the item's tooltip with what it replaces, and (Find in Bag) the bag's own
--     search set to its name, which dims everything else; off the list, the search is what it was.
--   * Click a row (Click to Equip): that one item goes on. Out of a fight only.
--   * The fold tab, at the bag's corner on the list's side: the list slides in behind the bag's edge
--     and out again (a fight too: none of it is protected). Kept per account.
--
-- THE BAG is one of two, and the window is inside it (its child's child), so it opens, fades, moves
-- and hides with it:
--   Daylight UI's   API.GetFrame("bags") (DaylightUIBag); its search box is .search, written the way
--                   Daylight UI itself searches for an item (DaylightUI_Bags\OpenClose.lua OC.ShowItem);
--                   it empties when the bag closes (Window.lua OnHide)
--   the game's      ContainerFrameCombinedBags, or the ContainerFrame1.. of bags 0-4 that are out
--                   (the one farthest left, where the game's next column would go: FX Blizzard_
--                   UIPanels_Game\Mainline\ContainerFrame.lua:1380-1410). Found on its own
--                   "ContainerFrame.OpenBag" / "CloseBag" callbacks (:786, :814), a frame later, when
--                   they are placed. ContainerFrameSettingsManager:GetBagsShown() is not called: it
--                   keeps the table it makes (:2615), and made by us it would taint the game's bags.
--                   Search: C_Container.SetItemSearch (DOC ContainerDocumentation.lua:503), what the
--                   game's box calls (its box holds 15 letters, too few for many names).
-- Another addon's, handed over through GloweyGearAPI.AddBag (Marks.lua; Best.AddBag below): its window,
--                   its search set and read through the calls it gave. Looked for before the game's
--                   (a bag addon may keep the game's frames out but hidden).
-- No other addon's bags otherwise: the window then does not show.
--
-- NO POLLING: painted when it comes on screen and when what is owned, the spec or a setting changed
-- while it is there; its side is looked at again when the bag opens and when a drag may have ended
-- (GLOBAL_MOUSE_UP, heard only while the bag is out). A frame script runs only while it slides.
--
-- luacheck: read globals CreateFrame UIParent C_Timer C_Item C_Container GameTooltip geterrorhandler
-- luacheck: read globals ERR_NOT_IN_COMBAT

local _, ns = ...
if ns.off or not ns.ok then return end

local L, API = ns.L, ns.API
local Game, Compare, Stats = ns.Game, ns.Compare, ns.Stats

local Best = {}
ns.BagBest = Best

local WIDTH, EDGE, ICON = 236, 10, 28
local MIN_H = 220        -- beside a small bag the window may be this tall
local LEAVE = 0.15       -- between two rows the search stays
local TAB_W, TAB_H, TAB_IN = 14, 34, 12   -- the fold tab, and how far from the bag's corner (the dock's)
local MARGIN = 6         -- room round the list for its shadow, inside the clip
local SLIDE = 0.3

local S = { hosted = nil, kind = nil, side = nil, list = {}, stale = true }
Best.S = S
local rows = {}

local function Wanted() return ns.Get("enabled") ~= false and ns.Get("bestGear") == true end
Best.Wanted = Wanted

local function HostCall(name, ...)
	local H = ns.Host
	local fn = type(H) == "table" and H[name]
	if type(fn) ~= "function" then return false end
	return true, fn(...)
end
local function Pad() return type(ns.Pad) == "table" and ns.Pad or nil end
local function Colors()
	local ok, c = pcall(API.Colors)
	return ok and type(c) == "table" and c or {}
end
local function Ink(fs, color)
	if type(color) == "table" then fs:SetTextColor(color[1], color[2], color[3]) end
end

-- =============================================================================================
-- The bag
-- =============================================================================================
-- (Shown, not only told to be: a bag in a hidden interface is no host.)
local function Out(f) return type(f) == "table" and type(f.IsVisible) == "function" and f:IsVisible() == true end

local function DuiBag()
	if ns.standalone or type(API.GetFrame) ~= "function" then return nil end
	local ok, f = pcall(API.GetFrame, "bags")
	return ok and type(f) == "table" and f or nil
end

local function GameBag()
	local f = rawget(_G, "ContainerFrameCombinedBags")
	if Out(f) then return f end
	local best, at
	for i = 1, 13 do
		f = rawget(_G, "ContainerFrame" .. i)
		if Out(f) then
			local ok, id = pcall(function() return f:GetBagID() end)
			local left = f:GetLeft()
			if ok and type(id) == "number" and id >= 0 and id <= 4 and type(left) == "number" then
				-- (Two in one column: the lower one, which the column stands on.)
				if not best or left < at - 1 or (left < at + 1 and (f:GetBottom() or 0) < (best:GetBottom() or 0)) then
					best, at = f, left
				end
			end
		end
	end
	return best
end

-- Other addons' bags: { frame = fn() -> its bag window, search = fn(text), text = fn() -> its search }.
local others = {}
Best.others = others
function Best.AddBag(spec)
	if type(spec) ~= "table" or type(spec.frame) ~= "function" then return false end
	others[#others + 1] = spec
	if Best.Soon then Best.Soon() end
	return true
end
local function OtherBag()
	for _, o in ipairs(others) do
		local ok, f = pcall(o.frame)
		if ok and Out(f) then return f, o end
	end
	return nil
end

-- The bag to sit on: Daylight UI's whenever it has one (also while shut: its child shows with it).
function Best.Host()
	local f = DuiBag()
	if f then return f, "daylight" end
	local o
	f, o = OtherBag()
	if f then return f, "other", o end
	f = GameBag()
	if f then return f, "game" end
	return nil
end

-- =============================================================================================
-- The search
-- =============================================================================================
-- A name as Daylight UI's search reads it: & | ; join terms and a leading ! or # changes one
-- (DaylightUI_Bags\Search.lua Parse), so each part of such a name is asked for, all of them.
function Best.Term(name)
	name = tostring(name or ""):gsub("[&|;]+", "&"):gsub("&%s*[!#]+", "&"):gsub("^[%s!#&]+", "")
	return name
end

local Find = {}
Best.Find = Find
local function Box() return S.kind == "daylight" and type(S.hosted) == "table" and S.hosted.search or nil end
local function GameText()
	local box = rawget(_G, "BagItemSearchBox")
	local ok, t = pcall(function() return box:GetText() end)
	return ok and type(t) == "string" and t or ""
end
local function GameSearch(text)
	local set = C_Container and C_Container.SetItemSearch
	if set then pcall(set, text) end
end
local function OtherText()
	local o = S.kind == "other" and S.other or nil
	if not (o and type(o.text) == "function") then return "" end
	local ok, t = pcall(o.text)
	return ok and type(t) == "string" and t or ""
end
local function OtherSearch(text)
	local o = S.kind == "other" and S.other or nil
	if o and type(o.search) == "function" then pcall(o.search, text) end
end

function Find.On(name)
	if ns.Get("bestGearFind") == false or Game.InCombat() or type(name) ~= "string" or name == "" then return end
	local box = Box()
	if box then
		local text = Best.Term(name)
		if Find.text == nil then Find.before = box:GetText() or "" end
		if Find.text ~= text then
			Find.text = text
			box:SetText(text)
		end
	elseif S.kind == "game" then
		Find.text = name
		GameSearch(name)
	elseif S.kind == "other" then
		if Find.text == nil then Find.before = OtherText() end
		if Find.text ~= name then
			Find.text = name
			OtherSearch(name)
		end
	end
end

-- Back to what was searched for before. closing: the bag is shutting, which empties its search.
function Find.Off(closing)
	local text = Find.text
	if text == nil then return end
	local before = Find.before or ""
	Find.text, Find.before = nil, nil
	local box = Box()
	if box then
		-- (Typed over meanwhile: the player's own search stays.)
		if box:GetText() == text then box:SetText(closing and "" or before) end
	elseif S.kind == "game" then
		GameSearch(closing and "" or GameText())
	elseif S.kind == "other" then
		-- (Typed over meanwhile: the player's own search stays.)
		if OtherText() == text or type(S.other.text) ~= "function" then OtherSearch(closing and "" or before) end
	end
end

-- =============================================================================================
-- The rows
-- =============================================================================================
local function Quality(q)
	local all = rawget(_G, "ITEM_QUALITY_COLORS")
	local c = type(all) == "table" and all[q]
	if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
	return 1, 1, 1
end

function Best.SlotText(e)
	local M = ns.Marks
	local text = type(M) == "table" and type(M.ItemSlot) == "function" and M.ItemSlot(e) or e.group
	if e.together then text = text .. " · " .. L["Both Together"] end
	return text
end

-- Puts a row's item on; true when the game was asked to.
function Best.Equip(e)
	if type(e) ~= "table" or ns.Get("bestGearClick") == false then return false end
	if Game.InCombat() then return false end
	return Game.EquipCarried(function(link) return Stats.Key(link) == e.key end, e.slot)
end

local function RowLeave(self)
	self.hover:Hide()
	if S.over == self then S.over = nil end
	if ns.CompareTip then ns.CompareTip.Hide() end
	GameTooltip:Hide()
	C_Timer.After(LEAVE, function() if not S.over then Find.Off() end end)
end

local function RowEnter(self)
	local e = self.entry
	if not e then return end
	S.over = self
	self.hover:Show()
	Find.On(e.name)
	GameTooltip:SetOwner(self, "ANCHOR_NONE")
	if not pcall(GameTooltip.SetHyperlink, GameTooltip, e.link) then return GameTooltip:Hide() end
	-- (An item the game has not got yet: drawn again when it lands, Game.TipWhenLoaded.)
	Game.TipWhenLoaded(self, e.link, RowEnter)
	local c = Colors().LABEL or { 0.72, 0.70, 0.66 }
	if ns.Get("bestGearClick") ~= false then
		GameTooltip:AddLine(Game.InCombat() and (ERR_NOT_IN_COMBAT or "") or L["Click to equip."], c[1], c[2], c[3], true)
	end
	GameTooltip:Show()
	-- (Clear of the whole of it, the bag too: the row's window up to UIParent is one box.)
	if not HostCall("PlaceTip", GameTooltip, self, { extra = e.replaces and 290 or 0, prefer = S.side }) then
		GameTooltip:ClearAllPoints()
		GameTooltip:SetPoint("TOPRIGHT", self, "TOPLEFT", 0, 0)
	end
	if ns.CompareTip then ns.CompareTip.Show(GameTooltip, e) end
end

local function RowTip()
	if GameTooltip:IsShown() and ns.CompareTip then ns.CompareTip.Place(GameTooltip) end
end

local function RowClick(self) Best.Equip(self.entry) end

local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, Best.frame.child)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetColorTexture(1, 1, 1, 0.06)
	r.hover:Hide()
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ICON, ICON)
	r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", EDGE, -4)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.name = API.Text(r, "body", "LEFT")
	r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0)
	r.name:SetWordWrap(true)
	r.name:SetNonSpaceWrap(true)
	r.slot = API.Text(r, "small", "LEFT")
	r.slot:SetWordWrap(true)
	r.gain = API.Text(r, "small", "RIGHT")
	r:SetScript("OnEnter", RowEnter)
	r:SetScript("OnLeave", RowLeave)
	r:SetScript("OnClick", RowClick)
	r.UpdateTooltip = RowTip
	rows[i] = r
	return r
end

local function FillRow(r, e, y, C)
	r.entry = e
	local W = WIDTH - EDGE - ICON - 8 - EDGE
	local ok, file = pcall(C_Item.GetItemIconByID, e.rec.id)
	r.icon:SetTexture(ok and file or 134400)   -- (134400: the game's question mark)
	r.name:SetWidth(W)
	r.name:SetText(e.name or "")
	r.name:SetTextColor(Quality(e.quality))
	r.slot:SetText(Best.SlotText(e))
	Ink(r.slot, C.LABEL)
	r.gain:SetText(ns.Window.GainText(e) .. (ns.Window.Uncounted(e) and " *" or ""))
	Ink(r.gain, C.GOOD)
	-- The slot and the gain on one line when both fit, else the gain under it: nothing is cut.
	local sw, gw = math.ceil(r.slot:GetStringWidth() or 0), math.ceil(r.gain:GetStringWidth() or 0)
	local beside = sw + 10 + gw <= W
	r.slot:SetWidth(beside and sw + 2 or W)
	r.slot:ClearAllPoints()
	r.slot:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
	r.gain:ClearAllPoints()
	if beside then
		r.gain:SetPoint("TOPRIGHT", r.name, "BOTTOMRIGHT", 0, -3)
	else
		r.gain:SetPoint("TOPLEFT", r.slot, "BOTTOMLEFT", 0, -2)
	end
	local h = (r.name:GetStringHeight() or 13) + 3 + (r.slot:GetStringHeight() or 12)
	if not beside then h = h + 2 + (r.gain:GetStringHeight() or 12) end
	h = math.ceil(math.max(ICON, h)) + 8
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", r:GetParent(), "TOPLEFT", 0, -y)
	r:SetSize(WIDTH, h)
	-- (Inside the border, which the bag's covers on one side.)
	r.hover:ClearAllPoints()
	r.hover:SetPoint("TOPLEFT", r, "TOPLEFT", S.seam or 0, 0)
	r.hover:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -(S.seam or 0), 0)
	r:Show()
	return h
end

-- =============================================================================================
-- The window
-- =============================================================================================
local gripCtl = {
	range = function() return Best.frame and Best.frame.range or 0 end,
	at = function() return Best.frame and Best.frame.scroll:GetVerticalScroll() or 0 end,
	set = function(v)
		Best.frame.scroll:SetVerticalScroll(v)
		Best.Thumb()
	end,
}
function Best.Thumb()
	local f = Best.frame
	local range, listH = f.range or 0, f.listH or 0
	local H = ns.Host
	if range <= 0 or listH <= 0 then
		f.thumb:Hide()
	else
		local h = math.max(16, listH * listH / (listH + range))
		local at = math.max(0, math.min(range, f.scroll:GetVerticalScroll() or 0)) / range * (listH - h)
		f.thumb:SetColorTexture(1, 1, 1, 0.18)
		f.thumb:SetHeight(h)
		f.thumb:ClearAllPoints()
		f.thumb:SetPoint("TOPRIGHT", f.scroll, "TOPRIGHT", -3, -at)
		f.thumb:Show()
	end
	local art = H and H.ScrollArt and H.ScrollArt(f.thumb, f.scroll, 4)
	f.thumb:SetAlpha(art and range > 0 and 0 or 1)
	if H and H.Grip then H.Grip(f.thumb, f.scroll, gripCtl, -3) end
end

-- The slide: 0 folded, 1 out. The clip is as wide as the list is out, its one side at the bag's edge,
-- and the list rides its other side, the tab the list's (S.geo, worked out by Best.Place).
local function Saved()
	local db = ns.DB()
	if type(db.bestGear) ~= "table" then db.bestGear = {} end
	return db.bestGear
end
function Best.Folded() return Saved().folded == true end

function Best.Slid()
	local f, g = Best.frame, S.geo
	if not (f and g) then return end
	local p = S.p or 1
	f.clip:SetWidth(math.max(0.01, p * g.width))
	f.clip:SetHeight(math.max(1, f:GetHeight() + g.ot + g.ob + 2 * MARGIN))
	f:SetAlpha(p)
	f.clip:SetShown(p > 0)
	local t, out = f.tab, p * g.out
	t:ClearAllPoints()
	if S.side == "right" then
		t:SetPoint(g.v .. "LEFT", S.hosted, g.v .. "RIGHT", out - g.tuck, g.tabY)
	else
		t:SetPoint(g.v .. "RIGHT", S.hosted, g.v .. "LEFT", g.tuck - out, g.tabY)
	end
	t:Show()
end

local slider
local function SlideTo(goal)
	local ok, motion = pcall(API.MotionOn or function() return true end)
	if (ok and motion == false) or S.p == nil then
		S.p = goal
		if slider then slider:Hide() end
		return Best.Slid()
	end
	S.from, S.goal, S.t = S.p, goal, 0
	if not slider then
		slider = CreateFrame("Frame")
		slider:Hide()
		slider:SetScript("OnUpdate", function(self, dt)
			S.t = math.min(1, S.t + (dt or 0) / SLIDE)
			S.p = S.from + (S.goal - S.from) * S.t * S.t * (3 - 2 * S.t)
			if S.t >= 1 then
				S.p = S.goal
				self:Hide()
			end
			Best.Slid()
		end)
	end
	slider:Show()
end

-- The tab fitted to the border it tucks under (the bag's: S.seam) on the list's side, its chevron
-- toward the bag while the list is out (it folds in), away while folded.
function Best.FitTab()
	local t = Best.frame and Best.frame.tab
	if not (t and S.side) then return end
	if t.__fold and HostCall("FoldFit", t, S.seam or 0, S.side, not Best.Folded()) then return end
	local seam, right = S.seam or 0, S.side == "right"
	t:SetWidth(TAB_W + seam)
	for i = 1, 3 do
		t.bars[i]:ClearAllPoints()
		t.bars[i]:SetPoint("CENTER", t, "CENTER", (right and seam or -seam) / 2, (2 - i) * 4)
	end
end

function Best.Fold(on)
	Saved().folded = on and true or nil
	Best.FitTab()
	GameTooltip:Hide()
	SlideTo(on and 0 or 1)
end

local function PaintGrip(t, hover)
	if t.__fold and HostCall("FoldLit", t, hover) then return end
	local r, g, b
	if hover and type(API.Accent) == "function" then
		r, g, b = API.Accent()
	else
		local c = Colors().LABEL or { 0.76, 0.71, 0.62 }
		r, g, b = c[1], c[2], c[3]
	end
	for i = 1, 3 do t.bars[i]:SetColorTexture(r, g, b, 1) end
end

-- (As Upgrades for Sale's tab: Window.lua BuildTab. GloweyLib Host.FoldTab, MINOR 19: Daylight UI's
-- own tab's thin border and chevron; fitted in Best.Place and as it folds, Best.FitTab.)
local function BuildTab(root)
	local okTab, t = HostCall("FoldTab", root, "GloweyGearBestTab")
	if not (okTab and t) then
		t = CreateFrame("Button", "GloweyGearBestTab", root)
		t:SetSize(TAB_W, TAB_H)
		local ok, shell = HostCall("Skin", t, { borderPx = 3 })
		if not ok then shell = API.Skin(t, { borderPx = 3 }) end
		t.shell = shell
		t.bars = {}
		for i = 1, 3 do
			t.bars[i] = t:CreateTexture(nil, "OVERLAY")
			t.bars[i]:SetSize(6, 2)
		end
	end
	t:Hide()
	PaintGrip(t, false)
	t:SetScript("OnClick", function() Best.Fold(not Best.Folded()) end)
	t:SetScript("OnEnter", function(self)
		PaintGrip(self, true)
		local title = Best.Folded() and L["Show Best Gear"] or L["Hide Best Gear"]
		local at = S.side == "right" and "ANCHOR_RIGHT" or "ANCHOR_LEFT"
		if not HostCall("Tip", self, title, nil, nil, at) then
			GameTooltip:SetOwner(self, at)
			GameTooltip:SetText(title)
			GameTooltip:Show()
		end
	end)
	t:SetScript("OnLeave", function(self)
		PaintGrip(self, false)
		GameTooltip:Hide()
	end)
	return t
end

-- A frame's level, kept: the bag is raised by every click on it, and its children's levels with it
-- (the way Blizzard holds one: FX Blizzard_SharedTalentUI\Blizzard_SharedTalentFrame.lua:816-821).
-- Daylight UI's shell is a child one level under its frame, which a raise does not keep there
-- (DaylightUI\Style.lua LevelShell): put back with it.
local function Level(f, level)
	f:SetFixedFrameLevel(false)
	f:SetFrameLevel(level)
	f:SetFixedFrameLevel(true)
	local s = f.shell
	if type(s) == "table" and type(s.SetFrameLevel) == "function" then
		s:SetFrameLevel(math.max(0, level - 1))
		if type(s.over) == "table" and type(s.over.SetFrameLevel) == "function" then s.over:SetFrameLevel(level + 10) end
	end
end

local function Dress(f)
	local ok, shell = HostCall("Skin", f, { window = true })
	if not ok then
		ok, shell = pcall(API.Skin, f, { window = true })
		shell = ok and shell or nil
	end
	f.shell = shell or f.shell
end

local function Build()
	if Best.frame or Best.failed then return Best.frame end
	for _, name in ipairs({ "Skin", "Text", "Colors" }) do
		if type(API[name]) ~= "function" then
			Best.failed = true
			return nil
		end
	end
	-- root: the bag's child, shown while the list is wanted. In it the tab and the clip, which holds
	-- the list.
	local root = CreateFrame("Frame", nil, UIParent)
	root:Hide()
	local clip = CreateFrame("Frame", nil, root)
	clip:SetClipsChildren(true)
	clip:SetSize(1, 1)
	clip:Hide()
	local f = CreateFrame("Frame", "GloweyGearBest", clip)
	f.root, f.clip = root, clip
	f:SetSize(WIDTH, 80)
	f:EnableMouse(true)
	f.title = API.Text(f, "head", "LEFT")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -10)
	f.title:SetWidth(WIDTH - 2 * EDGE)
	f.title:SetWordWrap(true)
	f.title:SetText(L["Best Gear"])
	Dress(f)
	HostCall("Chrome", f, { title = "Glowey's Gear" })
	f.scroll = CreateFrame("ScrollFrame", nil, f)
	f.child = CreateFrame("Frame", nil, f.scroll)
	f.child:SetSize(WIDTH, 1)
	f.scroll:SetScrollChild(f.child)
	f.scroll:EnableMouseWheel(true)
	f.scroll:SetScript("OnMouseWheel", function(self, delta)
		self:SetVerticalScroll(math.max(0, math.min(f.range or 0, (self:GetVerticalScroll() or 0) - delta * 44)))
		Best.Thumb()
	end)
	f.scroll:SetScript("OnVerticalScroll", function() Best.Thumb() end)
	f.thumb = f:CreateTexture(nil, "OVERLAY")
	f.thumb:SetWidth(2)
	f.thumb:Hide()
	f.empty = API.Text(f.child, "body", "LEFT")
	f.empty:SetPoint("TOPLEFT", f.child, "TOPLEFT", EDGE, -4)
	f.empty:SetWidth(WIDTH - 2 * EDGE)
	f.empty:SetWordWrap(true)
	-- (Out again from the fold: what changed meanwhile.)
	f:SetScript("OnShow", function() if S.stale then Best.Soon() end end)
	f:SetScript("OnHide", function()
		S.over = nil
		Find.Off(not root:IsVisible())
	end)
	root:SetScript("OnShow", function(self)
		pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_UP")
		-- (The bag has its size and place by the next frame.)
		C_Timer.After(0, Best.Refresh)
	end)
	root:SetScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_UP") end)
	root:SetScript("OnEvent", function()
		C_Timer.After(0, function() if root:IsVisible() then Best.Place() end end)
	end)
	f.tab = BuildTab(root)
	-- A controller: nothing of its own to follow. The game's cursor stops on every button in the
	-- window it is in, its children's children too (FX Blizzard_GamepadSmartNavigation\Utility.lua
	-- :279-335 FindButtons), so the D-pad walks from the bag's slots onto the rows, A clicks one and B
	-- is the bag's. Followed as a window it would be the last one listed as the bag shuts, and the
	-- game refuses an addon emptying that list (DaylightUI_Bags\OpenClose.lua OC.Follow).
	Best.frame = f
	return f
end

-- A frame's box and the room on each side of it, in UIParent units; the side: one clear of Daylight
-- UI's fixed frames, the bank and the game's open panels, the roomier of two, kept while it is clear.
function Best.Side(box, width, screenW, obstacles, now)
	local D = ns.Dock
	local free, room = {}, { left = box.l, right = screenW - box.r }
	for _, side in ipairs({ "left", "right" }) do
		local r = side == "left" and { l = box.l - width, r = box.l, t = box.t, b = box.b }
			or { l = box.r, r = box.r + width, t = box.t, b = box.b }
		free[side] = room[side] >= width
		for _, o in ipairs(obstacles) do if D.Hits(r, o) then free[side] = false end end
	end
	if now and free[now] then return now end
	if free.left ~= free.right then return free.left and "left" or "right" end
	return room.right > room.left and "right" or "left"
end

local function Obstacles(host)
	local D, out = ns.Dock, {}
	local function add(f)
		if f and f ~= host and Out(f) then
			local r = D.RectOf(f)
			if r then out[#out + 1] = r end
		end
	end
	if not ns.standalone and type(API.GetFrame) == "function" then
		for _, name in ipairs(D.FIXED or {}) do
			local ok, f = pcall(API.GetFrame, name)
			if ok then add(f) end
		end
	end
	local panel = rawget(_G, "GetUIPanel")
	if type(panel) == "function" then
		for _, area in ipairs({ "left", "center", "right", "doublewide" }) do
			local ok, f = pcall(panel, area)
			if ok then add(f) end
		end
	end
	return out
end

-- Flush against the bag. Beside Daylight UI's border the list tucks in behind it, a border's width, so
-- the bag's border and round corner stay whole over the list's end, as Daylight UI's threat meter does
-- beside its meter (DaylightUI_InfoPanel\ThreatMeter.lua TM.Layout, :456-475). A bag too low in its
-- layer to get behind (level 1 or 2) keeps the list off its border instead: the clip ends at its edge.
-- The edge that stays put when the bag grows is the one to line up with (the bag's filters come with a
-- search, and the list must not slide away under the mouse): Daylight UI's bag is held by one corner,
-- the game's stand on the bottom.
function Best.Place()
	local f, host, D = Best.frame, S.hosted, ns.Dock
	if not (f and host and D) or Game.InCombat() then return end
	local box = D.RectOf(host)
	if not box then return end
	local ol, o2, ot, ob = 0, 0, 0, 0
	if ns.Host and ns.Host.Outset then ol, o2, ot, ob = ns.Host.Outset(f) end
	local seam = D.Seam(host, S.kind)
	local span = WIDTH + ol + o2          -- the list as it is seen
	local k = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
	local side = Best.Side(box, (span - seam + TAB_W) * k, UIParent:GetWidth(), Obstacles(host), S.side)
	local ok, point = pcall(host.GetPoint, host, 1)
	local low = S.kind == "game" or (ok and type(point) == "string" and point:find("BOTTOM", 1, true) ~= nil)
	local level = host:GetFrameLevel() or 0
	local behind = seam > 0 and level >= 3
	local base = behind and level - 2 or level + 1
	local strata = host:GetFrameStrata()
	local sig = table.concat({ side, tostring(low), seam, ol, o2, ot, ob, base, tostring(strata), tostring(host) }, ":")
	S.side = side
	-- (The levels each time: a click since may have raised them.)
	if f.clip:GetFrameLevel() ~= base or f:GetFrameLevel() ~= base + 1 or f.tab:GetFrameLevel() ~= base or sig ~= S.sig then
		Level(f.clip, base)
		Level(f, base + 1)
		Level(f.tab, base)
	end
	if sig == S.sig then return end
	S.sig, S.seam = sig, seam
	local right = side == "right"
	local tuck = behind and seam or 0
	local v = low and "BOTTOM" or "TOP"
	local up = low and 1 or -1            -- into the bag's height from that edge
	S.geo = { v = v, tuck = tuck, ot = ot, ob = ob,
		width = MARGIN + span - seam + tuck,
		out = span - 2 * seam + tuck,     -- how far the tab goes: it tucks behind the list's border too
		tabY = up * TAB_IN }
	local inner, outer = right and "LEFT" or "RIGHT", right and "RIGHT" or "LEFT"
	f.clip:ClearAllPoints()
	f.clip:SetPoint(v .. inner, host, v .. outer, right and -tuck or tuck, -up * MARGIN)
	f:ClearAllPoints()
	if right then
		f:SetPoint(v .. "RIGHT", f.clip, v .. "RIGHT", -MARGIN - o2, up * (MARGIN + (low and ob or ot)))
	else
		f:SetPoint(v .. "LEFT", f.clip, v .. "LEFT", MARGIN + ol, up * (MARGIN + (low and ob or ot)))
	end
	Best.FitTab()
	if S.p == nil then S.p = Best.Folded() and 0 or 1 end
	Best.Slid()
end

function Best.Paint()
	local f, host = Best.frame, S.hosted
	-- (Folded: filled once, so a fold opened in a fight has a list, and then as it comes out.)
	if not (f and host and f.root:IsVisible()) or (S.count and not f:IsVisible()) then return end
	local ctx = ns.Context()
	if ctx then S.list = Compare.BagSet(ctx, ns.Get("minGain")) end
	S.stale = false
	local C = Colors()
	Ink(f.title, C.TITLE)
	local y = 0
	for i, e in ipairs(S.list) do y = y + FillRow(Row(i), e, y, C) end
	for i = #S.list + 1, #rows do
		rows[i].entry = nil
		rows[i]:Hide()
	end
	f.empty:SetShown(#S.list == 0)
	if #S.list == 0 then
		f.empty:SetText(L["No upgrades in the bags."])
		Ink(f.empty, C.TEXT)
		y = math.ceil(f.empty:GetStringHeight() or 13) + 10
	end
	f.child:SetSize(WIDTH, math.max(1, y))
	local head = 10 + math.ceil(f.title:GetStringHeight() or 15) + 6
	local most = math.max(MIN_H, host:GetHeight() or 0) - head - 4
	local listH = math.max(1, math.min(y, most))
	f.scroll:ClearAllPoints()
	f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -head)
	f.scroll:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -head)
	f.scroll:SetHeight(listH)
	f.range, f.listH = math.max(0, y - listH), listH
	if (f.scroll:GetVerticalScroll() or 0) > f.range then f.scroll:SetVerticalScroll(f.range) end
	local height = head + listH + 4
	f:SetHeight(height)
	if height ~= f.dressed then
		f.dressed = height
		Dress(f)
	end
	Best.Slid()
	Best.Thumb()
	-- The row under the mouse now holds another item, or none: its tooltip and search follow.
	local over = S.over
	if over then
		if over.entry and over:IsShown() then RowEnter(over) else RowLeave(over) end
	end
	local P = Pad()
	if P and P.On() and #S.list ~= S.count then P.Settle(nil) end
	S.count = #S.list
end

-- On the bag that is out, shown or not, filled when it is on screen. In a fight nothing is moved or
-- worked out: what the bag shows then is the last list.
function Best.Refresh()
	S.stale = true
	if not Wanted() then
		if Best.frame then Best.frame.root:Hide() end
		return
	end
	if Game.InCombat() then return end
	local host, kind, other = Best.Host()
	local f = host and Build()
	if not f then
		if Best.frame and S.kind == "game" then Best.frame.root:Hide() end
		return
	end
	if host ~= S.hosted then
		Find.Off()
		S.hosted, S.kind, S.side, S.sig, S.other = host, kind, nil, nil, other
		f.root:SetParent(host)
		f.root:ClearAllPoints()
		f.root:SetAllPoints(host)
	end
	if not f.root:IsShown() then f.root:Show() end
	if not f.root:IsVisible() then return end
	Best.Place()
	Best.Paint()
end

-- =============================================================================================
-- When
-- =============================================================================================
local soon = false
local function Soon()
	if soon then return end
	soon = true
	C_Timer.After(0, function()
		soon = false
		local ok, err = pcall(Best.Refresh)
		if not ok then geterrorhandler()(err) end
	end)
end
Best.Soon = Soon

for _, event in ipairs({ "OwnedChanged", "WhoChanged", "ItemsArrived" }) do ns.On(event, Soon) end
local MINE = { enabled = true, bestGear = true, minGain = true, bestArmor = true, includePoor = true }
ns.On("Setting", function(path)
	if path == "bestGearFind" then Find.Off() end
	if path == nil or MINE[path] then Soon() end
end)
ns.me.On("Login", function()
	Soon()
	local E = rawget(_G, "EventRegistry")
	if type(E) ~= "table" or type(E.RegisterCallback) ~= "function" then return end
	for _, event in ipairs({ "ContainerFrame.OpenBag", "ContainerFrame.CloseBag" }) do
		E:RegisterCallback(event, function() if Wanted() then Soon() end end, Best)
	end
end)
pcall(ns.me.On, "StyleChanged", function()
	S.sig = nil
	if Best.frame then
		Best.frame.dressed = nil
		PaintGrip(Best.frame.tab, false)
	end
	Soon()
end)
-- (A fight's end: Daylight UI's bag, made then when the login was in one, and what changed in it.)
local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", Soon)
pcall(watch.RegisterEvent, watch, "PLAYER_REGEN_ENABLED")
