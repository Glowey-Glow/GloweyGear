-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Best Gear on another addon's bag (GloweyGearAPI.AddBag / BagChanged, version 4), on the real
-- Gear files and Daylight UI's real look. The bag is shaped as atrocityEssentials' (UI\Bags\Views.lua
-- EnsureWindow: a plain frame, its search an EditBox), run without Daylight UI's own bag in the way
-- (as with Atrocity UI, where Daylight UI is not installed: ns.standalone). Checked as the player
-- sees it: the list's root sits in that window and shows with it; Find in Bag writes its search and
-- puts back what was there; a search typed over meanwhile stays; nothing when the window is shut or
-- nothing was handed over. Fails on the old code: no AddBag, the list never finds that window.
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
local ns = NSOF.GloweyGear
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

ns.standalone = true            -- (no Daylight UI bag to take first)
ns.SetSetting("bestGear", true)
Advance(0.5)
local Best = ns.BagBest
local api = rawget(_G, "GloweyGearAPI")
check("GloweyGearAPI version 4+ with AddBag and BagChanged",
	api and api.version >= 4 and type(api.AddBag) == "function" and type(api.BagChanged) == "function")

local win = CreateFrame("Frame", "OtherBagWindow", UIParent)
win:SetSize(400, 300)
win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20, 200)
local box = CreateFrame("EditBox", nil, win)
box:SetText("")
win:Hide()
Best.Refresh()
check("nothing handed over: no host", Best.Host() == nil)

local took = api and api.AddBag({
	frame = function() return win end,
	search = function(text) box:SetText(text) end,
	text = function() return box:GetText() end,
})
check("the bag is taken", took == true)
check("a spec without a frame call is refused", api and api.AddBag({}) == false)
Advance(0.5)
check("window shut: still no host", Best.Host() == nil)

win:Show()
api.BagChanged()
Advance(0.5)
local host, kind = Best.Host()
check("window open: it is the host", host == win and kind == "other", tostring(kind))
local root = Best.frame and Best.frame.root
check("the list's root is the window's child", root and root:GetParent() == win)
check("and shows with it", root and root:IsVisible())
win:Hide()
check("the window shut: the list goes with it", root and not root:IsVisible())
win:Show()
Advance(0.5)

box:SetText("cloth")
Best.Find.On("Lionheart Helm")
check("Find in Bag writes the window's search", box:GetText() == "Lionheart Helm", box:GetText())
Best.Find.Off()
check("off the row: the search put back", box:GetText() == "cloth", box:GetText())
Best.Find.On("Lionheart Helm")
box:SetText("typed")
Best.Find.Off()
check("typed over meanwhile: the player's search stays", box:GetText() == "typed", box:GetText())
ns.SetSetting("bestGearFind", false)
Advance(0.2)
Best.Find.On("Lionheart Helm")
check("Find in Bag off: the search is left alone", box:GetText() == "typed", box:GetText())

return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #ERRORS, table.concat(ERRORS, "\n--\n"))
