-- mods: Tooltip,AuctionHouse
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Window Placement carried OUT of Daylight UI (fix round 1, T1-carry): a pick made with Daylight UI
-- is kept in Gear's own copy (GloweyGearSettings.values, GloweyLib Host.lua's Mirror: only keys the
-- module's defaults have), so turning Daylight UI off keeps it. And the row is found by the setting
-- it saves (D7-jumpkey): Options.FindRow, API.SettingInfo, a "GloweyGear:winPlace" jump. On the REAL
-- Daylight UI options registry.
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
local D = DaylightUI
local ns = NSOF.GloweyGear
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

check("a new profile: Snap", ns.Placement() == "snap", ns.Placement())
D:Set("GloweyGear", "winPlace", "float")
Advance(0.2)
local values = type(GloweyGearSettings) == "table" and GloweyGearSettings.values or {}
check("Floating picked with Daylight UI is kept in Gear's own copy", values.winPlace == "float", values.winPlace)
D:Set("GloweyGear", "winPlace", "snap")
Advance(0.2)
check("Snap picked with Daylight UI is kept in Gear's own copy", values.winPlace == "snap", values.winPlace)

-- Found by the setting it saves
local row = D.Options.FindRow("GloweyGear", "winPlace")
check("Options.FindRow finds the Window Placement row", row and row.item and row.item.label == "Window Placement",
	row and row.item and row.item.label)
check("on the Gear Advice page (gear)", row ~= nil and row.page.id == "GloweyGear.gear", row and row.page.id)
local info = D.API.SettingInfo and D.API.SettingInfo("GloweyGear", "winPlace")
check("API.SettingInfo describes it: a dropdown, Snap now", info and info.type == "dropdown" and info.value == "snap",
	info and (tostring(info.type) .. " " .. tostring(info.value)))
check("its choices: Snap, Floating", info and info.choices and info.choices[1] and info.choices[1].key == "snap"
	and info.choices[2] and info.choices[2].key == "float")
check("in Upgrades for Sale, not hidden", info and info.group == "Upgrades for Sale" and not info.hidden,
	info and (tostring(info.group) .. " hidden=" .. tostring(info.hidden)))
local found = false
for _, k in ipairs(row and row.item.alsoKeys or {}) do if k == "GloweyGear:winPlace" then found = true end end
check("a jump by \"GloweyGear:winPlace\" names it", found)
local P = D.OptionsPanel
pcall(P.Show, "GloweyGear.gear")
Advance(1)
local pf = P.PageFrame and P.PageFrame()
local card, r
if pf and pf.Find then card, r = pf.Find("GloweyGear:winPlace") end
check("the shown page finds its row by \"GloweyGear:winPlace\"", type(r) == "table" and card and card:IsVisible() == true,
	tostring(r))
if P.IsShown() then P.Toggle() end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
