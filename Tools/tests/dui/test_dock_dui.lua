-- mods: Tooltip,AuctionHouse
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Upgrades for Sale docked to Daylight UI's REAL Auction House window (DaylightUI_AuctionHouse
-- Window.lua: Main.Build / Main.Open / Main.Close, Windows\Feel.lua: its fade, Windows\Room.lua: its
-- window room). The owner's decision of 2026-12-08: Gear hooks no function of Daylight UI's or the
-- game's. Docked, Gear's window is the Auction House window's child (it moves, fades, scales and
-- hides with it); it follows that window by its scripts (HookScript) and Daylight UI's plugin API
-- (me.Hook on Win.Room.Lay, which Daylight UI's own addHook must accept).
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
local D = DaylightUI
local ns = NSOF.GloweyGear
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

-- Every hooksecurefunc from here on is Gear's (Daylight UI's own were made at its load and login).
local before = #HOOKLOG
local mod = D:GetModule("AuctionHouse")
local Main = mod and mod.ns and mod.ns.Window
check("Daylight UI's Auction House window code is there", type(Main) == "table" and type(Main.Build) == "function")
local host = Main.frame or Main.Build(mod)
check("its window is DaylightUIAuctionHouse", host ~= nil and host == _G.DaylightUIAuctionHouse)

-- The Auction House opens: Daylight UI's window, and Gear's beside it.
C_AuctionHouse = C_AuctionHouse or {}
local okOpen, errOpen = pcall(Main.Open)
check("Daylight UI's window opens", okOpen and host:IsShown(), errOpen)
Fire("AUCTION_HOUSE_SHOW")
Advance(0.5)
local W = ns.Window
local f = _G.GloweyGearWindow
if f and not f:IsShown() then W.Open() Advance(0.5) end
check("Gear's window is docked", W.S.mode == "docked" or W.S.mode == "tab", tostring(W.S.mode))
check("Gear's window is the Auction House window's child (moves, fades, scales and hides with it)",
	f ~= nil and f:GetParent() == host, f and tostring(f:GetParent() and f:GetParent():GetName()))
check("its tab too", _G.GloweyGearWindowTab ~= nil and _G.GloweyGearWindowTab:GetParent() == host)
check("its own scale is 1: the host's is inherited", f and math.abs((f:GetScale() or 1) - 1) < 0.001, f and f:GetScale())

-- Daylight UI's own hook API took the window room's Lay (its addHook puts its own function in the
-- table, and refuses anything not its own with a chat line).
local Room = D.Win and D.Win.Room
-- (GloweyLib's Dock takes it as Gear's window joins the dock at login.)
check("me.Hook on Win.Room.Lay was accepted by Daylight UI", Room ~= nil and type(Room.Lay) == "function"
	and GloweyDock and GloweyDock.state.roomHooked == true)
local laid, layErr = pcall(Room.Lay)
Advance(0.5)
check("Room.Lay runs with Gear's hook on it, no error", laid, layErr)

-- No hooksecurefunc by Gear on anything.
local mine = {}
for i = before + 1, #HOOKLOG do
	local h = HOOKLOG[i]
	local name = type(h.target) == "table" and h.target.GetName and h.target:GetName() or tostring(h.target)
	mine[#mine + 1] = tostring(name) .. "." .. tostring(h.method)
end
check("no hooksecurefunc from Gear (Daylight UI's, the game's or UIParent)", #mine == 0, table.concat(mine, ", "))

-- Daylight UI shuts its window (Escape, its X): Gear's goes off the screen with it at once, then
-- Gear's own state follows from the window's OnHide.
pcall(Main.Close)
Advance(1)
-- (The stand-in's fade never reaches its end: what the end does, Feel.lua:318, done here.)
if host:IsShown() then host:Hide() end
check("Daylight UI's window is shut", not host:IsShown())
check("Gear's window is off the screen with it", f and not f:IsVisible())
Fire("AUCTION_HOUSE_CLOSED")
Advance(0.5)
check("Gear's window put away once the Auction House closed", W.S.mode == "hidden", tostring(W.S.mode))
check("and back on UIParent's side only when it stands alone again", f and (f:GetParent() == host or f:GetParent() == UIParent))
W.Toggle()
Advance(0.5)
check("/gear on its own: under UIParent, shown", f and f:GetParent() == UIParent and f:IsVisible(), f and tostring(f:GetParent()))
W.Toggle()
Advance(0.5)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
