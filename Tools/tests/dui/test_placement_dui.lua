-- mods: Tooltip,AuctionHouse
-- geometry: real
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Window Placement (1.9.0, owner decision D7: Gear's "Dock to the Auction House" became the same
-- Snap / Floating dropdown as Glowey's Recipes') on Daylight UI's REAL options window and its REAL
-- Auction House window and window room (DaylightUI_AuctionHouse Window.lua, Windows\Room.lua):
-- the row passes Daylight UI's registry, shows on the Gear Advice page in Upgrades for Sale; Floating
-- takes Upgrades for Sale off the Auction House window, out of the window room, and leaves it where
-- it is; /gear still opens and closes it there; Snap docks it again.
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
local D = DaylightUI
local ns = NSOF.GloweyGear
local P = D.OptionsPanel
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

-- The row, as Daylight UI's registry takes it.
local problems, found, old = {}, nil, nil
local mod = D:GetModule("GloweyGear")
for _, p in ipairs(ns.OptionsPages) do
	for _, g in ipairs(p.groups) do
		for _, e in ipairs(D.Options.Validate(g.items, mod and mod.defaults or {}, nil, "GloweyGear." .. p.id)) do
			problems[#problems + 1] = e
		end
		for _, item in ipairs(g.items) do
			if item.label == "Window Placement" then found = { page = p.id, group = g.label, item = item } end
			if item.key == "dock" then old = item end
		end
	end
end
check("Daylight UI's Options.Validate passes every row", #problems == 0, table.concat(problems, "; "))
check("Window Placement on the Gear Advice page (gear), in Upgrades for Sale",
	found and found.page == "gear" and found.group == "Upgrades for Sale", found and (found.page .. " / " .. found.group))
check("no Dock to the Auction House toggle", old == nil)
check("a dropdown: Snap, Floating", found and found.item.type == "dropdown" and found.item.values.snap == "Snap"
	and found.item.values.float == "Floating")
check("its description fits one line", found and #found.item.desc <= 70, found and #found.item.desc)
check("not hidden", found and found.item.hidden == nil)
check("Snap on a new profile", ns.Placement() == "snap", ns.Placement())

local ok, err = pcall(P.Show, "GloweyGear.gear")
Advance(1)
check("the Gear Advice page opens", ok and P.IsShown() == true, tostring(err) .. " " .. tostring(P.Current()))
local pf = P.PageFrame and P.PageFrame()
local card, row
if pf and pf.Find then card, row = pf.Find("winPlace") end
check("a row Daylight UI built for it, on a shown card", type(row) == "table" and card and card:IsVisible() == true
	and (not row.IsVisible or row:IsVisible() == true), tostring(row))
if P.IsShown() then P.Toggle() end
Advance(0.5)

-- The Auction House opens: Daylight UI's window, and Gear's docked beside it.
local am = D:GetModule("AuctionHouse")
local Main = am and am.ns and am.ns.Window
local host = Main.frame or Main.Build(am)
C_AuctionHouse = C_AuctionHouse or {}
pcall(Main.Open)
Fire("AUCTION_HOUSE_SHOW")
Advance(0.5)
local W = ns.Window
local f = _G.GloweyGearWindow
if f and not f:IsShown() then W.Open() Advance(0.5) end
check("Snap: docked beside Daylight UI's Auction House window", W.S.mode == "docked" and f:GetParent() == host, tostring(W.S.mode))
check("docked: not in the window room", not f.room)

-- Floating
D:Set("GloweyGear", "winPlace", "float")
Advance(0.5)
check("Floating: out on its own, shown", W.S.mode == "free" and f:IsVisible(), tostring(W.S.mode))
check("under UIParent, off the Auction House window", f:GetParent() == UIParent)
check("Floating: not in Daylight UI's window room", not f.room, tostring(f.room))
local l0, t0 = f:GetLeft(), f:GetTop()
-- Another window-room window opens right on top of it (real geometry, so Room.Lay really slides
-- every older window it knows): Floating, Upgrades for Sale is not one of them and stays put.
local R = D.Win and D.Win.Room
local other = CreateFrame("Frame", nil, UIParent)
other:SetSize(f:GetWidth(), f:GetHeight())
other:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l0, t0)
other.room = true
other:Show()
local opened = R and R.Opened and pcall(R.Opened, other)
Advance(1)
check("another window opens on top of it: it stays where it is", opened and f:GetLeft() == l0 and f:GetTop() == t0,
	tostring(l0) .. "," .. tostring(t0) .. " -> " .. tostring(f:GetLeft()) .. "," .. tostring(f:GetTop()))
if R and R.Closed then pcall(R.Closed, other) end
other:Hide()
Advance(1)
W.Toggle()
Advance(0.5)
check("/gear puts it away with the Auction House open", W.S.mode == "hidden" and not f:IsVisible(), tostring(W.S.mode))
W.Toggle()
Advance(0.5)
check("/gear brings it back on its own", W.S.mode == "free" and f:IsVisible() and f:GetParent() == UIParent, tostring(W.S.mode))

-- Snap again
D:Set("GloweyGear", "winPlace", "snap")
Advance(0.5)
check("Snap: docked again", W.S.mode == "docked" and f:GetParent() == host, tostring(W.S.mode))

-- The Auction House closes. The player opened it with /gear (on Floating): it stays out on its own,
-- as a window opened by /gear always has; in the room on Snap, out of it on Floating.
pcall(Main.Close)
Advance(1)
if host:IsShown() then host:Hide() end
Fire("AUCTION_HOUSE_CLOSED")
Advance(0.5)
check("opened by /gear: still out on its own once the Auction House closes", W.S.mode == "free" and f:IsVisible()
	and f:GetParent() == UIParent, tostring(W.S.mode))
check("Snap, on its own: in Daylight UI's window room", f.room == true, tostring(f.room))
D:Set("GloweyGear", "winPlace", "float")
Advance(0.5)
check("Floating, on its own: out of the window room at once", not f.room, tostring(f.room))
check("still shown", f:IsVisible())
W.Toggle()
D:Set("GloweyGear", "winPlace", "snap")
Advance(0.5)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
