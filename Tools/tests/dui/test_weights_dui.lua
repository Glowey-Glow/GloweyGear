-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Custom stat weights on Daylight UI's REAL options window (DaylightUI\Options: its registry
-- checks every row, Widgets draws the Stat Weights grid as a custom row). The Spec picker lists
-- Custom; "Weights to Edit" on Custom shows a box for every listed stat under its heading; a
-- number typed in a box Daylight UI drew is saved in Custom and scored.
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
local D = DaylightUI
local ns = NSOF.GloweyGear
local MW, L = ns.MyWeights, ns.L
local P = D.OptionsPanel
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

-- Daylight UI's own registry finds nothing wrong with any row of Gear's pages.
local problems = {}
local mod = D:GetModule("GloweyGear")
for _, p in ipairs(ns.OptionsPages) do
	for _, g in ipairs(p.groups) do
		for _, e in ipairs(D.Options.Validate(g.items, mod and mod.defaults or {}, nil, "GloweyGear." .. p.id)) do
			problems[#problems + 1] = e
		end
	end
end
check("Daylight UI's Options.Validate passes every row", #problems == 0, table.concat(problems, "; "))

-- The rows of the Stat Weights page, and the grid Daylight UI builds.
local by, grid = {}, nil
for _, p in ipairs(ns.OptionsPages) do
	for _, g in ipairs(p.groups) do
		for _, item in ipairs(g.items) do
			if type(item.label) == "string" then by[p.id .. ":" .. item.label] = item end
			if p.id == "weights" and item.type == "custom" then grid = item end
		end
	end
end
check("the Stat Weights grid is offered (Daylight UI takes custom rows)", grid ~= nil and MW.CanGrid())
local spec = by["gear:" .. L["Spec"]]
check("the Spec picker lists Custom, last", spec and spec.order[#spec.order] == "CUSTOM" and spec.values.CUSTOM == "Custom",
	spec and table.concat(spec.order, ","))

-- (The row Daylight UI built the grid into: found by walking its frames.)
local row
local function find(f, depth)
	if row or depth > 30 or type(f) ~= "table" or type(f.GetChildren) ~= "function" then return end
	if rawget(f, "byStat") and rawget(f, "heads") then row = f return end
	for _, k in ipairs({ f:GetChildren() }) do find(k, depth + 1) end
end
local edit = by["weights:" .. L["Weights to Edit"]]
edit.set("CUSTOM")
local ok, err = pcall(P.Show, "GloweyGear.weights")
Advance(1)
check("the Stat Weights page opens", ok and P.IsShown() == true, tostring(err) .. " " .. tostring(P.Current()))
find(UIParent, 0)
check("Daylight UI built the grid", row ~= nil and row.cells ~= nil)
local shown, heads = 0, 0
for _, c in ipairs(row and row.cells or {}) do if c:IsShown() then shown = shown + 1 end end
for _, h in ipairs(row and row.heads or {}) do if h:IsShown() then heads = heads + 1 end end
check("Custom: a box for every listed stat", shown == #MW.LIST, shown .. " of " .. #MW.LIST)
check("under every heading", heads == #MW.GROUPS, heads .. " of " .. #MW.GROUPS)
-- (Only stats some item of the client carries: Data/ItemStats.lua. Jewelcrafting is not in the game.)
local texts = {}
for _, c in ipairs(row and row.cells or {}) do
	if c:IsShown() and c.label then texts[#texts + 1] = c.label:GetText() end
end
local joined = table.concat(texts, "|")
check("no Jewelcrafting Skill box", row and row.byStat.PROF_JEWELCRAFTING == nil and not joined:find("Jewelcrafting", 1, true))
check("no Armor Penetration or Attack Power in Forms box", not joined:find("Armor Penetration", 1, true)
	and not joined:find("Attack Power in Forms", 1, true))
check("69 boxes", shown == 69, shown)
local cell = row and row.byStat.PROF_HERBALISM
check("Herbalism Skill has its box, labeled", cell and cell:IsVisible() and cell.label:GetText() == "Herbalism Skill",
	cell and cell.label:GetText())
if cell then
	cell.box:SetFocus()
	cell.box:SetText("1.5")
	cell.box:GetScript("OnEnterPressed")(cell.box)
end
Advance(1)
local db = _G.GloweyGearDB
local saved = db and db.custom and db.custom.WARRIOR and db.custom.WARRIOR.weights.PROF_HERBALISM
check("typed in Daylight UI's box: saved in Custom", saved == 1.5, tostring(saved))
-- Bonus Armor (2026-12-08): counted apart from Armor; not set, it follows Armor. Its hover says so,
-- and its box shows the Armor typed beside it.
local bonusCell, armorCell = row and row.byStat.BONUS_ARMOR, row and row.byStat.ARMOR
local said = {}
local realAdd = GameTooltip.AddLine
GameTooltip.AddLine = function(_, text) said[#said + 1] = text end
if bonusCell then bonusCell.box:GetScript("OnEnter")(bonusCell.box) end
GameTooltip.AddLine = realAdd
local apart = false
for _, line in ipairs(said) do if line == L["Counted apart from Armor. Not set: same as Armor."] then apart = true end end
check("Bonus Armor's hover: counted apart, follows Armor", apart, table.concat(said, " | "))
if armorCell then
	armorCell.box:SetFocus()
	armorCell.box:SetText("3")
	armorCell.box:GetScript("OnEnterPressed")(armorCell.box)
end
P.Refresh()
Advance(1)
check("Armor typed: Bonus Armor's box shows the same", bonusCell and bonusCell.box:GetText() == "3",
	bonusCell and bonusCell.box:GetText())
spec.set("CUSTOM")
Advance(1)
check("and Custom scores Bonus Armor at it", ns.Who().weights.BONUS_ARMOR == 0.03, tostring(ns.Who().weights.BONUS_ARMOR))
if armorCell then
	armorCell.box:SetFocus()
	armorCell.box:SetText("0")
	armorCell.box:GetScript("OnEnterPressed")(armorCell.box)
end
Advance(1)
local who = ns.Who()
check("picked in Spec: scored with it", who and who.spec == "CUSTOM" and who.weights.PROF_HERBALISM == 1.5,
	who and (tostring(who.spec) .. " " .. tostring(who.weights.PROF_HERBALISM)))
-- Back on a spec: its own stats only, and the headings follow.
edit.set("ARMS")
P.Refresh()
Advance(1)
shown = 0
for _, c in ipairs(row and row.cells or {}) do if c:IsShown() then shown = shown + 1 end end
check("a spec lists only the stats it weighs", shown > 0 and shown < #MW.LIST, shown)
check("Herbalism Skill is put away on Arms", cell and not cell:IsShown())
spec.set("auto")
P.Toggle()
Advance(0.5)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
