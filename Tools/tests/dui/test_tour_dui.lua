-- mods: Tooltip,AuctionHouse
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Gear's 1.6.0 What's New tour on Daylight UI's REAL options window and REAL character window
-- (DaylightUI\Character\Window.lua, Follow.lua: the game's CharacterFrame parked under it, as at
-- login). Each step alone: open() reaches what it shows (the Gear Advisor tab of Daylight UI's
-- character window on a pick; the options' Advisor Look row with none), target() is shown, close()
-- puts the window back as it was (shut, or open on the page it was on). Then the engine runs the
-- whole tour with Daylight UI's motion on (a closing window fades: here the fade never ends, the
-- moment right after a step's close() in the game): Done and Skip leave the options and the
-- character window as they were before the tour.

-- The game's character window, as its ToggleCharacter treats it (Blizzard CharacterFrame.lua:
-- the same tab again hides it, another tab shows that one).
CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent)
CharacterFrame:Hide()
CharacterFrame.activeSubframe = "PaperDollFrame"
for _, n in ipairs({ "PaperDollFrame", "ReputationFrame", "SkillFrame" }) do CreateFrame("Frame", n, CharacterFrame) end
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
local ns = NSOF.GloweyGear
local A, Guide, C = ns.Advisor, ns.Guide, D.Char
local P = D.OptionsPanel
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function visible(t)
	if type(t) ~= "table" then return false end
	if t.IsVisible then return t:IsVisible() == true end
	for _, f in ipairs(t) do if f.IsVisible and f:IsVisible() then return true end end
	return false
end
local function optionsOpen() return P.IsShown() == true end
local function charState() return tostring(C.Window.IsOpen()) .. "/" .. tostring(C.window.current) .. "/" .. tostring(CharacterFrame:IsShown()) end
local function shutChar()
	if CharacterFrame:IsShown() then ToggleCharacter(CharacterFrame.activeSubframe) end
	Advance(0.5)
end
local function openChar(frame)
	ToggleCharacter(frame)
	Advance(0.5)
end

check("Gear on Daylight UI, its character window in use", ns.standalone == false and A.Mode() == "dui" and C.Follow.Ready(), A.Mode())
-- (Audit 2026-12-17 #9: the settings path the welcome and tour name, from GloweyLib Hub.Path on the
-- real Daylight UI: since its API 1.30 each plugin has its own section on the rail, under its title.)
check("the Spec setting's path on the real Daylight UI", ns.GearSpecPath() == "Plugins > Glowey's Gear > Gear Advice",
	ns.GearSpecPath())
-- (Daylight UI 3.0.1+ (API 1.30): every page of Gear's shows in its own section, titled as on the rail;
-- no "Glowey's" entry forms. Options/Registry.lua Options.Sections lists the shown pages.)
do
	local gear, glowey
	for _, sec in ipairs(D.Options.Sections()) do
		if sec.label == "Glowey's Gear" then gear = sec end
		if sec.label == "Glowey's" then glowey = sec end
	end
	local ids = {}
	for _, pg in ipairs(gear and gear.pages or {}) do ids[#ids + 1] = tostring(pg.id) end
	check("Gear's own section on the rail, both pages shown", gear ~= nil and table.concat(ids, ",") == "GloweyGear.gear,GloweyGear.weights" and glowey == nil, table.concat(ids, ", "))
end
local steps
for _, n in ipairs(ns.GuideNews) do if n.version == "1.6.0" then steps = n.tour.steps end end
local function step(title, kind)
	for _, s in ipairs(steps) do if s.title == title and (kind == nil or s[kind]) then return s end end
end
local looks, picker, nerds = step("Advisor Looks", "advisor"), step("Look Picker"), step("Stats for Nerds")
local look = step("Advisor Looks", "options")

-- A pick (the Advisor's list: the first one it shows).
local collect = A.Collect
local PICK = { kind = "bag", group = "HEAD", key = "1234", name = "Test Helm",
	link = "|cffffffff|Hitem:1234::::::::60:::::|h[Test Helm]|h|r" }
A.Collect = function() return { PICK } end
check("a pick: the Advisor steps run, the options row doesn't", looks.when() and picker.when() and nerds.when() and not look.when())

-- Each Advisor step alone, the character window shut before.
for _, s in ipairs({ looks, picker, nerds }) do
	shutChar()
	local ok, err = pcall(s.open)
	Advance(1)
	check(s.title .. ": open() shows the Gear Advisor tab of Daylight UI's character window",
		ok and C.Window.IsOpen() and C.window.current == A.PAGE, tostring(err) .. " " .. charState())
	if s == nerds then
		-- (Stats for Nerds needs the pick's numbers: this stand-in pick is no real item, so the math
		-- has nothing to show and the engine would leave the step out. With a real pick it shows:
		-- Tools/tests/test_whatsnew.lua, on the mock world's items.)
		check(s.title .. ": no numbers for a stand-in pick: no target (left out)", s.target() == nil and A.MathAvailable() == false)
	else
		check(s.title .. ": target() shown", visible(s.target()))
	end
	s.close(nil)
	Advance(1)
	check(s.title .. ": close() shuts the character window again (and the game's)",
		not C.Window.IsOpen() and not CharacterFrame:IsShown() and not A.Wants(), charState())
end
-- Open on another page before: back on that page, still open.
openChar("ReputationFrame")
check("the character window open on Reputation", C.Window.IsOpen() and C.window.current == "reputation", charState())
looks.open()
Advance(1)
check("open over it: the Gear Advisor tab", C.window.current == A.PAGE, charState())
looks.close(picker)
Advance(0.5)
check("on to the next Advisor step: it stays", C.window.current == A.PAGE, charState())
picker.close(nil)
Advance(1)
check("closed: back on Reputation, still open", C.Window.IsOpen() and C.window.current == "reputation" and CharacterFrame:IsShown(), charState())
shutChar()

-- No pick: the options' Advisor Look row, on Daylight UI's real page.
A.Collect = function() return {} end
check("no pick: only the options row", look.when() and not looks.when() and not picker.when() and not nerds.when())
local ok, err = pcall(look.open)
Advance(1)
check("Advisor Look: open() shows Gear's Gear Advice page", ok and optionsOpen() and P.Current() == "GloweyGear.gear", tostring(err) .. " " .. tostring(P.Current()))
local row = look.target()
check("Advisor Look: target() is its row, shown", visible(row) and row ~= P.Frame())
look.close(nil)
Advance(1)
check("Advisor Look: close() closes the options", not optionsOpen())

-- The engine, Daylight UI's motion on (the fade never ends here).
D.Motion.On = function() return true end
local G = _G.GloweyGearDB and _G.GloweyGearDB.guide
local function start()
	-- (A player updating from 1.5.x: the notes newer than it, so 1.6.0's tour is among them. The
	-- Help card's What's New shows only the newest three, and 1.9.0 pushed 1.6.0 out of those.)
	_G.GloweyGearDB = _G.GloweyGearDB or {}
	_G.GloweyGearDB.guide = type(_G.GloweyGearDB.guide) == "table" and _G.GloweyGearDB.guide or {}
	_G.GloweyGearDB.guide.newsSeen = "1.5.0"
	Guide.News(false)
	Advance(0.5)
	-- (Daylight UI's first-run setup window comes back on this fresh profile: the guide waits behind it.)
	if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
	local okR = Guide.Run(Guide.NEWS_TOUR, false) == true
	if not okR then
		local t = {}
		for _, nm in ipairs({ "DaylightUIInstaller", "DaylightUITour", "DaylightUITourAsk" }) do
			local f = _G[nm] t[#t + 1] = nm .. "=" .. tostring(f and f:IsShown())
		end
		for k, v in pairs(_G.DaylightGuides or {}) do t[#t + 1] = tostring(k) .. ":" .. tostring(v) end
		out[#out + 1] = "  (not started: " .. table.concat(t, " ") .. " running=" .. tostring(Guide.Running()) .. ")"
	end
	Advance(1.5)
	return okR
end
local function walk()
	for _ = 1, 12 do
		if not Guide.Running() then break end
		Guide.Next()
		Advance(1.5)
	end
	return not Guide.Running()
end
check("motion on, no pick: the tour starts on the options row", start() and optionsOpen(), tostring(G and G.newsSeen))
Guide.Skip()
Advance(1.5)
check("skipped on the options step: the options closed", not optionsOpen())
check("again", start())
check("Next to the end", walk())
check("Done: the options closed", not optionsOpen())
P.Show("Tooltip.tooltip")
Advance(0.5)
check("options open on Tooltips before the tour", start())
Guide.Skip()
Advance(1.5)
check("skipped: the options open again on Tooltips", optionsOpen() and P.Current() == "Tooltip.tooltip", tostring(P.Current()))
P.Toggle()
Advance(0.5)

-- With a pick: the character window as before the tour.
A.Collect = function() return { PICK } end
-- (1.10.0's Best Gear card comes first, on the options: Next goes on to 1.6.0's.)
local function startPast() local ok1 = start() and optionsOpen() Guide.Next() Advance(1.5) return ok1 and not optionsOpen() end
check("a pick: past Best Gear, the tour goes on to the Gear Advisor tab", startPast() and C.window.current == A.PAGE and C.Window.IsOpen(), charState())
check("Next to the end", walk())
check("Done: the character window shut, as before", not C.Window.IsOpen() and not CharacterFrame:IsShown(), charState())
check("and no options", not optionsOpen())
openChar("ReputationFrame")
check("a pick, Reputation open: the tour goes on there", startPast() and C.window.current == A.PAGE, charState())
Guide.Skip()
Advance(1.5)
check("skipped: back on Reputation, still open", C.Window.IsOpen() and C.window.current == "reputation", charState())
shutChar()
A.Collect = collect

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
