extends Node
## Lists candidates for the hundred levels, for tools/pick_levels.py.
## Run through autotest: -- --autotest --candidates=1-25 --each=12


static func list(from: int, to: int, each: int) -> void:
	for n in range(from, to + 1):
		for k in each:
			var seed_no := n * 1000 + k
			var d := Generator.make(seed_no, (n - 1) / 99.0, Generator.theme_of(n))
			var types := {}
			for p: Array in d.platforms:
				types[p[4]] = types.get(p[4], 0) + 1
				for o: String in p[5]:
					types[o] = types.get(o, 0) + 1
			print("CANDIDATE ", JSON.stringify({"n": n, "seed": seed_no, "ground": d.get("ground", ""), "count": d.platforms.size(), "types": types,
				"parts": d.keys(), "wide": d.get("wide", false), "loose": d.get("crates", []).size() + d.get("barrels", []).size()}))
