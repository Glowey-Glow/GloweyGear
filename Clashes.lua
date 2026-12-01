-- Glowey's Gear: what other addons may do the same, for GloweyLib's Clash.lua (the "Overlaps With
-- Other Addons" window and its login note). The list and the choice are Overlap.lua's own: its
-- RIVALS for each surface (bag marks, tooltip advice), who does it now from its states (Rivals,
-- Yields, Ours) and a pick through Overlap.Choose, the same call its question window and the
-- options' "Leave ... to Them" switches make (so Polestar's own switches are taken and given back
-- per character as before). Its own question is asked as before; nothing here changes it.
-- Polestar's settings open with its /polestar options (Polestar/Core/Init.lua:1587, Core/Commands.lua:93).
-- Our frames other addons must not move: the Upgrades for Sale window and the Gear Advisor.

local ADDON, ns = ...
if ns.off or not ns.ok or type(ns.Clash) ~= "table" then return end

local L = ns.L
local Clash = ns.Clash
local O = ns.Overlap

local function PolestarOptions()
	local P = rawget(_G, "Polestar")
	if type(P) == "table" and type(P.RunCommand) == "function" then P.RunCommand("options") end
end

local LABEL = { bags = L["Upgrade Marks on Bags"], tips = L["Upgrade Advice on Tooltips"] }

local function Surface(surface)
	local rivals = {}
	for _, r in ipairs(type(O) == "table" and O.RIVALS or {}) do
		if r[surface] then
			rivals[#rivals + 1] = { addon = r.addon, name = r.name, options = r.addon == "Polestar" and PolestarOptions or nil }
		end
	end
	return {
		id = surface, label = LABEL[surface], page = "gear", rivals = rivals,
		status = function(addon)
			if not O then return nil end
			if not O.Ours(surface) or O.Yields(surface) then return "theirs" end
			for _, e in ipairs(O.Rivals(surface)) do
				if e.addon == addon then return e.state == "ours" and "ours" or "both" end
			end
			-- (Loaded, its own switched off by the player: ours alone.)
			return "ours"
		end,
		use = function(side) if O then O.Choose(surface, side == "theirs") end end,
	}
end

if type(O) == "table" then
	Clash.Declare(ADDON, Surface("bags"))
	Clash.Declare(ADDON, Surface("tips"))
end
Clash.Declare(ADDON, {
	id = "window", label = L["Upgrades for Sale"], page = "gear",
	frames = { "GloweyGearWindow", "GloweyGearAdvisor" },
	slash = { "GLOWEYGEAR" },
})
