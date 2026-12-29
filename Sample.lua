-- Glowey's Gear: the tours' sample (owner, 2026-12-29: a tour shows what it explains to every player, with no
-- Auction House list, no upgrades, a low level or a class without weights).
--
--   Sample.Ask()        asks the game for the sample's items ahead of its cards (a tour's start)
--   Sample.On()         Upgrades for Sale and the Gear Advisor show the sample from now on
--   Sample.Off()        and what they really hold again; no wait, frame or choice of the tour's left
--   Sample.Active()     it is on: asked by Window.lua, Advisor.lua and Looks.lua where they read their list
--   Sample.Who(), .Context(), .Picks(), .Model(), .Spend()    what they read then
--   Sample.Loading()    on, with items the game has not sent yet
--   Sample.look, .math  the look the card is about (else the player's), and Stats for Nerds
--   Sample.Preview(kind)   our own small frame ("tip", "bags" or "quest"; nil: away), for the cards about
--                       the game's tooltips, the bags and a quest's rewards
--
-- ALWAYS THE SAMPLE, also for a player who has picks: a real list can be greyed out ("Prices Outdated"), hold one
-- row with no other choices, or change under the card as a scan ends. It says "Sample" wherever it shows.
--
-- WHAT IT IS. Real items for the character's class and level (Data/Sample.lua: plain items seen for sale), worn and
-- for sale, with made-up prices. Everything said of them is worked out as for a real list: Compare.Context on the
-- sample's worn pieces, a Rank.Job, Rank.Arrange, Rank.Budget. The worn pieces are the sample's too: nothing in the
-- game beats every player's own gear. Scored for the player's own spec and weights; when those leave too little
-- to show (Custom weights of 0), for the class's first spec, and for a class with no weights, for another class.
--
-- WHAT IT NEVER TOUCHES. Nothing is saved and no setting is written. ns.Context, ns.Verdict and Market stay the real
-- ones, so tooltips, bag marks, chat alerts and GloweyGearAPI (Glowey's Recipes' arrow) never see it. While it is on,
-- Window.lua's own scoring stands still, as when the window is away; what a scan or the bags changed is done after.
-- Its Search, Why? and scan buttons do nothing. A tour's end, however it ends (Done, Skip, Escape, a fight, an
-- error), calls Off (GearGuide.lua); a /reload has nothing to put back.
--
-- Item data the game has not got is waited for by item ID (GloweyLib's Items.lua): the list shows once every item came or
-- was refused, or WAIT_S after the first ask with what is there.
-- luacheck: read globals CreateFrame UIParent C_Timer C_Item ITEM_QUALITY_COLORS geterrorhandler

local _, ns = ...
if ns.off or not ns.ok then return end

local L, API = ns.L, ns.API
local Stats, Spec, Compare, Rank, Game = ns.Stats, ns.Spec, ns.Compare, ns.Rank, ns.Game

local Sample = {}
ns.Sample = Sample

local OWNER = "GloweyGear.Sample"   -- (Items.lua's key for its waits)
local WAIT_S = 4
local ENOUGH = 3                    -- fewer slots than this with an upgrade: scored for another spec
local on, data = false, nil         -- data: { who, ctx, view, shown, model, spend }, nil until built
local asked, waiting, late = nil, {}, false
local kind, frame                   -- the preview: which one, and its frame

-- ---------------------------------------------------------------------------------------------
-- Who it is scored for, and the gear
-- ---------------------------------------------------------------------------------------------
-- The step of a class for a level: the last one at or under it, else the first there is.
local function Step(class, level)
	local steps = ns.SampleGear and ns.SampleGear[class]
	if not steps then return nil end
	local best = steps[1]
	for _, s in ipairs(steps) do if s.from <= level then best = s end end
	return best
end

local OTHER = "WARRIOR"   -- (a class without weights or sample gear)
local function Class()
	local class = Game.Class()
	if class and Spec.HasClass(class) and Step(class, 1) then return class end
	return OTHER
end

-- { class, spec, level, weights }, the player's own first, then the class's default spec. Under the first step's
-- level (casters under 10) it is that level's: nothing for sale helps every spec before.
local function Whos()
	local class = Class()
	local level = math.max(1, math.floor(tonumber(Game.Level()) or 1))
	local step = Step(class, level)
	local at = math.max(level, step.from)
	local out = {}
	local own = ns.Who()
	if type(own) == "table" and own.class == class then
		local w = {}
		for k, v in pairs(own) do w[k] = v end
		if at ~= level and Spec.Info(class, own.spec) then w.weights = Spec.Effective(class, own.spec, at) end
		w.level = at
		out[1] = w
	end
	local info = ns.WeightData and ns.WeightData[class]
	local key = info and info.default or Spec.List(class)[1]
	out[#out + 1] = { class = class, spec = key, level = at, how = "sample", custom = 0, weights = Spec.Weights(class, key, at) }
	return out, step
end

local function Link(id) return "item:" .. id end

local function Build()
	local whos, step = Whos()
	local worn = {}
	for _, id in ipairs(step.worn) do
		local rec = Stats.Of(Link(id))
		local group = rec and Compare.GROUP_OF[rec.equipLoc]
		local slot = group and Compare.SLOT_OF[group]
		if slot then
			worn[slot] = Link(id)
			-- (A dual wielder has one in each hand, so a pick replaces one of them.)
			if slot == 16 and rec.equipLoc == "INVTYPE_WEAPON" then worn[17] = Link(id) end
		end
	end
	local got
	for _, who in ipairs(whos) do
		local ctx = Compare.Context(who, worn, {}, {})
		local opts = ns.RankOptions(ctx.level)
		opts.maxPrice, opts.maxSpend, opts.minPct = 0, 0, 0
		local job = Rank.Job(ctx, opts)
		for _, s in ipairs(step.sale) do job:Add(Link(s[1]), s[2]) end
		job:Run()
		-- (A slot whose worn piece never came would read "Empty Slot".)
		local rows = {}
		for _, row in ipairs(job.rows) do if not row.empty then rows[#rows + 1] = row end end
		local view = Rank.Arrange(rows, opts)
		local slots, sum, open = 0, 0, nil
		for _, group in ipairs(Compare.GROUPS) do
			local list = view.groups[group]
			if list and list[1] then
				slots, sum = slots + 1, sum + list[1].price
				if not open and #list > 1 then open = group end
			end
		end
		-- (Max Spend, a fifth over what the picks cost, to a round figure.)
		local unit = sum >= 10000 and 10000 or 100
		local spend = math.ceil(sum * 1.2 / unit) * unit
		local shown = spend > 0 and Rank.Budget(view, spend) or view
		local new = { who = who, ctx = ctx, view = view, shown = shown, spend = spend, slots = slots,
			model = ns.Window.Model(shown, open, nil) }
		if not got or new.slots > got.slots then got = new end
		if slots >= ENOUGH then break end
	end
	return got
end

-- ---------------------------------------------------------------------------------------------
-- The items' data
-- ---------------------------------------------------------------------------------------------
local Ready

local function Arrived(id)
	waiting[id] = nil
	if next(waiting) == nil then Ready() end
end

function Sample.Ask()
	if asked then return end
	local token = {}
	asked, late = token, false
	local _, step = Whos()
	local ids = {}
	for _, id in ipairs(step.worn) do ids[#ids + 1] = id end
	for _, s in ipairs(step.sale) do ids[#ids + 1] = s[1] end
	-- (All marked first: an answer can come within the ask.)
	for _, id in ipairs(ids) do waiting[id] = true end
	for _, id in ipairs(ids) do
		if ns.Items.Want(id, OWNER, Arrived) then waiting[id] = nil end
	end
	if next(waiting) ~= nil then
		C_Timer.After(WAIT_S, function()
			if asked ~= token or next(waiting) == nil then return end
			late = true
			Ready()
		end)
	end
end

local function Tell()
	local W, A = ns.Window, ns.Advisor
	if W and W.SampleChanged then W.SampleChanged() end
	if A and A.Dirty then A.Dirty() end
	Sample.Paint()
end

-- Everything came (or enough time went by): built, and shown where the sample is up.
Ready = function()
	if not on then return end
	local ok, got = pcall(Build)
	data = ok and got or nil
	if not ok and geterrorhandler then geterrorhandler()(got) end
	-- (Nothing to show, the game having refused the items: what is really there, rather than an empty sample.)
	if not data or data.slots == 0 then return Sample.Off() end
	Tell()
end

-- ---------------------------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------------------------
function Sample.Active() return on end
function Sample.Loading() return on and data == nil end

function Sample.On()
	if on then return end
	Sample.Ask()
	on = true
	local A = ns.Advisor
	if A and A.SampleSet then A.SampleSet(true) end
	if next(waiting) == nil or late then Ready() else Tell() end
end

function Sample.Off()
	Sample.Preview(nil)
	Sample.look, Sample.math = nil, nil
	ns.Items.Drop(OWNER)
	waiting, asked, late = {}, nil, false
	if not on then return end
	on, data = false, nil
	local A, W = ns.Advisor, ns.Window
	if A and A.SampleSet then A.SampleSet(false) end
	if W and W.SampleChanged then W.SampleChanged() end
	if A and A.Dirty then A.Dirty() end
end

function Sample.Who() return data and data.who or nil end
function Sample.Context() return data and data.ctx or nil end
function Sample.Picks() return data and data.shown or nil, nil, data and data.ctx or nil end
function Sample.Model() return data and data.model or {} end
function Sample.Spend() return data and data.spend or 0 end
-- The game's own words while its items are on their way.
function Sample.LoadingText() return ns.GameText and ns.GameText("RETRIEVING_ITEM_INFO", "Retrieving item information") or "..." end
function Sample.Title(text) return L["%s (Sample)"]:format(text) end
function Sample.Note() return L["Sample items and prices, not the Auction House's."] end

-- Its first pick (a row of the list), for the Advisor and the preview.
function Sample.First()
	for _, e in ipairs(Sample.Model()) do if e.kind == "slot" then return e.row, e.group end end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- The preview
-- ---------------------------------------------------------------------------------------------
local PAD, WIDE, SLOT = 14, 320, 40

local function Icon(row)
	local get = C_Item and C_Item.GetItemIconByID   -- DOC ItemDocumentation.lua:611
	local ok, file = pcall(get, Stats.ItemID(row.link))
	return ok and file or 134400
end

local function Frame()
	if frame then return frame end
	local f = CreateFrame("Frame", "GloweyGearSample", UIParent)
	-- (Under the tour's own layer, which is FULLSCREEN_DIALOG; as that one, not faded with the interface.)
	f:SetFrameStrata("DIALOG")
	f:SetIgnoreParentAlpha(true)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	f:Hide()
	f.tag = API.Text(f, "small", "LEFT")
	f.tag:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(32, 32)
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.name = API.Text(f, "body", "LEFT")
	f.name:SetWordWrap(true)
	f.slot = API.Text(f, "small", "LEFT")
	f.label = API.Text(f, "body", "LEFT")
	f.value = API.Text(f, "body", "RIGHT")
	f.line = API.Text(f, "body", "LEFT")
	f.line:SetWordWrap(true)
	f.bag = {}
	for i = 1, 4 do
		local b = CreateFrame("Frame", nil, f)
		b:SetSize(SLOT, SLOT)
		b.back = b:CreateTexture(nil, "BACKGROUND")
		b.back:SetAllPoints(b)
		b.back:SetColorTexture(0, 0, 0, 0.5)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("TOPLEFT", 1, -1)
		b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		f.bag[i] = b
	end
	f.mark = CreateFrame("Frame", nil, f.bag[2])
	f.mark:SetFrameLevel(f.bag[2]:GetFrameLevel() + 2)
	frame = f
	return f
end

local function Ink(fs, role)
	local ok, c = pcall(API.Colors)
	c = ok and type(c) == "table" and c[role]
	if type(c) == "table" then fs:SetTextColor(c[1], c[2], c[3]) end
end
local function Quality(fs, quality)
	local c = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
	if type(c) == "table" and c.r then fs:SetTextColor(c.r, c.g, c.b) end
end

-- The verdict on a row as a tooltip gives it: against what is worn (Marks.Advice on Compare.Evaluate).
local function Verdict(row)
	return Compare.Evaluate(Stats.Of(row.link), data.ctx, { wornOnly = true }, {})
end

local PAINT = {}
-- The item, and Gear's own row under it.
function PAINT.tip(f, row, y)
	f.icon:SetTexture(Icon(row))
	f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
	f.icon:Show()
	f.name:SetWidth(WIDE - 2 * PAD - 40)
	f.name:SetText(row.name)
	Quality(f.name, row.quality)
	f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, 0)
	f.name:Show()
	f.slot:SetText(ns.Marks.ItemSlot(row))
	Ink(f.slot, "LABEL")
	f.slot:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -2)
	f.slot:Show()
	y = y + math.max(32, math.ceil((f.name:GetStringHeight() or 13) + 2 + (f.slot:GetStringHeight() or 12))) + 10
	local text, color = ns.Marks.Advice(Verdict(row), 0)
	f.label:SetText(ns.Marks.LABEL)
	Ink(f.label, "LABEL")
	f.label:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
	f.label:Show()
	f.value:SetText(text or "")
	if color then f.value:SetTextColor(color[1], color[2], color[3]) end
	local h = math.ceil(f.label:GetStringHeight() or 13)
	-- (Beside its label when both fit, else under it, as the tooltip does.)
	if (f.label:GetStringWidth() or 0) + 16 + (f.value:GetStringWidth() or 0) > WIDE - 2 * PAD then
		f.value:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -3)
		h = h + 3 + math.ceil(f.value:GetStringHeight() or 13)
	else
		f.value:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -y)
	end
	f.value:Show()
	return WIDE, y + h
end

-- Four slots, the upgrade among worn-out pieces, with Gear's mark in the corner picked in the options.
function PAINT.bags(f, row, y)
	local old = {}
	for _, e in ipairs(Sample.Model()) do
		if e.kind == "slot" and type(e.row.replaces) == "table" then old[#old + 1] = e.row.replaces end
	end
	for i, b in ipairs(f.bag) do
		local put = i == 2 and row or old[i < 2 and i or i - 1]
		b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + (i - 1) * (SLOT + 6), -y)
		if put then b.icon:SetTexture(Icon(put)) end
		b.icon:SetShown(put ~= nil)
		b:Show()
	end
	ns.Marks.PutMark(f.mark, f.bag[2])
	return 2 * PAD + 4 * SLOT + 18, y + SLOT
end

-- The chat line of a quest page's best reward.
function PAINT.quest(f, row, y)
	f.line:SetWidth(WIDE - 2 * PAD)
	f.line:SetText(ns.ChatLine(ns.Quest.Line({ kind = "upgrade", link = ns.Alert.Link(row), v = Verdict(row) })))
	Ink(f.line, "TEXT")
	f.line:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
	f.line:Show()
	return WIDE, y + math.ceil(f.line:GetStringHeight() or 13)
end

function Sample.Paint()
	local row = kind and data and Sample.First()
	if not row then
		if frame then frame:Hide() end
		return
	end
	local f = Frame()
	for _, r in ipairs({ f.icon, f.name, f.slot, f.label, f.value, f.line }) do
		r:Hide()
		r:ClearAllPoints()
	end
	for _, b in ipairs(f.bag) do
		b:Hide()
		b:ClearAllPoints()
	end
	f.tag:SetText(L["Sample"])
	Ink(f.tag, "LABEL")
	local w, h = PAINT[kind](f, row, PAD + math.ceil(f.tag:GetStringHeight() or 12) + 8)
	f:SetSize(w, h + PAD)
	API.Skin(f, { window = true })
	f:Show()
end

function Sample.Preview(want)
	kind = want
	Sample.Paint()
end
-- The preview's frame while it shows something, for the tour's light.
function Sample.PreviewFrame() return frame and frame:IsShown() and frame or nil end
