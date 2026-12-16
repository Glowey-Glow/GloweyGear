"""Builds Data/Enchantable.lua: which equipped items can take a permanent enchant on Forever.

From the game client's own tables (no Retail list, no wiki):
  SpellEffect           Effect 53 = a permanent item enchant (checked on 7771 "Enchant Cloak - Minor
                        Protection": effect 0 is Effect 53, Misc 783 = its SpellItemEnchantment).
  SkillLineAbility      the spell is taught by a skill line (Enchanting 333, Engineering 202 ...), or
  ItemEffect +          the spell is cast by an item (armor kits, scopes, arcanums, spikes ...).
  ItemXItemEffect
  SpellEquippedItems    what the spell may target: EquippedItemClass, EquippedItemSubclass (a bit per
                        subclass) and EquippedItemInvTypes (a bit per Enum.InventoryType).
  SpellItemEnchantment  RequiredSkillID / RequiredSkillRank: the wearer's skill the enchant asks for
                        (the belt tinkers 7919-7921: Engineering 250).

    python -I Tools/data/enchantable.py <folder with the CSVs> <build>

The folder is the local export of the installed game (E:/daylight/gamedata/<build>/DBFilesClient, made
by tools/gamedata/extract.py; hotfixes applied).

A mask of 0 means "any": the necklace enchants ask for subclass 0 as the bit 0x1, so 0x0 cannot mean
subclass 0, and the cloak enchants 13421 / 1219587 ask for class 4, subclass 0x0, CLOAK, while every
cloak is subclass 1 (cloth): they would fit nothing. EquippedItemClass -1 is any class.
Left out: the "QAEnchant" spells (the game's test items) and enchants cast by an item only one class
may use (ItemSparse.AllowableClass, e.g. the Druid's Wolfshead Trophy): the script prints each and
whether a rule kept already covers its targets. A rule whose targets another rule without a skill
covers is dropped (the file stays short; the answer is the same).
"""
import collections
import csv
import os
import sys

csv.field_size_limit(10 ** 9)
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(os.path.dirname(HERE)), "Data", "Enchantable.lua")
PERMANENT = 53
INV = {1: "Head", 2: "Neck", 3: "Shoulder", 4: "Shirt", 5: "Chest", 6: "Waist", 7: "Legs", 8: "Feet",
       9: "Wrist", 10: "Hands", 11: "Finger", 12: "Trinket", 13: "One-Hand", 14: "Shield", 15: "Ranged",
       16: "Back", 17: "Two-Hand", 19: "Tabard", 20: "Robe", 21: "Main Hand", 22: "Off Hand",
       23: "Held In Off-hand", 25: "Thrown", 26: "Ranged (wand, gun)", 28: "Relic"}


def rows(folder, name):
    with open(os.path.join(folder, name.lower() + ".csv"), encoding="utf-8", newline="") as handle:
        yield from csv.DictReader(handle)


def num(v):
    try:
        return int(float(v))
    except (TypeError, ValueError):
        return 0


def covers(a, b):
    """Rule a fits every item rule b fits, for every wearer b's skill allows."""
    if a["skill"] and (a["skill"] != b["skill"] or a["rank"] > b["rank"]):
        return False
    if a["cls"] != -1 and a["cls"] != b["cls"]:
        return False
    if a["sub"] and (not b["sub"] or (b["sub"] & ~a["sub"])):
        return False
    if a["inv"] and (not b["inv"] or (b["inv"] & ~a["inv"])):
        return False
    return True


def main():
    folder, build = sys.argv[1], sys.argv[2]
    perm = {}
    for r in rows(folder, "SpellEffect"):
        if num(r["Effect"]) == PERMANENT:
            perm[num(r["SpellID"])] = num(r["EffectMiscValue[0]"])
    names = {num(r["ID"]): r["Name_lang"] for r in rows(folder, "SpellName")}
    taught = collections.defaultdict(set)
    for r in rows(folder, "SkillLineAbility"):
        if num(r["Spell"]) in perm:
            taught[num(r["Spell"])].add(num(r["SkillLine"]))
    effect_spell = {num(r["ID"]): num(r["SpellID"]) for r in rows(folder, "ItemEffect")}
    cast_by = collections.defaultdict(set)
    for r in rows(folder, "ItemXItemEffect"):
        s = effect_spell.get(num(r["ItemEffectID"]))
        if s in perm:
            cast_by[s].add(num(r["ItemID"]))
    item_class = {num(r["ID"]): num(r["AllowableClass"]) for r in rows(folder, "ItemSparse")}
    equip = {num(r["SpellID"]): (num(r["EquippedItemClass"]), num(r["EquippedItemSubclass"]) & 0xFFFFFFFF,
                                 num(r["EquippedItemInvTypes"]) & 0xFFFFFFFF) for r in rows(folder, "SpellEquippedItems")}
    need = {num(r["ID"]): (num(r["RequiredSkillID"]), num(r["RequiredSkillRank"])) for r in rows(folder, "SpellItemEnchantment")}

    found, left_out = [], []
    for spell, enchant in sorted(perm.items()):
        if not taught[spell] and not cast_by[spell]:
            continue                                   # nobody can cast it: no line teaches it, no item casts it
        if spell not in equip:
            continue
        name = names.get(spell, "?")
        cls, sub, inv = equip[spell]
        skill, rank = need.get(enchant, (0, 0))
        rule = {"cls": cls, "sub": sub, "inv": inv, "skill": skill, "rank": rank, "spell": spell, "name": name}
        limited = not taught[spell] and all(item_class.get(i, -1) not in (-1, 0) for i in cast_by[spell])
        if name.startswith("QAEnchant") or limited:
            left_out.append(rule)
            continue
        found.append(rule)

    kept = []
    for r in sorted(found, key=lambda r: (r["skill"] != 0, r["cls"], r["sub"], r["inv"], r["spell"])):
        if any(covers(k, r) for k in kept):
            continue
        kept = [k for k in kept if not covers(r, k)] + [r]
    for r in left_out:
        print("left out %d %s: %s" % (r["spell"], r["name"], "covered" if any(covers(k, r) for k in kept) else "NOT covered"))

    def invs(mask):
        return "/".join(INV.get(b, str(b)) for b in range(32) if mask & (1 << b)) or "any"

    out = [
        "-- Generated by Tools/data/enchantable.py from the game client's own SpellEffect (Effect 53, a permanent",
        "-- enchant), SkillLineAbility, ItemEffect, SpellEquippedItems and SpellItemEnchantment tables (build %s," % build,
        "-- the local export of the installed client); do not edit: run the script again.",
        "-- An equipped item can take an enchant when a rule fits it: cls = its item class (-1 any), sub = a bit per",
        "-- subclass (0 any), inv = a bit per Enum.InventoryType (0 any); skill/rank = the wearer's skill the enchant",
        "-- asks (SpellItemEnchantment.RequiredSkillID/Rank). %d permanent-enchant spells anyone can cast; %d rules." % (len(found), len(kept)),
        "local _, ns = ...",
        "ns.Enchantable = {",
    ]
    for r in kept:
        extra = (", skill = %d, rank = %d" % (r["skill"], r["rank"])) if r["skill"] else ""
        out.append("\t{ cls = %d, sub = 0x%x, inv = 0x%x%s },   -- %s: %d %s" % (
            r["cls"], r["sub"], r["inv"], extra, invs(r["inv"]), r["spell"], r["name"]))
    out.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(out) + "\n")
    print("wrote", OUT, len(kept), "rules from", len(found), "spells")


if __name__ == "__main__":
    main()
