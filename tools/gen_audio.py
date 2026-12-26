#!/usr/bin/env python3
"""EmberQuest audio generator (M5) — chiptune SFX + looping music, stdlib only.

Writes 16-bit mono 22050 Hz WAVs:
  assets/audio/sfx/<name>.wav     short sound effects
  assets/audio/music/<name>.wav   seamless loops (tails wrap around the end)
  assets/audio/manifest.json      names (read by tests)

Run:  python3 tools/gen_audio.py
"""
from __future__ import annotations

import array
import json
import math
import random
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SR = 22050
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
MUSIC_DIR = ROOT / "assets" / "audio" / "music"

NOTES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6,
         "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}

_rnd = random.Random(3)
NOISE = [_rnd.uniform(-1.0, 1.0) for _ in range(4096)]


def freq(name: str) -> float:
    """'A4' / 'C#5' -> Hz."""
    n = name[:-1]
    octv = int(name[-1])
    midi = 12 * (octv + 1) + NOTES[n]
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def _render(kind: str, f0: float, f1: float, dur: float, vol: float,
            duty: float = 0.5, decay: float = 0.0, attack: float = 0.004,
            hold: int = 1) -> list[float]:
    """One voice burst. kind: sq | tri | saw | noise."""
    n = int(SR * dur)
    if n <= 0:
        return []
    out = [0.0] * n
    ph = 0.0
    step = 0
    sample = 0.0
    atk = max(1, int(attack * SR))
    rel = max(1, int(0.006 * SR))
    for i in range(n):
        if kind == "noise":
            if i % hold == 0:
                step += 1
                sample = NOISE[(step * 37) % len(NOISE)]
            v = sample
        else:
            f = f0 + (f1 - f0) * (i / n)
            ph += f / SR
            p = ph % 1.0
            if kind == "sq":
                v = 1.0 if p < duty else -1.0
            elif kind == "tri":
                v = 4.0 * abs(p - 0.5) - 1.0
            else:  # saw
                v = 2.0 * p - 1.0
        env = 1.0
        if decay > 0.0:
            env *= math.exp(-(i / SR) / decay)
        if i < atk:
            env *= i / atk
        if i > n - rel:
            env *= (n - i) / rel
        out[i] = v * vol * env
    return out


def _place(buf: list[float], t: float, w: list[float], wrap: bool = True) -> None:
    start = int(round(t * SR))
    n = len(buf)
    for i, x in enumerate(w):
        idx = start + i
        if idx >= n:
            if not wrap:
                break
            idx %= n
        buf[idx] += x


def _to_wav(path: Path, buf: list[float], peak: float = 0.86) -> None:
    pk = max(1e-9, max(abs(x) for x in buf))
    scale = peak / pk
    data = array.array("h", (int(max(-32767.0, min(32767.0, x * scale * 32767.0))) for x in buf))
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def _sweep(kind: str, f0: float, f1: float, dur: float, vol: float, **kw) -> list[float]:
    return _render(kind, f0, f1, dur, vol, **kw)


def _seq(entries: list[tuple]) -> list[float]:
    """entries: (kind, f0, f1, dur, vol, kw-dict) placed back to back."""
    total = sum(e[3] for e in entries)
    buf = [0.0] * int(round(SR * total))
    t = 0.0
    for kind, f0, f1, dur, vol, kw in entries:
        _place(buf, t, _render(kind, f0, f1, dur, vol, **kw), wrap=False)
        t += dur
    return buf


def _note(n: str, dur: float, vol: float, kind: str = "sq", **kw) -> list[float]:
    f = freq(n) if n != "r" else 0.0
    if n == "r":
        return [0.0] * int(round(SR * dur))
    return _render(kind, f, f, dur, vol, **kw)


def build_sfx() -> dict[str, list[float]]:
    d = int(0.006 * SR)
    out: dict[str, list[float]] = {}

    # swing: airy whoosh
    b = [0.0] * int(SR * 0.16)
    _place(b, 0.0, _render("noise", 0, 0, 0.13, 0.55, decay=0.05, hold=2), wrap=False)
    _place(b, 0.02, _render("noise", 0, 0, 0.1, 0.3, decay=0.04, hold=4), wrap=False)
    out["swing"] = b

    out["hit"] = _seq([
        ("sq", 320.0, 150.0, 0.07, 0.5, {"decay": 0.04}),
        ("noise", 0, 0, 0.06, 0.35, {"decay": 0.03, "hold": 2}),
    ])
    out["enemy_die"] = _seq([
        ("sq", 523.0, 523.0, 0.06, 0.45, {}),
        ("sq", 392.0, 392.0, 0.06, 0.45, {}),
        ("sq", 262.0, 200.0, 0.1, 0.45, {"decay": 0.05}),
        ("noise", 0, 0, 0.12, 0.3, {"decay": 0.04, "hold": 3}),
    ])
    out["hurt"] = _sweep("saw", 440.0, 160.0, 0.2, 0.5, decay=0.09)
    out["death"] = _seq([
        ("saw", 330.0, 150.0, 0.22, 0.45, {"decay": 0.1}),
        ("sq", 220.0, 70.0, 0.34, 0.4, {"decay": 0.14}),
    ])
    out["ping"] = _seq([
        ("sq", 880.0, 880.0, 0.05, 0.4, {}),
        ("sq", 1319.0, 1319.0, 0.09, 0.4, {"decay": 0.05}),
    ])
    out["pickup"] = _seq([
        ("sq", 660.0, 660.0, 0.05, 0.4, {}),
        ("sq", 880.0, 880.0, 0.05, 0.4, {}),
        ("sq", 1320.0, 1320.0, 0.1, 0.4, {"decay": 0.05}),
    ])
    out["point"] = _seq([
        ("sq", 988.0, 988.0, 0.04, 0.35, {}),
        ("sq", 1319.0, 1319.0, 0.08, 0.35, {"decay": 0.04}),
    ])
    out["tool_cycle"] = _note("C5", 0.04, 0.35, "tri")
    out["arrow"] = _seq([
        ("noise", 0, 0, 0.05, 0.35, {"decay": 0.02, "hold": 1}),
        ("sq", 1200.0, 700.0, 0.07, 0.3, {"decay": 0.03}),
    ])
    out["bomb_drop"] = _seq([
        ("tri", 190.0, 120.0, 0.1, 0.5, {"decay": 0.06}),
        ("noise", 0, 0, 0.07, 0.3, {"decay": 0.03, "hold": 6}),
    ])
    out["explosion"] = _seq([
        ("noise", 0, 0, 0.5, 0.6, {"decay": 0.15, "hold": 3}),
        ("sq", 90.0, 40.0, 0.32, 0.5, {"decay": 0.14}),
    ])
    out["hookshot"] = _seq([
        ("sq", 300.0, 1400.0, 0.12, 0.35, {"decay": 0.1}),
        ("noise", 0, 0, 0.04, 0.25, {"decay": 0.02, "hold": 1}),
    ])
    b = [0.0] * int(SR * 0.42)
    _place(b, 0.0, _render("tri", 1568.0, 1568.0, 0.32, 0.35, decay=0.12), wrap=False)
    _place(b, 0.02, _render("sq", 2093.0, 2093.0, 0.24, 0.18, decay=0.1), wrap=False)
    _place(b, 0.0, _render("tri", 1175.0, 1175.0, 0.34, 0.22, decay=0.14), wrap=False)
    out["crystal"] = b
    out["gate"] = _seq([
        ("sq", 130.0, 130.0, 0.1, 0.45, {"decay": 0.06}),
        ("noise", 0, 0, 0.16, 0.35, {"decay": 0.08, "hold": 8}),
        ("sq", 98.0, 98.0, 0.16, 0.4, {"decay": 0.08}),
    ])
    out["unlock"] = _seq([
        ("sq", 1000.0, 1000.0, 0.045, 0.4, {}),
        ("tri", 196.0, 196.0, 0.15, 0.5, {"decay": 0.07}),
    ])
    out["chest"] = _seq([
        ("sq", 523.0, 523.0, 0.07, 0.4, {}),
        ("sq", 784.0, 784.0, 0.12, 0.4, {"decay": 0.08}),
    ])
    out["key"] = _seq([
        ("sq", 1319.0, 1319.0, 0.06, 0.35, {}),
        ("sq", 1760.0, 1760.0, 0.12, 0.35, {"decay": 0.06}),
    ])
    out["door"] = _seq([
        ("noise", 0, 0, 0.22, 0.4, {"decay": 0.1, "hold": 5}),
        ("tri", 150.0, 110.0, 0.18, 0.4, {"decay": 0.09}),
    ])
    out["revive"] = _seq([
        ("sq", 523.0, 523.0, 0.07, 0.4, {}),
        ("sq", 659.0, 659.0, 0.07, 0.4, {}),
        ("sq", 784.0, 784.0, 0.07, 0.4, {}),
        ("sq", 1047.0, 1047.0, 0.18, 0.4, {"decay": 0.12}),
    ])
    out["dialogue"] = _note("G5", 0.035, 0.3, "sq", duty=0.25)
    out["objective"] = _seq([
        ("sq", 659.0, 659.0, 0.09, 0.4, {}),
        ("sq", 880.0, 880.0, 0.18, 0.4, {"decay": 0.1}),
    ])
    b = [0.0] * int(SR * 1.15)
    t = 0.0
    for nm, dd in (("C5", 0.11), ("E5", 0.11), ("G5", 0.11), ("C6", 0.22)):
        _place(b, t, _note(nm, dd, 0.45, "sq", duty=0.35), wrap=False)
        t += dd
    for nm in ("C6", "E6", "G6"):
        _place(b, t, _note(nm, 0.55, 0.26, "tri", decay=0.3), wrap=False)
    out["quest_complete"] = b
    return out


def _song(bpm: float, bars: int, tracks: list[dict], drums: dict | None = None) -> list[float]:
    beat = 60.0 / bpm
    total = bars * 4 * beat
    buf = [0.0] * int(round(total * SR))
    for tr in tracks:
        voice = tr["voice"]
        vol = tr.get("vol", 0.25)
        duty = tr.get("duty", 0.5)
        decay = tr.get("decay", 0.0)
        t = 0.0
        for notes, beats in tr["seq"]:
            dur = beat * beats
            if notes != "r":
                for nt in notes.split("+"):
                    w = _render(voice, freq(nt), freq(nt), dur * 0.92, vol, duty=duty,
                                decay=decay, attack=tr.get("attack", 0.004))
                    _place(buf, t, w, wrap=True)
            t += dur
    if drums is not None:
        sw = float(drums.get("hat", 0.0))
        kw = float(drums.get("kick", 0.0))
        for b in range(bars * 4):
            tb = b * beat
            if sw > 0.0:
                w = _render("noise", 0, 0, 0.03, sw if b % 2 == 0 else sw * 0.6, decay=0.015, hold=1)
                _place(buf, tb, w, wrap=True)
            if kw > 0.0 and b % 4 in (0, 2):
                k = _render("tri", 90.0, 45.0, 0.13, kw, decay=0.05)
                _place(buf, tb, k, wrap=True)
    return buf


def build_music() -> dict[str, list[float]]:
    tracks: dict[str, list[float]] = {}

    # ── overworld: bright C-major catch, 120 bpm, 8 bars ──
    ow_lead = [("E5", 1), ("G5", 1), ("C6", 2),
               ("B5", 1), ("A5", 1), ("G5", 2),
               ("F5", 1), ("A5", 1), ("C6", 2),
               ("G5", 1), ("F5", 1), ("E5", 2),
               ("D5", 1), ("F5", 1), ("A5", 2),
               ("G5", 1), ("E5", 1), ("C5", 2),
               ("F5", 1), ("G5", 1), ("A5", 1), ("B5", 1),
               ("C6", 4)]
    ow_bass = [("C3", 2), ("G2", 2), ("C3", 2), ("E3", 2),
               ("F2", 2), ("C3", 2), ("G2", 2), ("D3", 2),
               ("D3", 2), ("A2", 2), ("C3", 2), ("G2", 2),
               ("F2", 2), ("G2", 2), ("C3", 4)]
    tracks["overworld"] = _song(120.0, 8, [
        {"voice": "sq", "vol": 0.24, "duty": 0.25, "seq": ow_lead},
        {"voice": "tri", "vol": 0.32, "seq": ow_bass},
    ], drums={"hat": 0.09, "kick": 0.3})

    # ── dungeon: moody A-minor, 96 bpm, 8 bars ──
    dg_lead = [("A4", 1), ("C5", 1), ("B4", 2),
               ("E4", 1), ("G4", 1), ("A4", 2),
               ("F4", 1), ("A4", 1), ("C5", 2),
               ("B4", 2), ("G#4", 2),
               ("A4", 1), ("C5", 1), ("E5", 2),
               ("D5", 1), ("C5", 1), ("B4", 2),
               ("A4", 1), ("G#4", 1), ("E4", 2),
               ("A4", 4)]
    dg_bass = [("A2", 2), ("E2", 2), ("A2", 2), ("E2", 2),
               ("F2", 2), ("C3", 2), ("E2", 2), ("E2", 2),
               ("A2", 2), ("E2", 2), ("D3", 2), ("A2", 2),
               ("E2", 2), ("E2", 2), ("A2", 4)]
    tracks["dungeon"] = _song(96.0, 8, [
        {"voice": "sq", "vol": 0.22, "duty": 0.125, "seq": dg_lead},
        {"voice": "tri", "vol": 0.34, "seq": dg_bass},
    ], drums={"hat": 0.05, "kick": 0.24})

    # ── menu: calm G-major arpeggio, 100 bpm, 8 bars ──
    mn_lead = [("G4", 1), ("B4", 1), ("D5", 2), ("D5", 1), ("B4", 1), ("G4", 2),
               ("E4", 1), ("G4", 1), ("B4", 2), ("B4", 1), ("G4", 1), ("E4", 2),
               ("C5", 1), ("E5", 1), ("G5", 2), ("G5", 1), ("E5", 1), ("C5", 2),
               ("D5", 1), ("F#5", 1), ("A5", 2), ("A5", 1), ("F#5", 1), ("D5", 2)]
    mn_bass = [("G2", 4), ("G2", 4), ("E2", 4), ("E2", 4),
               ("C3", 4), ("C3", 4), ("D3", 4), ("D3", 4)]
    tracks["menu"] = _song(100.0, 8, [
        {"voice": "tri", "vol": 0.30, "seq": mn_lead},
        {"voice": "tri", "vol": 0.26, "decay": 0.6, "seq": mn_bass},
    ])
    return tracks


def main() -> None:
    sfx = build_sfx()
    for name, buf in sfx.items():
        _to_wav(SFX_DIR / f"{name}.wav", buf)
    music = build_music()
    for name, buf in music.items():
        _to_wav(MUSIC_DIR / f"{name}.wav", buf, peak=0.8)
    manifest = {"sfx": sorted(sfx), "music": sorted(music), "sample_rate": SR}
    (ROOT / "assets" / "audio" / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print("audio written:")
    for p in sorted(list(SFX_DIR.glob("*.wav")) + list(MUSIC_DIR.glob("*.wav"))):
        print(f"   {p.relative_to(ROOT)}  ({p.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
