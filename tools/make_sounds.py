#!/usr/bin/env python3
"""Makes the sound effects and ambience with ElevenLabs, then masters them for the game.

    ELEVENLABS_API_KEY=... python3 tools/make_sounds.py [--budget 4900] [id ...]
    python3 tools/make_sounds.py --master-only [id ...]

Raw takes are kept in build/sounds, so a take is only ever paid for once. Every sound
has several takes, saved as audio/sfx/<id>_<n>.wav, and the game picks one at random.
Loops go to audio/ambience/<id>.ogg.
"""
import concurrent.futures
import json
import os
import subprocess
import sys
import threading
import urllib.request
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfiltfilt

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "build" / "sounds"
SFX = ROOT / "audio" / "sfx"
AMB = ROOT / "audio" / "ambience"

# id: (takes, seconds, prompt, options). Options: thump = (Hz, level) adds a low kick under it,
# drive = saturation, peak = level in dB, cut = where the rumble is filtered off, in Hz.
# crack = a burst of bright noise on the attack, arcade = (from Hz, to Hz, seconds) of a falling
# game console blip mixed under it.
# Sounds in SUDDEN start on their loudest moment, whatever came before it in the take.
SUDDEN = {"pistol", "revolver", "uzi", "rifle", "minigun", "shotgun", "sniper", "boom", "punch", "kick", "bigko", "slam", "launcher"}
GUN = ", one single shot, close microphone, dry, powerful, action film sound design"
BANG = ", one shot only, blockbuster action film gunshot, extremely powerful"
ONE = ", single short sound, close, dry, no music"
SOUNDS = {
    "pistol": (4, 0.8, "Huge loud 9mm pistol bang, sharp supersonic crack, punchy low end, short boomy tail" + BANG, dict(thump=(90, 0.8), drive=2.6, crack=0.5)),
    "revolver": (3, 1.1, "Hand cannon .44 magnum bang, thunderous boom with a sharp crack, long boomy tail" + BANG, dict(thump=(58, 1.1), drive=3.0, crack=0.6)),
    "uzi": (4, 0.5, "Submachine gun, exactly one round, hard snappy bang" + BANG, dict(thump=(100, 0.7), drive=2.6, crack=0.45)),
    "rifle": (4, 0.6, "Assault rifle, exactly one round, violent loud bang with a cracking snap" + BANG, dict(thump=(78, 0.9), drive=2.8, crack=0.55)),
    "minigun": (4, 0.5, "Heavy .50 calibre machine gun, exactly one round, pounding deep bang" + BANG, dict(thump=(66, 1.0), drive=2.8, crack=0.45)),
    "shotgun": (4, 1.2, "Sawn-off 12 gauge shotgun blast, massive explosive boom that shakes the room" + BANG, dict(thump=(50, 1.2), drive=3.2, crack=0.6)),
    "sniper": (3, 1.6, "Anti-materiel .50 sniper rifle, gigantic cracking bang with thunder rolling away" + BANG, dict(thump=(46, 1.2), drive=3.0, crack=0.7)),
    "rocket": (3, 1.6, "Rocket launcher firing, explosive whoosh of rocket motor leaving the tube" + ONE, dict(thump=(60, 0.6), drive=1.6)),
    "launcher": (4, 0.8, "Grenade launcher firing, deep hollow metallic thoomp" + ONE, dict(thump=(65, 0.7), drive=1.5)),
    "rail": (3, 1.6, "Science fiction railgun shot, electric crack and heavy bass discharge" + ONE, dict(thump=(50, 0.7), drive=1.6)),
    "sawgun": (3, 0.9, "Spinning circular saw blade launched, metallic zing and whirr" + ONE, {}),
    "glove": (3, 0.7, "Huge spring released with a boing and a heavy leather punch" + ONE, dict(thump=(80, 0.4))),
    "cluck": (4, 0.7, "Startled chicken squawk, funny" + ONE, {}),
    "squish": (4, 0.5, "Wet banana splat, funny" + ONE, {}),
    "blackhole": (2, 2.6, "Black hole opening, deep reversed suction swell with sub bass rumble, science fiction", dict(drive=1.4)),
    "cock": (4, 0.6, "Pistol slide racked, crisp mechanical gun cocking clicks" + ONE, {}),
    "pump": (3, 0.6, "Pump action shotgun racked, chunky two-part clack" + ONE, {}),
    "bolt": (2, 0.8, "Sniper rifle bolt action cycled, precise metal clicks" + ONE, {}),
    "empty": (3, 0.5, "Empty gun trigger dry fire click" + ONE, {}),
    "casing": (5, 0.8, "One small brass bullet casing bouncing on concrete, bright tinkling" + ONE, {}),
    "hit_metal": (4, 0.5, "Bullet striking a steel plate, sharp clang" + ONE, dict(cut=150)),
    "hit_wood": (4, 0.5, "Bullet striking wood, splintering thwack" + ONE, dict(cut=75)),
    "hit_stone": (4, 0.5, "Bullet striking concrete, dusty crack and grit" + ONE, dict(cut=75)),
    "ricochet": (4, 0.8, "Bullet ricochet whine, classic western" + ONE, {}),
    "hit_body": (4, 0.5, "Bullet impact on a padded dummy, dull meaty thud" + ONE, dict(thump=(90, 0.4))),
    "boom": (4, 2.4, "Huge close explosion, tight attack, deep bass and falling debris, film sound design", dict(thump=(42, 1.0), drive=2.2)),
    "glass": (4, 1.2, "Large glass pane smashed, shards falling" + ONE, {}),
    "splinter": (4, 1.0, "Wooden planks smashed apart, loud splintering crack" + ONE, dict(thump=(90, 0.3))),
    "crumble": (3, 1.6, "Stone ledge breaking and crumbling, rocks falling" + ONE, dict(thump=(60, 0.4))),
    "crack": (3, 0.5, "Wood or ice cracking under strain, one sharp crack" + ONE, {}),
    "crate": (4, 0.5, "Heavy wooden crate knocked, solid thunk" + ONE, dict(cut=75)),
    "fuse": (2, 1.2, "Burning fuse hissing and sparking on an explosive barrel" + ONE, {}),
    "punch": (8, 0.5, "Retro 1990s arcade fighting game punch hit, exaggerated crunchy smack, bright and snappy" + ONE, dict(thump=(120, 0.6), drive=2.2, arcade=(520, 110, 0.11))),
    "kick": (6, 0.6, "Retro 1990s arcade fighting game heavy kick hit, exaggerated whip crack and booming slam" + ONE, dict(thump=(75, 0.9), drive=2.4, arcade=(380, 60, 0.17))),
    "block": (4, 0.5, "Forearm blocking a punch, dull smack" + ONE, dict(cut=75)),
    "parry": (3, 0.9, "Perfect parry, bright ringing metallic ting with a whoosh" + ONE, {}),
    "guardbreak": (2, 0.9, "Guard broken, heavy crunch and shatter" + ONE, dict(thump=(65, 0.6))),
    "bodyfall": (5, 0.7, "Body falling limp on a hard floor, thud and tumble" + ONE, dict(cut=75, thump=(75, 0.4))),
    "bigko": (3, 1.6, "Knockout blow, enormous cinematic punch impact with deep bass drop", dict(thump=(48, 1.0), drive=2.0)),
    "whoosh": (6, 0.5, "Fast arm swing whoosh through air, light" + ONE, dict(cut=140)),
    "bat": (3, 0.6, "Wooden baseball bat hitting something hard, solid crack" + ONE, dict(thump=(85, 0.5))),
    "pan": (3, 1.0, "Frying pan hitting a head, comic resonant bong" + ONE, {}),
    "fish": (3, 0.6, "Slapping someone with a big wet fish, comic" + ONE, {}),
    "oof": (8, 0.5, "Small cartoon man grunting in pain, short oof, funny" + ONE, {}),
    "yell": (6, 1.0, "Small cartoon man yelling as he falls, short, funny wail" + ONE, {}),
    "heave": (4, 0.5, "Small cartoon man straining with effort to climb, short hup grunt" + ONE, {}),
    "jump": (4, 0.5, "Light cloth whoosh of a quick jump, soft" + ONE, dict(cut=120)),
    "land": (4, 0.5, "Feet landing on the ground, soft thud" + ONE, dict(cut=75)),
    "step": (6, 0.5, "One single quick running footstep, light shoe on hard floor" + ONE, dict(cut=120)),
    "throw": (3, 0.6, "Heavy throw, big whoosh with cloth" + ONE, dict(cut=120)),
    "slip": (2, 0.8, "Comic slip on a banana skin, squeak and whoosh" + ONE, {}),
    "rope": (3, 0.6, "Hands grabbing a thick rope, creak and tension" + ONE, {}),
    "creak": (4, 1.2, "Thick rope creaking under a swinging weight" + ONE, {}),
    "switch": (3, 0.8, "Big industrial lever switch thrown, heavy clunk with electric buzz" + ONE, dict(thump=(80, 0.4))),
    "machine": (3, 1.8, "Heavy machinery platform sliding into place, motor whir, gears and final clunk", {}),
    "slam": (3, 1.0, "Hydraulic press slamming down on metal, massive clang" + ONE, dict(thump=(50, 0.8), drive=1.6)),
    "wrecking": (2, 1.2, "Huge iron wrecking ball swinging past, low whoosh and chain rattle" + ONE, dict(cut=75)),
    "saw": (3, 0.9, "Circular saw biting into something, harsh grinding buzz" + ONE, {}),
    "bounce": (3, 0.6, "Bouncing on a big inflatable castle, rubbery boing" + ONE, dict(cut=75)),
    "sizzle": (3, 1.0, "Something dropped in lava, violent sizzle and burst of flame" + ONE, {}),
    "pickup": (2, 0.5, "Item picked up, satisfying gear rattle" + ONE, {}),
    "arrive": (2, 0.7, "Item teleporting in with a bright electric pop, arcade game" + ONE, dict(cut=75, thump=(150, 0.4), arcade=(260, 1040, 0.12))),
    "drop": (3, 0.8, "Small parachute flapping open" + ONE, {}),
    "heal": (2, 1.0, "Health restored, warm magical shimmer rising" + ONE, {}),
    "revive": (2, 1.0, "Revived, rising power up shimmer with heartbeat" + ONE, dict(cut=75)),
    "mega": (2, 1.8, "Character growing into a giant, deep rising power up roar", dict(thump=(50, 0.6))),
    "wave": (3, 2.2, "War horn blast announcing an enemy attack, epic and low", dict(drive=1.4)),
    "stampede": (2, 2.0, "Crowd of small cartoon goons charging in, shouting and running", {}),
    "bell": (2, 1.4, "Boxing ring bell struck once, bright" + ONE, {}),
    "cash": (2, 0.9, "Bag of coins dropped, cash register ching" + ONE, {}),
    "ui_move": (2, 0.5, "Tiny soft interface tick, menu cursor" + ONE, dict(cut=75, peak=-9)),
    "ui_ok": (2, 0.5, "Punchy interface confirm click with short low thump" + ONE, dict(cut=75, peak=-5)),
}
LOOPS = {
    "rooftop": "High city rooftop at sunset, gentle wind, distant traffic and faint sirens far below, seamless ambience",
    "lava": "Volcanic cavern, bubbling lava, deep rumble and occasional flame bursts, seamless ambience",
    "ice": "Windy frozen mountain summit, cold gusts and faint creaking ice, seamless ambience",
    "sawmill": "Forest sawmill in the day, birdsong, breeze in pine trees, distant saw blade humming, seamless ambience",
    "castle": "Outdoor funfair in the distance, happy crowd murmur, soft breeze and air pumps, seamless ambience",
    "bridge": "Canyon at dusk, wind through a gorge, creaking ropes, distant river far below, seamless ambience",
    "dojo": "Japanese temple garden at night, crickets, bamboo wind chimes and trickling water, seamless ambience",
    "cranes": "Construction site high above a city, wind, distant hammering, crane motors, seamless ambience",
    "factory": "Large factory interior, conveyor belts, rhythmic machines, steam hisses, seamless ambience",
    "moon": "Moon base, low electronic hum, soft radio static and airy drone, seamless ambience",
}
LOOP_SECONDS = 18.0
# The announcer: (voice, words). Pitched far down, doubled and put in a stadium.
VOICES = {
    "winner_1": ("SOYHLrjzK2X1ezoPC6cr", "[shouting, epic fighting game announcer] WINNERRR!"),
    "winner_2": ("nPczCjzI2devNBz1zQrb", "[shouting, epic fighting game announcer] WINNERRR!"),
}

_spent = 0
_lock = threading.Lock()


def ledger(add=0):
    path = RAW / "spent.json"
    with _lock:
        total = json.loads(path.read_text())["credits"] if path.exists() else 0
        if add:
            total += add
            path.write_text(json.dumps({"credits": total}))
        return total


def speak(path, voice, words, budget):
    if path.exists():
        return
    if ledger() + len(words) * 1.1 > budget:
        print("skipped, budget reached:", path.name)
        return
    body = {"text": words, "model_id": "eleven_v3", "voice_settings": {"stability": 0.0, "similarity_boost": 0.8}}
    q = urllib.request.Request(f"https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_192",
                               json.dumps(body).encode(), {"Content-Type": "application/json", "xi-api-key": os.environ.get("ELEVENLABS_API_KEY", "-")})
    with urllib.request.urlopen(q, timeout=120) as r:
        data = r.read()
        ledger(int(r.headers.get("character-cost", len(words))))
    path.write_bytes(data)


def master_voice(name):
    x = decode(RAW / f"{name}.mp3", 1)[:, 0]
    level = np.convolve(np.abs(x), np.ones(900) / 900, "same")
    loud = np.nonzero(level > 0.06 * level.max())[0]
    x = x[max(0, loud[0] - 400):loud[-1] + 1500]

    def lower(semitones):
        # Slower as well as lower, like a giant.
        k = 2 ** (semitones / 12)
        return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)
    deep, giant = lower(-4.0), lower(-4.35)
    n = int(len(deep) + 1.5 * SR)
    y = np.zeros(n)
    y[:len(deep)] += deep
    y[300:300 + len(giant)] += 0.7 * giant[:n - 300]
    # A sub octave that follows the voice.
    low = sosfiltfilt(butter(2, [70, 190], "bandpass", fs=SR, output="sos"), y)
    bite = sosfiltfilt(butter(2, [1300, 4200], "bandpass", fs=SR, output="sos"), y)
    y = np.tanh(2.6 * (y / np.abs(y).max() + 0.45 * low / np.abs(low).max() + 0.35 * bite / np.abs(bite).max()))
    rng = np.random.default_rng(3)
    t = np.arange(int(1.5 * SR)) / SR
    room = rng.normal(size=len(t)) * np.exp(-t * 3.6)
    room = sosfiltfilt(butter(2, [150, 4200], "bandpass", fs=SR, output="sos"), room)
    wet = np.fft.irfft(np.fft.rfft(y, 2 * n) * np.fft.rfft(room, 2 * n))[:n]
    y = y / np.abs(y).max() + 0.42 * wet / np.abs(wet).max()
    y[-4000:] *= np.linspace(1, 0, 4000)
    save((0.84 * y / np.abs(y).max())[:, None], SFX / f"vo_{name}.wav")


def fetch(path, prompt, seconds, loop, budget):
    if path.exists():
        return
    # Costs about 11 credits a second, so stop a little early rather than go over.
    if ledger() + seconds * 12 + 60 > budget:
        print("skipped, budget reached:", path.name)
        return
    body = {"text": prompt, "duration_seconds": seconds, "prompt_influence": 0.55}
    if loop:
        body.update(loop=True, model_id="eleven_text_to_sound_v2")
    q = urllib.request.Request("https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_192",
                               json.dumps(body).encode(), {"Content-Type": "application/json", "xi-api-key": os.environ.get("ELEVENLABS_API_KEY", "-")})
    with urllib.request.urlopen(q, timeout=120) as r:
        data = r.read()
        ledger(int(r.headers.get("character-cost", seconds * 12)))
    path.write_bytes(data)


def decode(path, channels):
    out = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ar", str(SR), "-ac", str(channels), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(out, "<f4").reshape(-1, channels).astype(np.float64)


def master(name, n, opt):
    x = decode(RAW / f"{name}_{n}.mp3", 1)[:, 0]
    top = np.abs(x).max()
    if top < 0.01:
        print("silent take:", name, n)
        return
    x = sosfiltfilt(butter(3, opt.get("cut", 40), "highpass", fs=SR, output="sos"), x)
    x /= np.abs(x).max()
    # Start exactly on the attack: a late gunshot feels like a slow game.
    level = np.convolve(np.abs(x), np.ones(64) / 64, "same")
    start = max(0, int(np.argmax(level > 0.09 * level.max())) - 90)
    if name in SUDDEN:
        start = max(start, int(np.argmax(level)) - int(0.03 * SR))
    x = x[start:]
    level = np.convolve(np.abs(x), np.ones(1500) / 1500, "same")
    loud = np.nonzero(level > 0.006)[0]
    x = x[:min(len(x), (loud[-1] if len(loud) else len(x)) + 2500)].copy()
    if "thump" in opt:
        f, k = opt["thump"]
        t = np.arange(min(len(x), int(0.28 * SR))) / SR
        x[:len(t)] += k * np.sin(2 * np.pi * (f * t + f * 0.055 * (1 - np.exp(-t / 0.02)))) * np.exp(-t / 0.07) * np.minimum(1, t / 0.0015)
    if "crack" in opt:
        t = np.arange(min(len(x), int(0.06 * SR))) / SR
        hiss = np.random.default_rng(n).normal(size=len(t)) * np.exp(-t / 0.011) * np.minimum(1, t / 0.0004)
        x[:len(t)] += opt["crack"] * hiss
    if "arcade" in opt:
        f0, f1, long = opt["arcade"]
        f0 *= 2 ** ((n - 4) / 24)
        t = np.arange(min(len(x), int(long * 2.2 * SR))) / SR
        turn = f1 * t + (f0 - f1) * long / 3 * (1 - np.exp(-3 * t / long))
        blip = np.sign(np.sin(2 * np.pi * turn)) * np.exp(-t / long * 1.6)
        # Coarse steps, as an old sound chip would play it.
        grit = np.repeat(np.random.default_rng(n).normal(size=len(t) // 7 + 1), 7)[:len(t)] * np.exp(-t / long * 3.5)
        x[:len(t)] += 0.34 * blip + 0.22 * grit
    if "drive" in opt:
        x = np.tanh(opt["drive"] * x)
    x[:44] *= np.linspace(0, 1, 44)
    tail = min(len(x), 1800)
    x[-tail:] *= np.linspace(1, 0, tail) ** 1.5
    x *= 10 ** (opt.get("peak", -1.5) / 20) / np.abs(x).max()
    save(x[:, None], SFX / f"{name}_{n}.wav")


def save(x, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    codec = ["-c:a", "libvorbis", "-q:a", "5"] if path.suffix == ".ogg" else ["-c:a", "pcm_s16le"]
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[1]), "-i", "-", *codec, str(path)],
                   input=x.astype("<f4").tobytes(), check=True)


def master_loop(name):
    x = decode(RAW / f"loop_{name}.mp3", 2)
    # Fold the end over the beginning, in case the take does not quite meet itself.
    f = int(0.8 * SR)
    k = np.linspace(0, 1, f)[:, None]
    x[:f] = x[:f] * np.sqrt(k) + x[-f:] * np.sqrt(1 - k)
    x = x[:-f]
    x *= 0.09 / np.sqrt((x ** 2).mean())
    save(np.tanh(x), AMB / f"{name}.ogg")


def main():
    args = sys.argv[1:]
    budget = 4900
    if "--budget" in args:
        i = args.index("--budget")
        budget = int(args[i + 1])
        del args[i:i + 2]
    only_master = "--master-only" in args
    want = [a for a in args if not a.startswith("--")]
    RAW.mkdir(parents=True, exist_ok=True)
    jobs = []
    for name, (takes, seconds, prompt, _) in SOUNDS.items():
        jobs += [(RAW / f"{name}_{n}.mp3", prompt, seconds, False, budget) for n in range(1, takes + 1) if not want or name in want]
    for name, prompt in LOOPS.items():
        if not want or "loop_" + name in want:
            jobs.append((RAW / f"loop_{name}.mp3", prompt, LOOP_SECONDS, True, budget))
    voices = [v for v in VOICES if not want or v.rsplit("_", 1)[0] in want]
    if not only_master:
        for v in voices:
            speak(RAW / f"{v}.mp3", *VOICES[v], budget)
        with concurrent.futures.ThreadPoolExecutor(4) as pool:
            for job, f in [(j, pool.submit(fetch, *j)) for j in jobs]:
                try:
                    f.result()
                except Exception as e:
                    print("failed:", job[0].name, e, getattr(e, "read", lambda: b"")()[:200])
    for v in voices:
        if (RAW / f"{v}.mp3").exists():
            master_voice(v)
    for path, *_ in jobs:
        if path.exists():
            name = path.stem
            if name.startswith("loop_"):
                master_loop(name[5:])
            else:
                name, n = name.rsplit("_", 1)
                master(name, int(n), SOUNDS[name][3])
    print("credits used so far:", ledger())


if __name__ == "__main__":
    main()
