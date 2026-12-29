-- mods: Tooltip,AuctionHouse,Bags
-- geometry: real
-- fixture: sample_items
-- runs: WARRIOR:60, WARRIOR:1, MAGE:3, HUNTER:35, ROGUE:22, DRUID:50, PALADIN:44, SHAMAN:12, PRIEST:28, WARLOCK:60, MONK:20, WARRIOR:60:alone, MAGE:3:alone, MONK:20:alone
-- seed: C_Container = C_Container or {} C_Container.SetItemSearch = function() end
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- The tours' sample (Sample.lua; owner, 2026-12-29: a tour shows what it explains to EVERY player): no Auction
-- House list, no gear, any level, a class without weights (Monk), with Daylight UI and alone. The items are the
-- client's own (fixtures/sample_items.lua) and not cached: the game sends them when asked. What is checked is what the
-- player SEES: the words and rows inside the light. Then that nothing of it is saved, said, marked or left.
local ALONE = RUN_ALONE
UnitLevel = function() return RUN_LEVEL end
-- (The client's Button:SetText writes the button's own font string, SetFontString's: SimpleButtonAPIDocumentation.lua;
-- the harness keeps the two apart, and Host.lua's buttons are made that way.)
do
	local mt = getmetatable(UIParent)
	local index, fonts = mt.__index, setmetatable({}, { __mode = "k" })
	local function get(self, key) if type(index) == "function" then return index(self, key) end return index[key] end
	mt.__index = function(self, key)
		local was = get(self, key)
		if key == "SetFontString" then return function(b, fs) fonts[b] = fs return was(b, fs) end end
		if key == "SetText" and fonts[self] then return function(b, t) was(b, t) fonts[b]:SetText(t) end end
		return was
	end
end

Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
local ns = NSOF.GloweyGear
local W, Guide, A = ns.Window, ns.Guide, ns.Advisor
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function has(s, w) return s ~= nil and s:find(w, 1, true) ~= nil end

-- ---- What the player sees ----
local function Layer()
	for _, f in ipairs({ UIParent:GetChildren() }) do
		if rawget(f, "dim") and rawget(f, "edge") then return f end
	end
end
local function LightBox()
	local e = Layer() and Layer().edge
	if not (e and e[2]:IsVisible()) then return nil end
	local x, y = {}, {}
	for i = 1, 4 do
		local l, b, r, t = ScreenRect(e[i])
		if l then x[#x + 1], x[#x + 2], y[#y + 1], y[#y + 2] = l, r, b, t end
	end
	return { math.min(unpack(x)), math.min(unpack(y)), math.max(unpack(x)), math.max(unpack(y)) }
end
-- Every visible text drawn within `box` (its middle), not the tour's own card; and the frames that hold textures there.
local function Seen(root, box, out_, tex)
	for _, r in ipairs({ root:GetRegions() }) do
		if r:IsVisible() then
			local l, b, rr, t = ScreenRect(r)
			if l then
				local x, y = (l + rr) / 2, (b + t) / 2
				if x >= box[1] and x <= box[3] and y >= box[2] and y <= box[4] then
					if r.GetText and (r:GetText() or "") ~= "" then out_[#out_ + 1] = plain(r:GetText())
					elseif r.GetTexture and type(r:GetTexture()) == "number" and r:GetTexture() > 100000 and r:GetTexture() ~= 134400 then tex[#tex + 1] = r:GetTexture() - 100000 end
				end
			end
		end
	end
	for _, k in ipairs({ root:GetChildren() }) do if k:IsVisible() and k ~= Layer() then Seen(k, box, out_, tex) end end
end
local function InLight()
	local box = LightBox()
	if not box then return "", {} end
	local words, tex = {}, {}
	Seen(UIParent, box, words, tex)
	return table.concat(words, " / "), tex
end
local function Card()
	local words = {}
	local function dig(f)
		for _, r in ipairs({ f:GetRegions() }) do if r.GetText and r:IsVisible() and (r:GetText() or "") ~= "" then words[#words + 1] = plain(r:GetText()) end end
		for _, k in ipairs({ f:GetChildren() }) do if k:IsVisible() then dig(k) end end
	end
	if not Layer() then return nil end
	dig(Layer())
	return words[1], table.concat(words, " / ")
end
local real = {}
for _, d in pairs(FIXTURE) do real[d.name] = d end
local function Names(text)
	local n = 0
	for part in (text .. " / "):gmatch("(.-) / ") do if real[part] then n = n + 1 end end
	return n
end

-- ---- What must not change ----
local function copy(t, seen)
	if type(t) ~= "table" then return t end
	seen = seen or {}
	if seen[t] then return seen[t] end
	local c = {}
	seen[t] = c
	for k, v in pairs(t) do c[k] = copy(v, seen) end
	return c
end
local function diff(a, b, path, seen)
	seen = seen or {}
	if type(a) ~= "table" or type(b) ~= "table" then return a ~= b and (path .. ": " .. tostring(a) .. " -> " .. tostring(b)) or nil end
	if seen[a] then return nil end
	seen[a] = true
	for k, v in pairs(a) do local d = diff(v, b[k], path .. "." .. tostring(k), seen) if d then return d end end
	for k in pairs(b) do if a[k] == nil then return path .. "." .. tostring(k) .. ": added" end end
end
local function SavedNow()
	return copy({ db = _G.GloweyGearDB, set = _G.GloweyGearSettings, dui = _G.DaylightUIDB, opts = {
		ns.Get("advisorLook"), ns.Get("maxSpend"), ns.Get("maxPrice"), ns.Get("mode"), ns.Get("minGain"), ns.Get("bagCorner") } })
end
-- (The guide's own mark that a tour was taken is the engine's, not the sample's.)
local function Drop(s) if type(s.db) == "table" then s.db.guide = nil end if type(s.dui) == "table" then s.dui.pluginGuides = nil end return s end
local CHAT = 0
local add = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(...) local text = tostring((select(2, ...))) if text:find("Glowey", 1, true) then CHAT, WHAT = CHAT + 1, text end if type(add) == "function" then return add(...) end end
local WROTE = {}
local setSetting = ns.SetSetting
ns.SetSetting = function(k, v) WROTE[#WROTE + 1] = k return setSetting(k, v) end
local ALERTS = 0
local alert = ns.Alert.Check
ns.Alert.Check = function(...) ALERTS = ALERTS + 1 return alert(...) end

local function State()
	local adv = _G.GloweyGearAdvisorView
	return table.concat({ tostring(W.S.mode), tostring(W.S.free and true or false), tostring(W.S.peek), tostring(W.frame and W.frame:IsShown() and true or false),
		tostring(ns.DB().window.folded), tostring(A.S.sel), tostring(A.S.math and true or false), tostring(A.S.extra), tostring(adv and adv:IsVisible() and true or false),
		tostring(ns.Sample and ns.Sample.Active() or false), tostring(_G.GloweyGearSample and _G.GloweyGearSample:IsShown() or false) }, "|")
end

-- Walks a tour (run() starts it): per card its title -> what is in the light, the icons, its words.
local function Walk(run, each)
	local cards, order = {}, {}
	if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
	run()
	Advance(2.5)
	for _ = 1, 20 do
		if not Guide.Running() then break end
		local t, words = Card()
		local text, tex = InLight()
		cards[t] = { seen = text, tex = tex, words = words, extra = each and each(t) }
		order[#order + 1] = t
		Guide.Next()
		Advance(2.5)
	end
	return cards, table.concat(order, ", ")
end
local function Main() Guide.Run("gear", false) end
local function Of160()
	for _, n in ipairs(ns.GuideNews) do
		if n.version == "1.6.0" then
			Guide.AddTour("t160", n.tour)
			Guide.Run("t160", false)
		end
	end
end

W.Open() Advance(0.5) W.Close() Advance(1)
if W.frame:IsShown() then W.frame:Hide() end
Advance(0.5)
local before, state0 = Drop(SavedNow()), State()

-- ---- The first tour ----
local c, order = Walk(Main, function(t)
	if t == "Bag Slots" then return _G.GloweyGearSample and _G.GloweyGearSample.mark and _G.GloweyGearSample.mark:IsVisible() end
end)
local function S(t) return c[t] and c[t].seen or "" end
out[#out + 1] = order
local sale = S("Upgrades for Sale")
check("Upgrades for Sale: rows of real items in the light", Names(sale) >= 4, sale)
check("... with choices of an opened slot", ns.Sample ~= nil and Names(sale) >= 5, Names(sale))
check("... its buttons, gains, prices", has(sale, "Why?") and has(sale, "Search") and sale:find("% better", 1, true) ~= nil and (sale:find("|T", 1, true) ~= nil or sale:find("%d+[gsc]") ~= nil), sale)
check("... the footer: what the picks cost, both boxes, Check Prices", has(sale, "The picks cost") and has(sale, "Max Price per Item") and has(sale, "Max Spend for All Slots") and has(sale, "Check Prices"), sale)
check("... named a sample, no empty state", has(sale, "Upgrades for Sale (Sample)") and has(sale, "Sample items and prices, not the Auction House's.") and not has(sale, "No Auction House list"), sale)
local adv = S("Gear Advisor")
check("Gear Advisor: a pick explained in the light", Names(adv) >= 1 and has(adv, "Stats for Nerds"), adv)
local nerds = S("Stats for Nerds")
check("Stats for Nerds: the full numbers", has(nerds, "How It's Worked Out") and has(nerds, "Back to "), nerds)
if c["Item Tooltips"] or not ALONE then
	local tip = S("Item Tooltips")
	check("Item Tooltips: an item and Gear's row", has(tip, "Sample") and Names(tip) == 1 and has(tip, "Glowey's Gear") and has(tip, "better"), tip)
end
if c["Bag Slots"] or not ALONE then
	check("Bag Slots: slots with icons, the green plus on one", has(S("Bag Slots"), "Sample") and #c["Bag Slots"].tex >= 3 and c["Bag Slots"].extra == true, c["Bag Slots"] and #c["Bag Slots"].tex)
end
local quest = S("Quest Rewards")
check("Quest Rewards: the chat line", has(quest, "Sample") and has(quest, "Glowey's Gear: Best quest reward:"), quest)
check("Custom Stat Weights: its page", has(S("Custom Stat Weights"), "Custom Stat Weights"), S("Custom Stat Weights"))
Advance(2)
local function Clean(tag)
	check(tag .. ": everything as it was", State() == state0, state0 .. " -> " .. State())
	local d = diff(before, Drop(SavedNow()), "saved")
	check(tag .. ": nothing saved", d == nil, d)
	check(tag .. ": no setting written, no line in chat, no alert", #WROTE == 0 and CHAT == 0 and ALERTS == 0, #WROTE .. "/" .. CHAT .. "/" .. ALERTS .. " " .. tostring(WHAT))
end
Clean("after the tour")

-- ---- What's New, 1.6.0 ----
c, order = Walk(Of160)
out[#out + 1] = order
local cards, chips, rpg = S("Advisor Looks"), S("Stat Chips"), S("Classic RPG")
check("Trading Cards on a sample pick", Names(cards) >= 2 and has(cards, "VS"), cards)
check("Stat Chips on a sample pick", Names(chips) >= 1 and chips ~= cards and not has(chips, "VS"), chips)
check("Classic RPG on a sample pick", rpg ~= "" and rpg ~= cards and rpg ~= chips, rpg)
check("Look Picker lit", has(S("Look Picker"), "Look: Trading Cards"), S("Look Picker"))
check("Why? on a row", has(S("Why? and Search"), "Why?"), S("Why? and Search"))
check("the money boxes", has(S("Gold, Silver and Copper"), "Max Spend for All Slots"), S("Gold, Silver and Copper"))
Advance(2)
Clean("after What's New")

-- ---- Nothing acts, nothing leaks, every way out ----
local function To(title)
	Main()
	Advance(2.5)
	for _ = 1, 14 do
		if Card() == title then return true end
		if not Guide.Running() then return false end
		Guide.Next()
		Advance(2.5)
	end
end
if ns.Sample then
	check("to the list", To("Upgrades for Sale"))
	local searched, scanned, checked = 0, 0, 0
	local one, scan, start = ns.Check.One, ns.Market.Scan, ns.Check.Start
	ns.Check.One = function() searched = searched + 1 end
	ns.Market.Scan = function() scanned = scanned + 1 return true end
	ns.Check.Start = function() checked = checked + 1 end
	local shown = InLight()
	local e = ns.Sample.Model()[1]
	local f = W.frame
	check("Search, Why? do nothing", W.Search(e.row) == false and W.Advise(e) == false)
	for _, b in ipairs({ f.check, f.scan, f.advisor, f.mode, f.minus, f.plus, f.spendMinus, f.spendPlus }) do
		if b.GetScript and b:GetScript("OnClick") then b:GetScript("OnClick")(b, "LeftButton") end
	end
	f.spend:SetText("5g") f.spend:GetScript("OnEnterPressed")(f.spend)
	f.first:GetScript("OnClick")(f.first, "LeftButton")
	f.first:GetScript("OnClick")(f.first, "RightButton")
	Advance(1)
	check("nor any button of the window", searched + scanned + checked == 0 and #WROTE == 0 and InLight() == shown, searched .. "/" .. scanned .. "/" .. checked .. "/" .. #WROTE)
	ns.Check.One, ns.Market.Scan, ns.Check.Start = one, scan, start
	-- (The real context stays the real one: the sample's picks reach no tooltip, bag or other addon.)
	check("the real verdicts don't know the sample", ns.Context() ~= ns.Sample.Context())
	-- What a scan says in the middle of it waits.
	for _, ev in ipairs({ "MarketChanged", "OwnedChanged", "WhoChanged", "SweepChanged", "SweepProgress", "CheckProgress", "MarketProgress" }) do ns.Fire(ev) end
	Advance(1)
	check("real events mid-card: the sample stands, no alert", InLight() == shown and ALERTS == 0 and W.S.stale == true, InLight())
	Guide.Skip() Advance(2)
	Clean("Skip")
	check("to the Advisor", To("Gear Advisor"))
	Guide.Close() Advance(2)
	Clean("closed on the Advisor")
	check("to the preview", To("Quest Rewards"))
	_G.COMBAT = true
	Fire("PLAYER_REGEN_DISABLED") Advance(1)
	if Guide.Running() then Guide.Skip() end
	_G.COMBAT = false
	Fire("PLAYER_REGEN_ENABLED") Advance(2)
	Clean("a fight")
	-- An error in the middle of the sample's own work.
	local arrange = ns.Rank.Arrange
	local errs = #ERRORS
	ns.Rank.Arrange = function(rows, opts) if #rows > 0 then error("test") end return arrange(rows, opts) end
	Main() Advance(2.5) Guide.Next() Advance(3)
	ns.Rank.Arrange = arrange
	check("its scoring failed: the real window, not an empty sample", not ns.Sample.Active() and not has(InLight(), "(Sample)"), InLight())
	Guide.Skip() Advance(2)
	Clean("an error")
	for i = #ERRORS, errs + 1, -1 do ERRORS[i] = nil end
	-- The Advisor's own pick, the row asked for and Stats for Nerds, as the player left them.
	-- (The row is still for sale: a real list with it gone drops it, tour or not.)
	local EXTRA, collect = { group = "HEAD", key = "7" }, A.Collect
	A.Collect = function(extra)
		if ns.Sample.Active() then return collect(extra) end
		return {}, extra == EXTRA
	end
	A.S.sel, A.S.extra, A.S.math, A.S.shownId = "sale:7", EXTRA, true, "sale:7"
	check("to Stats for Nerds", To("Stats for Nerds") and A.S.sel ~= "sale:7", A.S.sel)
	Guide.Skip() Advance(2)
	check("the Advisor's own pick and view kept", A.S.sel == "sale:7" and A.S.extra == EXTRA and A.S.math == true and A.S.shownId == "sale:7",
		tostring(A.S.sel) .. " " .. tostring(A.S.extra) .. " " .. tostring(A.S.math) .. " " .. tostring(A.S.shownId))
	A.Collect = collect
	A.S.sel, A.S.extra, A.S.math, A.S.shownId = nil, nil, false, nil
	-- The player's own window out.
	W.Open() Advance(1)
	local out0 = State()
	Main() Advance(2.5) Guide.Next() Advance(2.5)
	check("the player's own window: the sample in it", has(InLight(), "(Sample)"))
	local box, own = W.frame.spend, W.MoneyInput(W.Copper(ns.Get("maxSpend")))
	check("its spend in the box", box:GetText() ~= own, box:GetText())
	box:SetFocus()
	Guide.Skip() Advance(2)
	check("a money box clicked under the sample: the player's own amount again", not box:HasFocus() and box:GetText() == own, box:GetText())
	check("and its own list again", State() == out0 and plain(W.frame.title:GetText()) == "Upgrades for Sale", State())
	W.Close() Advance(1)
	if W.frame:IsShown() then W.frame:Hide() end
	Advance(0.5)
	-- (A /reload mid-tour, the window folded by the player: nothing of the tour is in what is saved.)
	ns.DB().window.folded = true
	To("Upgrades for Sale")
	check("the player's fold stays saved while a card has the window out", ns.DB().window.folded == true and W.frame:IsVisible())
	Guide.Skip() Advance(2)
	ns.DB().window.folded = before.db.window.folded
	-- Items the game sends late, then never.
	ITEMS.cached, ITEMS.slow = {}, 1.5
	ns.Stats.Forget()
	Main() Advance(0.6) Guide.Next() Advance(0.6)
	check("still loading: the game's own words in the light", has(InLight(), "(Sample)") and Names(InLight()) == 0, InLight())
	Advance(3)
	check("arrived: the rows", Names(InLight()) >= 4, InLight())
	Guide.Skip() Advance(2)
	ITEMS.cached, ITEMS.slow, ITEMS.refuse = {}, 0.2, true
	ns.Stats.Forget()
	Main() Advance(2.5) Guide.Next() Advance(5)
	check("refused: what is really there", Guide.Running() and not ns.Sample.Active() and not has(InLight(), "(Sample)"), InLight())
	Guide.Skip() Advance(2)
	Clean("after refused items")
else
	check("there is a sample", false)
end

-- Every class, at every level, for each of its specs: enough to show, gains that read as real ones, within the
-- spend shown, worn by that class at that level. (Once is enough.)
if ns.Sample and HARNESS_CLASS == "WARRIOR" and ALONE then
	ITEMS.refuse = false
	for id in pairs(FIXTURE) do ITEMS.cached[id] = true end
	local class0, who0, Sp, Cn = ns.Game.Class, ns.Who, ns.Spec, ns.Score.CAN
	local bad, n, lo, hi = {}, 0, math.huge, 0
	for class in pairs(Cn) do
		for _, spec in ipairs(Sp.List(class)) do
			for level = 1, 60 do
				ns.Game.Class = function() return class end
				RUN_LEVEL = level
				ns.Who = function() return { class = class, spec = spec, level = level, custom = 0, how = "x", weights = Sp.Weights(class, spec, level) } end
				ns.Sample.On()
				local slots, opened, spend = 0, 0, 0
				for _, e in ipairs(ns.Sample.Model()) do
					local d = FIXTURE[tonumber(e.row.link:match("item:(%d+)"))]
					if e.kind == "slot" then slots, spend = slots + 1, spend + e.row.price else opened = opened + 1 end
					lo, hi = math.min(lo, e.row.pct), math.max(hi, e.row.pct)
					if d.minLevel > ns.Sample.Who().level then bad[#bad + 1] = class .. level .. " " .. d.name .. " level" end
					if e.row.empty or e.row.pct < 1 or e.row.pct > 200 then bad[#bad + 1] = class .. " " .. spec .. " " .. level .. " " .. d.name .. " " .. math.floor(e.row.pct) end
				end
				n = n + 1
				if slots < 4 or opened < 1 or spend > ns.Sample.Spend() then bad[#bad + 1] = class .. " " .. spec .. " " .. level .. ": " .. slots .. " slots, " .. opened .. " choices" end
				if ns.Sample.Who().spec ~= spec then bad[#bad + 1] = class .. " " .. spec .. " " .. level .. ": scored for " .. ns.Sample.Who().spec end
				ns.Sample.Off()
			end
		end
	end
	ns.Game.Class, ns.Who = class0, who0
	check("every class, spec and level: at least 4 slots, choices to open, real-looking gains", #bad == 0 and n > 1000, n .. " looked at, gains " .. math.floor(lo) .. " to " .. math.floor(hi) .. "%; " .. #bad .. " bad: " .. table.concat(bad, ", "):sub(1, 1500))
end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 600) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
