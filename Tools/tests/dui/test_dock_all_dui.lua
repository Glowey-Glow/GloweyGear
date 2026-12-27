-- mods: Tooltip,AuctionHouse,InfoPanel,Quests
-- addons: DaylightRecipes
-- geometry: real
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- All three around Daylight UI's REAL Auction House window (GloweyLib's Dock, the owner's decisions
-- of 2026-12-08): Glowey's Gear's Upgrades for Sale flush on its right edge, sharing one border line,
-- full height; Glowey's Recipes' shop strip flush under its bottom right corner, as wide as its row
-- needs (owner, 2026-12-15: "too wide" at the window's whole width), with its list under that at the
-- same width; Recipes' profession window beside the group, tops level, a window gap
-- away, and home again when the Auction House closes. Where frames stand is worked out from their
-- anchors (the harness's REAL_GEOMETRY), in UIParent units, as the player sees them.
-- Recipes' window is 760 wide since its Card Look (5.9.0): on a 1920 screen Gear is its tab beside the two, docked on 2560.
-- Then the owner's screenshot of 2026-12-08 (checks card gear-ah-dock: "some windows still
-- overlap"): Daylight UI's character window open beside the Auction House and its quest tracker
-- showing at the screen's right edge. Gear's pane never covers either (GloweyLib Dock.lua MINOR 2:
-- Daylight UI's fixed frames, the quest tracker, minimap and info panel, are obstacles too).

-- The game's character window, as its ToggleCharacter treats it (Blizzard CharacterFrame.lua: the same
-- tab again hides it, another tab shows that one), at the game's left panel spot, 631 x 484
-- (characterframeconstants.lua: CHARACTER_FRAME_WIDTH / HEIGHT). Daylight UI parks it and shows its own.
CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent)
CharacterFrame:SetSize(631, 484)
CharacterFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
CharacterFrame:Hide()
CharacterFrame.activeSubframe = "PaperDollFrame"
for _, n in ipairs({ "PaperDollFrame", "ReputationFrame", "PVPRankFrame" }) do CreateFrame("Frame", n, CharacterFrame) end
function ToggleCharacter(tab, onlyShow)
	local g = CharacterFrame
	if g:IsShown() and g.activeSubframe == tab and not onlyShow then g:Hide() return end
	g.activeSubframe = tab
	g:Show()
end
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
-- (The 3D model has no actor on the stand-in.)
DaylightUI.PlayerActor = function() return nil end
Advance(0.5)
local D = DaylightUI
local Dk = GloweyDock.api
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function near(a, b, e) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (e or 0.6) end
-- A frame's box as the player sees it: its rect grown by its drawn border/shadow outset.
local gearNS, rec = NSOF.GloweyGear, NSOF.DaylightRecipes
local function Box(f)
	local l, b, r, t = ScreenRect(f)
	if not l then return nil end
	local H = gearNS.Host
	local ol, ot, or_, ob = 0, 0, 0, 0
	if f == _G.GloweyGearWindow and H and H.Outset then ol, ot, or_, ob = H.Outset(f) end
	return { l = l - (ol or 0), b = b - (ob or 0), r = r + (or_ or 0), t = t + (ot or 0) }
end
local function str(x) return x and ("%.1f,%.1f,%.1f,%.1f"):format(x.l, x.b, x.r, x.t) or "nil" end
local function overlap(a, b, seam)
	seam = (seam or 0) + 0.6
	return a and b and math.min(a.r, b.r) - math.max(a.l, b.l) > seam and math.min(a.t, b.t) - math.max(a.b, b.b) > seam
end

-- Every hooksecurefunc from here on is ours.
local before = #HOOKLOG
local mod = D:GetModule("AuctionHouse")
local Main = mod.ns.Window
local host = Main.frame or Main.Build(mod)
-- (A shopping list of two items for the strip: the queue's sums are Recipes' own, tested there.)
local Shop = rec.Shop
local realList = Shop.List
Shop.List = function()
	return { { itemID = 2320, need = 5, have = { mine = 0 }, buy = 5 }, { itemID = 2604, need = 3, have = { mine = 0 }, buy = 3 } }, {}
end
C_AuctionHouse = C_AuctionHouse or {}
pcall(Main.Open)
Fire("AUCTION_HOUSE_SHOW")
Advance(1)
local recWin
pcall(rec.Window.Toggle, true)
recWin = _G.DaylightRecipesWindow
Advance(1)
local gear, tab, strip = _G.GloweyGearWindow, _G.GloweyGearWindowTab, _G.DaylightRecipesAHStrip
local seam = Dk.Seam(host, "dui") * host:GetEffectiveScale()

-- docked: Gear is expected out beside the window; else (no room for all three) as its tab. Its own box counts only while it
-- is on screen: folded, the hidden window's box is a stale one.
local function Look(when, docked)
	local h, s, w = Box(host), strip and Box(strip), Box(recWin)
	local g, tb = gear:IsVisible() and Box(gear) or nil, tab:IsVisible() and Box(tab) or nil
	local list = strip and strip.list and strip.list:IsVisible() and Box(strip.list)
	out[#out + 1] = when .. ": screen " .. UIParent:GetWidth() .. " host " .. str(h) .. " gear " .. str(g) .. " tab " .. str(tb) .. " strip " .. str(s) .. " list " .. str(list) .. " rec " .. str(w)
	if docked then
		check(when .. ": Gear docked on the right", gearNS.Window.S.mode == "docked" and g ~= nil, gearNS.Window.S.mode)
		check(when .. ": Gear flush, one shared border line", g and near(g.l, h.r - seam), g and (g.l - h.r))
		check(when .. ": Gear full height, tops and feet level", g and near(g.t, h.t) and near(g.b, h.b))
	else
		check(when .. ": no room for all three: Gear is its tab, its window away", gearNS.Window.S.mode == "tab" and g == nil and tb ~= nil, gearNS.Window.S.mode)
		-- (Tucked under the host's whole border, 14 of it out, at the host's scale: GloweyLib Host.FoldFit.)
		local border = D.Style.BorderPx(host) * 768 / select(2, GetPhysicalScreenSize())
		check(when .. ": the tab at the window's top right corner", tb and near(tb.l, h.r - border, 0.05)
			and near(tb.r, h.r + 14 * host:GetEffectiveScale(), 0.05) and tb.t <= h.t + 0.6 and tb.t >= h.t - 40, str(tb))
	end
	check(when .. ": no overlap: profession window and Gear's tab", tb and not overlap(w, tb), str(tb))
	check(when .. ": the strip is up", strip and strip:IsVisible())
	check(when .. ": the strip under the window's bottom right corner, narrower than it", s and near(s.r, h.r) and s.l > h.l + 1
		and near(s.t, h.b + seam, 1), str(s))
	if list then
		check(when .. ": the list under the strip, the same width, sharing its border line", near(list.l, s.l) and near(list.r, s.r) and near(list.t, s.b + seam, 1), str(list))
	end
	check(when .. ": the profession window shows", recWin and recWin:IsVisible())
	check(when .. ": no overlap: profession window and Auction House", not overlap(w, h))
	if g then check(when .. ": no overlap: profession window and Gear", not overlap(w, g)) end
	check(when .. ": no overlap: profession window and the strip", not overlap(w, s))
	check(when .. ": no overlap: profession window and the list", not overlap(w, list or nil))
	check(when .. ": no overlap: Gear and the strip", not overlap(g or tb, s, seam))
	check(when .. ": no overlap: Gear and the list", not overlap(g or tb, list or nil, seam))
	check(when .. ": profession window's top level with the window's", w and near(w.t, h.t, 1), w and (w.t - h.t))
	-- (Gear's tab stands out past its window's outer edge, or the host's while folded: the group ends there.)
	local right = math.max(h.r, g and g.r or h.r, tb and tb.r or h.r)
	local gap = w and (w.l >= h.r and w.l - right or h.l - w.r)
	check(when .. ": a window gap (8) from the group", near(gap, 8, 1), gap)
	check(when .. ": on the screen", w and w.l >= 0 and w.r <= UIParent:GetWidth() + 0.5)
end
-- Its list opened (List on the strip).
local function OpenList(when)
	if strip and strip.listButton and not strip.list:IsShown() then pcall(strip.listButton.Click, strip.listButton) Advance(0.5) end
	check(when .. ": the strip's list is open", strip and strip.list:IsVisible())
end
-- The harness's screen, 1920 wide: the Auction House (960), Gear (340) and the profession window (760, Card Look) need about
-- 2095 with their gaps, so Gear is its tab in every look here.
check("the screen is 1920 wide", UIParent:GetWidth() == 1920, UIParent:GetWidth())
OpenList("opened")
Look("opened", false)

-- Its spot before the Auction House: kept as home.
local home = rec.Window and DaylightRecipesDB and DaylightRecipesDB.window
-- A drag of Daylight UI's window (as its header's drag ends: Room.Changed, then its OnDragStop):
-- to the screen's left, the profession window beside the group on its right; to the middle, on the left.
local function Drag(x, y)
	host:ClearAllPoints()
	host:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y or -60)
	if D.Win and D.Win.Room and D.Win.Room.Changed then pcall(D.Win.Room.Changed, host) end
	local onDrag = host:GetScript("OnDragStop")
	if onDrag then pcall(onDrag, host) end
	Fire("GLOBAL_MOUSE_UP")
	Advance(1)
end
-- on: added to each look's name; docked: as Look; middle: where the window's left edge goes for the middle.
local function DragAndScale(on, docked, middle)
	Drag(20)
	Look("dragged left" .. on, docked)
	check("dragged left" .. on .. ": the profession window on the group's right", Box(recWin).l > Box(docked and gear or tab).r)
	-- (Below the minimap and the info panel: up at the top, Gear's right-hand spot would cover them, an
	-- obstacle, and it goes left: the cases at the end.)
	Drag(middle, -304)
	Look("dragged to the middle" .. on, docked)
	check("dragged to the middle" .. on .. ": the profession window on the group's left", Box(recWin).r < Box(host).l)

	-- Daylight UI's Auction House scale, as Ctrl + the mouse wheel sets it (Win.WheelScale).
	local w0 = Box(host)
	local okWheel = pcall(host.wheelScale, -1)
	pcall(host.wheelScale, -1)
	Advance(1)
	local w1 = Box(host)
	check("scaled" .. on .. ": Daylight UI's window is smaller", okWheel and w1.r - w1.l < w0.r - w0.l - 10, str(w1))
	seam = Dk.Seam(host, "dui") * host:GetEffectiveScale()
	Look("after a scale" .. on, docked)
	pcall(host.wheelScale, 1)
	pcall(host.wheelScale, 1)
	Advance(1)
	seam = Dk.Seam(host, "dui") * host:GetEffectiveScale()
end
DragAndScale("", false, 470)

-- The same on a screen with room for all three, 2560 wide: both windows shut, the screen changed, then opened in the same
-- order as above (the Auction House, then the profession window).
local W0, H0 = UIParent.__w, UIParent.__h
local WIDE = 2560
local function Screen(width)
	UIParent.__w = width
	Fire("DISPLAY_SIZE_CHANGED")
	Advance(1)
end
pcall(rec.Window.Toggle, true)
Advance(1)
check("shut before the wide screen: the profession window", not recWin:IsShown())
pcall(Main.Close)
Advance(1)
if host:IsShown() then host:Hide() end
Fire("AUCTION_HOUSE_CLOSED")
Advance(1)
Screen(WIDE)
pcall(Main.Open)
Fire("AUCTION_HOUSE_SHOW")
Advance(1)
pcall(rec.Window.Toggle, true)
Advance(1)
seam = Dk.Seam(host, "dui") * host:GetEffectiveScale()
OpenList("opened, 2560 wide")
Look("opened, 2560 wide", true)
-- (At 900 the profession window has no room on the group's right, as at 470 on the narrower screen.)
DragAndScale(", 2560 wide", true, 900)

-- A narrow screen: Gear, docked until then, folds to its tab at the host's corner before the profession window is pushed.
check("before the narrow screen: Gear is docked", gearNS.Window.S.mode == "docked" and gear:IsVisible(), gearNS.Window.S.mode)
UIParent.__w = 1774   -- (the profession window and the Auction House fit, 4 + 760 + 8 + 960, Gear's 340 doesn't)
host:ClearAllPoints()
host:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 440, -60)
Fire("DISPLAY_SIZE_CHANGED")
Advance(1)
local h = Box(host)
out[#out + 1] = "narrow: screen " .. UIParent:GetWidth() .. " host " .. str(h)
check("narrow: Gear folds to its tab", gearNS.Window.S.mode == "tab" and not gear:IsVisible() and tab:IsVisible(), gearNS.Window.S.mode)
local tb = Box(tab)
-- (Tucked under the host's whole border, 14 of it out: GloweyLib Host.FoldFit, MINOR 19.)
local hostSeam = DaylightUI.Style.BorderPx(host) * 768 / select(2, GetPhysicalScreenSize()) / host:GetEffectiveScale() * host:GetEffectiveScale()
check("narrow: the tab at the host's top right corner", tb and near(tb.l, h.r - hostSeam, 0.05) and near(tb.r, h.r + 14, 0.05)
	and tb.t <= h.t + 0.6 and tb.t >= h.t - 40, str(tb))
check("narrow: the player's own fold is untouched", not (GloweyGearDB and GloweyGearDB.window and GloweyGearDB.window.folded))
local w = Box(recWin)
check("narrow: the profession window on the left of it, clear", w and w.r <= h.l - 7.4 and near(w.t, h.t, 1), str(w))
check("narrow: no overlap with the tab", not overlap(w, tb))
Screen(WIDE)
Look("wide again", true)
UIParent.__h = H0
Screen(W0)
Look("1920 wide again", false)

-- The Auction House closes: the profession window goes home.
pcall(Main.Close)
Advance(1)
if host:IsShown() then host:Hide() end
Fire("AUCTION_HOUSE_CLOSED")
Advance(1)
w = Box(recWin)
check("closed: the profession window is home again (default spot 16, -116)", w and near(w.l, 16) and near(w.t, UIParent:GetHeight() - 116), str(w))
check("closed: its saved spot untouched by the snap", home == nil or home == (DaylightRecipesDB and DaylightRecipesDB.window))

-- The owner's screenshot (2026-12-08): Daylight UI's quest tracker showing at the screen's right edge,
-- its list hanging from its holder ("To Kill Dal Bloodclaw" under Gear's pane), the minimap and info
-- panel above it. The tracker made as at login when the game's own is starved (Tracker.lua:1265-1269,
-- :1393-1440), its list 300 tall as a few quests make it (Tracker.lua:498: view:SetHeight).
local Q = D:GetModule("Quests")
local T = Q and Q.ns.Tracker
if T and Q.ns.Blizzard then
	Q.ns.Blizzard.starved = true
	if not T.built then pcall(T.Build, Q) end
end
local qt = D.API.GetFrame("questtracker")
check("the quest tracker is up", qt ~= nil and qt:IsVisible())
if T and T.view then T.view:SetHeight(300) end
Advance(0.5)
local function Area(f)
	local r = f and Box(f)
	if not r then return nil end
	for _, c in ipairs({ f:GetChildren() }) do
		local cr = c:IsVisible() and Box(c)
		if cr and cr.t - cr.b > 2 and cr.r - cr.l > 2 then
			r = { l = math.min(r.l, cr.l), b = math.min(r.b, cr.b), r = math.max(r.r, cr.r), t = math.max(r.t, cr.t) }
		end
	end
	return r
end
local qa, mm, ip = Area(qt), Box(D.API.GetFrame("minimap")), Box(D.API.GetFrame("infopanel"))
out[#out + 1] = "tracker " .. str(qa) .. " minimap " .. str(mm) .. " infopanel " .. str(ip)
check("the tracker's list hangs 300 below its top", qa and qa.t - qa.b >= 299, str(qa))
-- (The profession window shut for these: with it open and no room for it beside the group, Gear
-- folds first, the owner's decision 4, checked above.)
pcall(rec.Window.Toggle, false)
if recWin:IsShown() then recWin:Hide() end
pcall(Main.Open)
Fire("AUCTION_HOUSE_SHOW")
Advance(1)
-- The Auction House toward the right: Gear's right-hand spot would cover the tracker and the info panel.
Drag(600, -150)
local h2, g2 = Box(host), Box(gear)
out[#out + 1] = "tracker case: host " .. str(h2) .. " gear " .. str(g2) .. " tab " .. str(tab:IsVisible() and Box(tab) or nil)
check("tracker: Gear's right-hand spot would cover it (the case is real)", h2 and qa and h2.r + 340 > qa.l and h2.b < qa.t and h2.t > qa.b, str(h2))
check("tracker: Gear never covers the quest tracker", not (gear:IsVisible() and overlap(g2, qa)), str(g2))
check("tracker: nor the minimap", not (gear:IsVisible() and overlap(g2, mm)))
check("tracker: nor the info panel", not (gear:IsVisible() and overlap(g2, ip)))
check("tracker: docked on the left instead, flush", gearNS.Window.S.mode == "docked" and g2 and near(g2.r, h2.l + seam), gearNS.Window.S.mode .. " " .. str(g2))
check("tracker: its tab clear of the tracker", not (tab:IsVisible() and overlap(Box(tab), qa)))

-- Daylight UI's character window opened beside it (the owner's screenshot: on the PvP tab), on a
-- screen with room for both of Daylight UI's windows (2300 wide). The character window is in Daylight
-- UI's window room (Character\Window.lua:445: f.room = true) and an obstacle to the dock like every
-- window of Daylight UI's (its header's FrameMade "window": Character\Window.lua:121, Windows\Frame.lua:
-- 233). The newest window stays home and the room slides the
-- older one aside (Room.lua:75-102), the Auction House here: where the room puts its two windows is
-- Daylight UI's own. Gear's right-hand spot is past the screen's edge, its left one over the character
-- window: its tab, on a corner clear of the windows and the tracker.
local W1 = UIParent.__w
UIParent.__w = 2300
Fire("DISPLAY_SIZE_CHANGED")
Advance(1)
qa, mm, ip = Area(qt), Box(D.API.GetFrame("minimap")), Box(D.API.GetFrame("infopanel"))
ToggleCharacter("PVPRankFrame")
Advance(1.5)
local cw = _G.DaylightUICharacter
check("Daylight UI's character window is open", cw and cw:IsVisible() and D.Char.Window.IsOpen())
local function charCase(when)
	local c, h3, g3 = Box(cw), Box(host), gear:IsVisible() and Box(gear) or nil
	local ftab = tab:IsVisible() and Box(tab) or nil
	out[#out + 1] = when .. ": char " .. str(c) .. " host " .. str(h3) .. " gear " .. str(g3) .. " tab " .. str(ftab) .. " mode " .. tostring(gearNS.Window.S.mode)
	check(when .. ": Daylight UI's room keeps its two windows apart (both fit)", c and h3 and not overlap(c, h3), str(c) .. " / " .. str(h3))
	check(when .. ": Gear never covers the character window", not overlap(g3, c), str(g3))
	check(when .. ": nor does its tab", not overlap(ftab, c), str(ftab))
	check(when .. ": Gear never covers the quest tracker, minimap or info panel", not (overlap(g3, qa) or overlap(g3, mm) or overlap(g3, ip)))
	-- (Its tab rides the Auction House's corner nearest the pane, as folded tabs always do.)
	check(when .. ": Gear shown docked or as its tab", (gearNS.Window.S.mode == "docked" and g3 ~= nil) or (gearNS.Window.S.mode == "tab" and ftab ~= nil), gearNS.Window.S.mode)
	return c, h3
end
local c1, h1 = charCase("character window opened")
out[#out + 1] = ("character window to Auction House (Daylight UI's room): gap %.1f"):format(c1 and h1 and (h1.l >= c1.r and h1.l - c1.r or c1.l - h1.r) or -1)
check("character window opened: Gear's left-hand spot was over it, so its tab", gearNS.Window.S.mode == "tab", gearNS.Window.S.mode)
-- Dragged further right: room on its left, between the two windows, for Gear.
Drag(1400, -150)
charCase("Auction House dragged right")
check("Auction House dragged right: Gear docked on the left, between the windows", gearNS.Window.S.mode == "docked" and Box(gear).r <= Box(host).l + seam + 0.6, gearNS.Window.S.mode)
ToggleCharacter("PVPRankFrame")
Advance(1)
check("the character window shut", not cw:IsVisible())
UIParent.__w = W1
Fire("DISPLAY_SIZE_CHANGED")
Advance(1)
pcall(Main.Close)
Advance(1)
if host:IsShown() then host:Hide() end
Fire("AUCTION_HOUSE_CLOSED")
Advance(1)

-- No hooksecurefunc by either addon.
local mine = {}
for i = before + 1, #HOOKLOG do
	local hk = HOOKLOG[i]
	local name = type(hk.target) == "table" and hk.target.GetName and hk.target:GetName() or tostring(hk.target)
	-- (Daylight UI's own, and ours on our own windows (Clash.lua), are not on Daylight UI's or the game's frames.)
	local own = tostring(name):find("^Glowey") or tostring(name):find("^DaylightRecipes")
	if not tostring(hk.by):find("^@DaylightUI") and not own then mine[#mine + 1] = tostring(name) .. "." .. tostring(hk.method) .. " (" .. tostring(hk.by) .. ")" end
end
check("no hooksecurefunc from Gear or Recipes", #mine == 0, table.concat(mine, ", "))
Shop.List = realList

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
