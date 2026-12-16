-- mods: Tooltip,AuctionHouse
-- geometry: real
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Upgrades for Sale's fold tab beside Daylight UI's REAL Auction House window, as the player sees it
-- (owner, 2026-12-15: "the anchor nub looks bad again": a dark box all rim, blocky bars, apart from
-- the edge). It is drawn as Daylight UI draws its own fold tab (DaylightUI_InfoPanel/Panel.lua:157-170,
-- 905-920, 1000-1016; GloweyLib Host.FoldTab, MINOR 19):
--   * its border thin: half the look's, at least 3 px, never more (the look's full 8 px on a 14 wide
--     tab left it all rim: the old code's { noBevel = true });
--   * Daylight UI's chevron (its own art, 12 x 12) in its gray, the accent under the mouse; no bars;
--   * tucked under the edge it hangs from by that edge's whole border, and as much wider: the part
--     that shows is 14 wide, flush with the edge's outer side, 14 down from the top corner, its level
--     under the edge's; the chevron in the middle of that part, toward the edge while open (it folds
--     in), away while folded.
-- Fails on the old code (BuildTab's noBevel shell and bars, the dock's 1-unit tuck).
local rotOf = {}
do
	-- (The stand-in has no texture rotation: kept here, as the client keeps it.)
	local probe = CreateFrame("Frame"):CreateTexture()
	local mt = getmetatable(probe)
	local index = mt.__index
	mt.__index = function(s, k)
		if k == "SetRotation" then return function(o, r) rotOf[o] = r end end
		if k == "GetRotation" then return function(o) return rotOf[o] or 0 end end
		return index(s, k)
	end
end
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
local D = DaylightUI
local ns = NSOF.GloweyGear
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function near(a, b, e) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (e or 0.01) end

local mod = D:GetModule("AuctionHouse")
local Main = mod.ns.Window
local host = Main.frame or Main.Build(mod)
C_AuctionHouse = C_AuctionHouse or {}
pcall(Main.Open)
Fire("AUCTION_HOUSE_SHOW")
Advance(1)
local W = ns.Window
local f = _G.GloweyGearWindow
if f and not f:IsShown() then W.Open() Advance(0.5) end
local tab = _G.GloweyGearWindowTab
check("Gear's window is docked on the right", W.S.mode == "docked" and W.S.side == "right", tostring(W.S.mode) .. " " .. tostring(W.S.side))
check("its tab is shown", tab and tab:IsShown())

-- The border: the look's (general borderPx, 8 by default: DaylightUI/DB.lua:81) on the window; the
-- tab's half of it (Daylight UI's own tab: Panel.XP_BORDER).
local Style = D.Style
local general = Style.BorderPx(f)
local mine = Style.BorderPx(tab)
local want = math.min(general, math.max(3, math.floor(general * 0.5 + 0.5)))
check("the tab wears Daylight UI's shell", Style.GetShell(tab) ~= nil)
check("its border is the thin one, as Daylight UI's own fold tab's", mine == want, ("%s px (the look's %s)"):format(tostring(mine), tostring(general)))
check("not the look's full border (all rim on a 14 wide tab)", general <= 3 or mine < general, mine)

-- The art: Daylight UI's chevron, no bars.
local icon = rawget(tab, "icon")
check("Daylight UI's chevron is on it", icon ~= nil and icon:GetTexture() == D.API.Media("ui-chevron.png"), icon and icon:GetTexture())
check("12 x 12, as Daylight UI's (Panel.ARROW)", icon and near(icon:GetWidth(), 12) and near(icon:GetHeight(), 12))
check("no bars", rawget(tab, "bars") == nil)
local function Color() if icon then return icon:GetVertexColor() end return 0, 0, 0 end
local r, g, b = Color()
check("in Daylight UI's tab gray", near(r, 0.55) and near(g, 0.55) and near(b, 0.58), ("%.2f %.2f %.2f"):format(r, g, b))

-- Where it stands: flush, tucked under the window's whole border.
local function Px(frame, n) return n * 768 / select(2, GetPhysicalScreenSize()) / frame:GetEffectiveScale() end
local function check_flush(what, edge, open)
	local _, _, er, et = ScreenRect(edge)
	local tl, tb, tr, tt = ScreenRect(tab)
	local k = edge:GetEffectiveScale()
	local seam = Px(edge, Style.BorderPx(edge)) * k   -- in screen units
	check(what .. ": the tab's outer side 14 past the edge (the part that shows)", near(tr - er, 14 * k), ("%.3f"):format(tr - er))
	check(what .. ": its inner side tucked under the edge's whole border, no gap, no more", near(er - tl, seam), ("%.3f vs %.3f"):format(er - tl, seam))
	check(what .. ": its top 14 below the edge's top corner", near(et - tt, 14 * k), ("%.3f"):format(et - tt))
	check(what .. ": 34 tall", near(tt - tb, 34 * k))
	check(what .. ": under the edge", tab:GetFrameLevel() < edge:GetFrameLevel() and tab:GetFrameStrata() == edge:GetFrameStrata(),
		("%s < %s"):format(tostring(tab:GetFrameLevel()), tostring(edge:GetFrameLevel())))
	local il, _, ir
	if icon then il, _, ir = ScreenRect(icon) end
	check(what .. ": the chevron in the middle of the part that shows", il ~= nil and near((il + ir) / 2, er + 7 * k), il and ("%.3f"):format((il + ir) / 2 - er))
	local rot = icon and rotOf[icon]
	if open then
		check(what .. ": the chevron points at the edge (it folds in)", near(rot, -math.pi / 2), rot)
	else
		check(what .. ": the chevron points away (it comes out)", near(rot, math.pi / 2), rot)
	end
end
check_flush("open", f, true)

-- Under the mouse: the accent; away: the gray again.
tab:GetScript("OnEnter")(tab)
local ar, ag, ab = D.API.Accent()
r, g, b = Color()
check("under the mouse: the accent", near(r, ar) and near(g, ag) and near(b, ab))
tab:GetScript("OnLeave")(tab)
r = Color()
check("the mouse gone: the gray again", near(r, 0.55))

-- Folded: on the Auction House window's own edge, the same way.
tab:Click()
Advance(0.5)
check("folded", W.S.mode == "tab", W.S.mode)
check_flush("folded", host, false)

-- A look change: still the thin border (Host re-dresses with the same opts).
D.Fire("StyleChanged")
Advance(0.2)
check("after a look change, still the thin border", Style.BorderPx(tab) == want, Style.BorderPx(tab))
tab:Click()
Advance(0.5)
check("open again", W.S.mode == "docked", W.S.mode)
check_flush("open again", f, true)

return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #ERRORS, table.concat(ERRORS, "\n--\n"))
