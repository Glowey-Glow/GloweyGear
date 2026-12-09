"""Builds Data/ItemStats.lua: the stats Stat Weights has a box for, because the game has them.

A box on the Stat Weights page is only worth having for a stat some item of this client carries.
The client's own item table says which: ItemSparse.StatModifier_bonusStat[0-9] (with a non-zero
StatPercentEditor) on the equippable items, numbered as Enum.BonusStatIndex
(Blizzard_APIDocumentationGenerated/ItemConstantsDocumentation.lua). Each number is turned into the
plugin's keys the way Stats.lua reads the game's stat names (READ there; BONUS below mirrors it).
Armor, weapon DPS and weapon speed are worked out by the game for every armor piece or weapon
(ItemArmorTotal, ItemDamage*, ItemDelay), so they are always written.

    python -I Tools/data/itemstats.py <folder with ItemSparse.csv> <build>

The folder is the local export of the installed game (E:/daylight/gamedata/<build>/DBFilesClient,
made by tools/gamedata/extract.py; hotfixes applied). Facts of the game only.
Items no player can have don't count (Unobtainable): ItemSparse Flags[0] bit 0x10, the client's own
mark on its retired rows (build 71309: 1600 rows, among them every "Deprecated ...", "OLD..." and old
class book, and the "90 Epic Warrior ..." dev sets), and, for the test rows the client left without
that bit, their names (NAMES: "(TEST)", "Test ...", "[PH]", "Monster - ...", "QA ..."; 62 equippable
rows with stats in build 71309, none a real item). The client names no Flags bit and has no
unobtainable list (no Quality 7 rows; ItemSearchName leaves out real items too, 23207 Mark of the
Champion), so the bit is the first test and the names the second.
Checked on every run: Strength is carried, Jewelcrafting Skill (110) is not (build 71309: no
SkillLine 755 row, no item asks for it); Fire and Frost Spell Penetration (119, 121) are not (only on
the test items 21101, 21102, 21516, 21518).
"""
import csv
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(os.path.dirname(HERE)), "Data", "ItemStats.lua")
NOT_GEAR = {"0", "18", "24", "27"}
RETIRED = 0x10   # ItemSparse Flags[0]
NAMES = re.compile(r"\(TEST\)|\bTEST\b|\bTest\b|\[PH\]|\bPH\b|Deprecated|DEPRECATED|\(OLD\)|^OLD|\bQA\b|^Monster - |\bDNT\b")


def unobtainable(r):
    """Retired (Flags[0] 0x10) or a test row by its name: no player can have it."""
    return int(r["Flags[0]"] or 0) & RETIRED != 0 or NAMES.search(r["Display_lang"] or "") is not None


COMPUTED = ["ARMOR", "MH_DPS", "OH_DPS", "RANGED_DPS", "MH_SPEED", "OH_SPEED", "RANGED_SPEED"]

SCHOOLS = {84: "HOLY", 85: "FIRE", 86: "NATURE", 87: "FROST", 88: "SHADOW", 89: "ARCANE"}
RES = {51: "FIRE", 52: "FROST", 53: "HOLY", 54: "SHADOW", 55: "NATURE", 56: "ARCANE"}
SKILLS = {90: "TWOHANDED_AXES", 91: "TWOHANDED_MACES", 92: "TWOHANDED_SWORDS", 93: "AXES", 94: "BOWS",
          95: "CROSSBOWS", 96: "DAGGERS", 97: "DUAL_WIELD", 98: "FIST_WEAPONS", 99: "GUNS", 100: "MACES",
          101: "POLEARMS", 102: "STAVES", 103: "SWORDS", 104: "THROWN", 105: "WANDS"}
PROFS = {106: "ALCHEMY", 107: "BLACKSMITHING", 108: "ENCHANTING", 109: "ENGINEERING", 110: "JEWELCRAFTING",
         111: "LEATHERWORKING", 112: "HERBALISM", 113: "MINING", 114: "SKINNING", 115: "COOKING",
         116: "FIRST_AID", 117: "FISHING", 118: "TAILORING"}
PEN = {119: "FIRE", 120: "NATURE", 121: "FROST", 122: "SHADOW", 123: "ARCANE"}
CREATURES = {0: "HUMANOID", 1: "ELEMENTAL", 2: "DEMON", 3: "UNDEAD", 4: "DRAGONKIN", 5: "GIANT", 6: "BEAST",
             7: "MECHANICAL"}

# Enum.BonusStatIndex -> the keys Stats.lua files it under.
BONUS = {
    0: ["MANA"], 1: ["HEALTH"], 3: ["AGI"], 4: ["STR"], 5: ["INT"], 6: ["SPI"], 7: ["STA"],
    12: ["DEFENSE"], 13: ["DODGE"], 14: ["PARRY"], 15: ["BLOCK"],
    16: ["HIT"], 17: ["HIT"], 18: ["SPELL_HIT"], 19: ["CRIT"], 20: ["CRIT"], 21: ["SPELL_CRIT"],
    31: ["HIT", "SPELL_HIT"], 32: ["CRIT", "SPELL_CRIT"], 36: ["HASTE"], 37: ["EXPERTISE"],
    38: ["AP", "RAP"], 39: ["RAP"], 41: ["HEAL"], 42: ["SPELL_DMG"], 43: ["MP5"], 44: ["ARMOR_PEN"],
    45: ["SPELL_DMG", "HEAL"], 46: ["HP5"], 47: ["SPELL_PEN"], 48: ["BLOCK_VALUE"], 50: ["BONUS_ARMOR"],
    83: ["PHYS_DMG"], 124: ["RES_FIRE", "RES_NATURE", "RES_FROST", "RES_SHADOW", "RES_ARCANE"],
}
for n, s in SCHOOLS.items():
    BONUS[n] = ["SPELL_DMG_" + s]
for n, s in RES.items():
    BONUS[n] = ["RES_" + s]
for n, s in SKILLS.items():
    BONUS[n] = ["SKILL_" + s]
for n, s in PROFS.items():
    BONUS[n] = ["PROF_" + s]
for n, s in PEN.items():
    BONUS[n] = ["PEN_" + s]
for i, c in CREATURES.items():
    BONUS[125 + i] = ["AP_VS_" + c]
    BONUS[133 + i] = ["SPELL_VS_" + c]


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    folder, build = sys.argv[1], sys.argv[2]
    count = {}
    with open(os.path.join(folder, "ItemSparse.csv"), encoding="utf-8", newline="") as handle:
        for r in csv.DictReader(handle):
            if r["InventoryType"] in NOT_GEAR or unobtainable(r):
                continue
            keys = set()
            for i in range(10):
                stat = int(r["StatModifier_bonusStat[%d]" % i])
                if stat >= 0 and int(r["StatPercentEditor[%d]" % i] or 0) != 0:
                    keys.update(BONUS.get(stat, []))
            for k in keys:
                count[k] = count.get(k, 0) + 1
    if "STR" not in count or "PROF_JEWELCRAFTING" in count or "PEN_FIRE" in count or "PEN_FROST" in count:
        sys.exit("check failed: Strength should be carried; Jewelcrafting Skill, Fire and Frost Penetration not")
    every = sorted({k for v in BONUS.values() for k in v})
    absent = [k for k in every if k not in count]
    out = [
        "-- Generated by Tools/data/itemstats.py from the game client's own ItemSparse table (StatModifier_bonusStat",
        "-- on equippable items; build %s, the local export of the installed client); do not edit: run the" % build,
        "-- script again. The stats some item a player can have carries (key = how many items; retired and test",
        "-- items left out: Flags[0] 0x10 or a test name, see the script), and the ones the game",
        "-- works out for every armor piece or weapon (true). Stat Weights has a box only for these.",
        "-- Not carried by any item (no box): " + " ".join(absent) + ".",
        "local _, ns = ...",
        "ns.ItemStats = {",
    ]
    keys = sorted(count)
    for i in range(0, len(keys), 6):
        out.append("\t" + " ".join("%s = %d," % (k, count[k]) for k in keys[i:i + 6]))
    out.append("\t" + " ".join("%s = true," % k for k in COMPUTED))
    out.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(out) + "\n")
    print("%d stats carried, %d not: %s -> %s (%d bytes)" % (len(count), len(absent), " ".join(absent), OUT,
                                                              os.path.getsize(OUT)))


main()
