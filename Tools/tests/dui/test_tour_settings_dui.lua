-- mods: Tooltip,AuctionHouse,Bags
-- geometry: real
-- fixture: sample_items
-- seed: C_Container = C_Container or {} C_Container.SetItemSearch = function() end
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Gear's tour under the player's own settings (owner, 2026-12-29: "make sure it's sending people to
-- the correct windows regardless of where their settings may be"), on Daylight UI's REAL options,
-- Auction House and bags. The engine walks it as the player does; read off its card: which cards
-- come up, what they say, what is lit. And what a card opened goes back exactly as it was.
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
local D = DaylightUI
local ns = NSOF.GloweyGear
local W, Guide, P = ns.Window, ns.Guide, D.OptionsPanel
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

-- The tour's layer (the card and the light round what it shows), found by its parts; read as drawn.
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Words(root)
	local words = {}
	local function dig(f)
		for _, r in ipairs({ f:GetRegions() }) do
			if r.GetText and r:IsVisible() and (r:GetText() or "") ~= "" then words[#words + 1] = plain(r:GetText()) end
		end
		for _, k in ipairs({ f:GetChildren() }) do if k:IsVisible() then dig(k) end end
	end
	dig(root)
	return words
end
local function Layer()
	for _, f in ipairs({ UIParent:GetChildren() }) do
		if rawget(f, "dim") and rawget(f, "edge") then return f end
	end
end
-- Whether the light is round this frame: the outline's left, bottom and right on the frame's.
local function Lit(f)
	local e = Layer().edge
	if not (f and f:IsVisible() and e[2]:IsVisible()) then return false end
	local l, b, r = ScreenRect(e[2])
	local fl, fb, fr = ScreenRect(f)
	if not (l and fl) then return false end
	return math.abs(l - fl) < 30 and math.abs(r - fr) < 30 and math.abs(b - fb) < 30
end
local function Title() return Guide.Running() and Words(Layer())[1] or nil end
local gear
-- The whole tour: { [title] = { words, onStep's answer } } and the titles in order.
local function Walk(onStep)
	local cards, order = {}, {}
	if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
	if not Guide.Run("gear", false) then return cards, "not started" end
	Advance(1.5)
	for _ = 1, 14 do
		if not Guide.Running() then break end
		local t = Title()
		cards[t] = { words = table.concat(Words(Layer()), " / "), lit = Lit(gear), seen = onStep and onStep(t) }
		order[#order + 1] = t
		Guide.Next()
		Advance(1.5)
	end
	Advance(0.5)
	return cards, table.concat(order, ", ")
end
local function To(title)
	Guide.Run("gear", false)
	Advance(1.5)
	for _ = 1, 14 do
		if Title() == title then return true end
		if not Guide.Running() then return false end
		Guide.Next()
		Advance(1.5)
	end
end
local function has(card, words) return card ~= nil and card.words:find(words, 1, true) ~= nil end
local function Set(key, v) ns.SetSetting(key, v) Advance(1) end
W.Open() Advance(0.5) W.Close() Advance(1)
gear = _G.GloweyGearWindow
if gear:IsShown() then gear:Hide() end

local SALE, TIPS, BAGS, QUEST, SWITCH = "Upgrades for Sale", "Item Tooltips", "Bag Slots", "Quest Rewards", "Show Gear Advice"
local ALL = "Glowey's Gear, Upgrades for Sale, Gear Advisor, Stats for Nerds, Item Tooltips, Bag Slots, Best Gear, Quest Rewards, Custom Stat Weights, About the Numbers"

-- Everything as it comes.
check("Daylight UI's bags took our mark", ns.Marks.shim == true)
local c, order = Walk()
check("new settings: every card", order == ALL, order)
check("Upgrades for Sale: its window lit", c[SALE] and c[SALE].lit)
check("Daylight UI's Auction House in use: its full scan", has(c[SALE], "Fills after a full scan in Daylight UI's Auction House."), c[SALE] and c[SALE].words)
check("the window away again", not gear:IsVisible() and ns.DB().window.folded == nil, W.S.mode)

-- Who scans.
D:Set("AuctionHouse", "enabled", false) Advance(0.5)
c = Walk()
check("Daylight UI's Auction House off: Gear's own scan", has(c[SALE], "Press Scan the Auction House at the Auction House to fill it.")
	and not has(c[SALE], "Daylight UI's Auction House"), c[SALE] and c[SALE].words)
local isLoaded, exists = C_AddOns.IsAddOnLoaded, C_AddOns.DoesAddOnExist
local function Runs(name)
	C_AddOns.IsAddOnLoaded = name and function(n) if n == name then return true end return isLoaded(n) end or isLoaded
	C_AddOns.DoesAddOnExist = name and function(n) return n == name or (exists and exists(n)) or false end or exists
	ns.AH.Scanners(true)
end
Runs("Auc-Advanced")
c = Walk()
check("another scanner: named", has(c[SALE], "Fills after a full scan in Auctioneer."), c[SALE] and c[SALE].words)
Runs(nil)
D:Set("AuctionHouse", "enabled", true) Advance(0.5)

-- What is switched off has no card.
local function Without(tag, title, on, off)
	on()
	Advance(1)
	local cards, o = Walk()
	check(tag .. ": no " .. title .. " card, the others there", cards[title] == nil and cards[SALE] ~= nil and cards["About the Numbers"] ~= nil, o)
	off()
	Advance(1)
	return cards
end
c = Without("Item Tooltips off", TIPS, function() Set("tooltips", false) end, function() Set("tooltips", true) end)
check("tooltips off: Quest Rewards speaks of chat alone", c[QUEST] and not c[QUEST].words:find("tooltip", 1, true), c[QUEST] and c[QUEST].words)
Without("Bag Slots off", BAGS, function() Set("bagMarks", false) end, function() Set("bagMarks", true) end)
Without("Best Reward in Chat off", QUEST, function() Set("questPick", false) end, function() Set("questPick", true) end)
local bagMod, tipMod = D:GetModule("Bags"), D:GetModule("Tooltip")
Without("Daylight UI's bags off", BAGS, function() bagMod.enabled = false end, function() bagMod.enabled = true end)
Without("Daylight UI's tooltips off", TIPS, function() tipMod.enabled = false end, function() tipMod.enabled = true end)
local function Pawn(on) Runs(on and "Pawn" or nil) end
Without("bag marks left to another addon", BAGS, function() Pawn(true) Set("yieldBags", true) end, function() Pawn(false) Set("yieldBags", false) end)
Without("tooltips left to another addon", TIPS, function() Pawn(true) Set("yieldTips", true) end, function() Pawn(false) Set("yieldTips", false) end)

-- The welcome's lines follow the same.
local function Welcome()
	Guide.Welcome()
	Advance(0.5)
	for _, f in ipairs({ UIParent:GetChildren() }) do
		if f:IsVisible() then
			local t = table.concat(Words(f), " / ")
			if t:find("What It Adds:", 1, true) then f:Hide() Advance(0.5) return t end
		end
	end
	return ""
end
local PLUS, ROW = "A green plus on bag and bank upgrades.", "Item tooltips: how much better"
local t = Welcome()
check("welcome: all it adds", t:find(PLUS, 1, true) and t:find(ROW, 1, true), t)
bagMod.enabled = false
Set("tooltips", false)
t = Welcome()
check("welcome, bags and tooltips off: neither promised", t:find("Upgrades for Sale:", 1, true) and not t:find(PLUS, 1, true) and not t:find(ROW, 1, true), t)
bagMod.enabled = true
Set("tooltips", true)
ns.standalone = true
t = Welcome()
check("welcome without Daylight UI: no bag mark promised, the tooltip row is", t:find(ROW, 1, true) and not t:find(PLUS, 1, true), t)
ns.standalone = false

-- Show Gear Advice off: the tour goes to its switch.
Set("enabled", false)
c, order = Walk(function(title)
	if title ~= SWITCH then return nil end
	local row = Guide.OptionRow("enabled", SWITCH)
	return P.IsShown() == true and P.Current() == "GloweyGear.gear" and row ~= nil and row:IsVisible() and Layer().edge[2]:IsVisible()
end)
check("Show Gear Advice off: its switch, and no card of what is off", order == "Glowey's Gear, Show Gear Advice, Custom Stat Weights, About the Numbers", order)
check("the switch lit on the Gear Advice page", c[SWITCH] and c[SWITCH].seen)
check("the options shut after", not P.IsShown())
local steps = 0
for _, n in ipairs(ns.GuideNews) do
	for _, s in ipairs(n.tour and n.tour.steps or {}) do
		if not s.when or s.when() then steps = steps + 1 end
	end
end
check("and What's New has no tour of what is off", steps == 0, steps)
Set("enabled", true)

-- Beside the Auction House, however the player keeps the window.
local Main = D:GetModule("AuctionHouse").ns.Window
local host = Main.frame or Main.Build(D:GetModule("AuctionHouse"))
C_AuctionHouse = C_AuctionHouse or {}
pcall(Main.Open)
Fire("AUCTION_HOUSE_SHOW")
Advance(1)
local function db() return ns.DB().window end
local function State() return tostring(W.S.mode) .. "/forced " .. tostring(W.S.forced == true) .. "/folded " .. tostring(db().folded) .. "/free " .. tostring(W.S.free and true or false) end
local function Same(tag)
	local before = State()
	local cards = Walk()
	check(tag .. ": the window lit", cards[SALE] and cards[SALE].lit, before)
	check(tag .. ": back as the player had it", State() == before, before .. " -> " .. State())
end
check("docked", W.S.mode == "docked", State())
Same("docked and open")
W.Close() Advance(1)
check("folded by the player", W.S.mode == "tab" and db().folded == true, State())
Same("folded")
-- (No room on either side: an Auction House window nearly the screen's width.)
local w0 = host:GetWidth()
host:ClearAllPoints()
host:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
host:SetWidth(UIParent:GetWidth() - 200)
W.PlacementChanged() Advance(0.5)
Same("folded, and no room")
db().folded = nil
W.PlacementChanged() Advance(0.5)
check("no room: the dock folds it", W.S.mode == "tab" and W.S.forced == true, State())
Same("folded for want of room")
-- /gear with no room, the tab alone beside the Auction House: the window comes out (it did nothing to see), goes and
-- comes back, and docks again with room.
for _, was in ipairs({ "folded for want of room", "folded by the player" }) do
	db().folded = was == "folded by the player" or nil
	W.S.popped = nil
	W.PlacementChanged() Advance(0.5)
	check("/gear, " .. was .. ": the tab alone before", W.S.mode == "tab" and not ns.Host.Shown(gear), State())
	ns.OpenWindow() Advance(1)
	check("/gear, " .. was .. ": the window is out", ns.Host.Shown(gear) and gear:IsVisible(), State())
	ns.OpenWindow() Advance(1)
	check("/gear again, " .. was .. ": put away", not ns.Host.Shown(gear), State())
	ns.OpenWindow() Advance(1)
	check("and again, " .. was .. ": out", ns.Host.Shown(gear) and gear:IsVisible(), State())
	host:SetWidth(w0)
	W.PlacementChanged() Advance(0.5)
	check("room again, " .. was .. ": docked", W.S.mode == "docked" and gear:IsVisible(), State())
	host:SetWidth(UIParent:GetWidth() - 200)
	W.PlacementChanged() Advance(0.5)
end
host:SetWidth(w0)
Set("winPlace", "float")
if gear:IsVisible() then W.Toggle() Advance(1) end
check("Floating, put away", W.S.mode == "hidden", State())
Same("Floating at the Auction House")
Set("winPlace", "snap")
db().folded = nil
pcall(Main.Close)
Advance(1)
if host:IsShown() then host:Hide() end
Fire("AUCTION_HOUSE_CLOSED")
Advance(1)

-- Back within the fade out: Next (the card's close starts the fade), and Back at once.
if gear:IsShown() then W.Close() Advance(1) end
D.Motion.On = function() return true end
check("to Upgrades for Sale", To(SALE) and ns.Host.Shown(gear))
Guide.Next()
check("Next: the window still shown, on its way out", gear:IsShown() and not ns.Host.Shown(gear), tostring(gear:IsShown()))
Guide.Back()
Advance(1.5)
check("Back: Upgrades for Sale, its window open again, not closing", Title() == SALE and gear:IsShown() and ns.Host.Shown(gear), Title())
Guide.Skip()
Advance(1.5)
check("skipped: put away", not ns.Host.Shown(gear))

-- The Gear Advisor's cards in its own window (its tab off): the same.
Set("advisorTab", false)
local A = ns.Advisor
local looks, picker
for _, n in ipairs(ns.GuideNews) do
	if n.version == "1.6.0" then looks, picker = n.tour.steps[1], n.tour.steps[4] end
end
check("no tab: the Advisor opens on its own", A.Mode() == "free", A.Mode())
looks.open() Advance(1)
check("its look lit", looks.target() ~= nil and ns.Host.Shown(_G.GloweyGearAdvisor))
looks.close(nil)
check("closing", not ns.Host.Shown(_G.GloweyGearAdvisor))
picker.open() Advance(1)
check("Back within its fade: open again, the Look button lit", picker.target() ~= nil and ns.Host.Shown(_G.GloweyGearAdvisor))
picker.close(nil) Advance(1)
check("and shut after", not ns.Host.Shown(_G.GloweyGearAdvisor))

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
