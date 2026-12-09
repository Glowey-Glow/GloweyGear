-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- "Include Poor Items" (includePoor, 2026-12-08) on Daylight UI's REAL options window: Daylight UI's
-- registry finds nothing wrong with any row of Gear's pages; the switch is on the Gear Advice page,
-- in Gear Advice, off by default, shown when the page opens; switched there, the setting reads on.
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
local D = DaylightUI
local ns = NSOF.GloweyGear
local P = D.OptionsPanel
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

local problems, found = {}, nil
local mod = D:GetModule("GloweyGear")
for _, p in ipairs(ns.OptionsPages) do
	for _, g in ipairs(p.groups) do
		for _, e in ipairs(D.Options.Validate(g.items, mod and mod.defaults or {}, nil, "GloweyGear." .. p.id)) do
			problems[#problems + 1] = e
		end
		for _, item in ipairs(g.items) do
			if item.key == "includePoor" then found = { page = p.id, group = g.label, item = item } end
		end
	end
end
check("Daylight UI's Options.Validate passes every row", #problems == 0, table.concat(problems, "; "))
check("on the Gear Advice page (gear), in Gear Advice", found and found.page == "gear" and found.group == "Gear Advice",
	found and (found.page .. " / " .. found.group))
check("labeled Include Poor Items", found and found.item.label == "Include Poor Items")
check("its description fits one line", found and #found.item.desc <= 70, found and #found.item.desc)
check("not hidden", found and found.item.hidden == nil)
check("off by default", mod and mod.defaults and mod.defaults.includePoor == false)
local disabled = found and found.item.disabled
check("not dimmed while Gear is on", not (type(disabled) == "function" and disabled(function(k) return D:Get("GloweyGear", k) end)))

local ok, err = pcall(P.Show, "GloweyGear.gear")
Advance(1)
check("the Gear Advice page opens", ok and P.IsShown() == true, tostring(err) .. " " .. tostring(P.Current()))
local pf = P.PageFrame and P.PageFrame()
local card, row
if pf and pf.Find then card, row = pf.Find("includePoor") end
check("a row Daylight UI built for it, on a shown card", type(row) == "table" and card and card:IsVisible() == true
	and (not row.IsVisible or row:IsVisible() == true), tostring(row))

check("reads off", ns.Get("includePoor") == false)
D:Set("GloweyGear", "includePoor", true)
Advance(0.5)
check("switched on in the options: Gear reads it on", ns.Get("includePoor") == true)
D:Set("GloweyGear", "includePoor", false)
Advance(0.5)
check("off again", ns.Get("includePoor") == false)
if P.IsShown() then P.Toggle() end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
