-- Glowey's Gear: when another addon does the same thing.
--
-- Other addons also mark upgrades in the bags or add upgrade lines to item tooltips. The
-- owner's standing rule for such overlaps: ask once, our side by default, every choice can be
-- changed back. One question per SURFACE, not per addon:
--     Upgrade Marks on Bags      (setting yieldBags: false = Glowey's Gear has them)
--     Upgrade Advice on Tooltips (setting yieldTips: false = Glowey's Gear has it)
-- "Ours" shows ours and, where the other addon has a switch of its own that an outside addon
-- may flip, turns its copy off (its value from before is kept and put back when the choice is
-- reversed). "Theirs" hides ours on that surface and puts their switches back.
--
--   Overlap.Rivals(surface)   -> { { addon, name, can = bool (it has a switch we may flip) }, ... } loaded ones
--   Overlap.Yields(surface)   -> true when ours stands down there ("bags" | "tips")
--   Overlap.Apply()           makes the other addons' switches follow the two settings
--   Overlap.Show(all)         the question window (all: also what was answered before)
--   Overlap.Names(list)       -> "Polestar", "Polestar and Pawn", "A, B and C"
--   Overlap.Relabel()         the options page's two switches name the addons loaded (Core.lua)
--   Overlap.Unasked()         -> the surfaces with a rival not asked about yet
--
-- WHO, AND WHAT CAN BE SWITCHED (each read in the addon's own files where its license lets
-- them be read; nothing of theirs is edited, hooked or copied):
--   * Polestar (GPL-3): its settings "gear.bagArrows" (the upgrade arrow on bag items) and
--     "gear.tooltip" (its gear line on tooltips) are registered defaults of its own (Polestar\
--     Gear\Gear.lua:104-110; read at Gear\Bags.lua:58 and Gear\Tooltip.lua:157), and its
--     table is the global `Polestar` with Get(path) and Set(path, value) (Core\Init.lua:11,
--     :966, :1002). The owner's Addon Skins hands settings of Polestar's over the same way
--     (DaylightAddonSkins\Packs\Polestar.lua:458-470). So: switched.
--     ITS BAG ARROW DOES REACH DAYLIGHT UI'S BAGS. Polestar lists its bag views as the game's
--     bags, Baganator, BagSmith and EllesmereUI Bags (Gear\Bags.lua:18-35), and for
--     "Baganator" it registers a corner widget with whatever `_G.Baganator.API` offers
--     RegisterCornerWidget (Core\BagSlots.lua:140-145, :155-168; Gear\Bags.lua:164, corner
--     top left, priority 1). Daylight UI's bags put exactly that stand-in in place at load
--     (DaylightUI_Bags\Plugins.lua:172-180, :199-213: `_G.Baganator = { DaylightUI = true,
--     API = ... }`, "created at load, before other addons look for it"), and they load before
--     Polestar (not load-on-demand; "DaylightUI_Bags" sorts before "Polestar"). It is the
--     same call our own mark goes through. (The stage 2 audit read the comment's list and
--     took Daylight UI's bags to be out of Polestar's reach; the registration path says
--     otherwise. To be confirmed in play: design\in-game-check.md.)
--   * A switch is taken only while ours really shows on that surface (Overlap.Ours) and is
--     given back the moment it stops (our own switch off, Daylight UI's module off). No
--     question is asked about a surface where ours does not show.
--   * Pawn: Daylight UI itself draws Pawn's arrow in its bags while Pawn is loaded (DaylightUI_
--     Bags\Plugins.lua:272-284, corner top left, priority 1). Pawn is not installed here and
--     no switch of its own could be verified, so nothing of Pawn's is touched: with "ours"
--     both show (ours in its own corner).
--   * Forever Leveling BiS: All Rights Reserved and not installed here; no switch verified.
--     Nothing of it is touched: with "ours" both show.
--   * CheapUpgrades: known by its folder name only. Its files were not opened for this plugin
--     and none of its settings is read or written: with "ours" both show. It is listed for
--     tooltips only: Daylight UI's bags are not among the bag windows other addons of its kind
--     hook, by the owner's study of the overlap (cheapupgrades-in-essentials.md, section 4.3).
-- An addon that marks bag upgrades through Daylight UI's corner-widget call without being on
-- this list cannot be told from any other corner widget (the call takes a free name:
-- DaylightUI_Bags\Plugins.lua:172), so it is not detected.
--
-- The window follows the owner's Addon Skins choice window (DaylightAddonSkins\Choices.lua, All
-- Rights Reserved, the owner's own): same widgets, same wording of the switch (on = the other
-- addon keeps its own), same waiting for Daylight UI's first-login windows and for the other
-- Daylight plugins' guides (_G.DaylightGuides).
--
-- luacheck: read globals CreateFrame UIParent C_Timer GetTime InCombatLockdown UISpecialFrames C_AddOns

local _, ns = ...
if ns.off or not ns.ok then return end

local Overlap = {}
ns.Overlap = Overlap

local API, L = ns.API, ns.L

local SURFACES = { "bags", "tips" }
local SETTING = { bags = "yieldBags", tips = "yieldTips" }
local RIVALS = {
	{ addon = "Polestar", name = "Polestar", bags = "gear.bagArrows", tips = "gear.tooltip" },
	{ addon = "Pawn", name = "Pawn", bags = true, tips = true },
	{ addon = "ForeverLevelingBiS", name = "Forever Leveling BiS", bags = true, tips = true },
	{ addon = "CheapUpgrades", name = "CheapUpgrades", tips = true },
}
Overlap.RIVALS = RIVALS

local function Loaded(addon)
	local A = rawget(_G, "C_AddOns")
	if type(A) ~= "table" or type(A.IsAddOnLoaded) ~= "function" then return false end
	local ok, on = pcall(A.IsAddOnLoaded, addon)
	return ok and on == true
end
Overlap.Loaded = Loaded

-- Polestar's own Get and Set, or nil when they are not as read.
local function Polestar()
	local P = rawget(_G, "Polestar")
	if type(P) ~= "table" or type(P.Get) ~= "function" or type(P.Set) ~= "function" then return nil end
	return P
end

-- The other addon's switch for a surface: get(), set(value), and master() = whether the part
-- of the addon the switch belongs to is on at all; nil when it has none we may use.
-- Polestar: its gear advice has a switch of its own, "gear.enabled", above the two
-- (Gear.IsEnabled: Polestar\Gear\Gear.lua:119-121; asked first at Gear\Bags.lua:58 and
-- Gear\Tooltip.lua:155).
local function Switch(rival, surface)
	local path = rival[surface]
	if type(path) ~= "string" then return nil end
	if rival.addon == "Polestar" then
		local P = Polestar()
		if not P then return nil end
		-- (A value it can't give, nil, reads as on: what was always kept for it, true.)
		return function()
			local ok, v = pcall(P.Get, path)
			if ok and v ~= nil then return v end
			return true
		end, function(value) return (pcall(P.Set, path, value)) end, function()
			local ok, v = pcall(P.Get, "gear.enabled")
			return not (ok and v == false)
		end
	end
	return nil
end

-- Whether OUR side of a surface is really on screen: there is an overlap only then.
--   bags: Show Gear Advice and Bag Slots on, and Daylight UI's bags took our corner mark
--         (Marks.shim: the mark is drawn nowhere else);
--   tips: Show Gear Advice and Item Tooltips on, and Daylight UI's Tooltip module on (the row
--         is added through it).
function Overlap.Ours(surface)
	if ns.Get("enabled") == false then return false end
	if surface == "bags" then
		return ns.Get("bagMarks") ~= false and type(ns.Marks) == "table" and ns.Marks.shim == true
	end
	if ns.Get("tooltips") == false then return false end
	return not (type(ns.ModuleOff) == "function" and ns.ModuleOff("Tooltip"))
end

-- GloweyGearDB.overlap = { asked = { ["Addon:surface"] = true },
--                            hand = { [character GUID] = GloweyLib Handover's records } }
-- What was taken is kept PER CHARACTER (Handover.Use): Polestar's settings follow its own
-- profiles, and a value taken on one character's profile must be put back there, not on another's.
-- The taking and the giving back are GloweyLib's Handover.lua, keyed "Addon:surface"; a switch
-- already off is not taken (the player's own), one taken is given back only while still off.
-- (Before it, o.took[guid]["Addon:surface"] held the value: moved in once, see Migrate below.)
local ADDON = ns.ADDON or "GloweyGear"

local function State()
	local db = ns.DB()
	if type(db.overlap) ~= "table" then db.overlap = {} end
	local o = db.overlap
	if type(o.asked) ~= "table" then o.asked = {} end
	return o
end

ns.Handover.Use(ADDON, function()
	local guid = ns.Game.Guid()
	if not guid then return nil end
	local o = State()
	if type(o.hand) ~= "table" then o.hand = {} end
	if type(o.hand[guid]) ~= "table" then o.hand[guid] = {} end
	return o.hand[guid]
end)

-- Each switchable rival's switch, for Handover (read through Switch at the time of each call: the
-- addon may load later).
for _, rival in ipairs(RIVALS) do
	for _, surface in ipairs(SURFACES) do
		if type(rival[surface]) == "string" then
			ns.Handover.Define(ADDON, rival.addon .. ":" .. surface, {
				off = false,
				ready = function() return Loaded(rival.addon) and Switch(rival, surface) ~= nil end,
				get = function() return (Switch(rival, surface))() end,
				set = function(value)
					local _, set = Switch(rival, surface)
					if not set then return false end
					return set(value)
				end,
			})
		end
	end
end

-- This character's records from before Handover.lua (o.took[guid][id] = the value to give back,
-- true standing for a value that was not set): moved in as they were, each old field dropped only
-- once Handover holds it. Run before every Apply (a character's own, at its first Apply).
local function Migrate()
	local o = State()
	local guid = ns.Game.Guid()
	local old = guid and type(o.took) == "table" and o.took[guid]
	if type(old) ~= "table" then return end
	for id, was in pairs(old) do
		if ns.Handover.Adopt(ADDON, id, was) or ns.Handover.Taken(ADDON, id) then old[id] = nil end
	end
	if next(old) == nil then o.took[guid] = nil end
	if next(o.took) == nil then o.took = nil end
end
Overlap.Migrate = Migrate

local function Took(id) return (ns.Handover.Taken(ADDON, id)) end

-- THE STATES OF A SURFACE (design\stage2.md, section 5, has the table).
-- Another addon's feature there is one of:
--   "on"    it shows;
--   "ours"  it is off because WE switched it off (this character's `took` holds its value);
--   "off"   it is off by the player's own hand (its switch, or the addon's part as a whole):
--           then it is NO RIVAL: ours shows, nothing is asked, nothing of it is written;
--   "fixed" it has no switch we can read: taken to be showing whenever the addon is loaded.
-- A RIVAL is a loaded addon whose feature is "on", "ours" or "fixed", on a surface where ours
-- is on screen (Overlap.Ours). Ours stands down only when the player chose "theirs" AND a
-- rival's feature is really showing ("on" or "fixed"). So a surface never has neither.
-- Everything is worked out once and kept for a second (a bag asks for every slot it paints,
-- and the other addon's switches can change without a word to us); Overlap.Changed() forgets
-- it at once: at login, when an addon loads, when a setting of ours changes, after Apply.
local known, knownAt = {}, {}
function Overlap.Changed()
	known.bags, known.tips = nil, nil
end

-- Every listed addon that is loaded, with its feature's state on the surface.
local function Listed(surface)
	local now = ns.Game.Clock()
	local list = known[surface]
	if list and now - (knownAt[surface] or 0) < 1000 then return list end
	list = { rivals = {}, showing = false }
	Migrate()
	for _, rival in ipairs(RIVALS) do
		if rival[surface] and Loaded(rival.addon) then
			local get, _, master = Switch(rival, surface)
			local state = "fixed"
			if get then
				local id = rival.addon .. ":" .. surface
				if not master() then
					state = "off"
				elseif get() ~= false then
					state = "on"
				else
					state = Took(id) and "ours" or "off"
				end
			end
			local e = { addon = rival.addon, name = rival.name, can = get ~= nil, state = state }
			list[#list + 1] = e
			if state ~= "off" then list.rivals[#list.rivals + 1] = e end
			if state == "on" or state == "fixed" then list.showing = true end
		end
	end
	if not Overlap.Ours(surface) then list.rivals, list.showing = {}, false end
	known[surface], knownAt[surface] = list, now
	return list
end

-- The other addons that do the same on a surface where ours shows: { { addon, name, can, state } }.
function Overlap.Rivals(surface) return Listed(surface).rivals end

function Overlap.Yields(surface)
	if ns.Get(SETTING[surface]) ~= true then return false end
	return Listed(surface).showing
end

-- One line for /gear debug: each loaded addon's state, and what ours does.
function Overlap.Describe(surface)
	local list = Listed(surface)
	local parts = {}
	local o = State()
	local unasked = false
	for _, e in ipairs(list) do
		local words = (e.state == "on" and "%s's is on") or (e.state == "ours" and "%s's switched off by us")
			or (e.state == "off" and "%s's is off (by the player)") or "%s is loaded (no switch we can read)"
		parts[#parts + 1] = words:format(e.name)
		if e.state ~= "off" and not o.asked[e.addon .. ":" .. surface] then unasked = true end
	end
	local who = #parts > 0 and table.concat(parts, ", ") or "none"
	if not Overlap.Ours(surface) then return who .. "; ours is switched off here, so nothing is asked or taken" end
	if Overlap.Yields(surface) then return who .. "; you chose theirs: ours stands down" end
	if #list.rivals > 0 and unasked then return who .. "; not asked yet: both show" end
	return who .. "; ours shows"
end

-- Makes the other addons' switches follow. A switch is taken (turned off, its value kept)
-- only while its feature is a rival that shows, the question for it was answered "ours", and
-- ours is on screen on that surface. In every other case what this character took is put
-- back (never more than that: a feature the player switched off stays off). Never in a fight
-- (done when it ends: PLAYER_REGEN_ENABLED, listened to only while something waits for it).
local applySoon, askSoon = false, nil
local afterFight = CreateFrame("Frame")
afterFight:SetScript("OnEvent", function(self, event)
	pcall(self.UnregisterEvent, self, event)
	local apply, ask = applySoon, askSoon
	applySoon, askSoon = false, nil
	if apply then Overlap.Apply() end
	if ask then ask() end
end)
local function AfterFight() pcall(afterFight.RegisterEvent, afterFight, "PLAYER_REGEN_ENABLED") end
function Overlap.Apply()
	if InCombatLockdown() then
		if not applySoon then
			applySoon = true
			AfterFight()
		end
		return
	end
	-- (Nobody known yet: nothing of this character's can be read or kept.)
	if not ns.Game.Guid() then return end
	Migrate()
	local o = State()
	for _, surface in ipairs(SURFACES) do
		local ours = Overlap.Ours(surface) and ns.Get(SETTING[surface]) ~= true
		for _, rival in ipairs(RIVALS) do
			local get, master = nil, nil
			if rival[surface] and Loaded(rival.addon) then
				local g, _, m = Switch(rival, surface)
				get, master = g, m
			end
			if get then
				local id = rival.addon .. ":" .. surface
				if ours and o.asked[id] and master() then
					ns.Handover.Take(ADDON, id)
				else
					ns.Handover.Give(ADDON, id)
				end
			end
		end
	end
	Overlap.Changed()
end

function Overlap.Unasked()
	local o = State()
	local out = {}
	for _, surface in ipairs(SURFACES) do
		for _, rival in ipairs(Overlap.Rivals(surface)) do
			if not o.asked[rival.addon .. ":" .. surface] then
				out[#out + 1] = surface
				break
			end
		end
	end
	return out
end

-- The player's answer for a surface: theirs = true when the other addons keep it.
function Overlap.Choose(surface, theirs)
	local o = State()
	for _, rival in ipairs(Overlap.Rivals(surface)) do o.asked[rival.addon .. ":" .. surface] = true end
	if type(ns.SetSetting) == "function" and (ns.Get(SETTING[surface]) == true) ~= (theirs and true or false) then
		ns.SetSetting(SETTING[surface], theirs and true or false)
	end
	Overlap.Changed()
	Overlap.Apply()
end

-- Names said together: "Polestar", "Polestar and Pawn", "Pawn, Forever Leveling BiS and CheapUpgrades".
function Overlap.Names(list)
	local n = #list
	if n == 0 then return "" end
	if n == 1 then return list[1] end
	local head = {}
	for i = 1, n - 1 do head[i] = list[i] end
	return L["%s and %s"]:format(table.concat(head, ", "), list[n])
end

local function RivalNames(surface)
	local names = {}
	for _, rival in ipairs(Overlap.Rivals(surface)) do names[#names + 1] = rival.name or rival.addon end
	return names
end

-- The sentence under a row of the question window: what happens to each other addon's own, in
-- plain words (each addon named).
function Overlap.What(surface)
	local can, cannot = {}, {}
	for _, rival in ipairs(Overlap.Rivals(surface)) do
		if rival.can then can[#can + 1] = rival.name else cannot[#cannot + 1] = rival.name end
	end
	local parts = {}
	for _, name in ipairs(can) do
		parts[#parts + 1] = (surface == "bags"
			and L["%s's arrows stay off while Glowey's Gear does it; picking %s turns them back on."]
			or L["%s's tooltip line stays off while Glowey's Gear does it; picking %s turns it back on."]):format(name, name)
	end
	if #cannot > 0 then
		parts[#parts + 1] = (#cannot == 1
			and L["%s can't be turned off here: with Glowey's Gear, both show."]
			or L["%s can't be turned off here: with Glowey's Gear, all show."]):format(Overlap.Names(cannot))
	end
	return table.concat(parts, " ")
end

-- The options page's switch for a surface: its label and its one-line description, naming the
-- addons loaded there; nil when there are none (the switch is hidden then).
function Overlap.Label(surface)
	local names = RivalNames(surface)
	if #names == 0 then return nil end
	local who = Overlap.Names(names)
	local allCan = true
	for _, rival in ipairs(Overlap.Rivals(surface)) do allCan = allCan and rival.can == true end
	local label, on, off
	if surface == "bags" then
		label = #names == 1 and L["Use %s's Bag Marks"] or L["Use Bag Marks From %s"]
		on = #names == 1 and L["On: only %s's marks."] or L["On: only the marks from %s."]
		off = allCan and L["Off: only Glowey's Gear's marks."] or L["Off: Glowey's Gear marks them too."]
	else
		label = #names == 1 and L["Use %s's Tooltip Advice"] or L["Use Tooltip Advice From %s"]
		on = #names == 1 and L["On: only %s's lines."] or L["On: only the lines from %s."]
		off = allCan and L["Off: only Glowey's Gear's row."] or L["Off: Glowey's Gear adds its row too."]
	end
	return label:format(who), on:format(who) .. " " .. off
end

-- Writes the two switches' words into the options page's items (Core.lua's ns.YieldItems): Daylight
-- UI's options take only strings there, read as the page is built.
function Overlap.Relabel()
	local items = ns.YieldItems
	if type(items) ~= "table" then return end
	for surface, item in pairs(items) do
		local label, desc = Overlap.Label(surface)
		if label then item.label, item.desc = label, desc end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------------------------
local W, PAD, ROW = 520, 18, 58
local THEIRS_W = 84    -- the switch's right-hand name: the other addon(s), wrapping in this column
local LABEL = { bags = L["Upgrade Marks on Bags"], tips = L["Upgrade Advice on Tooltips"] }
local frame
local rows = {}
local GUIDE_KEY = "GloweyGearOverlap"
local DAYLIGHT_DIALOGS = { "DaylightUIInstaller", "DaylightUITour", "DaylightUITourAsk", "DaylightUIAsk",
	"DaylightUIQuestieChoice", "DaylightAddonSkinsChoices" }

local function SetBusy(on)
	local busy = rawget(_G, "DaylightGuides")
	if type(busy) ~= "table" then return end
	busy[GUIDE_KEY] = on and true or nil
end

local function DaylightBusy()
	for _, name in ipairs(DAYLIGHT_DIALOGS) do
		local f = rawget(_G, name)
		if type(f) == "table" and f.IsShown and f:IsShown() and (f:GetAlpha() or 0) > 0.05 then return true end
	end
	local busy = rawget(_G, "DaylightGuides")
	if type(busy) == "table" then
		for name, on in pairs(busy) do
			if on and name ~= GUIDE_KEY then return true end
		end
	end
	return false
end

-- (Host.Ink: painted again after a look change.)
local function Ink(fs, role)
	local H = ns.Host
	if type(H) == "table" and type(H.Ink) == "function" then return H.Ink(fs, role) end
	local ok, colors = pcall(API.Colors)
	local c = ok and type(colors) == "table" and colors[role]
	if type(c) == "table" then fs:SetTextColor(c[1], c[2], c[3]) end
end

local function Build()
	for _, name in ipairs({ "Skin", "Text", "Button", "Close", "Switch", "Colors" }) do
		if type(API[name]) ~= "function" then return nil end
	end
	local f = CreateFrame("Frame", "GloweyGearOverlap", UIParent)
	f:SetSize(W, 240)
	f:SetPoint("CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:Hide()
	-- (Host.Skin: dressed again after a look change.)
	local H = ns.Host
	if type(H) == "table" and type(H.Skin) == "function" then H.Skin(f, { window = true }) else API.Skin(f, { window = true }) end
	f:HookScript("OnShow", function() SetBusy(true) end)
	f:HookScript("OnHide", function() SetBusy(false) end)
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "GloweyGearOverlap") end

	f.title = API.Text(f, "title", "LEFT")
	f.title:SetPoint("TOPLEFT", PAD, -PAD)
	f.title:SetText("Glowey's Gear")
	Ink(f.title, "VALUE")

	f.sub = API.Text(f, "body", "LEFT")
	f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)
	f.sub:SetWidth(W - PAD * 2)
	-- (Its words, naming the addons, are set in Overlap.Show.)
	Ink(f.sub, "TEXT")

	local close = API.Close(f, function() f:Hide() end)
	close:SetPoint("TOPRIGHT", -10, -10)

	-- Each row: the place, what happens to the other addon's own under it, and on the right a
	-- switch with a name on each side: "Glowey's Gear [switch] Polestar". On picks the right-hand
	-- name; the side picked is in the bright ink, the other dim.
	for i, surface in ipairs(SURFACES) do
		local r = CreateFrame("Frame", nil, f)
		r:SetHeight(ROW)
		r:EnableMouse(true)
		r.surface = surface
		r.name = API.Text(r, "body", "LEFT")
		r.name:SetPoint("TOPLEFT", 4, -6)
		r.name:SetText(LABEL[surface])
		r.what = API.Text(r, "small", "LEFT")
		r.what:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
		r.what:SetWordWrap(true)
		r.theirs = API.Text(r, "small", "LEFT")
		r.theirs:SetWidth(THEIRS_W)
		r.theirs:SetWordWrap(true)
		r.theirs:SetPoint("RIGHT", r, "RIGHT", -4, 0)
		r.switch = API.Switch(r)
		r.switch:SetPoint("RIGHT", r.theirs, "LEFT", -8, 0)
		r.ours = API.Text(r, "small", "RIGHT")
		r.ours:SetText("Glowey's Gear")
		r.ours:SetPoint("RIGHT", r.switch, "LEFT", -8, 0)
		function r.Sides()
			local on = r.switch.on == true
			Ink(r.ours, on and "OFF" or "VALUE")
			Ink(r.theirs, on and "VALUE" or "OFF")
		end
		r.switch:SetScript("OnClick", function(self)
			self.SetOn(not self.on)
			r.Sides()
		end)
		r:SetScript("OnMouseUp", function(self, button) if button == "LeftButton" then self.switch:Click() end end)
		rows[i] = r
	end

	local apply = API.Button(f, L["Apply"], 26)
	apply:SetSize(150, 26)
	apply:SetPoint("BOTTOMLEFT", PAD, PAD)
	if type(API.MainButton) == "function" then pcall(API.MainButton, apply, true) end
	apply:SetScript("OnClick", function()
		for _, r in ipairs(rows) do
			if r:IsShown() then Overlap.Choose(r.surface, r.switch.on == true) end
		end
		f:Hide()
	end)
	f.apply = apply
	local later = API.Button(f, L["Ask Me Later"], 26)
	later:SetSize(150, 26)
	later:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	later:SetScript("OnClick", function() f:Hide() end)

	-- A controller: the two switches and the two buttons are D-pad stops, B closes.
	local P = type(ns.Pad) == "table" and ns.Pad or nil
	if P and type(P.Popup) == "function" then P.Popup(f, function() f:Hide() end) end
	return f
end

-- all = true: every surface with a rival (as chosen now); otherwise only what was not asked yet.
function Overlap.Show(all)
	if InCombatLockdown() then return false end
	local want = {}
	for _, surface in ipairs(all and SURFACES or Overlap.Unasked()) do
		if #Overlap.Rivals(surface) > 0 then want[surface] = true end
	end
	if not next(want) then return false end
	frame = frame or Build()
	if not frame then return false end
	-- Named, never "the other addon": every rival loaded for the places shown.
	local names, seen = {}, {}
	for _, surface in ipairs(SURFACES) do
		if want[surface] then
			for _, rival in ipairs(Overlap.Rivals(surface)) do
				local n = rival.name or rival.addon
				if n and not seen[n] then seen[n] = true; names[#names + 1] = n end
			end
		end
	end
	-- (The addon named first, then what to do and where to change it later.)
	local who = (#names == 1 and L["%s also points out gear upgrades."] or L["%s also point out gear upgrades."]):format(Overlap.Names(names))
	frame.sub:SetText(who .. " " .. (ns.standalone
		and L["Pick the addon for each place. Change it later in /glowey, Gear, Overlaps With Other Addons."]
		or L["Pick the addon for each place. Change it later on the Gear Advice page, Overlaps With Other Addons."]))
	local y = PAD + (frame.title:GetStringHeight() or 20) + 8 + (frame.sub:GetStringHeight() or 40) + 14
	for _, r in ipairs(rows) do
		if want[r.surface] then
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
			r:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
			Ink(r.name, "VALUE")
			r.theirs:SetText(Overlap.Names(RivalNames(r.surface)))
			-- (The sentence takes what the switch and its two names leave.)
			local side = math.ceil(r.ours:GetStringWidth() or 80) + 8 + math.ceil(r.switch:GetWidth() or 40) + 8 + THEIRS_W + 4
			r.what:SetWidth(math.max(160, W - PAD * 2 - side - 16))
			r.what:SetText(Overlap.What(r.surface))
			Ink(r.what, "TEXT")
			r.switch.SetOn(ns.Get(SETTING[r.surface]) == true)
			r.Sides()
			local textH = 6 + (r.name:GetStringHeight() or 14) + 3 + (r.what:GetStringHeight() or 12) + 10
			r:SetHeight(math.max(ROW, textH, (r.theirs:GetStringHeight() or 12) + 16))
			r:Show()
			y = y + r:GetHeight()
		else
			r:Hide()
		end
	end
	frame:SetHeight(y + 58 + 4)
	frame:Show()
	local P = type(ns.Pad) == "table" and ns.Pad or nil
	if P and type(P.On) == "function" and P.On() and type(P.Settle) == "function" then P.Settle(frame.apply) end
	return true
end

-- At login: the other addons' switches follow the settings; then the question, once the
-- screen is free (Daylight UI's own first-login windows and the other Daylight plugins'
-- guides go first, and the screen must have been free for a moment). A fight is waited out on
-- its end (PLAYER_REGEN_ENABLED), Daylight UI's setup guide on its SetupClosed; the plugins'
-- guides have no event, so those are looked at again a few times (LOOKS, a minute in all),
-- then the question waits for the next login.
local FIRST, AGAIN, QUIET, LOOKS = 8, 3, 6, 20
if ns.me and type(ns.me.On) == "function" then
	ns.me.On("Login", function()
		-- (Twice: some addons read their settings a little after login, and Daylight UI's bags
		-- take our mark at login too.)
		C_Timer.After(1, function() Overlap.Changed() Overlap.Apply() Overlap.Relabel() end)
		C_Timer.After(6, function() Overlap.Changed() Overlap.Apply() Overlap.Relabel() end)
		Overlap.loggedIn = true
		-- (The waiting has an end: after LOOKS looks it is asked at the next login instead, or
		-- when Daylight UI's setup guide closes; no timer runs for the whole session.)
		local waited, freeSince, looks = nil, nil, 0
		local ask
		local function later()
			looks = looks + 1
			if looks < LOOKS then C_Timer.After(AGAIN, ask) end
		end
		function ask()
			if frame and frame:IsShown() then return end
			Overlap.Changed()
			if #Overlap.Unasked() == 0 then return end
			if InCombatLockdown() then
				waited, freeSince = true, nil
				askSoon = ask
				return AfterFight()
			end
			if DaylightBusy() then
				waited, freeSince = true, nil
				return later()
			end
			if waited then
				local now = GetTime()
				freeSince = freeSince or now
				if now - freeSince < QUIET then return later() end
			end
			Overlap.Show(false)
		end
		C_Timer.After(FIRST, ask)
		-- (Daylight UI's setup guide closed: a fresh few looks.)
		if type(ns.me.On) == "function" then
			pcall(ns.me.On, "SetupClosed", function()
				if looks < LOOKS then return end   -- (the looks still going will see it)
				looks = 0
				C_Timer.After(AGAIN, ask)
			end)
		end
	end)
end

-- A change on the options page is an answer too; any setting of ours can change where ours
-- shows, so the switches are looked at again.
ns.On("Setting", function(path)
	Overlap.Changed()
	local surface = (path == "yieldBags" and "bags") or (path == "yieldTips" and "tips") or nil
	if surface then
		local o = State()
		for _, rival in ipairs(Overlap.Rivals(surface)) do o.asked[rival.addon .. ":" .. surface] = true end
	end
	Overlap.Apply()
	Overlap.Relabel()
end)

-- An addon loaded later (load on demand): who is there is worked out again, and the options
-- page's switches name it (Daylight UI shows the new words on a page not built yet).
local watcher = CreateFrame("Frame")
pcall(watcher.RegisterEvent, watcher, "ADDON_LOADED")
watcher:SetScript("OnEvent", function()
	Overlap.Changed()
	if Overlap.loggedIn then pcall(Overlap.Relabel) end
end)
