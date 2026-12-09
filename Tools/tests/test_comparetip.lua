-- CompareTip.lua on stand-ins for the game's tooltips: hovering an upgrade shows the piece it
-- replaces beside the item's tooltip, headed "Equipped" when it is worn and "In Bags" when
-- it is carried, with the game's stat-change lines; nothing for an empty slot; it goes with the
-- item's tooltip.
-- With Daylight UI loaded it is in the game's own ShoppingTooltip1 (or 2, beside the game's own
-- comparison of a different piece), and nothing while the game's shows the same piece; without
-- Daylight UI it is our own GloweyGearCompareTip, which steps aside (alpha 0) instead. Its side:
-- away from the game's comparison, else away from the window (main.gloweySide), else room.
-- (The stand-ins follow Blizzard_GameTooltip/Mainline/GameTooltip.xml:109-146 for the template's
-- CompareHeader, TooltipComparisonManager.lua:31-45 / :148-176 for Clear and RefreshItems,
-- TooltipComparisonDocumentation.lua:24-40 for the delta, and TooltipDataHandler.lua:141-150 /
-- TooltipDataRules.lua:168-175 for the order: an item tooltip's fill runs the game's own
-- FinalizeItemTooltip (which compares or clears) and then every addon's post-call.)
-- Nothing may hooksecurefunc the game's manager (the owner's decision of 2026-12-08): every call
-- to it is kept, and it wraps nothing.
-- luacheck: ignore 111 112 113 121 122 212
setmetatable(_G, nil)

local function read(rel)
	local handle = assert(io.open(ADDON_ROOT .. "/" .. rel, "r"))
	local source = handle:read("*a")
	handle:close()
	return source
end

-- The game's post-calls (TooltipDataProcessor.AddTooltipPostCall) and its item type.
local posts = {}
Enum = { TooltipDataType = { Item = 0 } }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) posts[#posts + 1] = { kind = kind, fn = fn } end }
local function post(tooltip)
	for _, p in ipairs(posts) do if p.kind == 0 then p.fn(tooltip, { type = 0 }) end end
end
local secureHooks = {}
function hooksecurefunc(_, key) secureHooks[#secureHooks + 1] = tostring(key) end
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function nextFrame()
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do fn() end
end
geterrorhandler = function() return function(err) error(err, 0) end end

-- A frame or tooltip: points, shown state, lines; the template's CompareHeader when asked for.
local function frame(template)
	local f = { shown = false, points = {}, lines = {}, scripts = {}, left = 0, right = 0 }
	function f:Show() self.shown = true end
	function f:Hide() self.shown = false end
	function f:IsShown() return self.shown end
	function f:SetShown(on) self.shown = on and true or false end
	function f:SetFrameStrata() end
	function f:SetClampedToScreen() end
	function f:SetAlpha(a) self.alpha = a end
	function f:GetItem() return self.link and "Name" or nil, self.link end
	function f:SetScript(name, fn) self.scripts[name] = fn end
	function f:HookScript(name, fn) self.hooks = self.hooks or {}; self.hooks[name] = fn end
	function f:SetOwner(owner) self.owner = owner end
	function f:GetOwner() return self.owner end
	function f:ClearAllPoints() self.points = {} end
	function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
	function f:GetLeft() return self.left end
	function f:GetRight() return self.right end
	function f:GetEffectiveScale() return 1 end
	function f:AddLine(text) self.lines[#self.lines + 1] = text end
	function f:SetHyperlink(link)
		self.lines = { "tip of " .. link }
		self.link = link
		self.fills = (self.fills or 0) + 1
		if self.CompareHeader then self.CompareHeader:Hide() end   -- (OnTooltipCleared)
		post(self)   -- (an item filled: the addons' post-calls)
	end
	if template == "ShoppingTooltipTemplate" then
		local h = { shown = false }
		function h:Show() self.shown = true end
		function h:Hide() self.shown = false end
		function h:SetWidth(w) self.width = w end
		h.Label = { SetText = function(self, t) self.text = t end, GetWidth = function() return 70 end }
		f.CompareHeader = h
	end
	return f
end

local made = {}
CreateFrame = function(kind, name, parent, template)
	local f = frame(template)
	f.kind, f.name, f.template = kind, name, template
	made[#made + 1] = f
	return f
end
UIParent = frame()
function UIParent:GetEffectiveScale() return 1 end
GetScreenWidth = function() return 1920 end
EQUIPPED = "Equipped"
ITEM_DELTA_DESCRIPTION = "If you replace this item, the following stat changes will occur:"
local asked
C_TooltipComparison = { GetItemComparisonDelta = function(new, old)
	asked = { new.hyperlink, old.hyperlink }
	return { "+12 Stamina", "-3 Agility" }
end }
local row = frame()
local main = frame()
main.shown, main.left, main.right, main.owner = true, 600, 900, row
ShoppingTooltip1, ShoppingTooltip2 = frame("ShoppingTooltipTemplate"), frame("ShoppingTooltipTemplate")
local S1, S2 = ShoppingTooltip1, ShoppingTooltip2
main.shoppingTooltips = { S1, S2 }

-- The game's comparison manager: RefreshItems fills the shopping tooltips again where they stand
-- (compareInfo.item is the piece shown, by guid when worn); Clear hides both, only when it was
-- comparing for that tooltip.
TooltipComparisonManager = { RefreshItems = function() end, CompareItem = function() end }
function TooltipComparisonManager:Clear(tooltip)
	if self.tooltip and (self.tooltip == tooltip or not tooltip) then
		self.compareInfo = nil
		for _, s in ipairs(self.tooltip.shoppingTooltips) do s:Hide() end
		self.tooltip = nil
	end
end
local M = TooltipComparisonManager
function hooksecurefunc(t, key, fn)
	local orig = t[key]
	t[key] = function(...) local r = orig(...) fn(...) return r end
end
C_Item = { GetItemLinkByGUID = function(guid) return guid == "Item-worn-boots" and "item:100" or nil end }
local worn = { [5] = "item:100" }
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }),
	Game = { WornLink = function(slot) return worn[slot] end },
	Stats = { Key = function(link) return link end } }
assert(loadstring(read("CompareTip.lua"), "@CompareTip.lua"))("GloweyGear", ns)
local Tip = ns.CompareTip
local tip

local function side(f) f = f or tip; return f.points[1] and f.points[1][1] end
-- The item's tooltip filled with Shift held: the game's FinalizeItemTooltip compares (RefreshItems
-- fills its comparison: `link` in S1, on the right of main), then the addons' post-calls run.
local function gameShows(link, info, both)
	M.tooltip, M.compareInfo = main, info or { item = { hyperlink = link } }
	S1:SetOwner(main); S2:SetOwner(main)
	S1:SetHyperlink(link); S1.shown, S1.left = true, 900
	S2.shown = both and true or false
	if both then S2:SetHyperlink(both); S2.left = 1200 end
	post(main)
end
-- Filled again, Shift still held (the next row): compared again where it stands, then post-calls.
local function compareAgain()
	post(main)
end
-- Filled without Shift: FinalizeItemTooltip clears (Clear), then the post-calls.
local function gameGoes()
	M:Clear(main)
	post(main)
end

-- ---------------------------------------------------------------------------------------------
-- Without Daylight UI: our own tooltip
-- ---------------------------------------------------------------------------------------------

T.case("without Daylight UI: our own tooltip beside the item, Equipped, the game's stat changes", function()
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	tip = made[1]
	T.check(tip ~= nil and tip.template == "ShoppingTooltipTemplate", "our own tooltip, of the game's comparison template")
	T.eq(tip.name, "GloweyGearCompareTip", "named ours")
	T.check(tip:IsShown(), "shown")
	T.check(not S1:IsShown() and S1.link == nil, "the game's ShoppingTooltip1 left alone")
	T.eq(tip.link, "item:100", "the piece it replaces")
	T.eq(tip.CompareHeader.Label.text, "Equipped", "headed Equipped: it is worn")
	T.check(tip.CompareHeader.shown, "the header shows (set after the item, which clears it)")
	T.eq(tip.CompareHeader.width, 100, "as wide as the game makes it: label + 30")
	T.eq(asked[1] .. ">" .. asked[2], "item:200>item:100", "the delta asked from the new item to the old")
	T.eq(tip.lines[#tip.lines], "-3 Agility", "the stat changes listed")
	T.eq(tip.lines[3], ITEM_DELTA_DESCRIPTION, "under the game's own words")
	T.eq(side(), "TOPLEFT", "on the right of the item's tooltip: more room there (1020 > 600)")
end)

T.case("a piece in the bags is headed In Bags", function()
	Tip.Show(main, { link = "item:201", replaces = { link = "item:300" } })
	T.eq(tip.CompareHeader.Label.text, "In Bags", "carried")
end)

T.case("the side: room, away from the window, away from the game's own comparison", function()
	main.left, main.right = 1300, 1600
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	T.eq(side(), "TOPRIGHT", "on the left: no room on the right")
	main.left, main.right = 600, 900
	main.gloweySide, main.gloweyPlaced = "left", { owner = row }
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	T.eq(side(), "TOPRIGHT", "the item's tooltip stands left of the window (Host.PlaceTip): ours further left")
	main.gloweyPlaced = { owner = frame() }
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	T.eq(side(), "TOPLEFT", "that side was another owner's: room again")
	main.gloweySide, main.gloweyPlaced = nil, nil
	gameShows("item:999")
	T.eq(side(), "TOPRIGHT", "the game's comparison took the right: ours goes left (its RefreshItems, at once)")
	T.eq(tip.alpha, 1, "a different piece: ours shows")
	gameGoes()
	T.eq(side(), "TOPLEFT", "back on the right once it's gone (its Clear, at once)")
	T.check(tip.scripts.OnUpdate == nil, "no OnUpdate on our tooltip")
end)

T.case("without Daylight UI, the game's shows the same piece: ours steps aside until it goes", function()
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	T.eq(tip.alpha, 1, "alone: ours shows")
	gameShows("item:100")
	T.eq(tip.alpha, 0, "the game's shows the same boots: ours is out of sight")
	T.check(tip:IsShown(), "but kept, to come back")
	gameGoes()
	T.eq(tip.alpha, 1, "the game's gone (Shift let go): ours is back")
end)

T.case("Shift held, item to item: the game fills its comparison again without hiding it", function()
	gameShows("item:5", { item = { guid = "Item-other" } })
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	T.eq(tip.alpha, 1, "a different piece: ours shows")
	-- Next row, Shift still held: no OnShow, only RefreshItems with the worn boots.
	M.compareInfo = { item = { guid = "Item-worn-boots" } }
	compareAgain()
	T.eq(tip.alpha, 0, "the game's now shows the same boots (by guid): ours steps aside")
	M.compareInfo = { item = { hyperlink = "item:7" }, additionalItems = { { hyperlink = "item:100" } } }
	compareAgain()
	T.eq(tip.alpha, 0, "the same piece as the game's second one")
	M.compareInfo = { item = { hyperlink = "item:7" } }
	S1.link = "item:7"
	compareAgain()
	T.eq(tip.alpha, 1, "and back when it isn't")
	gameGoes()
end)

T.case("nothing to compare: hidden; gone with the item's tooltip", function()
	Tip.Show(main, { link = "item:200", empty = true })
	T.check(not tip:IsShown(), "an empty slot: no comparison")
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	main.shown = false
	main.hooks.OnHide(main)
	T.check(not tip:IsShown(), "hidden when the item's tooltip is")
	main.shown = true
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	Tip.Hide()
	T.check(not tip:IsShown(), "Hide")
end)

-- ---------------------------------------------------------------------------------------------
-- With Daylight UI: the game's own ShoppingTooltip1 / 2 (Daylight UI's Rich card dresses them)
-- ---------------------------------------------------------------------------------------------

DaylightUI = { API = {} }

T.case("with Daylight UI: ours fills ShoppingTooltip1 when the game's comparison is not up", function()
	S1.shown, S2.shown, S1.link, S2.link = false, false, nil, nil
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	T.check(S1:IsShown(), "ShoppingTooltip1 shows")
	T.eq(S1.owner, main, "owned by the item's tooltip")
	T.eq(S1.link, "item:100", "the piece it replaces")
	T.eq(S1.CompareHeader.Label.text, "Equipped", "headed Equipped")
	T.check(S1.CompareHeader.shown, "the header shows (set after the fill)")
	T.eq(S1.lines[3], ITEM_DELTA_DESCRIPTION, "the game's words")
	T.eq(S1.lines[#S1.lines], "-3 Agility", "and the stat changes")
	T.check(not S2:IsShown(), "ShoppingTooltip2 left alone")
	T.check(not tip:IsShown(), "our own tooltip not used")
	T.eq(side(S1), "TOPLEFT", "on the side with room")
	main.gloweySide, main.gloweyPlaced = "left", { owner = row }
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	T.eq(side(S1), "TOPRIGHT", "away from the window (left of a tooltip that stands left of it)")
	main.gloweySide, main.gloweyPlaced = nil, nil
	local fills = S1.fills
	Tip.Place(main)
	Tip.Place(main)
	T.eq(S1.fills, fills, "the row's UpdateTooltip only places it: no fill")
	-- The item's tooltip filled again without Shift: the game's Clear runs, as a no-op.
	gameGoes()
	T.eq(S1.fills, fills, "the game's Clear with nothing of its own up changes nothing")
	T.check(S1:IsShown(), "ours stays")
end)

T.case("with Daylight UI, the game's comparison shows the same piece: nothing of ours", function()
	S1.shown = false
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	local before = S1.fills
	gameShows("item:100")
	T.eq(S1.link, "item:100", "ShoppingTooltip1 is the game's")
	T.eq(S1.fills, before + 1, "filled once, by the game, not again by us")
	T.check(not S2:IsShown(), "no second copy in ShoppingTooltip2")
	T.check(not tip:IsShown(), "nor in our own")
	-- Moving to the next row with Shift held: Show again, the game's still up with the same piece.
	Tip.Show(main, { link = "item:201", replaces = { link = "item:100" } })
	T.check(not S2:IsShown() and S1.fills == before + 1, "still nothing of ours")
	gameGoes()
	T.check(S1:IsShown() and S1.owner == main, "Shift let go: ours back in ShoppingTooltip1, in the same frame")
	T.eq(S1.CompareHeader.Label.text, "Equipped", "with its header")
	T.eq(S1.lines[#S1.lines], "-3 Agility", "and its stat changes")
end)

T.case("with Daylight UI, the game's comparison shows a different piece: ours in ShoppingTooltip2", function()
	S1.shown, S2.shown = false, false
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	gameShows("item:999")
	T.eq(S1.link, "item:999", "ShoppingTooltip1 stays the game's")
	T.check(S2:IsShown(), "ours in ShoppingTooltip2")
	T.eq(S2.link, "item:100", "with our piece")
	T.eq(S2.CompareHeader.Label.text, "Equipped", "headed")
	T.eq(side(S2), "TOPRIGHT", "on the other side: the game's took the right")
	T.check(not tip:IsShown(), "our own tooltip not used")
	-- Item to item with Shift held: the game fills its own again; ours is filled again at once.
	S2.shown = false   -- (AnchorShoppingTooltips(primary, false) hides the second)
	compareAgain()
	T.check(S2:IsShown() and S2.link == "item:100", "ours back in ShoppingTooltip2 in the same frame")
	-- Its CycleItem (a key): it fills its comparison again with no fill of the item's tooltip; here
	-- its second tooltip now shows our piece: ours steps out a frame later, the game's stays
	M.compareInfo = { item = { hyperlink = "item:999" }, additionalItems = { { hyperlink = "item:100" } } }
	S2:SetHyperlink("item:100")
	S2.shown, S2.left = true, 1200
	local gameFills = S2.fills
	nextFrame()
	T.check(S2:IsShown() and S2.link == "item:100", "the game's own second tooltip stays")
	T.eq(S2.fills, gameFills, "not filled again by us")
	T.check(not tip:IsShown(), "and ours is not shown twice")
	-- cycled back to one piece, not ours: ours back in ShoppingTooltip2 a frame later
	M.compareInfo = { item = { hyperlink = "item:999" } }
	S1:SetHyperlink("item:999")
	S2.shown = false
	nextFrame()
	T.check(S2:IsShown() and S2.link == "item:100" and S2.owner == main, "ours back in ShoppingTooltip2")
	-- The game takes both (two rings), neither ours: our own tooltip, on the other side.
	gameShows("item:998", nil, "item:997")
	T.eq(S2.link, "item:997", "ShoppingTooltip2 is the game's now")
	T.check(tip:IsShown(), "ours on our own tooltip")
	T.eq(tip.link, "item:100", "with our piece")
	T.eq(side(), "TOPRIGHT", "away from the game's")
	gameGoes()
	T.check(not tip:IsShown(), "the game's gone: our own tooltip goes")
	T.check(S1:IsShown() and S1.link == "item:100", "and ours is back in ShoppingTooltip1")
end)

T.case("with Daylight UI: Hide takes ours away, never the game's; another owner hides ours", function()
	S1.shown, S2.shown = false, false
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	Tip.Hide()
	T.check(not S1:IsShown(), "ours gone from ShoppingTooltip1")
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	gameShows("item:100")
	Tip.Hide()
	T.check(S1:IsShown(), "the game's own comparison stays")
	gameGoes()
	T.check(not S1:IsShown(), "and nothing of ours comes back after Hide")
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	main.owner = frame()   -- (the tooltip now a bag slot's)
	gameShows("item:5")
	T.check(not S2:IsShown(), "the item's tooltip is another owner's now: ours doesn't come back")
	gameGoes()
	T.check(not S1:IsShown(), "nor after the game's goes")
	main.owner = row
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	main.shown = false
	main.hooks.OnHide(main)
	T.check(not S1:IsShown(), "gone with the item's tooltip")
	main.shown = true
end)

T.case("a tooltip with no shoppingTooltips: our own, even with Daylight UI", function()
	local bare = frame()
	bare.shown, bare.left, bare.right, bare.owner = true, 600, 900, row
	S1.shown = false
	Tip.Show(bare, { link = "item:200", replaces = { link = "item:100" } })
	T.check(tip:IsShown() and tip.link == "item:100", "our own tooltip")
	T.check(not S1:IsShown(), "the game's left alone")
	Tip.Hide()
	DaylightUI = nil
	C_TooltipComparison = nil
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	T.check(tip:IsShown(), "without the game's delta call: still the piece")
	T.eq(tip.lines[#tip.lines], "tip of item:100", "just the piece")
	Tip.Hide()
end)

T.case("secret edges (a secret-anchored tooltip on this client): no error, the default side", function()
	-- (A secret number can't be compared or used in sums: a table stands in, so any of that errors.)
	local SECRET = {}
	issecretvalue = function(v) return v == SECRET end
	main.left, main.right = SECRET, SECRET
	main.gloweySide, main.gloweyPlaced = nil, nil
	Tip.Show(main, { link = "item:200", replaces = { link = "item:100" } })
	T.eq(side(), "TOPLEFT", "the item's edges unreadable: on the right, the default")
	main.left, main.right = 600, 900
	gameShows("item:999")
	S1.left = SECRET
	Tip.Place(main)
	T.check(true, "the game's comparison with a secret edge: no error")
	gameGoes()
	S1.left = 900
	Tip.Hide()
	issecretvalue = nil
end)

T.case("no hook on the game's comparison manager (the owner's decision of 2026-12-08)", function()
	T.eq(#secureHooks, 0, "no hooksecurefunc: " .. table.concat(secureHooks, ","))
	T.eq(#posts, 1, "one post-call, on item tooltips")
end)

return T.done()
