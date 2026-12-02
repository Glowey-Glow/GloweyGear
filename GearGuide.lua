-- Glowey's Gear's welcome, what's new and tour (the engine: Guide.lua, the file shared by
-- Glowey's Daylight UI plugins). Loaded before Core.lua, so the options page can show the Help
-- card (Retake Tour, What's New); everything of Core.lua's and Window.lua's is looked up when
-- it is needed.
--
-- The tour is five cards of words: what the plugin does, where the list opens, the tooltip row,
-- the bag mark, and where the numbers come from (and that they can be wrong). The second card
-- opens the Upgrades for Sale window and lights it when Window.lua is there; the others have
-- nothing on screen to point at (a tooltip and a bag slot only exist while the player makes
-- them), so their cards sit in the middle. On a controller the cards, the welcome and What's
-- New take the D-pad through Guide.lua's own ns.Pad.
-- Each card's one thing to do or remember is its `key` (Guide.lua draws it as a band under the
-- words, in the bright ink); the words above it don't say it again.

local _, ns = ...
local Guide = ns.Guide
if not Guide then return end
local L = ns.L
local Pop = Guide.Pop

-- What the welcome lists; the first version's "what's new" is the same three lines.
local WINDOW = L["Upgrades for Sale: each slot's best Auction House upgrade per gold. /gear opens it."]
local TOOLTIP = L["Item tooltips: how much better than the equipped item, or the level to wear it."]
local BAGS = L["A green plus on bag and bank upgrades."]

-- What changed, newest first: shown once after an update ("What's New" in the options shows
-- them again). The first version's notes only ever show from that button: a new player gets
-- the welcome, which marks them as read.
local NEWS = {
	{ version = "1.4.0", lines = {
		L["Gear Advisor: a character window tab showing why each upgrade is one, stat by stat, with the spec's weights and points per gold."],
	} },
	{ version = "1.2.0", lines = {
		L["Comparison tooltips: hover a row in Upgrades for Sale to see the piece it replaces and the stat changes."],
		L["Full scans from AuctionMaster, AHDB, Auctioneer and ForeverForge Auction fill the list; Gear's own scan works beside Auctionator, TSM and Oribos Exchange."],
	} },
	{ version = "1.1.0", lines = {
		L["Custom stat weights: a box per stat on the Stat Weights page. The rest follow Glowey's recommendation; Revert restores it."],
		L["Works without Daylight UI: settings in /glowey. In Blizzard Style, Upgrades for Sale docks beside the Auction House."],
	} },
	{ version = "1.0.0", lines = {
		WINDOW,
		TOOLTIP,
		BAGS,
		L["Stat weights for every class and talent tree, with leveling values."],
		L["Quest rewards: a chat line names the best one."],
	} },
}

Guide.Setup({
	name = "Glowey's Gear",
	db = function() return _G.GloweyGearDB end,
	-- (The guide ships with the first version: nobody had the plugin before it.)
	existing = function() return false end,
	intro = L["Glowey's Gear scores gear for the spec and names upgrades over the equipped and bag gear."],
	heading = L["What It Adds:"],
	takes = function()
		return {
			WINDOW,
			TOOLTIP,
			BAGS,
			ns.standalone and L["Stat weights are a starting point and can be wrong. Set the spec in /glowey, Gear."]
				or L["Stat weights are a starting point and can be wrong. Set the spec in Daylight UI's options: Plugins > Gear."],
		}
	end,
	tour = "gear",
	news = NEWS,
	decline = { label = L["Okay"], fn = function() end },
})

-- The Upgrades for Sale window, when Window.lua is loaded and says where its frame is
-- (ARCHITECTURE.md 7.2: ns.Window.Open / Close; the frame under whichever name it is kept).
local opened = false
local function Window() return type(ns.Window) == "table" and ns.Window or nil end
local function WindowFrame()
	local W = Window()
	local f = W and (W.frame or W.window) or nil
	if type(f) == "table" and type(f.IsShown) == "function" then return f end
	return nil
end
local function CloseWindow()
	if not opened then return end
	opened = false
	local W = Window()
	if W and type(W.Close) == "function" then pcall(W.Close) end
end

Guide.AddTour("gear", {
	finished = CloseWindow,
	steps = {
	{ title = "Glowey's Gear",
	  text = L["Each item's score: its stats times the spec's stat weights."],
	  key = L["Upgrade: beats the best item for that slot, equipped or in bags."] },
	{ title = L["Upgrades for Sale"],
	  text = function()
		return string.format(L["%s opens this list: each slot's best Auction House upgrade. %s explains a row; %s finds it."],
			Pop("/gear"), Pop(L["Why?"]), Pop(L["Search"]))
	  end,
	  key = function()
		if ns.standalone then return L["Press Scan the Auction House at the Auction House to fill it."] end
		return L["Fills after a full scan in Daylight UI's Auction House."]
	  end,
	  -- (Shown for the card only when it was closed: a window the player had open stays open.)
	  enter = function()
		local W, f = Window(), WindowFrame()
		if W and f and not f:IsShown() and type(W.Open) == "function" then
			opened = pcall(W.Open)
		end
	  end,
	  leave = CloseWindow,
	  part = function()
		local f = WindowFrame()
		if f and f:IsShown() then return f end
	  end },
	{ title = L["Item Tooltips"],
	  text = L["A row says how much better than the equipped item, or the level to wear it. Gear the class can't wear gets none."],
	  key = L["Point at any gear to see it."] },
	{ title = L["Bag Slots"],
	  text = function()
		return string.format(L["%s in the options moves the mark."], Pop(L["Bag Corner"]))
	  end,
	  key = L["Green plus on a bag or bank slot: an upgrade. Equip it."] },
	{ title = L["Quest Rewards"],
	  text = L["Reward choices: the best one is named in chat and on its tooltip."],
	  key = L["Pick the named reward: the biggest upgrade."] },
	{ title = L["Custom Stat Weights"],
	  text = function()
		return string.format(L["%s in the options: a box per stat the spec uses. Unchanged ones follow Glowey's recommendation."],
			Pop(L["Stat Weights"]))
	  end,
	  key = function() return L["%s puts a spec's weights back to Glowey's."]:format(L["Revert This Spec"]) end },
	{ title = L["About the Numbers"],
	  text = function()
		return string.format(L["Stat weights are a starting point and can be wrong. %s in the options replays this tour."],
			Pop(L["Retake Tour"]))
	  end,
	  key = function()
		if ns.standalone then return L["Check the spec in %s, Gear."]:format("/glowey") end
		return L["Check the spec in Daylight UI's options: %s."]:format(L["Plugins > Gear"])
	  end },
} })
