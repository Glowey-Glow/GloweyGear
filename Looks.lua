-- Glowey's Gear: the Gear Advisor's looks. How a pick shows in the Advisor's detail (Advisor.lua),
-- picked with Advisor Look on the Gear Advice page:
--   "cards"  Trading Cards: what you have and the pick as two cards face to face, VS between, the
--            winner with a ribbon and its Gear Score in the accent, the one replaced dimmed. A pair of
--            weapons is two small cards stacked; an empty slot a dashed "Empty Head Slot" card.
--   "chips"  Stat Chips: the items on one line (yours, an arrow, the pick), the verdict chip, then
--            each change as a chip: an arrow up or down, the number large, the stat. (The price once,
--            on the verdict's line, as in the other looks.)
--   "rpg"    Classic RPG: the old console equipment screen in Daylight UI's look: Equip (one line,
--            yours -> the pick), Status (a row for every stat that changes: STR 2 -> 6, an arrow up
--            or down and a short bar on the graph's scale: what stays in the stat's color, the gain
--            in GOOD, the loss a thin BAD strip), a Stat Graph (3 to 8 corners: the stats that
--            change, topped up to 3 with the spec's most weighted ones; each scaled to the bigger of
--            now and new; the new shape a gem in the stats' colors, now a clear outline, a loss the
--            dent between them), and the verdict.
-- Every look ends with the verdict (a headline, the price, at most two lines; in Classic RPG only the
-- character sheet's, as the stats' own are its Status rows) and the buttons Search
-- Auction House (an item for sale) and Stats for Nerds (Advisor.ShowMath: the full details of the same
-- pick, with Back to the look at their top).
--
-- DAYLIGHT UI'S LOOK, THROUGH ITS API (API.md 1.21; nothing of Daylight UI's is copied). Cards and panels
-- are API.Skin shells; text is API.Text in its sizes and API.Colors() inks (VALUE numbers, TEXT
-- sentences, LABEL labels, OFF what doesn't count, GOOD and BAD for up and down); buttons API.Button
-- and API.MainButton; the chips API.Chip (1.18, b.SetOn(false): never picked here); accent fills (the
-- VS badge, the ribbon, the verdict chip) API.PaintAccent (1.18) else API.Accent(); the Status bars
-- API.ProgressBar (1.18) colored in the stat's color, else API.Bar. A call the player's Daylight UI
-- (or Host.lua's stand-in without it) doesn't have falls back to plain textures in the same inks:
-- GloweyLib's Host.lua offers Skin, Text, Button, MainButton, Bar, Accent and Colors, not Chip,
-- ProgressBar or PaintAccent. The only colors of our own are the stats' (STAT_COLOR, the same as
-- Glowey's Essentials' Stats, with the primary stats added) and the item's quality.
-- Gear's own windows are not Daylight UI's, so no Paint kind reports them: a look change
-- (StyleChanged, Daylight UI's or Host.lua's) paints the Advisor again (Advisor.lua), which reads
-- every ink, the accent and the shells afresh. Nothing polls.
--
-- Arrows and the graph are drawn, never typed: an arrow is a texture cut to a triangle
-- (SetVertexOffset, SimpleTextureBaseAPIDocumentation.lua:657; the vertex numbers of
-- Blizzard_FrameXMLBase\Constants.lua:591-594), a line is a Line region (Frame:CreateLine,
-- SimpleFrameAPIDocumentation.lua:95; SetStartPoint / SetEndPoint / SetThickness,
-- SimpleLineAPIDocumentation.lua:77-119). The graph's new shape is filled with such triangles (from
-- the middle to each pair of corners), each shaded with Texture:SetGradient (CreateColor colors,
-- SimpleTextureBaseAPIDocumentation.lua:439) from one stat's color to the next's, and darkened
-- toward the middle by a second one; without SetVertexOffset or SetGradient only the outlines are
-- drawn, the new one in the stats' colors.
--
-- The pure part (Looks.Model: which stats show, in what order, in which color, who wins, the words)
-- is tested offline (test_looks.lua), and so is what each look draws (Looks.shown).
--
-- luacheck: read globals CreateFrame CreateColor

local _, ns = ...
if ns.off or not ns.ok then return end

local L, API = ns.L, ns.API

-- The game's own word for a worn piece ("Equipped"), in the player's language.
local function EquippedWord() return rawget(_G, "EQUIPPED") or "Equipped" end
local Advisor = ns.Advisor
if type(Advisor) ~= "table" then return end

local Looks = {}
ns.Looks = Looks

-- =============================================================================================
-- Colors: the stats' own (Glowey's Essentials, Stats.lua STAT_COLOR), and the primary stats
-- =============================================================================================
local AP, CRIT, HIT, HASTE = { 1, 0.55, 0.3 }, { 1, 0.82, 0.2 }, { 0.45, 0.78, 1 }, { 0.35, 0.9, 0.4 }
local PEN, BLOCK, SP = { 0.75, 0.55, 1 }, { 0.8, 0.8, 0.92 }, { 0.62, 0.6, 1 }
local STA, REGEN, ARMOR, DODGE = { 1, 0.6, 0.75 }, { 0.35, 0.62, 1 }, { 0.86, 0.78, 0.6 }, { 0.95, 0.75, 0.45 }
local HEAL = { 0.4, 1, 0.78 }
local FIRE, NATURE, FROST, SHADOW, ARCANE = { 1, 0.45, 0.25 }, { 0.45, 0.9, 0.35 }, { 0.55, 0.85, 1 },
	{ 0.7, 0.45, 0.95 }, { 0.95, 0.65, 1 }
local STAT_COLOR = {
	STR = { 1, 0.42, 0.35 }, AGI = { 0.8, 0.95, 0.35 }, STA = STA, INT = SP, SPI = { 0.4, 0.9, 1 },
	AP = AP, RAP = AP, FERAL_AP = AP, MH_DPS = AP, OH_DPS = AP, RANGED_DPS = AP, MH_SPEED = AP, OH_SPEED = AP,
	CRIT = CRIT, SPELL_CRIT = CRIT, HIT = HIT, SPELL_HIT = HIT, HASTE = HASTE,
	EXPERTISE = PEN, ARMOR_PEN = PEN, SPELL_PEN = PEN,
	SPELL_DMG = SP, HEAL = HEAL, SPELL_DMG_HOLY = HEAL, SPELL_DMG_ARCANE = ARCANE, SPELL_DMG_FIRE = FIRE,
	SPELL_DMG_FROST = FROST, SPELL_DMG_NATURE = NATURE, SPELL_DMG_SHADOW = SHADOW,
	MP5 = REGEN, MANA = SP, HEALTH = STA, HP5 = STA,
	ARMOR = ARMOR, BONUS_ARMOR = ARMOR, DEFENSE = { 0.65, 0.8, 0.95 }, DODGE = DODGE, PARRY = { 1, 0.6, 0.4 }, BLOCK = BLOCK, BLOCK_VALUE = BLOCK,
	RES_FIRE = FIRE, RES_NATURE = NATURE, RES_FROST = FROST, RES_SHADOW = SHADOW, RES_ARCANE = ARCANE,
}
Looks.STAT_COLOR = STAT_COLOR
-- What It Does for You's rows (Advisor.Effects, row.key) in the color of the stat behind them.
local EFFECT_COLOR = { health = STA, mana = SP, ap = AP, rap = AP, crit = CRIT, spellCrit = CRIT, armor = ARMOR,
	dodge = DODGE, regen = REGEN }
Looks.EFFECT_COLOR = EFFECT_COLOR

-- Text in a color, for a sentence with a few words in their stat's color.
local function Hex(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
function Looks.Colored(text, c)
	if type(c) ~= "table" then return text end
	return Hex(c) .. text .. "|r"
end
local Colored = Looks.Colored

-- The short names of the Status lines and the graph's corners (Classic RPG), in each language;
-- a stat with none is called by its whole name.
local function Abbr(stat)
	local A = {
		STR = L["STR"], AGI = L["AGI"], STA = L["STA"], INT = L["INT"], SPI = L["SPI"], AP = L["AP"], RAP = L["RAP"],
		CRIT = L["CRIT"], SPELL_CRIT = L["CRIT"], HIT = L["HIT"], SPELL_HIT = L["HIT"], HASTE = L["HASTE"],
		MH_DPS = L["DPS"], OH_DPS = L["OFF"], RANGED_DPS = L["DPS"], ARMOR = L["ARM"], SPELL_DMG = L["SP"],
		HEAL = L["HEAL"], MP5 = L["MP5"], DODGE = L["DODGE"], DEFENSE = L["DEF"], HEALTH = L["HP"],
	}
	return A[stat] or Advisor.StatName(stat)
end
Looks.Abbr = Abbr

-- =============================================================================================
-- The model (pure: tested offline)
-- =============================================================================================
local MAX_CARD, MAX_CHIPS = 4, 5

-- One stat line as the looks show it: { stat, name, now, new, delta, value, up, gain (it adds
-- points), loss (it takes points), dim (the spec has no use for it), color (the stat's, or nil) }.
local function Shown(l, ex)
	return { stat = l.stat, name = Advisor.StatName(l.stat, ex), now = l.now, new = l.new, delta = l.delta, value = l.value,
		up = l.delta > 0, gain = l.value > 0, loss = l.value < 0, dim = l.weight == 0, color = STAT_COLOR[l.stat] }
end

-- The lines in the looks' order: gains first (biggest first), then losses (biggest first), then
-- what the spec has no use for (dim), at most `most`; dims only when withDim.
function Looks.Order(ex, most, withDim)
	local gains, losses, dims = {}, {}, {}
	for _, l in ipairs(ex and ex.lines or {}) do
		local s = Shown(l, ex)
		if s.dim then dims[#dims + 1] = s elseif s.gain then gains[#gains + 1] = s else losses[#losses + 1] = s end
	end
	-- (ex.lines are biggest worth first already: Advisor.ByWorth.)
	local out = {}
	for _, list in ipairs({ gains, losses, withDim and dims or {} }) do
		for _, s in ipairs(list) do if #out < most then out[#out + 1] = s end end
	end
	return out
end

local function Amount(s, n, signed) return Advisor.Amount(s.stat, n, signed) end

-- When no stat that counts changes: on Custom the weights are the player's, not a spec's.
function Looks.NoChange()
	local who = ns.Who and ns.Who()
	local custom = who and ns.Spec and who.spec == ns.Spec.CUSTOM
	return custom and L["No stat with a Custom weight changes."] or L["No stat this spec uses changes."]
end

-- The verdict's lines: what you gain, then what you give up (at most two lines, at most two
-- numbers each), each number in its stat's color. From What It Does for You (the character
-- sheet: "+8 Attack Power") when the game gives it, else from the stats themselves ("+4 Strength").
-- Returns the lines and whether they came from the character sheet.
function Looks.Say(ex, sheet)
	local ups, downs = {}, {}
	if type(sheet) == "table" and #sheet > 0 then
		for _, r in ipairs(sheet) do
			local text = Advisor.SheetText(r, math.abs(r.change), r.change > 0, r.about) .. " " .. r.label
			local entry = { text = text, color = EFFECT_COLOR[r.key] }
			if r.change > 0 then ups[#ups + 1] = entry else downs[#downs + 1] = entry end
		end
	end
	local fromSheet = #ups + #downs > 0
	if #ups == 0 and #downs == 0 then
		for _, s in ipairs(Looks.Order(ex, 99, false)) do
			if s.gain then ups[#ups + 1] = { text = Amount(s, s.delta, true) .. " " .. s.name, color = s.color }
			elseif s.loss then downs[#downs + 1] = { text = Amount(s, math.abs(s.delta)) .. " " .. s.name, color = s.color } end
		end
	end
	local function two(list)
		if #list == 0 then return nil end
		local a = Colored(list[1].text, list[1].color)
		if #list == 1 then return a end
		return L["%s and %s"]:format(a, Colored(list[2].text, list[2].color))
	end
	local out = {}
	local gain, give = two(ups), two(downs)
	if gain then out[#out + 1] = L["Gain %s."]:format(gain) end
	if give then out[#out + 1] = L["Lose %s."]:format(give) end
	if #out == 0 then out[1] = Looks.NoChange() end
	return out, fromSheet
end

local function Percent(pct)
	local M = ns.Marks
	if type(M) == "table" and type(M.Percent) == "function" then return M.Percent(pct) end
	return ("%d"):format(math.floor((tonumber(pct) or 0) + 0.5))
end

-- m = { win (an upgrade), empty, ribbon (the winner's ribbon or nil), head (the headline), headTone
-- ("GOOD" or "BAD"), price (text), say (Looks.Say), cards (Looks.Order, 4), chips (5),
-- score, base (Gear Score: the pick's and what it replaces, as written), pair (two pieces come off),
-- name (the pick's name), slot }
function Looks.Model(ex, opts)
	opts = opts or {}
	local e = ex.entry or {}
	local m = { win = (tonumber(ex.gain) or 0) > 0, empty = ex.empty == true or #(ex.gone or {}) == 0 }
	m.slot = Advisor.SlotName(e.twoHand and "TWOHAND" or e.group or ex.group)
	m.name = e.kind == "set" and L["Both Together"] or (e.name or (ex.rec and ex.rec.name) or "")
	if m.empty then
		m.ribbon = L["Fills a Slot"]
		m.head = L["%s fills the empty %s slot"]:format(m.name, m.slot)
	elseif m.win then
		if ex.far then m.ribbon = L["Far Better"]
		elseif ex.pct then m.ribbon = L["%s%% Better"]:format(Percent(ex.pct))
		else m.ribbon = L["Better"] end
		m.head = e.kind == "set" and L["The two together win"] or L["%s wins"]:format(m.name)
	else
		m.head = L["%s is no better"]:format(m.name)
	end
	m.headTone = (m.win or m.empty) and "GOOD" or "BAD"
	local money = ns.Money or (ns.Text and ns.Text.Money)
	if (e.kind == "sale" or e.kind == "set") and tonumber(e.price) and money then
		m.price = money(e.price)
	else
		m.price = Advisor.SourceText(e.kind)
	end
	m.say, m.sheetSay = Looks.Say(ex, opts.sheet)
	m.cards = Looks.Order(ex, MAX_CARD, true)
	m.chips = Looks.Order(ex, MAX_CHIPS, false)
	m.score = Advisor.Points(ex.score)
	m.base = m.empty and "0" or Advisor.Points(ex.base)
	m.pair = #(ex.gone or {}) >= 2
	return m
end

-- A piece's own amount of a stat (a one-hander in the off hand counts its damage as off-hand).
local OFF_KEY = { MH_DPS = "OH_DPS", MH_SPEED = "OH_SPEED" }
function Looks.PieceStat(p, stat)
	local stats = p and p.rec and p.rec.stats or {}
	if p.off and p.rec.equipLoc == "INVTYPE_WEAPON" then
		for from, to in pairs(OFF_KEY) do
			if stat == to then return stats[from] or 0 end
			if stat == from then return 0 end
		end
	end
	return stats[stat] or 0
end

-- The Stat Graph's corners (3 to 8), the same stats as the Status rows: every stat that changes
-- between the two (gains, losses, then what the spec has no use for), then, only to make three,
-- the spec's most weighted stats that either item or the character has (the five primary stats
-- every character has, or one a worn piece carries), never a weapon's DPS (it changes only with
-- a weapon). Never a corner that doesn't change and the spec doesn't weigh: no meaningless zero. In stat families (attack, defense, resistances, spells), so neighboring colors blend.
-- Each corner { stat, name, now, new, delta, color, changed, gain, loss, label ("+3", "-1"),
-- vNow, vNew }: v is the share of the bigger of now and new on that corner, so the bigger one
-- reaches the rim on every corner that changes; one that doesn't change sits at the MID ring,
-- the same for both.
Looks.GRAPH_MIN, Looks.GRAPH_MAX, Looks.GRAPH_MID = 3, 8, 0.6
local FAMILIES = {
	-- (Attack: reds to golds to greens to blues.)
	{ "attack", { "STR", "AP", "FERAL_AP", "RAP", "MH_DPS", "OH_DPS", "RANGED_DPS", "EXPERTISE", "ARMOR_PEN", "CRIT", "AGI",
		"HASTE", "HIT" } },
	-- (Defense: pinks to tans to steel.)
	{ "defense", { "STA", "HEALTH", "HP5", "PARRY", "DODGE", "ARMOR", "BONUS_ARMOR", "DEFENSE", "BLOCK", "BLOCK_VALUE" } },
	{ "resist", { "RES_FIRE", "RES_NATURE", "RES_FROST", "RES_ARCANE", "RES_SHADOW" } },
	-- (Spells: violets to blues to greens.)
	{ "spell", { "SPELL_PEN", "SPELL_DMG_SHADOW", "SPELL_DMG_ARCANE", "SPELL_DMG_FIRE", "SPELL_DMG_NATURE", "SPELL_DMG_FROST",
		"SPELL_DMG", "INT", "MANA", "SPELL_CRIT", "SPELL_HIT", "MP5", "SPI", "HEAL", "SPELL_DMG_HOLY" } },
}
local FAMILY_AT, FAMILY_OF, place = {}, {}, 0
for _, fam in ipairs(FAMILIES) do
	for _, stat in ipairs(fam[2]) do
		place = place + 1
		FAMILY_AT[stat] = place
		FAMILY_OF[stat] = fam[1]
	end
end
Looks.FAMILY_OF = FAMILY_OF
local PRIMARY = { STR = true, AGI = true, STA = true, INT = true, SPI = true }
local NO_FILL = { MH_DPS = true, OH_DPS = true, RANGED_DPS = true }

-- What a list of pieces carries of each stat, summed.
local function Carried(pieces)
	local out = {}
	for _, p in ipairs(pieces or {}) do
		for stat, n in pairs(p.rec and p.rec.stats or {}) do
			if type(n) == "number" then out[stat] = (out[stat] or 0) + n end
		end
	end
	return out
end

-- ctx: the Compare context (its weights, and what is worn: ctx.wornRec); a table of weights alone
-- does too.
function Looks.Graph(ex, ctx)
	local weights = type(ctx) == "table" and (ctx.weights or ctx) or {}
	local axes, seen = {}, {}
	for _, s in ipairs(Looks.Order(ex, Looks.GRAPH_MAX, true)) do
		s.changed = true
		axes[#axes + 1] = s
		seen[s.stat] = true
	end
	if #axes < Looks.GRAPH_MIN then
		local now, new = Carried(ex.gone), Carried(ex.added)
		local worn = {}
		for _, rec in pairs(type(ctx) == "table" and ctx.wornRec or {}) do
			for stat, n in pairs(rec.stats or {}) do if type(n) == "number" and n > 0 then worn[stat] = true end end
		end
		local rest = {}
		for stat, wt in pairs(weights) do
			wt = tonumber(wt) or 0
			local has = (now[stat] or 0) > 0 or (new[stat] or 0) > 0 or PRIMARY[stat] or worn[stat]
			if not seen[stat] and not NO_FILL[stat] and Advisor.ORDER[stat] and wt > 0 and has then rest[#rest + 1] = { stat = stat, w = wt } end
		end
		table.sort(rest, function(a, b)
			if a.w ~= b.w then return a.w > b.w end
			return (Advisor.ORDER[a.stat] or 999) < (Advisor.ORDER[b.stat] or 999)
		end)
		for _, r in ipairs(rest) do
			if #axes >= Looks.GRAPH_MIN then break end
			local n = now[r.stat] or 0
			axes[#axes + 1] = { stat = r.stat, name = Advisor.StatName(r.stat, ex), now = n, new = n, delta = 0, value = 0,
				color = STAT_COLOR[r.stat], changed = false }
			seen[r.stat] = true
		end
	end
	-- (In families, each in its place; the order they came in breaks a tie.)
	for i, a in ipairs(axes) do a.came = i end
	table.sort(axes, function(a, b)
		local fa, fb = FAMILY_AT[a.stat] or 999, FAMILY_AT[b.stat] or 999
		if fa ~= fb then return fa < fb end
		return a.came < b.came
	end)
	for _, a in ipairs(axes) do
		a.came = nil
		if a.changed then
			local top = math.max(a.now or 0, a.new or 0, 1e-9)
			a.vNow = math.max(0, a.now or 0) / top
			a.vNew = math.max(0, a.new or 0) / top
			a.gain, a.loss = a.delta > 0, a.delta < 0
			a.label = Amount(a, a.delta, true)
		else
			a.vNow, a.vNew = Looks.GRAPH_MID, Looks.GRAPH_MID
			a.gain, a.loss = false, false
		end
	end
	return axes
end

-- =============================================================================================
-- Drawing: pooled pieces on one holder in the Advisor's detail
-- =============================================================================================
local D = { pool = {}, used = {} }   -- the holder, its two layers, the pooled pieces
Looks.D = D
-- What the last paint drew (for the tests, and nothing else): see the end of Looks.Paint.
Looks.shown = nil

local function Holder(parent)
	if D.holder and D.holder:GetParent() == parent then return D.holder end
	if not D.holder then
		local h = CreateFrame("Frame", nil, parent)
		-- (Two layers: the shells (cards, panels) under, everything drawn over them above.)
		h.back = CreateFrame("Frame", nil, h)
		h.back:SetAllPoints(h)
		h.front = CreateFrame("Frame", nil, h)
		h.front:SetAllPoints(h)
		D.holder = h
	else
		D.holder:SetParent(parent)
	end
	local h = D.holder
	h:ClearAllPoints()
	h:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	local lvl = (parent.GetFrameLevel and parent:GetFrameLevel() or 0) or 0
	h:SetFrameLevel(lvl + 1)
	h.back:SetFrameLevel(lvl + 2)
	h.front:SetFrameLevel(lvl + 8)
	return h
end

-- A pooled piece of a kind (made by make() the first time); nil when make() can't make one.
-- While D.collect is a list, every piece taken goes in it (a card to dim as a whole).
local function Take(kind, make)
	local list = D.pool[kind]
	if not list then
		list = {}
		D.pool[kind] = list
	end
	local at = (D.used[kind] or 0) + 1
	local r = list[at]
	if not r then
		r = make()
		if not r then return nil end
		list[at] = r
	end
	D.used[kind] = at
	r:Show()
	if r.SetAlpha then r:SetAlpha(1) end
	if D.collect then D.collect[#D.collect + 1] = r end
	return r
end
local function Count(kind) return D.used[kind] or 0 end

local function Begin()
	D.used = {}
end
local function Finish()
	for kind, list in pairs(D.pool) do
		for i = (D.used[kind] or 0) + 1, #list do
			local r = list[i]
			r:Hide()
			if r.ClearAllPoints and kind:find("^text") then r:SetText("") end
		end
	end
end

-- Text in one of Daylight UI's sizes ("tiny", "small", "body", "head", "title") at (x, y) of the
-- holder, in color c; w: wrapped in that width (else as wide as it is: never cut).
local function Txt(size, text, c, x, y, w, justify)
	local fs = Take("text." .. size, function() return API.Text(D.holder.front, size, "LEFT") end)
	fs:ClearAllPoints()
	fs:SetJustifyH(justify or "LEFT")
	if w then
		fs:SetWordWrap(true)
		fs:SetWidth(math.max(1, w))
	else
		fs:SetWordWrap(false)
		fs:SetWidth(0)
	end
	fs:SetText(text or "")
	if c then fs:SetTextColor(c[1], c[2], c[3]) end
	fs:SetPoint("TOPLEFT", D.holder, "TOPLEFT", x, -y)
	return fs
end
local function TH(fs) return math.ceil(fs:GetStringHeight() or 13) end
-- A text's width and height before it is placed (a probe of each size, never shown).
local probes = {}
local function Measure(size, text, w)
	local fs = probes[size]
	if not fs then
		fs = API.Text(D.holder.front, size, "LEFT")
		probes[size] = fs
	end
	fs:Hide()
	fs:SetWordWrap(w ~= nil)
	fs:SetWidth(w or 0)
	fs:SetText(text or "")
	return math.ceil(fs:GetStringWidth() or 0), math.ceil(fs:GetStringHeight() or 13)
end

-- A plain texture at (x, y), w x h, in color c (alpha a), on the front layer (or back).
local function Tex(x, y, w, h, c, a, back)
	local kind = back and "texback" or "tex"
	local t = Take(kind, function() return (back and D.holder.back or D.holder.front):CreateTexture(nil, "ARTWORK") end)
	if t.bent then
		for i = 1, 4 do pcall(t.SetVertexOffset, t, i, 0, 0) end
		t.bent = nil
	end
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", D.holder, "TOPLEFT", x, -y)
	t:SetSize(math.max(1, w), math.max(1, h))
	if c then t:SetColorTexture(c[1], c[2], c[3], a or 1) end
	return t
end

-- A triangle: an arrow ("up", "down", "right") in a w x h box at (x, y), cut from a texture by its
-- corners (SetVertexOffset: 1 top left, 2 bottom left, 3 top right, 4 bottom right; +y is up).
local function Arrow(dir, x, y, w, h, c)
	local t = Tex(x, y, w, h, c)
	if type(t.SetVertexOffset) ~= "function" then return t end
	t.bent = true
	if dir == "up" then
		pcall(t.SetVertexOffset, t, 1, w / 2, 0)
		pcall(t.SetVertexOffset, t, 3, -w / 2, 0)
	elseif dir == "down" then
		pcall(t.SetVertexOffset, t, 2, w / 2, 0)
		pcall(t.SetVertexOffset, t, 4, -w / 2, 0)
	else
		pcall(t.SetVertexOffset, t, 3, 0, -h / 2)
		pcall(t.SetVertexOffset, t, 4, 0, h / 2)
	end
	return t
end

-- A triangle a, b, c (points { x, y } of the holder, y down) cut from a texture of `kind` (its own
-- pool, made in draw layer `layer`, sublevel `sub`, on the front layer): a takes both top corners,
-- b the bottom left, c the bottom right, so a horizontal gradient runs from the edge a-b (its
-- left, minColor) to the edge a-c (its right, maxColor), and a vertical one from a (the top,
-- maxColor) to the edge b-c (the bottom, minColor). nil without SetVertexOffset.
local function Shape(kind, layer, sub, a, b, c)
	local left, right = math.min(a[1], b[1], c[1]), math.max(a[1], b[1], c[1])
	local top, bottom = math.min(a[2], b[2], c[2]), math.max(a[2], b[2], c[2])
	right, bottom = math.max(right, left + 1), math.max(bottom, top + 1)
	local t = Take(kind, function() return D.holder.front:CreateTexture(nil, layer, nil, sub) end)
	if type(t.SetVertexOffset) ~= "function" then
		t:Hide()
		return nil
	end
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", D.holder, "TOPLEFT", left, -top)
	t:SetSize(right - left, bottom - top)
	-- (Every corner set each time: a pooled shape keeps nothing of its last one.)
	pcall(t.SetVertexOffset, t, 1, a[1] - left, top - a[2])
	pcall(t.SetVertexOffset, t, 3, a[1] - right, top - a[2])
	pcall(t.SetVertexOffset, t, 2, b[1] - left, bottom - b[2])
	pcall(t.SetVertexOffset, t, 4, c[1] - right, bottom - c[2])
	return t
end

-- A color for SetGradient (the game's ColorMixin, CreateColor: Blizzard_SharedXMLBase\Color.lua:3).
local function Color(c, a) return CreateColor(c[1], c[2], c[3], a) end
-- Whether a texture can be cut (SetVertexOffset) and shaded (SetGradient, with CreateColor's
-- colors: SimpleTextureBaseAPIDocumentation.lua:439).
local function CanShade(t)
	return type(t) == "table" and type(t.SetVertexOffset) == "function" and type(t.SetGradient) == "function"
		and type(rawget(_G, "CreateColor")) == "function"
end
Looks.CanShade = CanShade

-- A Line region from (x1, y1) to (x2, y2) of the holder, thick px, in color c at alpha.
local function Line(x1, y1, x2, y2, c, thick, alpha)
	local front = D.holder.front
	if type(front.CreateLine) ~= "function" then return nil end
	local l = Take("line", function()
		local ok, made = pcall(front.CreateLine, front, nil, "ARTWORK")
		return ok and type(made) == "table" and made or nil
	end)
	-- (No Line regions on this client: nothing drawn.)
	if not l then return nil end
	l:SetStartPoint("TOPLEFT", D.holder, x1, -y1)
	l:SetEndPoint("TOPLEFT", D.holder, x2, -y2)
	l:SetThickness(thick or 1)
	l:SetColorTexture(c[1], c[2], c[3], alpha or 1)
	-- (Faint rings under, outlines over: sublevels of the ARTWORK layer.)
	if l.SetDrawLayer then l:SetDrawLayer("ARTWORK", D.lineSub or 0) end
	return l
end
-- A dashed line: dash px on, gap px off.
local function Dashed(x1, y1, x2, y2, c, thick, alpha, dash, gap)
	dash, gap = dash or 5, gap or 4
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 1 then return end
	local ux, uy = dx / len, dy / len
	local at = 0
	while at < len do
		local stop = math.min(len, at + dash)
		Line(x1 + ux * at, y1 + uy * at, x1 + ux * stop, y1 + uy * stop, c, thick, alpha)
		at = stop + gap
	end
end

-- A shell (API.Skin: Daylight UI's, or Host.lua's) at (x, y), w x h, on the back layer.
local function Shell(x, y, w, h, opts)
	local f = Take("shell", function()
		local s = CreateFrame("Frame", nil, D.holder.back)
		s.fill = s:CreateTexture(nil, "ARTWORK")
		s.fill:SetAllPoints(s)
		return s
	end)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", D.holder, "TOPLEFT", x, -y)
	f:SetSize(math.max(1, w), math.max(1, h))
	-- (Above the shells under it: an accent badge over a card's corner. Under the front layer.)
	f:SetFrameLevel((D.holder.back:GetFrameLevel() or 0) + ((opts and opts.over) and 3 or 1))
	f.fill:Hide()
	if f.inner then f.inner:Hide() end
	if type(API.Skin) == "function" then pcall(API.Skin, f, opts and { noBackground = opts.noBackground } or nil) end
	return f
end
-- A shell filled with the accent (Daylight UI's gradient when the player picked one).
local function AccentShell(x, y, w, h)
	local f = Shell(x, y, w, h, { noBackground = true, over = true })
	local t = f.fill
	t:Show()
	t:SetColorTexture(1, 1, 1, 1)
	local done = type(API.PaintAccent) == "function" and pcall(API.PaintAccent, t, 0.9)
	if not done then
		local r, g, b = API.Accent()
		t:SetColorTexture(r, g, b, 0.9)
	end
	return f
end

-- The winner's badge: solid, never a gradient under text. A 1 px GOOD edge round a dark GOOD
-- fill, as the stat chips' "+4", so its words read on any accent and any background.
local function GoodBadge(x, y, w, h, C)
	local g = C.GOOD or { 0.3, 0.9, 0.3 }
	local f = Shell(x, y, w, h, { noBackground = true, over = true })
	f.fill:Show()
	f.fill:SetColorTexture(g[1], g[2], g[3], 1)
	if not f.inner then f.inner = f:CreateTexture(nil, "ARTWORK", nil, 1) end
	f.inner:ClearAllPoints()
	f.inner:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
	f.inner:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
	f.inner:SetColorTexture(g[1] * 0.18, g[2] * 0.18, g[3] * 0.18, 1)
	f.inner:Show()
	return f
end

-- A rule: a faint line across, as Daylight UI's (API.Rule, 1.18), else a texture in the OFF ink.
local function Rule(x, y, w, C)
	if type(API.Rule) == "function" then
		local r = Take("rule", function() return API.Rule(D.holder.front) end)
		if r then
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", D.holder, "TOPLEFT", x, -y)
			r:SetWidth(w)
			return r
		end
	end
	return Tex(x, y, w, 1, C.OFF or { 1, 1, 1 }, 0.25)
end

-- An item's icon as a button: its tooltip (with Gear's comparison) on hover.
local function ItemIcon(x, y, size, link, replaces, quality)
	local b = Take("icon", function()
		local i = CreateFrame("Button", nil, D.holder.front)
		i.icon = i:CreateTexture(nil, "ARTWORK")
		i.icon:SetPoint("TOPLEFT", i, "TOPLEFT", 1, -1)
		i.icon:SetPoint("BOTTOMRIGHT", i, "BOTTOMRIGHT", -1, 1)
		i.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		i.edge = i:CreateTexture(nil, "BACKGROUND")
		i.edge:SetAllPoints(i)
		i:SetScript("OnEnter", function(self) Advisor.ItemTip(self, self.link, self.replaces) end)
		i:SetScript("OnLeave", function() Advisor.TipLeave() end)
		i.UpdateTooltip = function() Advisor.TipUpdate() end
		return i
	end)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", D.holder, "TOPLEFT", x, -y)
	b:SetSize(size, size)
	b:SetFrameLevel((D.holder.front:GetFrameLevel() or 0) + 1)
	b.link, b.replaces = link, replaces
	b.icon:SetTexture(Advisor.Icon(link))
	b.edge:SetColorTexture(Advisor.QualityColor(quality))
	return b
end

-- A frame of the back layer placed at (x, y), w x h, over the shells and under what is drawn.
local function Under(f, x, y, w, h)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", D.holder, "TOPLEFT", x, -y)
	f:SetSize(w, h)
	f:SetFrameLevel((D.holder.back:GetFrameLevel() or 0) + 4)
end

-- A small chip: an arrow up (GOOD) or down (BAD), then the number. Daylight UI's chip (API.Chip)
-- under it, never picked; without it a faint pill of the OFF ink. Returns its width.
local function DeltaChip(x, y, s, C, size)
	local tone = s.up and (C.GOOD or { 0, 1, 0 }) or (C.BAD or { 1, 0, 0 })
	local text = Amount(s, s.delta, true)
	local tw, th = Measure(size or "small", text)
	local h = math.max(18, th + 6)
	local w = 6 + 8 + 4 + tw + 8
	local chip = Take("chip", function()
		if type(API.Chip) == "function" then
			local ok, c = pcall(API.Chip, D.holder.back, "")
			if ok and c then
				if c.SetOn then pcall(c.SetOn, false) end
				c:EnableMouse(false)
				return c
			end
		end
		local c = CreateFrame("Frame", nil, D.holder.back)
		c.wash = c:CreateTexture(nil, "BACKGROUND")
		c.wash:SetAllPoints(c)
		return c
	end)
	Under(chip, x, y, w, h)
	if chip.wash then
		local o = C.OFF or { 1, 1, 1 }
		chip.wash:SetColorTexture(o[1], o[2], o[3], 0.18)
	end
	Arrow(s.up and "up" or "down", x + 6, y + math.floor((h - 7) / 2), 8, 7, tone)
	Txt(size or "small", text, tone, x + 18, y + math.floor((h - th) / 2))
	return w, h
end

-- The Search Auction House and Stats for Nerds buttons, in a row at y (stacked when they don't fit);
-- returns the height used.
local buttons = {}
local function Buttons(x, y, w)
	if not buttons.math then
		buttons.math = API.Button(D.holder.front, L["Stats for Nerds"], 24)
		buttons.math:SetScript("OnClick", function() Advisor.ShowMath(true) end)
		buttons.search = API.Button(D.holder.front, L["Search Auction House"], 24)
		buttons.search:SetScript("OnClick", function() Advisor.Search() end)
		buttons.search:SetScript("OnEnter", function(self)
			local text = Advisor.CanSearch() and L["Searches the Auction House for this item."] or L["Open the Auction House first."]
			local H = ns.Host
			if H and H.Tip and H.Tip(self, nil, text, nil, "ANCHOR_TOP") then return end
			local tip = rawget(_G, "GameTooltip")
			if tip then
				tip:SetOwner(self, "ANCHOR_TOP")
				tip:SetText(text, 1, 1, 1, 1, true)
				tip:Show()
			end
		end)
		buttons.search:SetScript("OnLeave", function() local tip = rawget(_G, "GameTooltip"); if tip then tip:Hide() end end)
	end
	local list = {}
	if Advisor.Searchable() then
		local b = buttons.search
		b.text:SetText(L["Search Auction House"])
		if b.FitWidth then b.FitWidth(120) end
		local can = Advisor.CanSearch()
		if b.SetOff then pcall(b.SetOff, not can) end
		if type(API.MainButton) == "function" then pcall(API.MainButton, b, can) end
		list[#list + 1] = b
	else
		buttons.search:Hide()
	end
	local m = buttons.math
	m.text:SetText(L["Stats for Nerds"])
	if m.FitWidth then m.FitWidth(110) end
	list[#list + 1] = m
	local at, row, used = x, y, 0
	for _, b in ipairs(list) do
		local bw = math.ceil(b:GetWidth() or 110)
		if at > x and at + bw > x + w then
			at, row = x, row + 30
		end
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", D.holder, "TOPLEFT", at, -row)
		b:SetFrameLevel((D.holder.front:GetFrameLevel() or 0) + 2)
		b:Show()
		at = at + bw + 8
		used = row - y + 26
	end
	Looks.shown.buttons = #list
	return used
end

-- The verdict: the headline in GOOD (or BAD), the price on the right (under it when it doesn't
-- fit), at most two lines; returns the height used. boxed: in a shell with a line of the
-- headline's ink along its top.
local function Verdict(m, x, y, w, C, boxed)
	local pad = boxed and 12 or 0
	local top = y
	y = y + pad
	local tone = C[m.headTone] or C.VALUE
	local pw = Measure("head", m.price)
	local hw = w - 2 * pad
	local head
	if hw - pw - 12 >= 80 then
		head = Txt("head", m.head, tone, x + pad, y, hw - pw - 12)
		Txt("head", m.price, C.VALUE, x + w - pad - pw, y)
		y = y + TH(head) + 6
	else
		head = Txt("head", m.head, tone, x + pad, y, hw)
		y = y + TH(head) + 2
		y = y + TH(Txt("head", m.price, C.VALUE, x + pad, y)) + 6
	end
	for _, line in ipairs(m.say) do
		y = y + TH(Txt("body", line, C.TEXT, x + pad, y, hw)) + 3
	end
	y = y + 6
	y = y + Buttons(x + pad, y, hw)
	y = y + pad
	if boxed then
		Shell(x, top, w, y - top)
		Tex(x + 1, top + 1, w - 2, 2, tone)
	end
	Looks.shown.verdictBox = { x = x, y = top, w = w, h = y - top }
	Looks.shown.head, Looks.shown.say, Looks.shown.price = m.head, m.say, m.price
	return y - top
end

-- =============================================================================================
-- Trading Cards
-- =============================================================================================
local CARD_MIN, VS, GAP, PAD = 170, 34, 8, 10
local BADGE_GAP = 8   -- the least room between the pick's label and the winner's badge on one row

-- A stat row's parts: the number shown, its width, the change chip's width (0: none), and the
-- width left for the name.
local function RowParts(s, cw, vals, chips)
	local value = vals(s)
	local vw = Measure("title", value)
	local cwid = 0
	if chips and s.delta ~= 0 and not s.dim then cwid = 6 + 8 + 4 + Measure("small", Amount(s, s.delta, true)) + 8 end
	local nameW = math.max(30, cw - 2 * PAD - vw - 6 - (cwid > 0 and cwid + 6 or 0))
	return value, vw, cwid, nameW
end
-- How tall a stat row is on a card cw wide (the name wraps; a dim stat says why under it).
local function RowNeed(s, cw, vals, chips)
	local _, _, _, nameW = RowParts(s, cw, vals, chips)
	local _, h = Measure("body", s.name, nameW)
	if s.dim then
		local _, why = Measure("tiny", (Looks.noUse or L["No use to %s"]:format(Looks.spec or "")), nameW)
		h = h + why
	end
	return math.max(h, 20)
end

-- A card's stat rows: name (its color, wrapped), the number (large, white), and on the pick's
-- card the change as a chip. heights[i]: the row's height (two cards side by side: the taller of
-- the two, so their rows line up). Returns y.
local function StatRows(list, x, y, cw, vals, chips, C, heights)
	for i, s in ipairs(list) do
		local value, vw, cwid, nameW = RowParts(s, cw, vals, chips)
		local name = Txt("body", s.name, s.dim and C.OFF or s.color or C.VALUE, x + PAD, y, nameW)
		if s.dim then Txt("tiny", (Looks.noUse or L["No use to %s"]:format(Looks.spec or "")), C.OFF, x + PAD, y + TH(name), nameW) end
		local h = heights and heights[i] or RowNeed(s, cw, vals, chips)
		local right = x + cw - PAD
		if cwid > 0 then
			right = right - cwid
			DeltaChip(right, y + math.max(0, math.floor((h - 20) / 2)), s, C)
			right = right - 6
		end
		Txt("title", value, s.dim and C.OFF or C.VALUE, right - vw, y + math.max(0, math.floor((h - 18) / 2)))
		Rule(x + PAD, y + h + 3, cw - 2 * PAD, C)
		y = y + h + 7
	end
	return y
end

-- One card: the quality line along its top, the name, the icon with its slot and item level, the
-- stat rows, the Gear Score (the winner's in the accent, underlined). Returns its height (the
-- shell is sized by the caller: two cards side by side are as tall as each other).
local function CardBody(side, x, y, cw, C, heights)
	local top = y
	y = y + PAD
	local r, g, b = Advisor.QualityColor(side.quality)
	Tex(x + 1, top + 1, cw - 2, 2, { r, g, b })
	local name = Txt("head", side.name, { r, g, b }, x + PAD, y, cw - 2 * PAD)
	y = y + TH(name) + 6
	ItemIcon(x + PAD, y, 36, side.link, side.replaces, side.quality)
	local sub = Txt("small", side.sub, C.LABEL, x + PAD + 44, y + 2, cw - 2 * PAD - 44)
	y = y + math.max(36, TH(sub) + 2) + 6
	y = StatRows(side.stats, x, y, cw, side.vals, side.chips, C, heights)
	y = y + 4
	local label = Txt("small", L["Gear Score"], C.LABEL, x + PAD, y + 4)
	local sw, sh = Measure("title", side.score)
	local tone = side.winner and { API.Accent() } or C.VALUE
	Txt("title", side.score, tone, x + cw - PAD - sw, y + 1)
	if side.winner then
		-- (The winner's score underlined in the accent: the number that matters.)
		Tex(x + cw - PAD - sw, y + 1 + sh + 1, sw, 2, tone)
	end
	y = y + math.max(TH(label) + 8, sh + 6) + PAD
	return y - top
end

-- A small card for one hand of a pair: icon, name and hand, its own amounts of the stats shown.
local function MiniCard(p, stats, x, y, cw, C)
	local top = y
	y = y + 8
	local r, g, b = Advisor.QualityColor(p.rec.quality)
	Tex(x + 1, top + 1, cw - 2, 2, { r, g, b })
	ItemIcon(x + 8, y, 28, p.rec.link, nil, p.rec.quality)
	local name = Txt("body", p.rec.name or "", { r, g, b }, x + 42, y, cw - 50)
	local hand = Txt("small", Looks.SubLine(p), C.LABEL, x + 42, y + TH(name) + 1, cw - 50)
	y = y + math.max(28, TH(name) + 1 + TH(hand)) + 6
	for _, s in ipairs(stats) do
		local n = Looks.PieceStat(p, s.stat)
		if n ~= 0 then
			local value = Amount(s, n)
			local vw = Measure("head", value)
			local nm = Txt("body", s.name, s.dim and C.OFF or s.color or C.VALUE, x + 8, y, cw - 16 - vw - 6)
			Txt("head", value, s.dim and C.OFF or C.VALUE, x + cw - 8 - vw, y)
			y = y + math.max(TH(nm), 16) + 3
		end
	end
	y = y + 6
	Shell(x, top, cw, y - top)
	return y - top
end

-- A dashed box at (x, y), w x h.
local function DashedBox(x, y, w, h, c)
	Dashed(x, y, x + w, y, c, 1, 0.8, 4, 4)
	Dashed(x + w, y, x + w, y + h, c, 1, 0.8, 4, 4)
	Dashed(x + w, y + h, x, y + h, c, 1, 0.8, 4, 4)
	Dashed(x, y + h, x, y, c, 1, 0.8, 4, 4)
end
Looks.DashedBox = DashedBox

-- The dashed card of an empty slot, h tall: a dashed square, "Empty Head Slot", Gear Score 0.
local function EmptyCard(m, x, y, cw, h, C)
	local edge = C.OFF or { 1, 1, 1 }
	DashedBox(x, y, cw, h, edge)
	local t1 = L["Empty %s Slot"]:format(m.slot)
	local _, th = Measure("head", t1, cw - 16)
	local mid = y + math.floor(h / 2)
	DashedBox(x + math.floor((cw - 30) / 2), mid - th - 40, 30, 30, edge)
	local t = Txt("head", t1, C.LABEL, x + 8, mid - th - 2, cw - 16, "CENTER")
	Txt("small", L["Gear Score"] .. " 0", C.OFF, x + 8, mid - th - 2 + TH(t) + 4, cw - 16, "CENTER")
	Looks.shown.emptyCard = t1
end

-- Dims everything a card drew (its shell, texts, icons, chips): the one replaced by a winner.
local function Dim(list)
	for _, r in ipairs(list or {}) do if r.SetAlpha then r:SetAlpha(0.5) end end
end

local function Cards(m, ex, w, C)
	local e = ex.entry or {}
	local across = (w - VS - 2 * GAP) / 2 >= CARD_MIN
	local cw = across and math.floor((w - VS - 2 * GAP) / 2) or w
	Looks.shown.layout = across and "across" or "stacked"
	-- The two sides: what you have (one card, a pair of small cards, or the empty slot's), the pick.
	local old = ex.gone or {}
	local mine = (#old == 1) and old[1] or nil
	local oldSide = mine and {
		name = mine.rec.name or "", quality = mine.rec.quality, link = mine.rec.link, stats = m.cards,
		sub = Looks.SubLine(mine), vals = function(s) return Amount(s, s.now) end, score = m.base,
	} or nil
	local newSide = {
		name = m.name, quality = e.quality, link = e.link, replaces = e.replaces, stats = m.cards, chips = true,
		sub = Looks.SubLine(ex.added and ex.added[1], e), vals = function(s) return Amount(s, s.new) end,
		score = m.score, winner = m.win or m.empty,
	}
	-- (Each row as tall as the taller of its two, so the rows of cards side by side line up.)
	local heights = {}
	for i, s in ipairs(m.cards) do
		heights[i] = RowNeed(s, cw, newSide.vals, true)
		if oldSide then heights[i] = math.max(heights[i], RowNeed(s, cw, oldSide.vals, false)) end
	end
	local rlabel = Advisor.SourceText(e.kind)
	local lx, rx = 0, across and (cw + GAP + VS + GAP) or 0
	-- (The winner's badge sits on the pick's label row, right-aligned: never across a card's top line.)
	local badge = m.ribbon and (m.win or m.empty) and m.ribbon or nil
	local bw, bh = 0, 0
	if badge then
		local tw, th = Measure("body", badge)
		bw, bh = math.min(tw + 16, cw), th + 6
	end
	local lh = select(2, Measure("small", EquippedWord()))
	-- (A label and badge too wide for one row, as "Recompensa de mision" beside "Ocupa una ranura" on
	-- a 182 card: the badge on a row of its own above the label, both right where they were.)
	local stack = badge and (Measure("small", rlabel) + BADGE_GAP + bw > cw) or false
	local function LabelRow()
		if stack then return bh + 2 + lh, bh + 2 end
		local h = math.max(lh, bh)
		return h, math.floor((h - lh) / 2)
	end
	local row, ly = lh, 0
	if across then row, ly = LabelRow() end
	local la = Txt("small", EquippedWord(), C.LABEL, lx, ly)
	if across then Txt("small", rlabel, C.LABEL, rx, ly) end
	local leftTop = math.max(TH(la) + ly, row) + 4
	local badgeY, labelY = across and 0 or nil, ly
	-- What you have.
	local leftH
	local drawn = {}
	D.collect = drawn
	if m.pair then
		local yy = leftTop
		for i, p in ipairs(old) do
			if i > 2 then break end
			yy = yy + MiniCard(p, m.cards, lx, yy, cw, C) + 6
		end
		leftH = yy - leftTop - 6
		Looks.shown.minis = math.min(2, #old)
	elseif oldSide then
		leftH = CardBody(oldSide, lx, leftTop, cw, C, heights)
	elseif not across then
		leftH = 150
		EmptyCard(m, lx, leftTop, cw, leftH, C)
	end
	D.collect = nil
	-- The pick's card: beside (VS between), or under (VS between, centered).
	local rightTop = leftTop
	if not across then
		local vy = leftTop + leftH + GAP
		AccentShell(math.floor((w - VS) / 2), vy, VS, 22)
		local t = Txt("small", L["VS"], C.VALUE, math.floor((w - VS) / 2), vy + 4, VS, "CENTER")
		Looks.shown.vs = t:GetText()
		local ry = vy + 22 + GAP
		local srow, sy = LabelRow()
		local rl = Txt("small", rlabel, C.LABEL, 0, ry + sy)
		rightTop = ry + math.max(TH(rl) + sy, srow) + 4
		badgeY, labelY = ry, ry + sy
	end
	local newH = CardBody(newSide, rx, rightTop, cw, C, heights)
	local tall = across and math.max(newH, leftH or newH) or newH
	Shell(rx, rightTop, cw, tall)
	if across and not leftH then
		-- (The empty slot's card, as tall as the pick's.)
		leftH = tall
		EmptyCard(m, lx, leftTop, cw, leftH, C)
	end
	if oldSide then
		D.collect = drawn
		Shell(lx, leftTop, cw, across and tall or leftH)
		D.collect = nil
	end
	-- (The one replaced, dimmed when the pick wins.)
	if m.win and #old > 0 then
		Dim(drawn)
		Looks.shown.dimmed = true
	end
	if across then
		local vy = leftTop + 60
		AccentShell(cw + GAP, vy, VS, VS)
		local t = Txt("head", L["VS"], C.VALUE, cw + GAP, vy + math.floor((VS - 15) / 2), VS, "CENTER")
		Looks.shown.vs = t:GetText()
	end
	-- The winner's badge: on the pick's label row, flush with the card's right edge, above its top line.
	if badge and badgeY then
		local rxr = rx + cw - bw
		GoodBadge(rxr, badgeY, bw, bh, C)
		Txt("body", badge, C.GOOD or C.VALUE, rxr + 8, badgeY + 3, bw - 16, "CENTER")
		Looks.shown.ribbon = badge
		Looks.shown.ribbonBox = { x = rxr, y = badgeY, w = bw, h = bh, cardX = rx, cardW = cw, cardTop = rightTop,
			label = { x = rx, y = labelY, w = Measure("small", rlabel), h = lh }, stacked = stack }
	end
	Looks.shown.winner = (m.win or m.empty) and "new" or nil
	Looks.shown.stats, Looks.shown.colors = {}, {}
	for i, s in ipairs(m.cards) do
		Looks.shown.stats[i] = s.stat
		Looks.shown.colors[s.stat] = s.dim and "OFF" or s.color
	end
	return (across and (leftTop + tall) or (rightTop + newH)) + 12
end

-- The line under a card's name: the slot (Two-Hand for a two-hander) and the item level.
function Looks.SubLine(p, e)
	local rec = p and p.rec
	local slot
	if e then
		slot = Advisor.SlotName(e.twoHand and "TWOHAND" or e.group)
	elseif rec then
		local group = rec.equipLoc == "INVTYPE_2HWEAPON" and "TWOHAND" or (ns.Compare.GROUP_OF[rec.equipLoc] or "")
		slot = Advisor.SlotName(p.off and "OFFHAND" or group)
	end
	slot = slot or ""
	local level = rec and rec.link and ns.Game.ItemFacts(rec.link) or nil
	if tonumber(level) then return L["%s, %s"]:format(slot, L["Item Level %d"]:format(level)) end
	return slot
end

-- =============================================================================================
-- Stat Chips
-- =============================================================================================
-- An item tile: icon, name, and under it whose it is and its slot. Returns its width and height.
local function Tile(p, rec, x, y, maxW, C, source, dim)
	local name = rec and rec.name or ""
	local r, g, b = Advisor.QualityColor(rec and rec.quality)
	local nw = Measure("body", name)
	local sub = L["%s, %s"]:format(source, Looks.SubLine(p))
	local sw = Measure("small", sub)
	local tw = math.max(40, math.min(maxW - 44, math.max(nw, sw)))
	local drawn = {}
	D.collect = drawn
	ItemIcon(x, y, 34, rec and rec.link, nil, rec and rec.quality)
	local n = Txt("body", name, { r, g, b }, x + 42, y, tw)
	local s = Txt("small", sub, C.LABEL, x + 42, y + TH(n) + 1, tw)
	D.collect = nil
	local h = math.max(34, TH(n) + 1 + TH(s))
	if dim then
		for _, region in ipairs(drawn) do region:SetAlpha(0.5) end
	end
	return 42 + tw, h
end

local function ArrowRight(x, y, w, C)
	local c = C.LABEL or { 1, 1, 1 }
	if not Line(x, y, x + w - 6, y, c, 3) then
		Tex(x, y - 1, w - 6, 3, c)
	end
	Arrow("right", x + w - 9, y - 6, 9, 12, c)
end

-- A stat chip: the arrow badge (GOOD up, BAD down), the change large and white, the stat in its
-- color; a pill of Daylight UI's (API.Chip) under it. At most maxW wide: a long stat name wraps.
-- Returns width, height.
local function ChipSize(s, maxW)
	local nw, nh = Measure("head", Amount(s, s.delta, true))
	local sw = Measure("body", s.name)
	local fixed = 8 + 14 + 6 + nw + 6 + 12
	local nameW = math.min(sw, math.max(30, maxW - fixed))
	local _, sh = Measure("body", s.name, nameW)
	return fixed + nameW, math.max(30, nh + 10, sh + 10), nw, nh, nameW, sh
end
local function StatChip(s, x, y, C, maxW)
	local tone = s.up and (C.GOOD or { 0, 1, 0 }) or (C.BAD or { 1, 0, 0 })
	local num = Amount(s, s.delta, true)
	local w, h, nw, nh, nameW, sh = ChipSize(s, maxW)
	local chip = Take("statchip", function()
		if type(API.Chip) == "function" then
			local ok, c = pcall(API.Chip, D.holder.back, "")
			if ok and c then
				if c.SetOn then pcall(c.SetOn, false) end
				return c
			end
		end
		local c = CreateFrame("Frame", nil, D.holder.back)
		c.wash = c:CreateTexture(nil, "BACKGROUND")
		c.wash:SetAllPoints(c)
		return c
	end)
	Under(chip, x, y, w, h)
	if chip.wash then
		local o = C.OFF or { 1, 1, 1 }
		chip.wash:SetColorTexture(o[1], o[2], o[3], 0.18)
	end
	-- (The stat's color along the chip's foot.)
	if s.color then Tex(x + 10, y + h - 3, w - 20, 2, s.color) end
	Arrow(s.up and "up" or "down", x + 8, y + math.floor((h - 12) / 2), 14, 12, tone)
	Txt("head", num, C.VALUE, x + 28, y + math.floor((h - nh) / 2))
	Txt("body", s.name, s.color or C.VALUE, x + 28 + nw + 6, y + math.floor((h - sh) / 2), nameW)
	return w, h
end

local function Chips(m, ex, w, C)
	local e = ex.entry or {}
	local y, x = 0, 0
	-- The items: yours (dimmed when the pick wins), an arrow, the pick; the verdict chip on the
	-- right. Stacked when they don't fit on one line.
	local olds = ex.gone or {}
	local maxTile = math.max(150, math.floor((w - 40) / 2))
	local vText = m.ribbon or L["Not Better"]
	local vw, vh = Measure("body", vText)
	-- (The price is said once, on the verdict's line under the chips, as in the other looks.)
	local verdictW = vw + 24
	-- (Measured first: one line holds yours, the arrow, the pick and the verdict, or not.)
	local function tileW(rec, p, source)
		local nw = Measure("body", rec and rec.name or "")
		local sw = Measure("small", L["%s, %s"]:format(source, Looks.SubLine(p)))
		return 42 + math.min(maxTile - 44, math.max(nw, sw))
	end
	local leftW = 0
	for _, p in ipairs(olds) do leftW = math.max(leftW, tileW(p.rec, p, EquippedWord())) end
	if #olds == 0 then leftW = Measure("body", L["Empty %s Slot"]:format(m.slot)) + 42 end
	local newRec = ex.added and ex.added[1] and ex.added[1].rec or ex.rec
	local rightW = tileW(newRec, ex.added and ex.added[1], Advisor.SourceText(e.kind))
	local oneLine = leftW + 40 + rightW + 16 + verdictW <= w
	Looks.shown.layout = oneLine and "line" or "stacked"
	local ty = y
	if #olds == 0 then
		DashedBox(x, ty, 34, 34, C.OFF or { 1, 1, 1 })
		local t = Txt("body", L["Empty %s Slot"]:format(m.slot), C.LABEL, x + 42, ty + 9, maxTile - 44)
		Looks.shown.emptyCard = t:GetText()
		ty = ty + math.max(38, TH(t) + 13)
	else
		for _, p in ipairs(olds) do
			local _, h = Tile(p, p.rec, x, ty, maxTile, C, EquippedWord(), m.win)
			ty = ty + h + 4
		end
	end
	local leftBottom = ty
	local ny, nx
	if oneLine then
		nx, ny = x + leftW + 40, y + math.max(0, math.floor((leftBottom - y - 34) / 2))
		ArrowRight(x + leftW + 6, ny + 17, 28, C)
	else
		nx, ny = x + 40, leftBottom + 4
		ArrowRight(x + 4, ny + 17, 28, C)
	end
	local _, nh = Tile(ex.added and ex.added[1], newRec, nx, ny, oneLine and rightW or (w - 40), C, Advisor.SourceText(e.kind))
	local itemsBottom = math.max(leftBottom, ny + nh)
	-- The verdict chip, in the accent (a pick that isn't better: a plain shell).
	local vx, vy
	local cw, ch = vw + 24, vh + 12
	if oneLine then
		vx, vy = w - cw, y
	else
		vx, vy = 0, itemsBottom + 8
	end
	if m.win or m.empty then AccentShell(vx, vy, cw, ch) else Shell(vx, vy, cw, ch) end
	Txt("body", vText, C.VALUE, vx + 12, vy + 6)
	Looks.shown.ribbon = (m.win or m.empty) and m.ribbon or nil
	if oneLine then
		y = math.max(itemsBottom, vy + ch) + 12
	else
		y = vy + ch + 12
	end
	-- The chips: gains first, at most five, wrapped onto more lines.
	local cx, rowH = 0, 0
	Looks.shown.chips, Looks.shown.colors = {}, {}
	for _, s in ipairs(m.chips) do
		local need = ChipSize(s, w)
		if cx > 0 and cx + need > w then
			cx, y = 0, y + rowH + 8
			rowH = 0
		end
		local cw2, ch2 = StatChip(s, cx, y, C, w)
		cx = cx + cw2 + 8
		rowH = math.max(rowH, ch2)
		Looks.shown.chips[#Looks.shown.chips + 1] = s.stat
		Looks.shown.colors[s.stat] = s.color
	end
	y = y + rowH + 12
	Looks.shown.winner = (m.win or m.empty) and "new" or nil
	Looks.shown.dimmed = m.win and #olds > 0 or nil
	return y
end

-- =============================================================================================
-- Classic RPG
-- =============================================================================================
-- A panel's shell and its title in the accent; Looks.shown.panels keeps where each one went.
local function Panel(title, x, y, w, h)
	Shell(x, y, w, h)
	local r, g, b = API.Accent()
	Txt("small", title, { r, g, b }, x + 10, y + 8)
	local list = Looks.shown.panels or {}
	Looks.shown.panels = list
	list[#list + 1] = { title = title, x = x, y = y, w = w, h = h }
end
local TITLE_H = 8 + 18   -- a panel's title and the gap under it

-- A text cut to maxW px with "..." at its end, a whole character at a time (UTF-8); the text
-- itself when it fits. Returns the text and whether it was cut.
local function Cut(size, text, maxW)
	if Measure(size, text) <= maxW then return text, false end
	local chars = {}
	for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
	local lo, hi = 0, #chars
	while lo < hi do
		local mid = math.ceil((lo + hi) / 2)
		if Measure(size, table.concat(chars, "", 1, mid) .. "...") <= maxW then lo = mid else hi = mid - 1 end
	end
	local kept = table.concat(chars, "", 1, lo):gsub("%s+$", "")
	return kept .. "...", true
end

-- A small arrow to the right: a 2 px line and its head, 18 px wide, centered on mid.
local function Pointer(x, mid, C)
	local c = C.LABEL or { 1, 1, 1 }
	if not Line(x, mid, x + 12, mid, c, 2) then Tex(x, mid - 1, 12, 2, c) end
	Arrow("right", x + 12, mid - 4, 6, 8, c)
end

-- The tooltip of the Equip line: both sides' full names.
local function EquipTip(self)
	local lines = self.tipLines or {}
	local H = ns.Host
	if H and H.Tip and H.Tip(self, nil, lines, nil, "ANCHOR_TOP") then return end
	local tip = rawget(_G, "GameTooltip")
	if not tip then return end
	tip:SetOwner(self, "ANCHOR_TOP")
	tip:SetText(lines[1] or "", 1, 1, 1, 1, true)
	for i = 2, #lines do tip:AddLine(lines[i], 1, 1, 1, true) end
	tip:Show()
end

-- Equip: one line, what you have -> the pick, each in its quality's color ("Empty Head Slot" in
-- OFF for an empty slot; a pair "Twisted Sabre + Diamond Hammer"). A name too long for its half is
-- cut with "..."; the whole line shows both full names on hover. Returns the panel's bottom.
local function Equip(m, ex, x, y, w, C)
	local function side(list)
		local names = {}
		for _, p in ipairs(list) do names[#names + 1] = p.rec and p.rec.name or "" end
		local q = list[1] and list[1].rec and list[1].rec.quality
		return table.concat(names, " + "), { Advisor.QualityColor(q) }
	end
	local old = ex.gone or {}
	local adds = {}
	for _, p in ipairs(ex.added or {}) do if p.new then adds[#adds + 1] = p end end
	if #adds == 0 then adds = ex.added or {} end
	local nowT, nowC
	if #old == 0 then
		nowT, nowC = L["Empty %s Slot"]:format(m.slot), C.OFF or { 0.5, 0.5, 0.5 }
	else
		nowT, nowC = side(old)
	end
	local newT, newC = side(adds)
	-- (The two names share what the arrow leaves; a short one keeps its whole width.)
	local avail = math.max(40, w - 20 - 30)
	local nw0, ww0 = Measure("body", nowT), Measure("body", newT)
	local nw, ww = nw0, ww0
	if nw0 + ww0 > avail then
		local half = math.floor(avail / 2)
		if nw0 <= half then ww = avail - nw0
		elseif ww0 <= half then nw = avail - ww0
		else nw, ww = half, avail - half end
	end
	local nowS, cutNow = Cut("body", nowT, nw)
	local newS, cutNew = Cut("body", newT, ww)
	local ty = y + TITLE_H
	local a = Txt("body", nowS, nowC, x + 10, ty)
	local ax = x + 10 + Measure("body", nowS) + 6
	Pointer(ax, ty + 7, C)
	local bx = ax + 24
	local b = Txt("body", newS, newC, bx, ty)
	local right = bx + Measure("body", newS)
	local h = math.max(TH(a), TH(b))
	local hover = Take("hover", function()
		local f = CreateFrame("Button", nil, D.holder.front)
		f:SetScript("OnEnter", EquipTip)
		f:SetScript("OnLeave", function() local tip = rawget(_G, "GameTooltip"); if tip then tip:Hide() end end)
		return f
	end)
	hover:ClearAllPoints()
	hover:SetPoint("TOPLEFT", D.holder, "TOPLEFT", x + 10, -ty)
	hover:SetSize(math.max(1, right - x - 10), h)
	hover:SetFrameLevel((D.holder.front:GetFrameLevel() or 0) + 1)
	hover.tipLines = { L["Now"] .. ": " .. Colored(nowT, nowC), L["New"] .. ": " .. Colored(newT, newC) }
	Looks.shown.equip = { y = ty, now = nowS, new = newS, full = { nowT, newT }, cut = cutNow or cutNew, x = x + 10,
		arrowX = ax, newX = bx, right = right, hover = hover }
	return ty + h + 10
end

-- A bar on the Stat Graph's scale: the bigger of now and new fills it. What stays (the smaller of
-- the two) in the stat's color, and the change over it: a gain in GOOD up to the new value, a loss
-- in BAD from the new value up to what you had (1 -> 0: an empty bar, red where the 1 was).
function Looks.BarParts(now, new)
	now, new = math.max(0, tonumber(now) or 0), math.max(0, tonumber(new) or 0)
	local top = math.max(now, new)
	if top <= 0 then return { keep = 0, from = 0, to = 0 } end
	local keep = math.min(now, new) / top
	local parts = { keep = keep, from = keep, to = 1 }
	if new > now then parts.tone = "GOOD" elseif new < now then parts.tone = "BAD" else parts.to = keep end
	return parts
end
-- The Status rows' bars: BAR_W at most (BAR_MIN at least, else none), BAR_H tall; a loss is a
-- thin LOSS_H strip at LOSS_ALPHA in the middle, so a small loss reads small.
local BAR_W, BAR_MIN, BAR_H, LOSS_H, LOSS_ALPHA = 120, 40, 8, 4, 0.5
Looks.BAR_W, Looks.LOSS_ALPHA = BAR_W, LOSS_ALPHA
-- Daylight UI's progress pill (API.ProgressBar) or the plain status bar (API.Bar), its own fill
-- what stays, in the stat's color; the change a piece of its own over it.
local function InlineBar(s, x, y, bw, C)
	local parts = Looks.BarParts(s.now, s.new)
	local bar = Take("bar", function()
		local b
		if type(API.ProgressBar) == "function" then
			local ok, made = pcall(API.ProgressBar, D.holder.front, BAR_H)
			if ok then b = made end
		end
		if not b and type(API.Bar) == "function" then
			local ok, made = pcall(API.Bar, D.holder.front)
			if ok then b = made end
		end
		b = b or CreateFrame("StatusBar", nil, D.holder.front)
		b.seg = b:CreateTexture(nil, "OVERLAY", nil, 7)
		return b
	end)
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", D.holder, "TOPLEFT", x, -y)
	bar:SetSize(bw, BAR_H)
	if bar.SetMinMaxValues then bar:SetMinMaxValues(0, 1) end
	if bar.SetValue then bar:SetValue(parts.keep) end
	local c = s.color or C.VALUE
	if type(bar.fill) == "table" and bar.fill.SetVertexColor then
		bar.fill:SetVertexColor(c[1], c[2], c[3], 1)
	elseif bar.SetStatusBarColor then
		bar:SetStatusBarColor(c[1], c[2], c[3], 1)
	end
	local seg = bar.seg
	local rec = { keep = parts.keep, from = parts.from, to = parts.to, tone = parts.tone, width = bw, x = x, y = y, h = BAR_H }
	if parts.tone then
		local tone = C[parts.tone] or (parts.tone == "GOOD" and { 0, 1, 0 } or { 1, 0, 0 })
		local loss = parts.tone == "BAD"
		rec.segX = math.floor(parts.from * bw + 0.5)
		rec.segW = math.max(2, math.floor((parts.to - parts.from) * bw + 0.5))
		rec.segH = loss and LOSS_H or BAR_H
		rec.segA = loss and LOSS_ALPHA or 1
		seg:ClearAllPoints()
		seg:SetPoint("TOPLEFT", bar, "TOPLEFT", rec.segX, -math.floor((BAR_H - rec.segH) / 2))
		seg:SetSize(rec.segW, rec.segH)
		seg:SetColorTexture(tone[1], tone[2], tone[3], rec.segA)
		seg:Show()
	else
		seg:Hide()
	end
	Looks.shown.bars = Looks.shown.bars or {}
	Looks.shown.bars[s.stat] = rec
	return bar
end

-- The Status rows' columns: the abbreviation (abW), now (nW, right-aligned), a small arrow, new
-- (nW), up or down, then the bar. STATUS_FIXED: every pad and arrow between them.
local STATUS_FIXED = 10 + 8 + 5 + 22 + 5 + 9 + 10 + 10
local function StatusWidths(rows)
	local abW, nW = 0, 0
	for _, s in ipairs(rows) do
		abW = math.max(abW, Measure("body", Abbr(s.stat)))
		nW = math.max(nW, Measure("body", Amount(s, s.now)), Measure("body", Amount(s, s.new)))
	end
	return abW, nW
end

-- Status: a row for every stat that changes (the Stat Graph's, in its order): the abbreviation in
-- its color, "0 -> 4", an arrow up in GOOD or down in BAD, and the bar. Returns the rows' bottom.
local function Status(rows, x, y, w, C)
	local abW, nW = StatusWidths(rows)
	abW = math.max(1, math.min(abW, w - STATUS_FIXED - 2 * nW - BAR_MIN))
	local ly = y + TITLE_H
	Looks.shown.status = {}
	for _, s in ipairs(rows) do
		local tone = s.up and (C.GOOD or { 0, 1, 0 }) or (C.BAD or { 1, 0, 0 })
		local a = Txt("body", Abbr(s.stat), s.color or C.VALUE, x + 10, ly, abW)
		local rh = math.max(TH(a), 18)
		local nx = x + 10 + abW + 8
		local oldT, newT = Amount(s, s.now), Amount(s, s.new)
		Txt("body", oldT, C.VALUE, nx + nW - Measure("body", oldT), ly)
		local ax = nx + nW + 5
		Pointer(ax, ly + 7, C)
		Txt("body", newT, tone, ax + 22 + nW - Measure("body", newT), ly)
		local ux = ax + 22 + nW + 5
		Arrow(s.up and "up" or "down", ux, ly + 3, 9, 8, tone)
		local bx = ux + 9 + 10
		local bw = math.min(BAR_W, x + w - 10 - bx)
		if bw >= BAR_MIN then InlineBar(s, bx, ly + math.floor((14 - BAR_H) / 2), bw, C) end
		ly = ly + rh
		local list = Looks.shown.status
		list[#list + 1] = s.stat
	end
	if #rows == 0 then
		ly = ly + TH(Txt("body", Looks.NoChange(), C.OFF, x + 10, ly, w - 20)) + 2
	end
	return ly + 8
end

-- The Stat Graph's corner labels: the name (small, in its stat's color) and under it the change
-- (tiny, in GOOD or BAD), centered on each other.
local GRAPH_R_MAX, GRAPH_R_MIN, LABEL_PAD = 100, 34, 8
local function Labels(axes)
	local out = {}
	for i, ax in ipairs(axes) do
		local name = Abbr(ax.stat)
		local nw, nh = Measure("small", name)
		local dw, dh = 0, 0
		if ax.changed and ax.label then dw, dh = Measure("tiny", ax.label) end
		out[i] = { name = name, nw = nw, nh = nh, dw = dw, dh = dh, w = math.max(nw, dw), h = nh + (dw > 0 and dh + 1 or 0) }
	end
	return out
end
local function Angle(i, n) return -math.pi / 2 + (i - 1) * 2 * math.pi / n end
-- How far past the rim a label's center sits: LABEL_PAD from the rim point to the box's nearest
-- edge. The rim point is the shape's furthest point in its direction, so the box touches nothing.
local function LabelOff(lb, a) return LABEL_PAD + lb.w / 2 * math.abs(math.cos(a)) + lb.h / 2 * math.abs(math.sin(a)) end
local function LabelBox(lb, i, n, cx, cy, R)
	local a = Angle(i, n)
	local d = R + LabelOff(lb, a)
	local mx, my = cx + math.cos(a) * d, cy + math.sin(a) * d
	return { x = math.floor(mx - lb.w / 2 + 0.5), y = math.floor(my - lb.h / 2 + 0.5), w = lb.w, h = lb.h }
end
-- The biggest radius whose labels fit in a panel gw wide (6 px in from each side), at most
-- GRAPH_R_MAX; and how far the graph and its labels reach above and below its middle.
local function GraphSize(lbs, gw)
	local n = #lbs
	local half = gw / 2 - 6
	local R = GRAPH_R_MAX
	for i, lb in ipairs(lbs) do
		local a = Angle(i, n)
		local c = math.abs(math.cos(a))
		if c > 1e-6 then R = math.min(R, (half - lb.w / 2) / c - LabelOff(lb, a)) end
	end
	R = math.max(GRAPH_R_MIN, math.floor(R))
	local up, down = R, 0
	for i, lb in ipairs(lbs) do
		local a = Angle(i, n)
		local s = math.sin(a)
		local d = (R + LabelOff(lb, a)) * s
		up = math.max(up, -d + lb.h / 2)
		down = math.max(down, R * s, d + lb.h / 2)
	end
	return R, math.ceil(up), math.ceil(down)
end

-- The Stat Graph at (cx, cy), radius R:
--   rings and spokes faint;
--   the NEW shape as a lit gem: one wedge per corner (middle -> corner i -> corner i + 1), its
--   left edge in stat i's color and its right edge in stat i + 1's (a horizontal gradient, about
--   0.45 alpha, light enough that the now outline reads), under a second wedge dark at the middle
--   and clear at the rim (a vertical one);
--   what you have NOW as a clear outline (2 px, the VALUE ink, dashed) over it: a loss is the dent
--   of the new shape inside it;
--   at each corner that changes a dot on the new point (the stat's color for a gain, BAD for a
--   loss); outside the rim each corner's name, and under it its change ("+4", "-1") in GOOD or BAD.
-- Without SetVertexOffset or SetGradient: the outlines alone, the new one in the stats' colors.
local FILL_ALPHA, DEPTH_ALPHA, FLOOR = 0.45, 0.5, 0.04
Looks.FILL_ALPHA = FILL_ALPHA
local function Graph(axes, lbs, cx, cy, R, C)
	local n = #axes
	local function at(i) return axes[(i - 1) % n + 1] end
	local function pt(i, v)
		local a = Angle(i, n)
		return { cx + math.cos(a) * R * v, cy + math.sin(a) * R * v }
	end
	local function mid(p, q) return { (p[1] + q[1]) / 2, (p[2] + q[2]) / 2 } end
	local g = { axes = n, stats = {}, wedges = {}, marks = {}, labels = {}, cx = cx, cy = cy, R = R, rim = {} }
	Looks.shown.graph = g
	for i, ax in ipairs(axes) do
		g.stats[i] = ax.stat
		g.rim[i] = pt(i, 1)
	end
	local lines0 = Count("line")
	local faint = C.OFF or { 1, 1, 1 }
	local bad = C.BAD or { 1, 0, 0 }
	local good = C.GOOD or { 0, 1, 0 }
	local ink = C.VALUE or C.TEXT or { 1, 1, 1 }
	D.lineSub = 0
	for k = 1, 4 do
		for i = 1, n do
			local a, b = pt(i, k / 4), pt(i + 1, k / 4)
			Line(a[1], a[2], b[1], b[2], faint, 1, 0.15)
		end
	end
	for i = 1, n do
		local b = pt(i, 1)
		Line(cx, cy, b[1], b[2], faint, 1, 0.15)
	end
	local newP, nowP = {}, {}
	for i = 1, n do
		newP[i] = pt(i, math.max(FLOOR, axes[i].vNew))
		nowP[i] = pt(i, math.max(FLOOR, axes[i].vNow))
	end
	newP[n + 1], nowP[n + 1] = newP[1], nowP[1]
	-- The fill: a gem of the stats' colors, or (no gradients here) nothing.
	local probe = Take("probe", function() return D.holder.front:CreateTexture(nil, "BACKGROUND") end)
	probe:Hide()
	local fill = CanShade(probe)
	g.mode = fill and "fill" or "outline"
	local center = { cx, cy }
	local fallback = { 1, 1, 1 }
	if fill then
		for i = 1, n do
			local c1, c2 = at(i).color or ink, at(i + 1).color or ink
			local t = Shape("wedge", "BORDER", 0, center, newP[i], newP[i + 1])
			if t then
				t:SetColorTexture(1, 1, 1, 1)
				pcall(t.SetGradient, t, "HORIZONTAL", Color(c1, FILL_ALPHA), Color(c2, FILL_ALPHA))
				g.wedges[#g.wedges + 1] = { from = at(i).stat, to = at(i + 1).stat }
			end
			local d = Shape("wedgedepth", "BORDER", 1, center, newP[i], newP[i + 1])
			if d then
				d:SetColorTexture(1, 1, 1, 1)
				-- (Dark at the middle, the top corners; clear at the rim, the bottom ones.)
				pcall(d.SetGradient, d, "VERTICAL", Color({ 0, 0, 0 }, 0), Color({ 0, 0, 0 }, DEPTH_ALPHA))
			end
		end
	end
	-- The new shape's rim, each half of an edge in the color of the corner it leaves.
	D.lineSub = 2
	for i = 1, n do
		local a, b = newP[i], newP[i + 1]
		local m = mid(a, b)
		local thick, alpha = fill and 1 or 2, fill and 0.85 or 1
		Line(a[1], a[2], m[1], m[2], at(i).color or fallback, thick, alpha)
		Line(m[1], m[2], b[1], b[2], at(i + 1).color or fallback, thick, alpha)
	end
	-- What you have now: a clear outline over it all.
	D.lineSub = 4
	for i = 1, n do
		local a, b = nowP[i], nowP[i + 1]
		Dashed(a[1], a[2], b[1], b[2], ink, 2, 0.8, 5, 3)
	end
	D.lineSub = 0
	g.outline = "dashed"
	-- The dots on the new points, and each corner's name with its change under it.
	for i, ax in ipairs(axes) do
		if ax.changed then
			local tone = ax.loss and bad or (ax.color or ink)
			local p = newP[i]
			local dot = Take("dot", function() return D.holder.front:CreateTexture(nil, "OVERLAY") end)
			dot:ClearAllPoints()
			dot:SetPoint("TOPLEFT", D.holder, "TOPLEFT", p[1] - 3, -(p[2] - 3))
			dot:SetSize(6, 6)
			dot:SetColorTexture(tone[1], tone[2], tone[3], 1)
		end
		local lb = lbs[i]
		local box = LabelBox(lb, i, n, cx, cy, R)
		g.labels[i] = box
		local nx = box.x + math.floor((box.w - lb.nw) / 2)
		Txt("small", lb.name, ax.color or C.VALUE, nx, box.y)
		if lb.dw > 0 then
			local tone = ax.gain and good or bad
			local dx, dy = box.x + math.floor((box.w - lb.dw) / 2), box.y + lb.nh + 1
			Txt("tiny", ax.label, tone, dx, dy)
			g.marks[#g.marks + 1] = { stat = ax.stat, color = tone, text = ax.label, nameX = nx, nameY = box.y, x = dx, y = dy,
				w = lb.dw, nameW = lb.nw }
		end
	end
	g.fills = #g.wedges
	g.lines = Count("line") - lines0
	return fill
end

-- The key under the graph, centered on cx at y: Now a dashed outline, New a swatch of the gem's
-- colors (a plain one without gradients).
local function Legend(axes, cx, y, filled, C)
	local nowW = Measure("small", L["Now"])
	local kx = cx - math.floor((24 + nowW + 16 + 18 + Measure("small", L["New"])) / 2)
	Dashed(kx, y + 6, kx + 18, y + 6, C.VALUE or { 1, 1, 1 }, 2, 0.8, 5, 3)
	Txt("small", L["Now"], C.LABEL, kx + 24, y)
	local nx2 = kx + 24 + nowW + 16
	local c1 = axes[1] and axes[1].color or C.VALUE or { 1, 1, 1 }
	local c2 = axes[2] and axes[2].color or c1
	-- (A swatch of its own: a gradient left on a pooled texture would tint whatever took it next.)
	local sw = Take("swatch", function() return D.holder.front:CreateTexture(nil, "ARTWORK") end)
	sw:ClearAllPoints()
	sw:SetPoint("TOPLEFT", D.holder, "TOPLEFT", nx2, -(y + 1))
	sw:SetSize(14, 10)
	if filled and CanShade(sw) then
		sw:SetColorTexture(1, 1, 1, 1)
		pcall(sw.SetGradient, sw, "HORIZONTAL", Color(c1, 0.8), Color(c2, 0.8))
	else
		sw:SetColorTexture(c1[1], c1[2], c1[3], 0.8)
	end
	Looks.shown.legend = { now = "outline", new = filled and "gradient" or "swatch", y = y }
	Txt("small", L["New"], C.LABEL, nx2 + 18, y)
end
local LEGEND_H = 18

-- Equip (one line) across the top; under it Status on the left and the Stat Graph on the right
-- (the graph's panel at least as tall as Status); under 400 px all three stacked. (Equip spans both columns: in the
-- 720 px window's half its two names would both be cut.) Status takes the width its rows need
-- (with a bar of 72 px) up to half, at least 42%; the graph the rest.
local function Rpg(m, ex, w, C, ctx)
	local axes = Looks.Graph(ex, ctx)
	local rows = {}
	for _, a in ipairs(axes) do if a.changed then rows[#rows + 1] = a end end
	local graph = #axes >= 3
	local two = graph and w >= 400
	local leftW = w
	if two then
		local abW, nW = StatusWidths(rows)
		local need = STATUS_FIXED + abW + 2 * nW + 72
		leftW = math.max(math.floor((w - GAP) * 0.42), math.min(math.floor((w - GAP) / 2), need))
	end
	Looks.shown.layout = two and "two" or "one"
	-- Equip, then Status.
	local eb = Equip(m, ex, 0, 0, w, C)
	local sy = eb + GAP
	local leftBottom = Status(rows, 0, sy, leftW, C)
	-- The Stat Graph: its size from its width, then its place.
	local gx, gy = two and (leftW + GAP) or 0, two and sy or (leftBottom + GAP)
	local gw = two and (w - leftW - GAP) or w
	local bottom = leftBottom
	if graph then
		local lbs = Labels(axes)
		local R, up, down = GraphSize(lbs, gw)
		local content = up + down + 10 + LEGEND_H
		local gh = TITLE_H + 4 + content + 8
		if two and gh < leftBottom - gy then gh = leftBottom - gy end
		-- (A taller column than the graph needs: the graph in the middle of what's left.)
		local spare = gh - (TITLE_H + 4 + content + 8)
		local cy = gy + TITLE_H + 4 + math.floor(spare / 2) + up
		local filled = Graph(axes, lbs, gx + math.floor(gw / 2), cy, R, C)
		Legend(axes, gx + math.floor(gw / 2), cy + down + 10, filled, C)
		Panel(L["Stat Graph"], gx, gy, gw, gh)
		bottom = math.max(leftBottom, gy + gh)
	end
	Panel(L["Equip"], 0, 0, w, eb)
	Panel(L["Status"], 0, sy, leftW, leftBottom - sy)
	Looks.shown.winner = (m.win or m.empty) and "new" or nil
	Looks.shown.stats, Looks.shown.colors = {}, {}
	for i, s in ipairs(rows) do
		Looks.shown.stats[i] = s.stat
		Looks.shown.colors[s.stat] = s.color
	end
	return bottom + GAP
end

-- =============================================================================================
-- Painting
-- =============================================================================================
-- Paints `look` for ex (Advisor.Detail's) into parent (the detail's scroll child), w wide, in the
-- inks C (API.Colors()). Returns the height used.
function Looks.Paint(look, ex, parent, w, C)
	Holder(parent)
	D.holder:SetWidth(w)
	D.holder:Show()
	Begin()
	Looks.shown = { look = look }
	local who = ns.Who and ns.Who()
	Looks.spec = who and (ns.SpecValues and ns.SpecValues[who.spec] or who.spec) or ""
	-- (Under a stat worth nothing: "No use to Arms"; with Custom, its weight is 0.)
	Looks.noUse = (who and who.spec == ns.Spec.CUSTOM) and L["Custom weight 0"] or L["No use to %s"]:format(Looks.spec)
	local sheet = Advisor.Effects(ex)
	if sheet == nil and type(Advisor.WaitForStats) == "function" then Advisor.WaitForStats() end
	local m = Looks.Model(ex, { sheet = sheet })
	Looks.shown.model = m
	local y
	if look == "chips" then
		y = Chips(m, ex, w, C)
		y = y + Verdict(m, 0, y, w, C, false)
	elseif look == "rpg" then
		local ctx = ns.Context and ns.Context()
		y = Rpg(m, ex, w, C, ctx)
		-- (Lines from the stats themselves only repeat the Status rows: Classic RPG leaves them out.
		-- The character sheet's numbers are not on screen, so they stay.)
		if not m.sheetSay then m.say = {} end
		y = y + Verdict(m, 0, y, w, C, true)
	else
		y = Cards(m, ex, w, C)
		y = y + Verdict(m, 0, y, w, C, true)
	end
	Finish()
	D.holder:SetHeight(math.max(1, y))
	Looks.shown.lines = Count("line")
	return y
end

function Looks.Hide()
	if D.holder then D.holder:Hide() end
	for _, b in pairs(buttons) do b:Hide() end
	Looks.shown = nil
end
