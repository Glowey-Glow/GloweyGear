-- GloweyLib's Host.PlaceTip (Libs/GloweyLib/Host.lua), which places the Upgrades for Sale rows'
-- tooltips (Window.lua) and every Host.Tip / TipLines: beside the window the hovered row is in,
-- never over it. Right of the window, else left, below, above (opts.prefer first): the first that
-- fits on the screen, comparison room (opts.extra) included, else the one with the most room. Its
-- top level with the row (left / right), or its left edge with it (below / above), kept on the
-- screen. Checked for a window at every edge and corner of the screen, at three UI scales and with
-- tooltips and windows scaled apart from UIParent; a pane docked outside its host window counts as
-- the window, a scroll child and a screen-sized click catcher don't; a tooltip that grows is placed
-- again (OnSizeChanged) only while it is the same owner's.
-- luacheck: ignore 111 112 113 121 122 212
setmetatable(_G, nil)

local function read(rel)
	local handle = assert(io.open(ADDON_ROOT .. "/" .. rel, "r"))
	local source = handle:read("*a")
	handle:close()
	return source
end

local UI = 1          -- UIParent's effective scale (the UI scale)
local SW, SH = 1920, 1080   -- the screen in pixels

UIParent = {}
function UIParent:GetEffectiveScale() return UI end
function UIParent:GetWidth() return SW / UI end
function UIParent:GetHeight() return SH / UI end

-- A frame whose box is given in UIParent units (l, r, t, b) at effective scale `scale` (relative to
-- UIParent's: 1 = the same): its own Get* answers are in its own units, as the game's are.
local function box(l, r, t, b, scale, parent, kind)
	local f = { parent = parent or UIParent, kind = kind or "Frame", rel = scale or 1 }
	function f:GetEffectiveScale() return UI * self.rel end
	local function own(v) return v / f.rel end
	function f:GetLeft() return own(self.l) end
	function f:GetRight() return own(self.r) end
	function f:GetTop() return own(self.t) end
	function f:GetBottom() return own(self.b) end
	function f:GetParent() return self.parent end
	function f:GetObjectType() return self.kind end
	f.l, f.r, f.t, f.b = l, r, t, b
	return f
end

-- The tooltip: w x h in its own units, at `scale` relative to UIParent.
local function tooltip(w, h, scale)
	local t = { w = w, h = h, rel = scale or 1, points = {}, shown = true, hooks = {} }
	function t:GetEffectiveScale() return UI * self.rel end
	function t:GetWidth() return self.w end
	function t:GetHeight() return self.h end
	function t:SetClampedToScreen(on) self.clamped = on end
	function t:ClearAllPoints() self.points = {} end
	function t:SetPoint(...) self.points[#self.points + 1] = { ... } end
	function t:HookScript(name, fn) self.hooks[name] = fn end
	function t:GetOwner() return self.owner end
	function t:GetAnchorType() return "ANCHOR_NONE" end
	function t:IsShown() return self.shown end
	return t
end

GameTooltip = tooltip(300, 200)
local ns = {}
-- (Loaded as a plugin with Daylight UI there: it joins and makes its one event frame.)
CreateFrame = function()
	local f = {}
	function f:RegisterEvent() end
	function f:SetScript() end
	return f
end
DaylightUI = { API = { major = 1 } }
assert(loadstring(read("Libs/GloweyLib/Host.lua"), "@Host.lua"))("GloweyGear", ns)
DaylightUI = nil
local H = _G.GloweyHost.impl.host
local function Place(tip, owner, opts) return H.PlaceTip(nil, tip, owner, opts) end

-- Where the tooltip ended up, in UIParent units: left, right, top, bottom.
local function where(tip)
	T.eq(#tip.points, 1, "one point")
	local p = tip.points[1]
	T.eq(p[1] .. ">" .. p[3], "TOPLEFT>TOPLEFT", "its top-left held by the row's")
	local rel = p[2]
	local k = tip.rel
	local l = rel.l + p[4] * k
	local t = rel.t + p[5] * k
	return l, l + tip.w * k, t, t - tip.h * k
end

local W, Hh
local function onScreen(tip, what)
	local l, r, t, b = where(tip)
	local e = 1e-6
	T.check(l >= -e and r <= W + e and b >= -e and t <= Hh + e, what .. ": on the screen")
end
local function clear(tip, win, what)
	local l, r, t, b = where(tip)
	local e = 1e-6
	local apart = r <= win.l + e or l >= win.r - e or t <= win.b + e or b >= win.t - e
	T.check(apart, what .. ": not over the window")
end

-- A window of `ww` x `wh` UIParent units at (fx, fy) of the free screen (0 = left / bottom edge,
-- 1 = right / top edge), with a row at its top, its scale `ws` against UIParent's.
local function window(fx, fy, ww, wh, ws)
	local l = (W - ww) * fx
	local b = (Hh - wh) * fy
	local win = box(l, l + ww, b + wh, b, ws)
	local row = box(l + 10, l + ww - 10, b + wh - 40, b + wh - 60, ws, win)
	return win, row
end

local SCALES = { 1, 0.64, 1.2 }

T.case("a window at each edge and corner, at three UI scales: the side, on the screen, clear of it", function()
	for _, ui in ipairs(SCALES) do
		UI = ui
		W, Hh = SW / UI, SH / UI
		local tw = 300            -- the tooltip, in UIParent units at its scale 1
		local ww, wh = 420, 500
		-- Expected, from the room: left edge -> right; right edge -> left; anywhere else -> right.
		for _, fx in ipairs({ 0, 0.5, 1 }) do
			for _, fy in ipairs({ 0, 0.5, 1 }) do
				for _, scales in ipairs({ { 1, 1 }, { 1.25, 0.8 } }) do
					local ts, ws = scales[1], scales[2]
					local win, row = window(fx, fy, ww, wh, ws)
					local tip = tooltip(tw, 200, ts)
					local what = ("ui %.2f at %.1f,%.1f tip x%.2f win x%.2f"):format(ui, fx, fy, ts, ws)
					local side = Place(tip, row)
					local roomRight = W - win.r - 2
					local want = roomRight >= tw * ts and "right" or "left"
					T.eq(side, want, what .. ": side")
					T.eq(tip.gloweySide, want, what .. ": gloweySide")
					onScreen(tip, what)
					clear(tip, win, what)
					local _, _, t = where(tip)
					if want == "right" or want == "left" then
						local rowTop = row.t
						local th = 200 * ts
						local top = math.max(math.min(rowTop, Hh), th)
						T.near(t, top, what .. ": top level with the row (kept on the screen)")
					end
					T.check(tip.clamped == true, what .. ": clamped as the last resort")
				end
			end
		end
	end
	UI = 1
end)

T.case("room for the comparison: a window right of center goes left once the compare can't fit", function()
	UI, W, Hh = 1, 1920, 1080
	local win, row = window(0, 0.5, 400, 500)
	win.l, win.r, row.l, row.r = 760, 1160, 770, 1150
	local tip = tooltip(300, 200)
	T.eq(Place(tip, row, { extra = 290 }), "right", "1160 + 2 + 300 + 290 = 1752 fits")
	win.l, win.r, row.l, row.r = 1100, 1500, 1110, 1490
	T.eq(Place(tip, row, { extra = 290 }), "left", "right would need 2092: left (508 free)")
	T.eq(Place(tip, row), "right", "without the comparison it fits on the right (1802)")
	clear(tip, win, "right")
end)

T.case("wide windows: below, then above; nothing fits: the most room, clamped", function()
	UI, W, Hh = 1, 1920, 1080
	local tip = tooltip(300, 200)
	local top = box(100, 1820, 1080, 600)
	local row = box(500, 700, 1040, 1020, 1, top)
	T.eq(Place(tip, row), "below", "a wide window at the top: below it")
	onScreen(tip, "below")
	clear(tip, top, "below")
	local l = where(tip)
	T.near(l, 500, "its left edge the row's")
	local bottom = box(100, 1820, 500, 0)
	local row2 = box(1700, 1800, 460, 440, 1, bottom)
	T.eq(Place(tip, row2), "above", "a wide window at the bottom: above it")
	onScreen(tip, "above (moved in from the right edge)")
	clear(tip, bottom, "above")
	local big = box(20, 1900, 1060, 20)
	local row3 = box(40, 200, 1000, 980, 1, big)
	local side = Place(tip, row3, { frame = big })
	T.check(side == "right" or side == "left" or side == "below" or side == "above", "a side all the same")
	T.check(tip.clamped == true, "and clamped to the screen")
end)

T.case("prefer: the side named first when it fits", function()
	UI, W, Hh = 1, 1920, 1080
	local win, row = window(0.5, 0.5, 400, 500)
	local tip = tooltip(300, 200)
	T.eq(Place(tip, row, { prefer = "left" }), "left", "left fits: left")
	win.l, win.r = 100, 500
	row.l, row.r = 110, 490
	T.eq(Place(tip, row, { prefer = "left" }), "right", "left doesn't fit (100 px): right")
	T.eq(Place(tip, row, { prefer = "sideways" }), "right", "an unknown side is ignored")
end)

T.case("the window: a docked pane counts, a scroll child and a click catcher don't", function()
	UI, W, Hh = 1, 1920, 1080
	local tip = tooltip(300, 200)
	-- A host window with a pane docked on its right: a child of it, outside its edges.
	local host = box(400, 800, 800, 300)
	local pane = box(800, 1100, 800, 300, 1, host)
	local row = box(810, 1090, 760, 740, 1, pane)
	T.eq(Place(tip, row), "right", "right of the pane")
	local l = where(tip)
	T.check(l >= 1100, "not over the pane (left edge " .. l .. ")")
	pane.l, pane.r, row.l, row.r = 1500, 1800, 1510, 1790
	host.l, host.r = 1100, 1500
	T.eq(Place(tip, row), "left", "no room right of the pane: left of the host window")
	local _, r = where(tip)
	T.check(r <= 1100, "clear of the host window too")
	-- A row in a scroll child far taller than the window: the window's edges count.
	local win = box(400, 800, 800, 300)
	local scroll = box(410, 790, 780, 310, 1, win, "ScrollFrame")
	local child = box(410, 790, 780, -3000, 1, scroll)
	local row2 = box(420, 780, 700, 680, 1, child)
	T.eq(Place(tip, row2), "right", "right of the window")
	local _, _, t = where(tip)
	T.near(t, 700, "top level with the row")
	win.l, win.r, scroll.l, scroll.r, child.l, child.r, row2.l, row2.r = 300, 1900, 310, 1890, 310, 1890, 320, 1880
	win.b, scroll.b = 400, 410
	T.eq(Place(tip, row2), "below", "below the window, not below the scroll child")
	-- A menu in a screen-sized click catcher.
	local catcher = box(0, W, Hh, 0)
	local menu = box(600, 810, 700, 400, 1, catcher)
	local row3 = box(605, 805, 690, 670, 1, menu)
	T.eq(Place(tip, row3), "right", "beside the menu, not off the catcher")
	clear(tip, menu, "menu")
end)

T.case("a row near the bottom: the tooltip moves up to stay on the screen", function()
	UI, W, Hh = 1, 1920, 1080
	local tip = tooltip(300, 200)
	local win = box(400, 800, 400, 0)
	local row = box(410, 790, 60, 40, 1, win)
	T.eq(Place(tip, row), "right", "right")
	local _, _, t, b = where(tip)
	T.near(b, 0, "its bottom on the screen's")
	T.near(t, 200, "moved up from the row's 60")
end)

T.case("grown while shown: placed again for the same owner only", function()
	UI, W, Hh = 1, 1920, 1080
	local tip = tooltip(300, 200)
	local win = box(1300, 1600, 800, 300)
	local row = box(1310, 1590, 760, 740, 1, win)
	tip.owner = row
	T.eq(Place(tip, row), "right", "300 wide fits on the right (1902)")
	T.check(type(tip.hooks.OnSizeChanged) == "function", "one OnSizeChanged hook")
	tip.w = 400
	tip.hooks.OnSizeChanged(tip)
	T.eq(tip.gloweySide, "left", "grown to 400: placed again, on the left")
	clear(tip, win, "after growing")
	tip.owner = box(0, 10, 10, 0)
	tip.w = 300
	tip.hooks.OnSizeChanged(tip)
	T.eq(tip.gloweySide, "left", "another owner's now: left alone")
	T.check(tip.gloweyPlaced == nil, "and forgotten")
	tip.owner = row
	Place(tip, row)
	tip.hooks.OnHide(tip)
	T.check(tip.gloweyPlaced == nil, "hidden: forgotten")
end)

T.case("Host.TipLines places its tooltip the same way", function()
	UI, W, Hh = 1, 1920, 1080
	local tip = GameTooltip
	tip.lines = {}
	function tip:SetOwner(owner, anchor) self.owner, self.anchor = owner, anchor end
	function tip:AddLine(text) self.lines[#self.lines + 1] = text end
	function tip:AddDoubleLine(a) self.lines[#self.lines + 1] = a end
	function tip:Show() self.shown = true end
	local win = box(1500, 1900, 800, 300)
	local row = box(1510, 1890, 760, 740, 1, win)
	H.Tip(nil, row, "Title", "Text", nil, "ANCHOR_RIGHT")
	T.eq(tip.anchor, "ANCHOR_NONE", "owned with ANCHOR_NONE")
	T.eq(tip.gloweySide, "left", "ANCHOR_RIGHT asked, no room: left of the window")
	clear(tip, win, "TipLines")
	H.Tip(nil, row, "Title", nil, nil, "ANCHOR_CURSOR")
	T.eq(tip.anchor, "ANCHOR_CURSOR", "the cursor stays the game's")
end)

return T.done()
