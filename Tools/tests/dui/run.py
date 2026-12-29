"""Glowey's Gear against Daylight UI's REAL code (the What's New tour's steps on its real options
window and its real character window; Upgrades for Sale docked to its real Auction House window), never
on a fake. Tools/tests/run.py runs these after its own.
The loader is Glowey's Essentials' Tools/tests/run.py (and stand_in.lua, copied from there).

    python -I Tools/tests/dui/run.py                every Tools/tests/dui/test_*.lua
    python -I Tools/tests/dui/run.py test_tour_dui  one test (name with or without .lua)

Each test runs in a fresh Lua 5.1 state (lupa): the standalone harness's wow.lua (a permissive
stand-in for the client: E:/daylight/standalone-harness, or GLOWEY_HARNESS), stand_in.lua here, then
the installed Daylight UI exactly as the client loads it (each .toc in order, every file given its
addon name and namespace; DAYLIGHTUI_ADDONS, else the Forever AddOns folder): the core and the
InfoPanel, Buffs and Chat modules (a test can ask for more on a first line "-- mods: A,B"), then this
addon's own .toc. Login is fired, and time is played frame by frame (Advance: timers, then every
visible frame's OnUpdate). Daylight UI is All Rights Reserved: it is only read from where it is
installed, never copied here. Without it the run says SKIP and passes.

A test returns its report; its last lines are "PASS: n checks, 0 failed" and "other errors: 0".
Left out of the zip players download (.pkgmeta ignores Tools). Needs `pip install lupa`.
"""
import glob
import io
import os
import re
import sys

import lupa.lua51 as l51

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
ADDON = "GloweyGear"
ADDONS = os.environ.get("DAYLIGHTUI_ADDONS", r"D:/World of Warcraft/_forever_/Interface/AddOns")
HARNESS = os.environ.get("GLOWEY_HARNESS", r"E:/daylight/standalone-harness")
MODS = ("Tooltip", "AuctionHouse")


def text(p):
    with io.open(p, encoding="utf-8-sig") as fh:
        return fh.read()


def toc_files(folder, name):
    out = []
    for line in text(os.path.join(folder, name + ".toc")).splitlines():
        line = line.strip().replace("\\", "/")
        if not line or line.startswith("#"):
            continue
        if line.lower().endswith(".xml"):
            x, d = text(os.path.join(folder, line)), os.path.dirname(line)
            for m in re.finditer(r'<Script\s+file="([^"]+)"', x):
                out.append((d + "/" + m.group(1)).lstrip("/"))
        elif line.lower().endswith(".lua"):
            out.append(line)
    return out


def run(test_path, ess_root=ROOT, variant=""):  # noqa: C901
    src = text(test_path)
    m = re.match(r"--\s*mods:\s*([\w,]+)", src)
    mods = tuple(m.group(1).split(",")) if m else MODS
    # (A test's "-- addons: A,B" line: our own other addons loaded after this one, from E:/daylight/<A>;
    # "-- geometry: real": the harness works out where frames stand from their anchors, REAL_GEOMETRY;
    # "-- seed: <Lua>" lines: saved variables as the game would have read them from disk, run before
    # any addon loads, e.g. GloweyGearSettings made without Daylight UI.)
    a = re.search(r"^--\s*addons:\s*([\w,]+)", src, re.M)
    extra = tuple(a.group(1).split(",")) if a else ()
    # ("-- runs: WARRIOR:60, MAGE:3:alone": the test once per entry, as that class at that level;
    # "alone" without Daylight UI. "-- fixture: <name>": fixtures/<name>.lua's answer as FIXTURE,
    # and C_Item answering for its items: items.lua.)
    who = (variant or "WARRIOR:60").split(":")
    alone = "alone" in who[2:]
    fixture = re.search(r"^--\s*fixture:\s*(\w+)", src, re.M)
    L = l51.LuaRuntime(unpack_returned_tuples=True)
    comp = L.eval("function(src, n) local f, e = loadstring(src, n) if not f then error(e, 0) end return f end")
    g = L.globals()
    if re.search(r"^--\s*geometry:\s*real", src, re.M):
        L.execute("REAL_GEOMETRY = true")
    if variant:
        g.HARNESS_CLASS = who[0]
        g.RUN_LEVEL, g.RUN_ALONE = int(who[1]), alone
    comp(text(os.path.join(HARNESS, "wow.lua")), "@wow.lua")()
    if fixture:
        g.FIXTURE = comp(text(os.path.join(os.path.dirname(HERE), "fixtures", fixture.group(1) + ".lua")), "@fixture")()
        comp(text(os.path.join(HERE, "items.lua")), "@items.lua")()
    comp(text(os.path.join(HERE, "stand_in.lua")), "@stand_in.lua")()
    for seed in re.findall(r"^--\s*seed:\s*(.+)$", src, re.M):
        comp(seed, "@seed")()
    files = []
    for d in sorted(os.listdir(ADDONS)):
        if d.startswith("DaylightUI"):
            for root, _, fs in os.walk(os.path.join(ADDONS, d)):
                files += [os.path.join(root, f).replace(os.sep, "/") for f in fs if f.endswith(".lua")]
    g.ALL_DUI_FILES = L.table_from(files)
    g.DUI_DIR = ADDONS
    call = L.eval("function(f, a, ns, rel) local ok, e = pcall(f, a, ns) if not ok then LOADERR[#LOADERR+1] = rel .. ': ' .. tostring(e) end end")
    L.execute("LOADERR = {} NSOF = {}")

    def addon(folder, name):
        ns = L.eval("{}")
        g.NSOF[name] = ns
        for rel in toc_files(folder, name):
            call(comp(text(os.path.join(folder, rel)), "@" + name + "/" + rel), name, ns, name + "/" + rel)
        L.execute("FireAddonLoaded('%s')" % name)

    if not alone:
        addon(os.path.join(ADDONS, "DaylightUI"), "DaylightUI")
    for mod in () if alone else mods:
        addon(os.path.join(ADDONS, "DaylightUI_" + mod), "DaylightUI_" + mod)
    addon(ess_root, ADDON)
    for name in extra:
        addon(os.path.join(os.path.dirname(ROOT), name), name)
    loaderr = list(g.LOADERR.values())
    if loaderr:
        raise RuntimeError("files failed to load: " + "; ".join(loaderr))
    return comp(src, "@" + os.path.basename(test_path))()


def main():
    if not os.path.exists(os.path.join(ADDONS, "DaylightUI", "DaylightUI.toc")):
        print("SKIP no Daylight UI at %s (set DAYLIGHTUI_ADDONS)" % ADDONS)
        sys.exit(0)
    wanted = sys.argv[1:]
    tests = sorted(glob.glob(os.path.join(HERE, "test_*.lua")))
    if wanted:
        names = {w if w.endswith(".lua") else w + ".lua" for w in wanted}
        tests = [t for t in tests if os.path.basename(t) in names]
    failed = 0
    jobs = []
    for path in tests:
        runs = re.search(r"^--\s*runs:\s*(.+)$", text(path), re.M)
        jobs += [(path, v.strip()) for v in runs.group(1).split(",")] if runs else [(path, "")]
    for path, variant in jobs:
        name = os.path.basename(path) + (" " + variant if variant else "")
        try:
            report = run(path, variant=variant)
            lines = str(report).splitlines()
            summary = next((l for l in lines if re.match(r"^(PASS|FAIL): ", l)), "")
            other = next((l for l in lines if l.startswith("other errors: ")), "other errors: ?")
            if not (summary.startswith("PASS") and other == "other errors: 0"):
                raise RuntimeError("\n" + str(report))
            print("PASS %-24s %s" % (name, summary[6:]))
        except Exception as err:  # a Lua error is a failed test, never a crash of the runner
            failed += 1
            print("FAIL %-24s %s" % (name, err))
    print("%d tests, %d failed" % (len(jobs), failed))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
