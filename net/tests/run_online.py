#!/usr/bin/env python3
"""Plays whole online sessions with several copies of the game on this computer.

Everything stays local: a small stand-in for the introduction service, one for the address server, and a relay that
adds delay, jitter, loss and outages. Usage: python3 net/tests/run_online.py [name of a test ...]
"""
import bisect, collections, concurrent.futures, heapq, http.server, json, os, pathlib, random, shutil, socket, struct, subprocess, sys
import tempfile, threading, time, traceback

ROOT = pathlib.Path(__file__).resolve().parents[2]
MODES = ["survival", "chicken", "climb", "chained", "heist", "bossrush"]


class Mailbox:
    """The parts of ntfy the game uses."""
    def __init__(self):
        self.topics = collections.defaultdict(list)
        self.lock = threading.Condition()
        box = self

        class Handler(http.server.BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"
            def log_message(self, *a): pass
            def do_POST(self):
                body = self.rfile.read(int(self.headers["Content-Length"])).decode()
                with box.lock:
                    n = sum(len(v) for v in box.topics.values()) + 1
                    box.topics[self.path.strip("/")].append({"id": f"m{n}", "event": "message", "message": body})
                    box.lock.notify_all()
                self.send_response(200); self.send_header("Content-Length", "2"); self.end_headers()
                self.wfile.write(b"{}")
            def do_GET(self):
                path, _, query = self.path.partition("?")
                topic = path.strip("/").split("/")[0]
                since = query.partition("since=")[2]
                self.send_response(200); self.send_header("Transfer-Encoding", "chunked"); self.end_headers()
                def line(obj):
                    data = (json.dumps(obj) + "\n").encode()
                    self.wfile.write(b"%x\r\n%s\r\n" % (len(data), data)); self.wfile.flush()
                messages = box.topics[topic]
                at = len(messages)
                if since[-1:] in ("h", "m") and since[:-1].isdigit(): at = 0
                for i, m in enumerate(messages):
                    if m["id"] == since: at = i + 1
                try:
                    line({"event": "open", "id": "o"})
                    while True:
                        with box.lock:
                            if at >= len(messages): box.lock.wait(5)
                            new = messages[at:]
                        at += len(new)
                        for m in new: line(m)
                        if not new: line({"event": "keepalive", "id": "k"})
                except OSError: pass
        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.server.daemon_threads = True
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.url = f"http://127.0.0.1:{self.server.server_port}"


class Stun:
    def __init__(self):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); self.sock.bind(("127.0.0.1", 0))
        self.address = "127.0.0.1:%d" % self.sock.getsockname()[1]
        threading.Thread(target=self.run, daemon=True).start()
    def run(self):
        while True:
            try: data, who = self.sock.recvfrom(2000)
            except OSError: return  # closed, to be opened elsewhere
            if len(data) < 20 or data[:2] != b"\0\1": continue
            ip = struct.unpack("!I", socket.inet_aton(who[0]))[0] ^ 0x2112A442
            attr = struct.pack("!HHBBHI", 0x20, 8, 0, 1, who[1] ^ 0x2112, ip)
            self.sock.sendto(b"\1\1" + struct.pack("!H", len(attr)) + data[4:20] + attr, who)


class Relay:
    """Sits between a player and the host and spoils the connection."""
    def __init__(self, target, delay=0.0, jitter=0.0, loss=0.0):
        self.target, self.delay, self.jitter, self.loss, self.cut = target, delay, jitter, loss, False
        self.front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); self.front.bind(("127.0.0.1", 0))
        self.port = self.front.getsockname()[1]
        self.backs, self.heap, self.cv, self.n, self.bytes = {}, [], threading.Condition(), 0, 0
        threading.Thread(target=self.up, daemon=True).start()
        threading.Thread(target=self.out, daemon=True).start()
    def later(self, sock, data, to):
        self.bytes += len(data)
        if self.cut or random.random() < self.loss: return
        with self.cv:
            self.n += 1
            heapq.heappush(self.heap, (time.time() + self.delay + random.random() * self.jitter, self.n, sock, data, to))
            self.cv.notify()
    def up(self):
        while True:
            data, who = self.front.recvfrom(65536)
            if who not in self.backs:
                back = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); back.bind(("127.0.0.1", 0))
                self.backs[who] = back
                threading.Thread(target=self.down, args=(back, who), daemon=True).start()
            self.later(self.backs[who], data, self.target)
    def down(self, back, who):
        while True:
            try: data, _ = back.recvfrom(65536)
            except OSError: continue
            self.later(self.front, data, who)
    def out(self):
        while True:
            with self.cv:
                while not self.heap or self.heap[0][0] > time.time():
                    self.cv.wait(max(0.0, self.heap[0][0] - time.time()) if self.heap else None)
                _, _, sock, data, to = heapq.heappop(self.heap)
            try: sock.sendto(data, to)
            except OSError: pass


class Player:
    def __init__(self, session, name, extra=()):
        self.dir, self.name, self.n = session.dir, name, 0
        self.log = open(self.dir / f"{name}.log", "a")
        self.proc = subprocess.Popen(["godot", "--headless", "--path", str(ROOT), "--max-fps", "60", "--", "--net-test",
            f"--dir={self.dir}", f"--name={name}", f"--player-id={name}", f"--introducer={session.box.url}", f"--stun={session.stun.address}", *extra],
            stdout=self.log, stderr=self.log, env={**os.environ, "XDG_DATA_HOME": str(self.dir / ("home_" + name))})
        self.wait(lambda m: m.get("up"), 15)
    def said(self):
        path = self.dir / f"{self.name}.out"
        return [json.loads(l) for l in path.read_text().splitlines() if l.endswith("}")] if path.exists() else []
    def wait(self, test, limit=40, start=0):
        end = time.time() + limit
        while time.time() < end:
            for m in self.said()[start:]:
                if test(m): return m
            assert self.proc.poll() is None, f"{self.name} stopped"
            time.sleep(0.05)
        raise AssertionError(f"{self.name}: nothing after {limit}s; last heard {self.said()[-4:]}")
    def mark(self): return len(self.said())
    def order(self, do, **what):
        with open(self.dir / f"{self.name}.in", "a") as f: f.write(json.dumps({"do": do, **what}) + "\n")
    def net(self, method, *args): self.order("net", method=method, args=list(args))
    def report(self):
        self.n += 1
        self.order("report", id=self.n)
        return self.wait(lambda m: m.get("report") == self.n)
    def until(self, test, limit=20):
        end = time.time() + limit
        while time.time() < end:
            r = self.report()
            if test(r): return r
            time.sleep(0.2)
        raise AssertionError(f"{self.name}: never happened; {json.dumps(r)[:1500]}")
    def state(self, wanted, limit=40, start=0): return self.wait(lambda m: m.get("state") == wanted, limit, start)
    def failed(self, words, limit=40, start=0):
        said = self.wait(lambda m: "failed" in m, limit, start)["failed"]
        assert words in said, said
    def trail(self):
        m = self.mark(); self.order("trace", on=False); self.wait(lambda x: "traced" in x, 20, m)
        return json.loads((self.dir / f"{self.name}.trail").read_text())
    def stop(self):
        self.proc.kill(); self.proc.wait()
        for end in ("in", "out"): (self.dir / f"{self.name}.{end}").unlink()


class Session:
    def __init__(self):
        self.dir = pathlib.Path(tempfile.mkdtemp(prefix="stick_net_"))
        self.box, self.stun, self.players = Mailbox(), Stun(), []
    def player(self, name, *extra):
        p = Player(self, name, extra); self.players.append(p); return p
    def host(self, name="Ann"):
        h = self.player(name); h.order("host")
        self.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
        self.port = h.report()["port"]
        return h
    def friend(self, name, port=0):
        p = self.player(name); p.order("join", code=f"{self.code}@127.0.0.1:{port or self.port}"); p.state("lobby"); return p
    def close(self):
        errors = []
        for p in self.players:
            if p.proc.poll() is None: p.proc.kill()
            p.proc.wait()
        for p in {p.name: p for p in self.players}.values():
            text = (self.dir / f"{p.name}.log").read_text().splitlines()
            errors += [f"{p.name}: {l} {' '.join(x.strip() for x in text[i + 1:i + 4])}" for i, l in enumerate(text)
                       if "ERROR" in l and "still in use at exit" not in l]
        return errors


def people(r): return [s["name"] for s in r["lobby"].get("slots", []) if s["pad"] is not None]
def fighter(r, name): return next((p for p in r.get("fight", {}).get("players", []) if p["title"].lower() == name.lower()), None)
def fighting(r): return r["state"] == "fight" and len(r.get("fight", {}).get("players", [])) > 0 and r["fight"]["mode"] != "demo"


def compare(host, friend, only=""):
    """How far a friend's picture is from what the host had at the same moment, and how evenly it moves."""
    clocks = [t[0] for t in host]
    off, count, gaps = [], 0, []
    for before, t in zip(friend, friend[1:]):
        gaps.append(t[0] - before[0])
        i = bisect.bisect(clocks, t[0])
        if not 0 < i < len(host) or host[i][1] != t[1] or host[i - 1][1] != t[1]: continue
        a, b = host[i - 1], host[i]
        k = (t[0] - a[0]) / max(1e-6, b[0] - a[0])
        for who, at in t[2].items():
            if who in a[2] and who in b[2] and (who.isdigit() if not only else who.startswith(only)):
                p = [a[2][who][n] + (b[2][who][n] - a[2][who][n]) * k for n in (0, 1)]
                if abs(a[2][who][1] - b[2][who][1]) > 5: continue  # put away or dropped back in between these two
                off.append(((at[0] - p[0]) ** 2 + (at[1] - p[1]) ** 2) ** 0.5)
    off.sort()
    assert len(off) > 150, f"only {len(off)} moments to compare"
    still = sum(g <= 0 for g in gaps) / len(gaps)
    return {"middle_cm": off[len(off) // 2] * 100, "worst_1%_cm": off[int(len(off) * 0.99)] * 100, "frozen": still, "back": sum(g < -0.001 for g in gaps)}


def test_code_only(s):
    """Friends find each other with nothing but the code. Four computers fit, and everyone hears when the host goes."""
    h = s.host(); time.sleep(1)
    b, c, d, e = (s.player(n) for n in ("Bob", "Cat", "Dan", "Eve"))
    for p in (b, c, d):
        p.order("join", code=s.code.lower()); p.state("lobby")
    r = h.until(lambda r: len(people(r)) == 4)
    assert people(r) == ["Ann", "Bob", "Cat", "Dan"], people(r)
    assert people(b.until(lambda r: len(people(r)) == 4)) == people(r)
    e.order("join", code=s.code); e.failed("full")
    m = e.mark(); e.order("join", code="ABCDE-ABCDE"); e.failed("Nobody", 40, m)
    m = e.mark(); e.order("join", code="hello"); e.failed("isn't a room code", 40, m)
    text = json.dumps(s.box.topics)
    assert s.code.replace("-", "") not in text and "127.0" not in text and str(s.port) not in text
    d.order("ui", id="menu"); h.until(lambda r: len(people(r)) == 3)
    m = b.mark(); h.order("ui", id="menu"); b.failed("Ann has closed the game", 40, m)
    m = b.mark(); b.order("join", code=s.code); b.failed("has ended", 40, m)


def test_versions(s):
    """Two versions of the game can't meet, and are told who should update."""
    h = s.host(); time.sleep(1)
    b = s.player("Bob", "--pretend-version=0.1.0")
    b.order("join", code=s.code); b.failed("you should get")
    assert "version 0.1.0" in h.wait(lambda m: "tried to join" in m.get("notice", ""))["notice"]


def link(s, **bad):
    relay = Relay(("127.0.0.1", s.port), **bad)
    return relay


def test_versus(s):
    """Three friends brawl over a bad link: 50 to 70 ms each way with 5% loss. All see the same fight, results and lobby."""
    h = s.host(); relay = link(s, delay=0.05, jitter=0.02, loss=0.05)
    b, c = s.friend("Bob", relay.port), s.friend("Cat")
    h.until(lambda r: len(people(r)) == 3)
    h.net("set_bots", 1); h.net("set_choice", "game", "versus"); h.net("set_choice", "wins", 1)
    b.until(lambda r: r["lobby"]["game"] == "versus" and len(r["lobby"]["slots"]) == 4)
    h.order("ui", id="start")
    for p in (h, b, c): p.until(lambda r: fighting(r) and len(r["fight"]["players"]) == 4 and r["screen"] == "hud")
    r = h.until(lambda r: r["fight"]["live"])
    kinds = {p["title"].lower(): p["brain"] for p in r["fight"]["players"]}
    assert kinds["ann"] == "HumanBrain" and kinds["bob"] == kinds["cat"] == "RemoteBrain", kinds
    # Each friend's buttons move their own fighter and nobody else's.
    waits = []
    for i in range(4):
        time.sleep(1.2); m = b.mark(); b.order("jump")
        try: waits.append(b.wait(lambda x: "answered_ms" in x, 4, m)["answered_ms"])
        except AssertionError: pass
        if not h.report()["fight"]["live"]: break
    m = h.mark(); h.order("jump")
    try: waits.append(("the host's own", h.wait(lambda x: "answered_ms" in x, 4, m)["answered_ms"]))
    except AssertionError: pass
    h.order("arm", count=16)
    for p in (h, b, c): p.order("trace", on=True); p.order("fuzz", on=True)
    relay.bytes = 0; t = time.time(); time.sleep(12); rate = relay.bytes / (time.time() - t) / 1000
    ours, theirs, close = h.trail(), b.trail(), c.trail()
    for name, trail in (("bad link", theirs), ("good link", close)):
        q = compare(ours, trail)
        print(f"    {name}: " + ", ".join(f"{k} {v:.2f}" for k, v in q.items()))
        assert q["middle_cm"] < 3 and q["worst_1%_cm"] < 40 and q["frozen"] < 0.1 and q["back"] == 0, q
    print(f"    {rate:.0f} kB/s both ways for one friend, jump seen after {waits} ms, ping {h.report()['pings']}")
    assert min(w for w in waits if isinstance(w, int)) < 330, waits
    for p in (h, b, c): p.order("fuzz", on=False)
    def over(r):
        if r["screen"] == "results": return True
        h.order("kill"); time.sleep(0.5)
    h.until(over, 40)
    ends = [p.until(lambda r: r["screen"] == "results", 60)["result"] for p in (h, b, c)]
    assert ends[0]["winner"] == ends[1]["winner"] == ends[2]["winner"], ends
    assert "again" not in b.report()["items"]
    h.order("ui", id="to_lobby")
    for p in (h, b, c): p.until(lambda r: r["screen"] == "lobby" and r["state"] == "lobby")
    h.order("ui", id="start")
    for p in (h, b, c): p.until(lambda r: fighting(r) and r["screen"] == "hud")


def coop(s, modes):
    h = s.host(); relay = link(s, delay=0.03, jitter=0.01, loss=0.03)
    b = s.friend("Bob", relay.port)
    h.until(lambda r: len(people(r)) == 2)
    h.net("set_choice", "game", "coop"); h.net("set_bots", 1)
    for mode in modes:
        h.net("set_choice", "coop", mode); h.order("ui", id="start")
        for p in (h, b): p.until(lambda r: fighting(r) and r["fight"]["coop"] == mode and len(r["fight"]["players"]) == 3)
        for p in (h, b): p.order("trace", on=True); p.order("fuzz", on=True)
        time.sleep(9)
        q = compare(h.trail(), b.trail())
        for p in (h, b): p.order("fuzz", on=False)
        for i in range(20):  # the friend is a moment behind, so give the two a few tries to agree
            mine, theirs = h.report(), b.report()
            if mine["screen"] == "results": break
            keys = ("arena", "epoch", "wave", "track", "roped", "loose", "bosses", "guest", "foes", "left")
            apart = {k: (mine["fight"][k], theirs["fight"][k]) for k in keys if mine["fight"][k] != theirs["fight"][k]}
            if not apart: break
            time.sleep(0.15)
        else: raise AssertionError(f"{mode}: the two games differ: {apart}")
        print(f"    {mode}: " + ", ".join(f"{k} {v:.2f}" for k, v in q.items()))
        assert q["middle_cm"] < 3 and q["frozen"] < 0.1 and q["back"] == 0, q
        h.order("ui", id="to_lobby")
        for p in (h, b): p.until(lambda r: r["screen"] == "lobby")


def test_coop_waves(s):
    """Survival, chicken and chained look the same on both computers."""
    coop(s, ["survival", "chicken", "chained"])


def test_coop_journeys(s):
    """Climb, heist and boss rush look the same on both computers."""
    coop(s, ["climb", "heist", "bossrush"])


def test_new_arena(s):
    """The friend follows into every arena."""
    h = s.host(); b = s.friend("Bob"); h.until(lambda r: len(people(r)) == 2)
    h.net("set_choice", "game", "coop"); h.order("ui", id="start")
    for p in (h, b): p.until(fighting)
    for arena in ("lava", "ice", "sawmill", "castle", "bridge", "dojo", "cranes", "factory", "moon", "rooftop"):
        h.order("arena", id=arena)
        epoch = h.until(lambda r: r["fight"]["arena"] == arena)["fight"]["epoch"]
        b.until(lambda r: r["fight"]["arena"] == arena and r["fight"]["epoch"] == epoch, 5)
        time.sleep(0.6)


ARENAS = ["lava", "ice", "sawmill", "castle", "bridge", "dojo", "cranes", "factory", "moon", "rooftop"]


def parts(s, arenas):
    h = s.host(); relay = link(s, delay=0.03, jitter=0.01, loss=0.03)
    b = s.friend("Bob", relay.port); h.until(lambda r: len(people(r)) == 2)
    h.net("set_choice", "game", "versus"); h.net("set_bots", 0); h.order("ui", id="start")
    for p in (h, b): p.until(lambda r: fighting(r) and r["fight"]["live"])
    def agree(what, wanted=None):
        for i in range(12):
            mine, theirs = h.report()["fight"], b.report()["fight"]
            if all(mine[k] == theirs[k] for k in ("broken", "hurt", "switches", "loose")) and (not wanted or wanted(mine)): return mine
            time.sleep(0.1)
        raise AssertionError(f"{what}: the two games differ: {[(k, mine[k], theirs[k]) for k in ('broken', 'hurt', 'switches', 'loose')]}")
    for arena in arenas:
        h.order("visit", id=arena)
        epoch = h.until(lambda r: r["fight"]["arena"] == arena)["fight"]["epoch"]
        b.until(lambda r: r["fight"]["arena"] == arena and r["fight"]["epoch"] == epoch, 5)
        for p in (h, b): p.order("trace", on=True, parts=True)
        h.order("wreck", much=0.5)
        agree(f"{arena} damaged", lambda f: all(f["hurt"]) and all(f["switches"]))
        time.sleep(1.5); h.order("wreck", much=5)
        agree(f"{arena} broken", lambda f: all(f["broken"]) and not any(f["switches"]))
        time.sleep(1.5)
        ours, theirs = h.trail(), b.trail()
        kinds = sorted({k.split()[0] for t in ours for k in t[2] if not k.isdigit()})
        for kind in kinds:
            q = compare(ours, theirs, kind)
            # Godot reports a platform's place on the host one step late, which is a few centimetres when it slides.
            assert q["middle_cm"] < (6 if kind == "platform" else 3) and q["worst_1%_cm"] < 40, (arena, kind, q)
        print(f"    {arena}: {', '.join(kinds)} all in step")


def test_parts_1(s):
    """Switches, moving platforms, ropes, crates and breaking floors look the same to a friend, in half of the arenas."""
    parts(s, ARENAS[:5])


def test_parts_2(s):
    """The same in the other half, and in a tower and a heist."""
    parts(s, ARENAS[5:] + ["tower:1:77", "heist:ice:0"])


def test_parts_3(s):
    """The same in levels that every computer builds by itself from a number."""
    parts(s, ["level:1", "level:25", "level:50", "level:75", "level:100", "wild:1234", "wild:777"])


def test_crowd(s):
    """A huge wave stays smooth for a friend whose link loses 3% of what is sent."""
    h = s.host(); relay = link(s, delay=0.03, jitter=0.01, loss=0.03)
    b = s.friend("Bob", relay.port); h.until(lambda r: len(people(r)) == 2)
    h.net("set_choice", "game", "coop"); h.net("set_bots", 2); h.order("ui", id="start")
    for p in (h, b): p.until(fighting)
    for count in (12, 14, 14):
        h.order("crowd", count=count); time.sleep(2)
        for p in (h, b): p.order("trace", on=True); p.order("fuzz", on=True)
        relay.bytes = 0; t = time.time(); time.sleep(6); rate = relay.bytes / (time.time() - t) / 1000
        q = compare(h.trail(), b.trail()); r = h.report()["fight"]
        print(f"    {r['foes']} bad guys, {r['things']} loose things, {r['bytes']} bytes a picture, {rate:.0f} kB/s: " + ", ".join(f"{k} {v:.2f}" for k, v in q.items()))
        assert q["middle_cm"] < 3 and q["worst_1%_cm"] < 40 and q["frozen"] < 0.1 and q["back"] == 0, q
        b.until(lambda f: f["fight"]["foes"] == h.report()["fight"]["foes"])


def test_friend_moves(s):
    """A friend swings on a rope, clambers up a ledge, throws a switch and empties a gun, over a bad link."""
    h = s.host(); relay = link(s, delay=0.05, jitter=0.02, loss=0.05)
    b = s.friend("Bob", relay.port); h.until(lambda r: len(people(r)) == 2)
    h.net("set_choice", "game", "versus"); h.net("set_bots", 0); h.order("ui", id="start")
    for p in (h, b): p.until(lambda r: fighting(r) and r["fight"]["live"])
    def both(what, test, limit=5):
        for p in (h, b): p.until(lambda r: fighter(r, "Bob") and test(fighter(r, "Bob"), r["fight"]), limit)
        print(f"    {what}")
    HANG, CLAMBER, SWING, FREE = 8, 9, 10, 0
    h.order("visit", id="dojo"); b.until(lambda r: r["fight"]["arena"] == "dojo")
    b.order("key", key="W", on=True); time.sleep(0.3); h.order("put", who="Bob", at="rope")
    both("swings on a rope", lambda f, _: f["state"] == SWING)
    b.order("key", key="W", on=False); b.order("key", key="D", on=True); time.sleep(0.5); b.order("key", key="Space", on=True)
    both("lets go", lambda f, _: f["state"] != SWING)
    b.order("key", key="Space", on=False); b.order("key", key="D", on=False); time.sleep(0.8)
    b.order("key", key="W", on=True); time.sleep(0.3); h.order("put", who="Bob", at="ledge")
    both("clambers up a ledge", lambda f, _: f["state"] == FREE and f["y"] > 4.4)
    b.order("key", key="W", on=False)
    h.order("put", who="Bob", at="switch"); time.sleep(0.8)
    b.order("key", key="E", on=True)
    both("throws a switch", lambda _, r: r["switches"] == [True])
    b.order("key", key="E", on=False)
    for gun, rounds in (("revolver", 6), ("rifle", 24), ("shotgun", 6)):
        h.order("give", who="Bob", id=gun)
        both(f"holds a {gun}", lambda f, _: f["weapon"] == gun and f["ammo"] == rounds)
        shots = 0
        while shots < rounds + 6 and fighter(h.report(), "Bob")["weapon"] == gun:
            b.order("key", key="J", on=True); time.sleep(0.4 if gun != "rifle" else 3.2); b.order("key", key="J", on=False); time.sleep(0.4); shots += 1
        both(f"empties it and throws it away after {shots} pulls of the trigger", lambda f, _: f["weapon"] == "")


def test_dropout(s):
    """The link dies in a fight. A bot steps in, and the player gets the same fighter back. The same after a crash."""
    h = s.host(); relay = link(s, delay=0.02)
    b, c = s.friend("Bob", relay.port), s.friend("Cat")
    h.until(lambda r: len(people(r)) == 3)
    h.net("set_choice", "game", "coop"); h.order("ui", id="start")
    for p in (h, b, c): p.until(fighting)
    m = b.mark(); relay.cut = True; b.order("mailbox", url="http://127.0.0.1:9")
    b.state("reconnecting", 25, m)
    h.until(lambda r: fighter(r, "Bob")["brain"] == "AiBrain")
    h.wait(lambda x: x.get("notice") == "Bob has left.")
    assert fighter(h.report(), "Cat")["brain"] == "RemoteBrain"
    relay.cut = False; b.order("mailbox", url=s.box.url)
    b.state("fight", 40, m)
    h.until(lambda r: r["screen"] == "results" or fighter(r, "Bob")["brain"] == "RemoteBrain")
    b.until(lambda r: fighting(r) and len(r["fight"]["players"]) == 3)
    b.stop(); h.until(lambda r: r["screen"] == "results" or fighter(r, "Bob")["brain"] == "AiBrain", 25)
    b = s.player("Bob"); b.order("join", code=s.code); b.state("fight", 40)
    b.until(lambda r: fighting(r) and len(r["fight"]["players"]) == 3)
    h.until(lambda r: r["screen"] == "results" or fighter(r, "Bob")["brain"] == "RemoteBrain")
    # Someone who comes in the middle of a fight watches, and has a place in the next one.
    d = s.friend_late("Dan")
    d.until(fighting); assert fighter(d.report(), "Dan") is None
    h.order("ui", id="to_lobby")
    for p in (h, b, c, d): p.until(lambda r: r["screen"] == "lobby" and len(people(r)) == 4)
    h.order("ui", id="start"); d.until(lambda r: fighting(r) and fighter(r, "Dan"))
    m = d.mark(); h.proc.kill()
    d.state("reconnecting", 30, m)


def friend_late(self, name):
    p = self.player(name); p.order("join", code=self.code); p.state("fight"); return p
Session.friend_late = friend_late


def run(name, test):
    began = time.time(); s = Session(); problem = ""
    try: test(s)
    except Exception as e: problem = traceback.format_exc() if not isinstance(e, AssertionError) else f"{traceback.extract_tb(e.__traceback__)[1].lineno}: {e}"
    errors = s.close()
    ok = not problem and not errors
    print(f"{'ok  ' if ok else 'FAIL'} {name} {time.time() - began:.0f}s {problem}", flush=True)
    for e in sorted(set(errors))[:8]: print("    ", e, errors.count(e))
    if ok: shutil.rmtree(s.dir, ignore_errors=True)
    else: print("     logs in", s.dir)
    return ok


if __name__ == "__main__":
    wanted = sys.argv[1:]
    tests = [(n, t) for n, t in list(globals().items()) if n.startswith("test_") and (not wanted or any(w in n for w in wanted))]
    with concurrent.futures.ThreadPoolExecutor(2) as pool:  # each session has its own services and port
        results = list(pool.map(lambda nt: run(*nt), tests))
    sys.exit(0 if results and all(results) else 1)
