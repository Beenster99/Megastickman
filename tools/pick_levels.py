#!/usr/bin/env python3
"""Chooses the hundred numbered levels and writes scripts/level_seeds.gd.

Takes varied candidates from the generator, sends tourists through each one (scripts/leveltest.gd) and
replaces every level with a platform that nobody could reach. Run it again after changing the generator or
the parts it uses. "--check" only tests the levels as they are.
"""
import concurrent.futures, json, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
SEEDS = ROOT / "scripts" / "level_seeds.gd"
JOBS = 4


def godot(*args):
    out = subprocess.run(["godot", "--headless", "--path", str(ROOT), "--fixed-fps", "120", "--", "--autotest", *args],
                         capture_output=True, text=True, timeout=900)
    if "SCRIPT ERROR" in out.stdout + out.stderr:
        print((out.stdout + out.stderr)[-3000:])
    return out.stdout


def parallel(calls):
    with concurrent.futures.ThreadPoolExecutor(JOBS) as pool:
        return "".join(pool.map(lambda a: godot(*a), calls))


def tour(levels):
    """Walks the levels. Returns those where a platform was missed or too many fell."""
    out = parallel([[f"--levels={','.join(map(str, levels[i::JOBS]))}"] for i in range(JOBS) if levels[i::JOBS]])
    seen, bad = set(), {}
    for n, text in re.findall(r"^level:(\d+) (.*)$", out, re.M):
        seen.add(int(n))
        if "missed" in text or int(re.search(r"(\d+) falls", text)[1]) > 3:
            bad[int(n)] = text
    for n in set(levels) - seen:
        bad[n] = "did not finish"
    return bad


def score(c, chosen):
    """How welcome a candidate is after the levels chosen so far."""
    hard = (c["n"] - 1) / 99
    t, parts = c["types"], c["parts"]
    movers = sum(t.get(k, 0) > 0 for k in ("move", "swing", "orbit", "belt", "bounce"))
    tricks = movers + sum(k in parts for k in ("saws", "balls", "presses", "switches", "panes", "lava", "bridge")) + (t.get("hp", 0) > 1)
    s = -abs(tricks - (2.5 + hard * 4.5)) + 0.3 * ("switches" in parts)
    recent = chosen[-6:]
    s -= sum(1.6 for o in recent if o["ground"] == c["ground"])
    s -= 0.09 * sum(o["ground"] == c["ground"] for o in chosen)
    s += 0.8 * ("orbit" in t) - 1.2 * (c["loose"] > 6) - 0.5 * max(0, c["count"] - 17)
    # Co-op only uses levels with a wide floor, so keep plenty of them.
    s += 0.8 * c["wide"] * (sum(o["wide"] for o in chosen) < len(chosen) * 0.5)
    return s


def write(seeds):
    rows = [", ".join(str(s) for s in seeds[i:i + 10]) for i in range(0, 100, 10)]
    SEEDS.write_text("class_name LevelSeeds\nextends RefCounted\n## The hundred numbered levels, chosen by tools/pick_levels.py.\n\n"
                     "const SEEDS: Array[int] = [\n\t" + ",\n\t".join(rows) + ",\n]\n")


def main():
    if "--check" in sys.argv:
        bad = tour(list(range(1, 101)))
        for n, text in sorted(bad.items()):
            print(n, text)
        print(f"{100 - len(bad)} of 100 levels are fine")
        return len(bad)
    text = parallel([[f"--candidates={a}-{a + 9}", "--each=14"] for a in range(1, 100, 10)])
    pool = {n: [] for n in range(1, 101)}
    for line in re.findall(r"^CANDIDATE (.*)$", text, re.M):
        c = json.loads(line)
        if c["ground"]:
            pool[c["n"]].append(c)
    chosen = []
    for n in range(1, 101):
        pool[n].sort(key=lambda c: -score(c, chosen))
        chosen.append(pool[n][0])
    todo = list(range(1, 101))
    while todo:
        write([pool[n][0]["seed"] for n in range(1, 101)])
        bad = tour(todo)
        print(f"{len(todo)} walked, {len(bad)} replaced", flush=True)
        for n, why in bad.items():
            print("  ", n, why)
            pool[n].pop(0)
            if not pool[n]:
                sys.exit(f"Out of candidates for level {n}")
        todo = sorted(bad)
    grounds = [pool[n][0]["ground"] for n in range(1, 101)]
    print({g: grounds.count(g) for g in set(grounds)}, "wide:", sum(pool[n][0]["wide"] for n in range(1, 101)))


sys.exit(main())
