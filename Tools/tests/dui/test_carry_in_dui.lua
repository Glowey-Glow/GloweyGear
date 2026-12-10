-- mods: Tooltip,AuctionHouse
-- seed: GloweyGearSettings = { from = "standalone", values = { winPlace = "float" } }
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Window Placement carried INTO Daylight UI (fix round 1, T1-carry): Floating picked while Gear ran
-- without Daylight UI (its own copy, GloweyGearSettings.values) is the choice once Daylight UI is
-- installed. GloweyLib Host.lua's TakeIn copies only keys the module's defaults have, so winPlace
-- needs a DEFAULTS entry (Core.lua). On the REAL Daylight UI and its REAL Auction House window.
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

check("Daylight UI holds the standalone choice (Floating)", D:Get("GloweyGear", "winPlace") == "float",
	D:Get("GloweyGear", "winPlace"))
check("Window Placement reads Floating", ns.Placement() == "float", ns.Placement())
check("Gear's own copy is Daylight UI's now", GloweyGearSettings.from == "dui", GloweyGearSettings.from)

local am = D:GetModule("AuctionHouse")
local Main = am and am.ns and am.ns.Window
local host = Main.frame or Main.Build(am)
C_AuctionHouse = C_AuctionHouse or {}
pcall(Main.Open)
Fire("AUCTION_HOUSE_SHOW")
Advance(0.5)
local W = ns.Window
local f = _G.GloweyGearWindow
if not (f and f:IsShown()) then W.Toggle() Advance(0.5) f = _G.GloweyGearWindow end
check("Auction House open: Upgrades for Sale on its own, not docked", f and W.S.mode == "free"
	and f:GetParent() ~= host, tostring(W.S.mode))

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
