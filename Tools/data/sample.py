"""Builds Data/Sample.lua (the tours' sample gear, read by Sample.lua) and Tools/tests/fixtures/sample_items.lua (what
the game answers for those items, for the tests).

    python -I Tools/data/sample.py <folder with the client's tables> <build> <GloweyGear.lua saved variables>

The folder is the local export of the installed game (E:/daylight/gamedata/<build>/DBFilesClient, made by
tools/gamedata/extract.py). The saved variables are only read: an item is taken only if it was seen for sale there (so it
is in the game for players), as a plain item (no random roll). No price, seller or character is taken from them.

Each class and level step gets, per slot, one worn piece and pieces for sale that beat it for EVERY spec of the class at
both ends of the step, picked by the addon's own scoring (Stats, Spec, Score.lua and the Data files run unchanged in Lua
5.1), the ones nearest a 25% gain first. Stats by the client's formulas (tools/gamedata/README.md, "Stats"; checked here
on Green Iron Hauberk 3844: 358 armor, 11 Stamina, 7 Strength, the in-game figures). Prices are ours: a round figure by
level, a sample and not the market's.
"""
import collections
import csv
import math
import os
import re
import sys

import lupa.lua51 as lua51

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
from bonusarmor import SLOT, column, rows  # noqa: E402

STEPS = [5, 10, 20, 30, 40, 50, 60]
LOC = {1: "HEAD", 2: "NECK", 3: "SHOULDER", 5: "CHEST", 6: "WAIST", 7: "LEGS", 8: "FEET", 9: "WRIST", 10: "HAND", 11: "FINGER",
       12: "TRINKET", 13: "WEAPON", 14: "SHIELD", 15: "RANGED", 16: "CLOAK", 17: "2HWEAPON", 20: "ROBE", 21: "WEAPONMAINHAND",
       22: "WEAPONOFFHAND", 23: "HOLDABLE", 25: "THROWN", 26: "RANGEDRIGHT"}
STAT = {0: "MANA", 1: "HEALTH", 3: "AGILITY", 4: "STRENGTH", 5: "INTELLECT", 6: "SPIRIT", 7: "STAMINA"}
MATERIAL = {1: ("Cloth", "Clothmodifier"), 2: ("Leather", "Leathermodifier"), 3: ("Mail", "Chainmodifier"), 4: ("Plate", "Platemodifier")}


def build(folder, seen):
    points = {r["ItemLevel"] if "ItemLevel" in r else r["ID"]: r for r in rows(folder, "RandPropPoints")}
    by = lambda name, key: {r[key]: r for r in rows(folder, name)}  # noqa: E731
    total, quality, place = by("ItemArmorTotal", "ItemLevel"), by("ItemArmorQuality", "ID"), by("ArmorLocation", "ID")
    onehand, twohand, ranged = (by("ItemDamage" + n, "ItemLevel") for n in ("OneHand", "TwoHand", "Ranged"))
    item = by("Item", "ID")
    effects = {r["ItemID"] for r in rows(folder, "ItemXItemEffect")}
    out = {}
    for s in rows(folder, "ItemSparse"):
        i = int(s["ID"])
        if (i not in seen and i != 3844) or s["ID"] in effects:
            continue
        it, inv, q = item[s["ID"]], int(s["InventoryType"]), int(s["OverallQualityID"])
        cls, sub, lv = int(it["ClassID"]), int(it["SubclassID"]), s["ItemLevel"]
        if inv not in LOC or q not in (1, 2, 3) or s["Bonding"] not in ("0", "2"):
            continue
        if s["PlayerLevelToItemLevelCurveID"] != "0" or s["RequiredSkill"] != "0" or s["RequiredAbility"] != "0":
            continue
        raw, armor, plain = {}, 0, True
        for k in range(10):
            st, alloc = int(s["StatModifier_bonusStat[%d]" % k]), int(s["StatPercentEditor[%d]" % k])
            if st == -1 or alloc == 0:
                continue
            n = int(math.floor(alloc * float(points[lv]["%s[%d]" % (column(q), SLOT[inv])]) / 10000 + 0.5))
            if st == 50:
                armor += n
            elif st in STAT:
                raw["ITEM_MOD_%s_SHORT" % STAT[st]] = n
            else:
                plain = False   # (a stat whose stem isn't one of the plain ones: left out, nothing to guess)
        if not plain:
            continue
        if cls == 4 and sub in MATERIAL and inv != 16:
            mat, mod = MATERIAL[sub]
            armor += int(math.floor(float(total[lv][mat]) * float(place[str(5 if inv == 20 else inv)][mod])
                                    * float(quality[lv]["Qualitymod[%d]" % q]) + 0.5))
        if armor:
            raw["RESISTANCE0_NAME"] = armor
        if cls == 2:
            if inv not in (13, 21, 17, 15, 26) or sub in (14, 19, 20) or int(s["Flags[1]"]) & 0x200:
                continue
            row = (twohand if inv == 17 else ranged if inv in (15, 26) else onehand)[lv]
            raw["ITEM_MOD_DAMAGE_PER_SECOND_SHORT"] = round(float(row["Quality[%d]" % q]), 1)
        elif inv in (13, 15, 17, 21, 26):
            continue
        out[i] = dict(name=s["Display_lang"], quality=q, minLevel=int(s["RequiredLevel"]), equipLoc="INVTYPE_" + LOC[inv], ilvl=int(lv),
                      classID=cls, subclassID=sub, sellPrice=int(s["SellPrice"]), bind=int(s["Bonding"]), raw=raw)
    got = out[3844]["raw"]
    if got != {"ITEM_MOD_STAMINA_SHORT": 11, "ITEM_MOD_STRENGTH_SHORT": 7, "RESISTANCE0_NAME": 358}:
        raise SystemExit("check failed: 3844 gives %s" % got)
    return out


PICK = r'''
local items, STEPS = ...
local ns = NS
for id, d in pairs(items) do
	WORLD.items[id .. ":"] = d
end
assert(#ns.Spec.Load(ns.WeightData) == 0)
local function groupOf(d)
	local loc = d.equipLoc:gsub("INVTYPE_", "")
	if d.classID == 2 then
		if loc == "2HWEAPON" then return "TWOHAND" end
		if loc == "RANGED" or loc == "RANGEDRIGHT" then return "RANGED" end
		return "MAINHAND"
	end
	return ({ CHEST = "CHEST", ROBE = "CHEST", HAND = "HANDS", LEGS = "LEGS", FEET = "FEET", WAIST = "WAIST" })[loc]
end
local WEAPON = { HUNTER = { "RANGED" }, ROGUE = { "MAINHAND" } }
local out = {}
for class, can in pairs(ns.Score.CAN) do
	out[class] = {}
	for at, step in ipairs(STEPS) do
		local last = STEPS[at + 1] and STEPS[at + 1] - 1 or 60
		local tables = {}
		for _, key in ipairs(ns.Spec.List(class)) do
			for level = step, last do
				tables[#tables + 1] = ns.Spec.Weights(class, key, level)
			end
		end
		local best = (step >= 40 and can.armor40) or can.armor
		local set = {}
		-- (The percent is measured against half a typical worn piece at least, Compare.lua, and the weapon is most
		-- of a typical piece for some: chosen first, its worth sets that floor for the armor.)
		local floor = {}
		local function choose(group, want)
			local list = {}
			for id, d in pairs(items) do
				if groupOf(d) == group and d.minLevel <= step and d.minLevel >= step - 20
					and (d.classID == 2 or d.subclassID == best or (step >= 40 and best > 1 and d.subclassID == best - 1)) then
					local rec = ns.Stats.Of("item:" .. id)
					local who = { class = class, level = step }
					if rec and not rec.unique and ns.Score.Usable(rec, who) then
						local s, low = {}, math.huge
						for k, w in ipairs(tables) do s[k] = ns.Score.Value(rec.stats, w) low = math.min(low, s[k]) end
						if low > 0 then list[#list + 1] = { id = id, s = s, q = d.quality, lv = d.minLevel } end
					end
				end
			end
			table.sort(list, function(a, b) return a.id < b.id end)
			local top, topScore
			for _, w in ipairs(list) do
				local up = {}
				for _, p in ipairs(list) do
					if p ~= w and (p.q >= 2 or step < 10) and p.lv >= step - 12 then
						local lo, hi = math.huge, 0
						for k = 1, #tables do
							local r = 1 + (p.s[k] - w.s[k]) / math.max(w.s[k], floor[k] or 0)
							lo, hi = math.min(lo, r), math.max(hi, r)
						end
						if lo >= 1.05 and hi <= 2.9 then
							up[#up + 1] = { id = p.id, off = math.max(math.abs(math.log(lo / 1.25)), math.abs(math.log(hi / 1.25))) }
						end
					end
				end
				table.sort(up, function(a, b) if a.off ~= b.off then return a.off < b.off end return a.id < b.id end)
				local n = math.min(want, #up)
				if n > 0 then
					local sum = 0
					for i = 1, n do sum = sum + up[i].off end
					local score = n * 10 - sum
					if not top or score > topScore then
						topScore, top = score, { s = w.s, group = group, worn = w.id, sale = {} }
						for i = 1, n do top.sale[i] = up[i].id end
					end
				end
			end
			return top
		end
		local arms = {}
		for _, g in ipairs(WEAPON[class] or { "TWOHAND" }) do
			local got = choose(g, 3)
			arms[#arms + 1] = got
			if got then
				-- (Six worn pieces, a rogue's weapon in both hands: a sixth of it, halved, and a little over for the armor.)
				for k = 1, #tables do floor[k] = got.s[k] * (class == "ROGUE" and 2 or 1) / 12 * 1.5 end
			end
		end
		for _, g in ipairs({ "CHEST", "HANDS", "WAIST", "LEGS", "FEET" }) do set[#set + 1] = choose(g, g == "CHEST" and 3 or 2) end
		for _, got in ipairs(arms) do set[#set + 1] = got end
		out[class][at] = set
	end
end
return out
'''


def silver(level, k):
    """A sample price in copper: a round figure that grows with the level, a little apart per piece."""
    base = 60 + 9 * level * level // 2
    return int(round(base * (1 + 0.35 * (k % 4)), -1))


def main():
    folder, name, saved = sys.argv[1:4]
    with open(saved, encoding="utf-8") as handle:
        seen = {int(m) for m in re.findall(r'"(\d+)#\d+#', handle.read())}
    facts = build(folder, seen)
    lua = lua51.LuaRuntime()
    comp = lua.eval("function(s, n) local f, e = loadstring(s, n) if not f then error(e, 0) end return f end")
    text = lambda *p: open(os.path.join(ROOT, *p), encoding="utf-8").read()  # noqa: E731
    lua.globals()["ADDON_ROOT"] = ROOT.replace(os.sep, "/")
    comp(text("Tools", "tests", "mocks.lua"), "@mocks.lua")()
    run = lua.eval("function(f) return f('GloweyGear', NS) end")
    for f in ("Data/Weights.lua", "Data/Requirements.lua", "Data/BonusArmor.lua", "Data/Limits.lua", "Data/Speeds.lua", "Data/ItemStats.lua",
              "Stats.lua", "Spec.lua", "Score.lua"):
        run(comp(text(*f.split("/")), "@" + f))
    table = lua.table_from({i: lua.table_from({**d, "raw": lua.table_from(d["raw"])}) for i, d in facts.items()})
    got = comp(PICK, "@pick")(table, lua.table_from(STEPS))
    used, lines, thin = set(), [], []
    for cls in sorted(got):
        lines.append("\t%s = {" % cls)
        for at, step in enumerate(STEPS, 1):
            slots = [s for s in got[cls][at].values()]
            # (A step without enough to show is left out: Sample.lua takes the nearest one there is.)
            if len(slots) < 4 or not any(len(s["sale"]) >= 3 for s in slots):
                thin.append((cls, step, [(s["group"], len(s["sale"])) for s in slots]))
                continue
            worn = [s["worn"] for s in slots]
            sale = []
            for s in slots:
                for k, i in enumerate(s["sale"].values()):
                    sale.append((i, silver(step, k + len(sale))))
            used.update(worn, (i for i, _ in sale))
            lines.append("\t\t{ from = %d, worn = { %s }," % (step, ", ".join(map(str, worn))))
            lines.append("\t\t  sale = { %s } }," % ", ".join("{ %d, %d }" % p for p in sale))
        lines.append("\t},")
    head = [
        "-- Generated by Tools/data/sample.py from the game client's own item tables (build %s, the local export of the" % name,
        "-- installed client); do not edit: run the script again. The tours' sample gear (Sample.lua), by class and level step:",
        "-- worn = item IDs in the slots, sale = { item ID, sample price in copper }. Every piece for sale beats the worn one of",
        "-- its slot for every spec of the class (the addon's own scores); the prices are made up.",
        "local _, ns = ...", "ns.SampleGear = {"]
    with open(os.path.join(ROOT, "Data", "Sample.lua"), "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(head + lines + ["}"]) + "\n")
    q = lambda s: '"' + s.replace('"', '\\"') + '"'  # noqa: E731
    fix = ["-- Generated by Tools/data/sample.py (build %s): the items of Data/Sample.lua as the game answers for them (stats by" % name,
           "-- the client's formulas). For the tests.", "return {"]
    for i in sorted(used):
        d = facts[i]
        fix.append("\t[%d] = { name = %s, quality = %d, minLevel = %d, ilvl = %d, equipLoc = %s, classID = %d, subclassID = %d, sellPrice = %d, bind = %d, raw = { %s } }," % (
            i, q(d["name"]), d["quality"], d["minLevel"], d["ilvl"], q(d["equipLoc"]), d["classID"], d["subclassID"], d["sellPrice"], d["bind"],
            ", ".join("%s = %s" % kv for kv in sorted(d["raw"].items()))))
    fix.append("}")
    with open(os.path.join(ROOT, "Tools", "tests", "fixtures", "sample_items.lua"), "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(fix) + "\n")
    print("%d items; %d facts; thin: %s" % (len(used), len(facts), thin))


if __name__ == "__main__":
    main()
