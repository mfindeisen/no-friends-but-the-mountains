#!/usr/bin/env python3
"""Synthesise the Act I music, the footstep sounds and the hand foley.

Deterministic (fixed seeds), so the files can be rebuilt at any time:

    python tools/gen_audio.py                 # everything
    python tools/gen_audio.py foley steps     # only the named parts (steps, foley, flare,
                                              # ambience, voices)

Writes:
  assets/audio/theme_ridge_dawn.ogg       Act I theme (Chapter I ridge, Chapter II trail).
                                          A breathy blûr (shepherd's flute) in maqam Bayati
                                          on D over a low drone, a few tembûr plucks and a
                                          canyon echo. Seamless loop.
  assets/audio/sfx/step_earth_N.wav       Soft steps on packed earth (Prologue village).
  assets/audio/sfx/step_gravel_N.wav      Steps on limestone scree (ridge, trail, cave).
  assets/audio/sfx/foley_<kind>.wav       Things in Avîn's hands: cloth, herb, wood, water,
                                          beads, glass, fire (AudioManager.play_foley).
  assets/audio/sfx/flare_thump.wav        A distant illumination flare launch (Prologue),
  assets/audio/sfx/flare_pop.wav          and its shell bursting open high above.
  assets/audio/amb_<layer>.ogg            Ambience loops (wind, wind_soft, fire, river,
                                          rotor) until there are field recordings.
  assets/audio/amb_hum.ogg                Bapîr Hesen humming a lawik under his breath:
                                          an old man's closed-mouth hum in maqam Kurd on D,
                                          three descending phrases. A stand-in until a
                                          dengbêj can be recorded (PLAN 4.3).

  assets/audio/sfx/voice_infant.wav       An infant crying behind canvas in the border yard
                                          (Chapter IV): a few cries, then it stops.
  assets/audio/sfx/voice_breath_N.wav     Dayê's laboured breath on the climb (Chapter II).

Needs numpy, scipy and soundfile, e.g.
    uv run --with numpy --with scipy --with soundfile python tools/gen_audio.py voices
"""
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

ROOT = Path(__file__).resolve().parent.parent
AUDIO = ROOT / "assets" / "audio"
SFX = AUDIO / "sfx"

SR = 32000


# ---------------------------------------------------------------- helpers

def _sos(kind, freq, order=2, sr=SR):
    return signal.butter(order, freq, btype=kind, fs=sr, output="sos")


def lowpass(x, f, order=2, sr=SR):
    return signal.sosfilt(_sos("lowpass", f, order, sr), x)


def highpass(x, f, order=2, sr=SR):
    return signal.sosfilt(_sos("highpass", f, order, sr), x)


def bandpass(x, lo, hi, order=2, sr=SR):
    hi = min(hi, sr / 2 - 200)
    return signal.sosfilt(_sos("bandpass", [lo, hi], order, sr), x)


def unit_rms(x):
    r = np.sqrt(np.mean(x ** 2))
    return x / r if r > 0 else x


def coloured_noise(rng, n, lo=None, hi=None):
    x = rng.standard_normal(n)
    if lo and hi:
        x = bandpass(x, lo, hi)
    elif hi:
        x = lowpass(x, hi)
    elif lo:
        x = highpass(x, lo)
    return unit_rms(x)


def write_wav(path, data, sr=SR):
    path.parent.mkdir(parents=True, exist_ok=True)
    sf.write(str(path), data.astype(np.float32), sr, subtype="PCM_16")


# ---------------------------------------------------------------- footsteps
#
# A step is a heel strike and a toe roll ~80 ms later. Each strike is a soft,
# low thud (no click), and on gravel a scatter of tiny stone grains. All of it
# is kept below ~6 kHz so it never hisses. Volume is set in AudioManager.

STEP_SR = 32000


def _thud(t, t0, amp, f0, decay, rng):
    n = len(t)
    dt = np.clip(t - t0, 0.0, None)
    env = np.exp(-dt / decay) * np.clip((t - t0) / 0.004, 0.0, 1.0)
    freq = f0 * (1.0 + 0.6 * np.exp(-dt / 0.012))
    tone = np.sin(2 * np.pi * np.cumsum(freq) / STEP_SR)
    body = coloured_noise(rng, n, hi=420)
    return (0.45 * tone + 0.55 * body) * env * amp


def _grains(out, rng, t0, t1, count, amp, lo, hi):
    for _ in range(count):
        start = t0 + (t1 - t0) * rng.beta(1.3, 2.6)
        length = int(STEP_SR * rng.uniform(0.0015, 0.005))
        g = rng.standard_normal(length + 64) * np.exp(-np.arange(length + 64) / (length * 0.35))
        fc = rng.uniform(lo, hi)
        g = bandpass(g, fc * 0.7, fc * 1.35)
        g = g / (np.abs(g).max() + 1e-9)
        i = int(start * STEP_SR)
        j = min(len(out), i + len(g))
        out[i:j] += g[: j - i] * amp * min(rng.exponential(1.0), 2.5)


def footstep(rng, surface):
    n = int(STEP_SR * 0.34)
    t = np.arange(n) / STEP_SR
    out = np.zeros(n)
    toe = rng.uniform(0.068, 0.094)
    if surface == "earth":
        out += _thud(t, 0.003, 1.0, rng.uniform(78, 96), 0.032, rng)
        out += _thud(t, toe, 0.45, rng.uniform(95, 115), 0.024, rng)
        scuff_env = np.exp(-np.clip(t - toe, 0, None) / 0.05) * (t >= toe - 0.01)
        out += coloured_noise(rng, n, 350, 1600) * scuff_env * 0.10
        _grains(out, rng, 0.0, 0.10, 6, 0.07, 900, 2400)
        _grains(out, rng, toe, toe + 0.09, 5, 0.05, 900, 2400)
    else:  # gravel / scree
        out += _thud(t, 0.003, 0.75, rng.uniform(85, 105), 0.028, rng)
        out += _thud(t, toe, 0.35, rng.uniform(100, 125), 0.022, rng)
        _grains(out, rng, 0.0, 0.13, int(rng.integers(26, 38)), 0.20, 1100, 4200)
        _grains(out, rng, toe, toe + 0.14, int(rng.integers(18, 28)), 0.15, 1100, 4200)
        scuff_env = np.exp(-np.clip(t - toe, 0, None) / 0.06) * (t >= toe - 0.01)
        out += coloured_noise(rng, n, 600, 2600) * scuff_env * 0.06
    out = highpass(out, 45)
    out = lowpass(out, 5200, order=4)
    out *= np.clip((t[-1] - t) / 0.04, 0.0, 1.0)  # no cut-off at the end
    return out / np.abs(out).max() * 0.5  # -6 dBFS peak


def make_footsteps():
    for surface, seed in (("earth", 11), ("gravel", 23)):
        rng = np.random.default_rng(seed)
        for k in range(1, 6):
            write_wav(SFX / f"step_{surface}_{k}.wav", footstep(rng, surface), STEP_SR)


# ---------------------------------------------------------------- foley
#
# Short sounds of things in Avîn's hands, played instead of a UI chime when she
# picks something up, covers the lamp or wakes a fire. Quiet and close; nothing
# above ~7 kHz. Volume is set in AudioManager.play_foley().

def _env(t, attack, decay):
    return np.clip(t / max(attack, 1e-4), 0.0, 1.0) * np.exp(-np.clip(t - attack, 0.0, None) / decay)


def _fade(x, ms=12):
    k = int(STEP_SR * ms / 1000)
    x[-k:] *= np.linspace(1.0, 0.0, k)
    return x


def foley_cloth(rng):
    """Wool and linen moved by hand: two or three soft rustling swells."""
    n = int(STEP_SR * 0.55)
    t = np.arange(n) / STEP_SR
    out = np.zeros(n)
    for start in np.sort(rng.uniform(0.0, 0.25, int(rng.integers(2, 4)))):
        swell = np.exp(-0.5 * ((t - start - 0.08) / 0.055) ** 2)
        out += coloured_noise(rng, n, 500, 3200) * swell * rng.uniform(0.6, 1.0)
    return _fade(out * 0.35)


def foley_herb(rng):
    """A sprig of thyme pulled and crushed: a brief, dry high rustle."""
    n = int(STEP_SR * 0.4)
    t = np.arange(n) / STEP_SR
    out = coloured_noise(rng, n, 1600, 6000) * _env(t, 0.03, 0.09) * 0.22
    _grains(out, rng, 0.0, 0.25, 14, 0.12, 2500, 5500)
    return _fade(out)


def foley_wood(rng):
    """A bundle of dry oak branches lifted: a few hollow knocks and a creak."""
    n = int(STEP_SR * 0.7)
    t = np.arange(n) / STEP_SR
    out = np.zeros(n)
    for k, start in enumerate([0.0, 0.09, 0.16, 0.31]):
        f0 = rng.uniform(170, 330)
        dt = np.clip(t - start, 0.0, None)
        env = np.exp(-dt / rng.uniform(0.03, 0.06)) * (t >= start)
        tone = np.sin(2 * np.pi * f0 * dt) + 0.4 * np.sin(2 * np.pi * f0 * 2.7 * dt)
        knock = tone + coloured_noise(rng, n, 200, 1800) * 0.8
        out += knock * env * (0.9 if k == 0 else rng.uniform(0.4, 0.7))
    _grains(out, rng, 0.05, 0.5, 10, 0.08, 1200, 3200)
    return _fade(out * 0.4)


def foley_water(rng):
    """Cupped hands and a copper jug in cold running water."""
    n = int(STEP_SR * 0.9)
    t = np.arange(n) / STEP_SR
    out = coloured_noise(rng, n, 250, 2600) * _env(t, 0.015, 0.22) * 0.45
    for _ in range(14):
        start = rng.uniform(0.02, 0.6)
        dur = rng.uniform(0.02, 0.05)
        i, m = int(start * STEP_SR), int(dur * STEP_SR)
        tt = np.arange(m) / STEP_SR
        f = rng.uniform(450, 1100) * (1.0 + 2.2 * tt / dur)
        bub = np.sin(2 * np.pi * np.cumsum(f) / STEP_SR) * np.exp(-tt / (dur * 0.4))
        j = min(n, i + m)
        out[i:j] += bub[: j - i] * rng.uniform(0.08, 0.2)
    return _fade(lowpass(out, 3800))


def foley_beads(rng):
    """Olive-wood prayer beads slipping through fingers: small dry clicks."""
    n = int(STEP_SR * 0.6)
    out = np.zeros(n)
    start = 0.02
    for _ in range(int(rng.integers(7, 10))):
        m = int(STEP_SR * 0.018)
        tt = np.arange(m) / STEP_SR
        f = rng.uniform(1900, 3100)
        click = (np.sin(2 * np.pi * f * tt) + 0.5 * coloured_noise(rng, m, 1500, 4500)) * np.exp(-tt / 0.004)
        i = int(start * STEP_SR)
        j = min(n, i + m)
        out[i:j] += click[: j - i] * rng.uniform(0.15, 0.3)
        start += rng.uniform(0.03, 0.07)
    return _fade(out)


def foley_glass(rng):
    """A thin tea glass set down on a tray: a soft, short clink."""
    n = int(STEP_SR * 0.5)
    t = np.arange(n) / STEP_SR
    out = np.zeros(n)
    for f, a, d in ((2950, 1.0, 0.16), (5150, 0.5, 0.09), (6650, 0.25, 0.05)):
        out += np.sin(2 * np.pi * f * rng.uniform(0.98, 1.02) * t) * a * np.exp(-t / d)
    out += coloured_noise(rng, n, 800, 3000) * _env(t, 0.001, 0.006) * 0.3
    return _fade(out * 0.12)


def foley_fire(rng):
    """Kindling catching: a low breath of flame swelling, then a few crackles."""
    n = int(STEP_SR * 1.2)
    t = np.arange(n) / STEP_SR
    swell = np.clip(t / 0.45, 0.0, 1.0) ** 1.5 * np.exp(-np.clip(t - 0.45, 0.0, None) / 0.5)
    out = coloured_noise(rng, n, 60, 700) * swell * 0.5
    _grains(out, rng, 0.25, 1.1, 22, 0.2, 900, 3600)
    return _fade(out * 0.6)


FOLEY = {
    "cloth": (foley_cloth, 31), "herb": (foley_herb, 37), "wood": (foley_wood, 41),
    "water": (foley_water, 43), "beads": (foley_beads, 47), "glass": (foley_glass, 53),
    "fire": (foley_fire, 59),
}


def make_foley():
    for name, (fn, seed) in FOLEY.items():
        data = fn(np.random.default_rng(seed))
        data = data / max(np.abs(data).max(), 1e-9) * 0.7
        write_wav(SFX / f"foley_{name}.wav", data, STEP_SR)


def flare_thump(rng):
    """An illumination flare fired far down the valley: a dull mortar thump, two softer
    echoes off the limestone walls, and a faint airy hiss of the round climbing."""
    n = int(STEP_SR * 2.6)
    t = np.arange(n) / STEP_SR
    out = np.zeros(n)
    # The launch: a low pitch-dropping thud with a muffled noise body.
    dt = t
    freq = 46.0 * (1.0 + 0.9 * np.exp(-dt / 0.05))
    tone = np.sin(2 * np.pi * np.cumsum(freq) / STEP_SR)
    body = coloured_noise(rng, n, hi=260)
    out += (0.7 * tone + 0.5 * body) * _env(t, 0.006, 0.22)
    # Valley echoes: later, softer, darker.
    for delay, gain in ((0.48, 0.32), (1.05, 0.14)):
        k = int(delay * STEP_SR)
        echo = lowpass(out[: n - k], 160)
        out[k:] += echo * gain
    # The round climbing away: a thin hiss swelling and fading.
    hiss_env = np.clip((t - 0.12) / 0.4, 0.0, 1.0) * np.exp(-np.clip(t - 0.52, 0.0, None) / 0.45)
    out += coloured_noise(rng, n, 900, 2600) * hiss_env * 0.05
    return _fade(lowpass(out, 3200), 60)


def flare_pop(rng):
    """The shell bursting open high above to free the flare: a small, flat, far-off pop,
    softened by distance, with a short echo off the valley walls."""
    n = int(STEP_SR * 1.6)
    t = np.arange(n) / STEP_SR
    out = coloured_noise(rng, n, 120, 1400) * _env(t, 0.002, 0.035) * 0.9
    out += np.sin(2 * np.pi * 95.0 * t) * _env(t, 0.003, 0.06) * 0.4
    k = int(0.62 * STEP_SR)
    out[k:] += lowpass(out[: n - k], 700) * 0.22
    return _fade(lowpass(out, 2200), 60)


def make_flare():
    for name, fn, seed in (("flare_thump", flare_thump, 61), ("flare_pop", flare_pop, 67)):
        data = fn(np.random.default_rng(seed))
        data = data / max(np.abs(data).max(), 1e-9) * 0.8
        write_wav(SFX / f"{name}.wav", data, STEP_SR)


def make_ui_chime():
    """Soft D4 sine chime for menus and dialogue choices (replaces runtime AudioStreamGenerator)."""
    sr = 22050
    n = int(sr * 0.30)
    t = np.arange(n) / sr
    env = 1.0 - np.arange(n) / n
    data = np.sin(2.0 * np.pi * 293.66 * t) * (env ** 2) * 0.22
    write_wav(SFX / "ui_chime.wav", data, sr)


# ---------------------------------------------------------------- music
#
# Maqam Bayati on D: D, E half-flat, F, G, A, Bb, C, D. Cents from D4.

LOOP_S = 96.0
D4 = 293.66
NOTE = {
    "A3": -500, "C4": -200, "D4": 0, "Eh4": 150, "F4": 300, "G4": 500,
    "A4": 700, "Bb4": 800, "C5": 1000, "D5": 1200, "Eh5": 1350,
    "D3": -1200, "Eh3": -1050, "F3": -900, "G3": -700, "A2": -1700, "A3p": -500,
}

# (start, phrase gain, [(note, seconds) ...]); a duration of 0 marks a grace note.
PHRASES = [
    (6.0, 0.85, [("A4", 2.8), ("Bb4", 0.45), ("A4", 0.9), ("G4", 0.6), ("F4", 0.6), ("G4", 2.6)]),
    (16.5, 0.80, [("F4", 0.7), ("G4", 0.5), ("A4", 1.6), ("G4", 0.5), ("F4", 0.6),
                  ("Eh4", 0.9), ("D4", 3.4)]),
    (28.5, 0.90, [("D4", 0.6), ("F4", 0.6), ("A4", 1.2), ("C5", 0.7), ("Bb4", 0.5),
                  ("C5", 0.5), ("D5", 3.2)]),
    (37.6, 1.00, [("Eh5", 0), ("D5", 1.4), ("C5", 0.6), ("Bb4", 0.6), ("A4", 2.2),
                  ("G4", 0.5), ("A4", 0.5), ("Bb4", 1.6), ("A4", 2.4)]),
    (51.0, 0.70, [("G4", 0.8), ("F4", 0.6), ("Eh4", 1.2), ("F4", 0.6), ("Eh4", 0.5),
                  ("D4", 1.4), ("C4", 0.6), ("D4", 3.0)]),
    (68.0, 0.85, [("A4", 1.8), ("Bb4", 0.4), ("A4", 0.5), ("G4", 0.6), ("A4", 2.4),
                  ("F4", 0.6), ("G4", 0.6), ("A4", 0), ("G4", 0.5), ("F4", 0.7),
                  ("Eh4", 0.8), ("D4", 4.0)]),
]

# Tembûr plucks: (time, note, gain)
PLUCKS = [
    (1.2, "D3", 0.8), (2.6, "A3p", 0.5),
    (14.8, "D3", 0.7), (15.5, "A3p", 0.45),
    (25.2, "D3", 0.8), (26.0, "F3", 0.4), (26.5, "A3p", 0.45),
    (36.2, "A3p", 0.5),
    (47.9, "D3", 0.7), (48.4, "F3", 0.45), (49.0, "A3p", 0.5),
    (60.4, "D3", 0.75), (61.2, "A3p", 0.5), (61.8, "G3", 0.45), (62.4, "F3", 0.45),
    (63.3, "Eh3", 0.45), (64.6, "D3", 0.7),
    (82.6, "D3", 0.75), (83.4, "A3p", 0.45), (88.5, "A3p", 0.4), (89.1, "D4", 0.35),
]

GRACE_S = 0.075


def _cents_to_hz(c):
    return D4 * 2.0 ** (np.asarray(c) / 1200.0)


def render_flute(n, rng):
    """Breathy end-blown flute line, rendered as one continuous voice."""
    t = np.arange(n) / SR
    target = np.full(n, np.nan)
    amp = np.zeros(n)
    vib_depth = np.zeros(n)
    onset = np.zeros(n)

    for start, gain, notes in PHRASES:
        cur = start
        events = []
        for name, dur in notes:
            d = GRACE_S if dur == 0 else dur
            events.append((cur, d, NOTE[name], dur == 0))
            cur += d
        end = cur
        s0, s1 = int(start * SR), int(end * SR)
        release = int(0.35 * SR)
        seg = np.arange(s1 + release - s0) / SR
        env = np.clip(seg / 0.14, 0.0, 1.0) ** 1.5
        env[s1 - s0:] *= np.linspace(1.0, 0.0, len(seg) - (s1 - s0)) ** 2
        amp[s0:s1 + release] += env * gain
        for i, (es, ed, c, grace) in enumerate(events):
            a, b = int(es * SR), int((es + ed) * SR)
            target[a:b] = c
            if not grace and i > 0 and not events[i - 1][3]:
                # small breath articulation between notes
                k = np.arange(a - 800, a + 800)
                amp[k] *= 1.0 - 0.22 * np.exp(-((k - a) / 380.0) ** 2)
                onset[a] = 0.35
            if ed >= 0.9:
                ramp = np.clip((t[a:b] - es - 0.35) / 0.6, 0.0, 1.0)
                vib_depth[a:b] = ramp * 13.0
            # long notes swell a little and then settle
            if ed >= 1.2:
                x = (t[a:b] - es) / ed
                amp[a:b] *= 0.9 + 0.14 * np.sin(np.pi * np.clip(x * 1.3, 0, 1))
        target[s1:s1 + release] = events[-1][2]
        onset[s0] = 1.0
        # scoop into the first note from below
        target[s0] = events[0][2] - 70

    # portamento: one-pole glide over the target pitch, reset at phrase starts
    cents = np.zeros(n)
    state = 0.0
    alpha = 1.0 - np.exp(-1.0 / (0.022 * SR))
    for i in range(n):
        tg = target[i]
        if np.isnan(tg):
            continue
        if i == 0 or np.isnan(target[i - 1]):
            state = tg
        state += (tg - state) * alpha
        cents[i] = state

    drift = lowpass(rng.standard_normal(n), 1.5)
    drift = drift / (np.abs(drift).max() + 1e-9) * 5.0
    vib = vib_depth * np.sin(2 * np.pi * 5.2 * t + 0.6 * np.sin(2 * np.pi * 0.37 * t))
    freq = _cents_to_hz(cents + vib + drift)
    phase = 2 * np.pi * np.cumsum(freq) / SR

    bright = np.clip(amp, 0, 1) ** 1.4
    weights = [1.0, 0.30, 0.13, 0.055, 0.025, 0.012]
    tone = np.zeros(n)
    for k, w in enumerate(weights, start=1):
        wk = w if k == 1 else w * (0.45 + 0.55 * bright)
        tone += wk * np.sin(k * phase + 0.3 * k)

    # breath that follows the pitch (noise sidebands around the harmonics)
    nb = coloured_noise(rng, n, hi=110)
    breath_h = nb * (0.55 * np.sin(phase) + 0.25 * np.sin(2 * phase)) * 0.30
    air = coloured_noise(rng, n, 1200, 5000) * 0.045
    chiff_env = signal.lfilter([1.0], [1.0, -np.exp(-1.0 / (0.035 * SR))], onset)
    chiff = coloured_noise(rng, n, 1800, 6000) * chiff_env * 0.22

    out = (tone + breath_h + air) * amp + chiff * np.clip(amp * 3, 0, 1)
    return lowpass(out, 7000)


def karplus(freq, dur, rng, gain):
    n = int(dur * SR)
    period = SR / freq - 0.5
    d = int(period)
    frac = period - d
    exc = rng.uniform(-1, 1, d + 2)
    exc = exc - exc.mean()
    exc = np.convolve(exc, [0.25, 0.5, 0.25], mode="same")  # a pick, not a click
    y = np.zeros(n)
    y[: d + 2] = exc
    decay = 0.9965
    ap_c = (1 - frac) / (1 + frac)
    ap_x1 = 0.0
    ap_y1 = 0.0
    for i in range(d + 2, n):
        s = 0.5 * (y[i - d] + y[i - d - 1]) * decay
        ap = ap_c * s + ap_x1 - ap_c * ap_y1  # fractional delay (all-pass)
        ap_x1, ap_y1 = s, ap
        y[i] += ap
    y = highpass(y, 70)
    body = bandpass(y, 180, 420) * 0.6 + bandpass(y, 900, 2600) * 0.25
    y = (y + body) * np.exp(-np.arange(n) / (1.6 * SR))
    y *= np.clip((n - np.arange(n)) / (0.05 * SR), 0, 1)
    return y / (np.abs(y).max() + 1e-9) * gain


def render_drone(n_loop):
    """Low D/A drone. Every frequency is a multiple of 1/LOOP_S, so it loops exactly."""
    t = np.arange(n_loop) / SR
    snap = lambda f: round(f * LOOP_S) / LOOP_S
    left = np.zeros(n_loop)
    right = np.zeros(n_loop)
    swell = 0.75 + 0.15 * np.sin(2 * np.pi * snap(1 / 48) * t) + 0.10 * np.sin(2 * np.pi * snap(1 / 32) * t + 1.0)
    shimmer = 0.5 + 0.5 * np.sin(2 * np.pi * snap(1 / 24) * t + 2.0)
    for base, g in ((D4 / 4, 1.0), (D4 * 1.5 / 4, 0.45), (D4 / 2, 0.35)):
        for k in range(1, 15):
            f = base * k
            if f > 1800:
                break
            w = g / k ** 1.7
            if k > 4:
                w *= 0.4 + 0.6 * shimmer
            fl = snap(f - 0.07 * k ** 0.5)
            fr = snap(f + 0.07 * k ** 0.5)
            left += w * np.sin(2 * np.pi * fl * t + k)
            right += w * np.sin(2 * np.pi * fr * t + 2 * k)
    return left * swell, right * swell


def reverb_ir(rng, seconds=3.4):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    irs = []
    for _ in range(2):
        bright = rng.standard_normal(n) * np.exp(-t * 6.9 / 1.4)
        dark = lowpass(rng.standard_normal(n), 2200) * np.exp(-t * 6.9 / 3.2) * 1.6
        ir = bright + dark
        ir[: int(0.022 * SR)] = 0.0
        irs.append(ir / np.sqrt(np.sum(ir ** 2)))
    return irs


def make_music():
    rng = np.random.default_rng(1988)
    n_loop = int(LOOP_S * SR)
    tail = int(12 * SR)
    n = n_loop + tail

    flute = render_flute(n, rng)

    plucks = np.zeros(n)
    for when, name, g in PLUCKS:
        p = karplus(_cents_to_hz(NOTE[name]), 4.0, rng, g)
        i = int(when * SR)
        j = min(n, i + len(p))
        plucks[i:j] += p[: j - i]

    flute = flute / np.abs(flute).max()
    plucks = plucks / np.abs(plucks).max() * 0.32

    # stereo placement: flute a touch right, tembûr a touch left
    dry_l = flute * 0.92 + plucks * 1.0
    dry_r = flute * 1.0 + plucks * 0.78

    # canyon echo: two distant, darker repeats
    def echo(x, delay, gain, cutoff):
        y = np.zeros_like(x)
        k = int(delay * SR)
        y[k:] = lowpass(x, cutoff)[:-k] * gain
        return y

    src = flute + plucks
    dry_l += echo(src, 0.62, 0.20, 2600) + echo(src, 1.31, 0.08, 1700)
    dry_r += echo(src, 0.71, 0.17, 2600) + echo(src, 1.43, 0.07, 1700)

    drone_l, drone_r = render_drone(n_loop)
    drone_scale = 0.11 / np.abs(drone_l).max()
    dl = np.zeros(n)
    dr = np.zeros(n)
    dl[:n_loop] = drone_l * drone_scale
    dr[:n_loop] = drone_r * drone_scale

    ir_l, ir_r = reverb_ir(rng)
    wet_l = signal.fftconvolve(dry_l + dl * 0.6, ir_l)
    wet_r = signal.fftconvolve(dry_r + dr * 0.6, ir_r)

    def fold(x):
        out = np.zeros(n_loop)
        for k in range(0, len(x), n_loop):
            chunk = x[k:k + n_loop]
            out[: len(chunk)] += chunk
        return out

    left = fold(dry_l + dl) + fold(wet_l) * 0.42
    right = fold(dry_r + dr) + fold(wet_r) * 0.42
    mix = np.stack([left, right], axis=1)


    # match the loudness of the Prologue theme (about -16.6 dBFS RMS), soft-limit peaks
    rms = np.sqrt(np.mean(mix ** 2))
    mix *= 10 ** (-17.0 / 20) / rms
    mix = np.tanh(mix * 1.1) / 1.1
    mix *= min(1.0, 0.89 / np.abs(mix).max())

    path = AUDIO / "theme_ridge_dawn.ogg"
    # libsndfile's Vorbis encoder overflows the stack on one huge write: feed it in blocks.
    data = mix.astype(np.float32)
    with sf.SoundFile(str(path), "w", SR, 2, format="OGG", subtype="VORBIS") as f:
        for k in range(0, len(data), 8192):
            f.write(data[k:k + 8192])
    print("wrote", path.relative_to(ROOT), f"{LOOP_S:.0f}s")


# ---------------------------------------------------------------- ambience
#
# Stand-ins until there are field recordings (PLAN.md 4.1): wind, fire, river and a
# distant helicopter as seamless loops. Every layer is built in the frequency domain
# (random phases under a filter curve), so it is periodic in the loop length and
# loops without a seam; envelopes are periodic too, and one-off events wrap around.

AMB_SR = 32000


def periodic_noise(rng, n, lo=None, hi=None, order=2, sr=AMB_SR):
    f = np.fft.rfftfreq(n, 1 / sr)
    mag = np.ones_like(f)
    if hi:
        mag /= np.sqrt(1 + (f / hi) ** (2 * order))
    if lo:
        mag *= 1 - 1 / np.sqrt(1 + (f / lo) ** (2 * order))
    mag[0] = 0.0
    spec = mag * np.exp(1j * rng.uniform(0, 2 * np.pi, len(f)))
    return unit_rms(np.fft.irfft(spec, n))


def periodic_lfo(rng, n, max_hz, sr=AMB_SR):
    """Slow random wobble in -1..1 that repeats exactly every n samples."""
    spec = np.zeros(n // 2 + 1, dtype=complex)
    bins = max(1, int(max_hz * n / sr))
    k = np.arange(1, bins + 1)
    spec[1:bins + 1] = (rng.standard_normal(bins) + 1j * rng.standard_normal(bins)) / np.sqrt(k)
    x = np.fft.irfft(spec, n)
    return x / np.abs(x).max()


def _wrap_add(out, event, at):
    idx = (np.arange(len(event)) + at) % len(out)
    np.add.at(out, idx, event)


def _to_level(x, dbfs=-20.0):
    x = x * 10 ** (dbfs / 20) / np.sqrt(np.mean(x ** 2))
    return np.tanh(x * 1.2) / 1.2


def write_ogg(path, data, sr=AMB_SR):
    path.parent.mkdir(parents=True, exist_ok=True)
    data = data.astype(np.float32)
    channels = 1 if data.ndim == 1 else data.shape[1]
    with sf.SoundFile(str(path), "w", sr, channels, format="OGG", subtype="VORBIS") as f:
        for k in range(0, len(data), 8192):
            f.write(data[k:k + 8192])
    print("wrote", path.relative_to(ROOT), f"{len(data) / sr:.0f}s")


def amb_wind(rng, seconds, hi, gust_hz, whistle):
    n = int(seconds * AMB_SR)
    gust = 0.55 + 0.45 * periodic_lfo(rng, n, gust_hz)
    chans = []
    for _ in range(2):
        body = periodic_noise(rng, n, hi=hi)
        tone = periodic_noise(rng, n, lo=520, hi=1250, order=3) * whistle * np.clip(gust, 0, None) ** 2
        chans.append((body + tone) * gust)
    return _to_level(np.stack(chans, axis=1), -21.0)


def amb_fire(rng, seconds=20.0):
    n = int(seconds * AMB_SR)
    roar = periodic_noise(rng, n, hi=170) * (0.8 + 0.2 * periodic_lfo(rng, n, 2.5))
    hiss = periodic_noise(rng, n, lo=1600, hi=5200) * 0.14 * (0.7 + 0.3 * periodic_lfo(rng, n, 4.0))
    out = roar + hiss
    crackle = np.zeros(n)
    for _ in range(int(seconds * 9)):
        at = rng.integers(0, n)
        if rng.random() < 0.8:
            m = int(rng.uniform(0.002, 0.008) * AMB_SR)
            ev = highpass(rng.standard_normal(m), 1800) * np.exp(-np.arange(m) / (m / 4))
            amp = min(rng.pareto(2.2) * 0.9 + 0.3, 4.0)
        else:
            m = int(rng.uniform(0.015, 0.03) * AMB_SR)
            ev = bandpass(rng.standard_normal(m), 280, 900) * np.exp(-np.arange(m) / (m / 3))
            amp = rng.uniform(1.0, 2.4)
        _wrap_add(crackle, ev / (np.abs(ev).max() + 1e-9) * amp, at)
    out = out + crackle * 0.55
    return _to_level(out, -20.0)


def amb_river(rng, seconds=24.0):
    n = int(seconds * AMB_SR)
    body = periodic_noise(rng, n, lo=220, hi=1700) * (0.85 + 0.15 * periodic_lfo(rng, n, 0.6))
    low = periodic_noise(rng, n, hi=140) * 0.55
    out = body + low
    t_all = np.arange(n) / AMB_SR
    for _ in range(int(seconds * 7)):
        at = rng.integers(0, n)
        m = int(rng.uniform(0.03, 0.08) * AMB_SR)
        t = np.arange(m) / AMB_SR
        f0 = rng.uniform(380, 1150)
        ev = np.sin(2 * np.pi * (f0 * t + f0 * 1.8 * t ** 2 / (2 * t[-1]))) * np.sin(np.pi * t / t[-1]) ** 2
        _wrap_add(out, ev * rng.uniform(0.15, 0.45), at)
    return _to_level(out, -21.0)


def amb_rotor(rng, seconds=12.0, blade_hz=6.5):
    n = int(seconds * AMB_SR)
    t = np.arange(n) / AMB_SR
    slap = (0.5 + 0.5 * np.cos(2 * np.pi * blade_hz * t)) ** 6
    thump = periodic_noise(rng, n, hi=130) * (0.25 + slap)
    tone = np.sin(2 * np.pi * 46 * t) * 0.35 + np.sin(2 * np.pi * 92 * t) * 0.12
    whine = np.sin(2 * np.pi * 1180 * t) * 0.015
    out = thump + tone * (0.4 + 0.6 * slap) + whine
    # Heard from far off: everything above ~1 kHz gone (a periodic filter keeps the loop).
    f = np.fft.rfftfreq(n, 1 / AMB_SR)
    out = np.fft.irfft(np.fft.rfft(out) / np.sqrt(1 + (f / 1000) ** 4), n)
    return _to_level(out, -20.0)


def amb_rain(rng, seconds=36.0):
    """Steady, cold mountain rain over wet limestone and dry scrub: stereo filtered body,
    subtle slow wind swells, and fine droplet ticks without harsh digital hiss."""
    n = int(seconds * AMB_SR)
    swell = 0.78 + 0.22 * periodic_lfo(rng, n, 0.14)
    chans = []
    for _ in range(2):
        # Mid-body rush of falling rain plus a low patter against stone
        sheet = periodic_noise(rng, n, lo=450, hi=4600, order=2)
        stone = periodic_noise(rng, n, lo=140, hi=520, order=2) * 0.42
        base = (sheet + stone) * swell
        ticks = np.zeros(n)
        for _ in range(int(seconds * 28)):
            at = rng.integers(0, n)
            m = int(rng.uniform(0.002, 0.007) * AMB_SR)
            fc = rng.uniform(1400, 4200)
            ev = bandpass(rng.standard_normal(max(m, 16)), fc * 0.75, min(fc * 1.35, AMB_SR / 2 - 400))
            env = np.exp(-np.arange(len(ev)) / max(len(ev) / 3.5, 1.0))
            ev = ev * env / (np.abs(ev).max() + 1e-9) * rng.uniform(0.18, 0.65)
            _wrap_add(ticks, ev, at)
        chans.append(base + ticks * 0.28)
    return _to_level(np.stack(chans, axis=1), -19.0)


def make_rain():
    rng = np.random.default_rng(1988_0902)
    write_ogg(AUDIO / "amb_rain.ogg", amb_rain(rng))


def make_ambience():
    rng = np.random.default_rng(880316)
    write_ogg(AUDIO / "amb_wind.ogg", amb_wind(rng, 48.0, hi=480, gust_hz=0.13, whistle=0.16))
    write_ogg(AUDIO / "amb_wind_soft.ogg", amb_wind(rng, 48.0, hi=330, gust_hz=0.07, whistle=0.05))
    write_ogg(AUDIO / "amb_fire.ogg", amb_fire(rng))
    write_ogg(AUDIO / "amb_river.ogg", amb_river(rng))
    write_ogg(AUDIO / "amb_rotor.ogg", amb_rotor(rng))
    make_rain()


# ---------------------------------------------------------------- Hesen's hum

HUM_TONIC = 146.83  # D3: an old man's voice, quiet
# Maqam Kurd on D, in cents above the tonic.
HUM_NOTE = {"D": 0, "Eb": 100, "F": 300, "G": 500, "A": 700, "Bb": 800, "C": 1000, "D'": 1200}
# (start s, gain, [(note, seconds)]): free-rhythm phrases that sink to the tonic, like a
# lawik line hummed half to oneself. Grace notes are short (<= 0.3 s).
HUM_PHRASES = [
    (0.8, 0.9, [("A", 0.9), ("Bb", 0.22), ("A", 0.6), ("G", 0.5), ("A", 1.4), ("G", 0.4),
                ("F", 0.5), ("G", 0.3), ("F", 0.4), ("Eb", 0.6), ("D", 2.2)]),
    (11.6, 0.8, [("F", 0.5), ("G", 0.5), ("A", 0.6), ("C", 1.2), ("Bb", 0.4), ("A", 0.5),
                 ("Bb", 0.28), ("A", 0.9), ("G", 0.6), ("F", 1.6)]),
    (20.6, 0.85, [("G", 0.4), ("A", 0.4), ("Bb", 1.0), ("A", 0.4), ("G", 0.5), ("F", 0.4),
                  ("G", 0.3), ("F", 0.5), ("Eb", 0.5), ("D", 0.5), ("Eb", 0.26), ("D", 2.6)]),
]
HUM_SECONDS = 33.0


def render_hum(rng):
    n = int(HUM_SECONDS * AMB_SR)
    sr = AMB_SR
    t = np.arange(n) / sr
    target = np.full(n, np.nan)
    amp = np.zeros(n)
    vib_depth = np.zeros(n)
    breath = np.zeros(n)
    for start, gain, notes in HUM_PHRASES:
        cur = start
        s0 = int(start * sr)
        for i, (name, dur) in enumerate(notes):
            a, b = int(cur * sr), int((cur + dur) * sr)
            target[a:b] = HUM_NOTE[name]
            if dur >= 0.9:
                ramp = np.clip((t[a:b] - cur - 0.25) / 0.5, 0.0, 1.0)
                vib_depth[a:b] = ramp * 24.0
            if i > 0 and dur > 0.3:
                # a soft re-articulation of the hum between notes ("hm-m")
                k = np.arange(max(a - 700, 0), min(a + 700, n))
                amp[k] -= 0.18 * gain * np.exp(-((k - a) / 330.0) ** 2)
            cur += dur
        s1 = int(cur * sr)
        rel = int(0.45 * sr)
        seg = np.arange(s1 + rel - s0) / sr
        env = np.clip(seg / 0.18, 0.0, 1.0) ** 1.3
        env[s1 - s0:] *= np.linspace(1.0, 0.0, len(seg) - (s1 - s0)) ** 2
        # the voice tires through a long note
        amp[s0:s1 + rel] += env * gain * (1.0 - 0.12 * np.clip(seg / max(cur - start, 0.1), 0, 1))
        target[s1:s1 + rel] = HUM_NOTE[notes[-1][0]] - 30.0
        target[s0] = HUM_NOTE[notes[0][0]] - 90.0  # scoop into the first note
        # an audible breath in before the phrase
        b0 = max(s0 - int(0.55 * sr), 0)
        bl = s0 - b0
        breath[b0:s0] += np.sin(np.linspace(0, np.pi, bl)) ** 2 * 0.5
    amp = np.clip(amp, 0.0, None)

    cents = np.zeros(n)
    state = 0.0
    alpha = 1.0 - np.exp(-1.0 / (0.035 * sr))
    for i in range(n):
        tg = target[i]
        if np.isnan(tg):
            continue
        if i == 0 or np.isnan(target[i - 1]):
            state = tg
        state += (tg - state) * alpha
        cents[i] = state
    drift = lowpass(rng.standard_normal(n), 2.0, sr=sr)
    drift = drift / (np.abs(drift).max() + 1e-9) * 8.0
    jitter = lowpass(rng.standard_normal(n), 30.0, sr=sr)
    jitter = jitter / (np.abs(jitter).max() + 1e-9) * 4.0
    vib = vib_depth * np.sin(2 * np.pi * 5.1 * t + 0.8 * np.sin(2 * np.pi * 0.31 * t))
    freq = HUM_TONIC * 2.0 ** ((cents + vib + drift + jitter) / 1200.0)
    phase = 2 * np.pi * np.cumsum(freq) / sr

    # Glottal-ish source, then a closed mouth: nasal resonance low, the rest muffled.
    tone = np.zeros(n)
    for k in range(1, 16):
        tone += (1.0 / k ** 1.5) * np.sin(k * phase + 0.4 * k)
    shimmer = lowpass(rng.standard_normal(n), 12.0, sr=sr)
    shimmer = 1.0 + shimmer / (np.abs(shimmer).max() + 1e-9) * 0.06
    voiced = tone * amp * shimmer
    b, a = signal.iirpeak(270.0, 1.6, fs=sr)
    nasal = signal.lfilter(b, a, voiced)
    bn, an = signal.iirnotch(1050.0, 1.2, fs=sr)
    muffled = signal.lfilter(bn, an, lowpass(voiced, 1400, sr=sr))
    hum = 0.55 * muffled + 0.9 * nasal
    air = coloured_noise(rng, n, 400, 2600) * breath * 0.12
    nose = coloured_noise(rng, n, 180, 900) * amp * 0.02
    return lowpass(hum + air + nose, 3200, sr=sr)


def make_hum():
    rng = np.random.default_rng(1988_0825)
    hum = render_hum(rng)
    write_ogg(AUDIO / "amb_hum.ogg", _to_level(hum, -17.0))


# ---------------------------------------------------------------- voices without words

# (start s, seconds, peak pitch Hz, gain): each cry a little shorter and lower than the one
# before; the last one breaks off, as if the infant had been picked up.
INFANT_CRIES = [
    (0.10, 0.95, 455, 0.75), (1.45, 1.15, 490, 1.0), (3.05, 1.05, 480, 0.95),
    (4.55, 0.85, 450, 0.72), (5.75, 0.42, 415, 0.45),
]


def _resonance(x, freq, q, sr=SR):
    b, a = signal.iirpeak(freq, q, fs=sr)
    return signal.lfilter(b, a, x)


def render_infant(rng, sr=SR):
    n = int(6.9 * sr)
    out = np.zeros(n)
    for start, dur, peak, gain in INFANT_CRIES:
        m = int(dur * sr)
        u = np.arange(m) / m
        # The pitch climbs fast, holds, and sinks away with the breath.
        pitch = peak * (0.80 + 0.20 * np.clip(u / 0.16, 0, 1) - 0.20 * np.clip((u - 0.5) / 0.5, 0, 1) ** 1.6)
        wobble = lowpass(rng.standard_normal(m), 9.0, sr=sr)
        pitch *= 1.0 + wobble / (np.abs(wobble).max() + 1e-9) * 0.022
        phase = 2 * np.pi * np.cumsum(pitch) / sr
        tone = sum((1.0 / k ** 0.95) * np.sin(k * phase + 0.3 * k) for k in range(1, 11))
        # A rough edge where the cry is loudest.
        rough = 1.0 + 0.28 * np.sin(phase * 0.5) * np.clip(np.sin(np.pi * u), 0, 1) ** 2
        env = np.clip(u / 0.09, 0, 1) ** 1.2 * np.clip((1.0 - u) / 0.24, 0, 1) ** 1.1
        air = coloured_noise(rng, m, 900, 3600) * 0.10
        cry = (tone * rough + air) * env
        cry = 0.45 * cry + 1.0 * _resonance(cry, 1050, 2.2, sr) + 0.7 * _resonance(cry, 2900, 3.0, sr)
        a = int(start * sr)
        out[a:a + m] += cry / np.abs(cry).max() * gain
        # The gasp in before the next one.
        g = int(0.24 * sr)
        b = a + m + int(0.05 * sr)
        if b + g < n and gain > 0.5:
            gu = np.arange(g) / g
            out[b:b + g] += coloured_noise(rng, g, 700, 2600) * np.sin(np.pi * gu) ** 1.5 * 0.035
    # Heard through canvas and across a yard.
    out = lowpass(out, 1500, sr=sr)
    late = np.zeros(n)
    for delay, amt in ((0.031, 0.22), (0.067, 0.14), (0.113, 0.08)):
        d = int(delay * sr)
        late[d:] += out[:-d] * amt
    out = out + lowpass(late, 900, sr=sr)
    return out / np.abs(out).max() * 0.55


def render_breath(rng, pull, push, voice, sr=SR):
    """One laboured breath of an old woman climbing: in through the mouth, a catch, out."""
    gap = 0.12
    n = int((pull + gap + push + 0.15) * sr)
    out = np.zeros(n)
    m = int(pull * sr)
    u = np.arange(m) / m
    breath_in = coloured_noise(rng, m, 700, 2600) * np.sin(np.pi * u ** 0.8) ** 1.6
    out[:m] += 0.55 * breath_in + 0.35 * _resonance(breath_in, 1500, 2.5, sr)
    a = int((pull + gap) * sr)
    m = int(push * sr)
    u = np.arange(m) / m
    env = np.clip(u / 0.10, 0, 1) * (1.0 - u) ** 1.5
    breath_out = coloured_noise(rng, m, 260, 1700) * env
    # A trace of voice under it, too weak to be a groan.
    f0 = 196.0 * (1.0 - 0.10 * u)
    hum = lowpass(np.sin(2 * np.pi * np.cumsum(f0) / sr), 500, sr=sr) * env ** 1.5 * voice
    out[a:a + m] += 0.8 * breath_out + 0.5 * _resonance(breath_out, 620, 2.0, sr) + hum
    out = lowpass(out, 3400, sr=sr)
    return out / np.abs(out).max() * 0.5


def make_voices():
    rng = np.random.default_rng(1988_0906)
    write_wav(SFX / "voice_infant.wav", render_infant(rng))
    for k, (pull, push, voice) in enumerate([(0.62, 0.95, 0.10), (0.50, 0.80, 0.0), (0.72, 1.15, 0.16)], 1):
        write_wav(SFX / f"voice_breath_{k}.wav", render_breath(rng, pull, push, voice))


if __name__ == "__main__":
    import sys
    # Optional: name the parts to rebuild (steps, foley, ui, flare, music, ambience, hum, voices); default is all.
    parts = set(sys.argv[1:]) or {"steps", "foley", "ui", "flare", "music", "ambience", "hum", "voices"}
    if "steps" in parts:
        make_footsteps()
        print("wrote", (SFX / "step_*.wav").relative_to(ROOT))
    if "foley" in parts:
        make_foley()
        print("wrote", (SFX / "foley_*.wav").relative_to(ROOT))
    if "ui" in parts:
        make_ui_chime()
        print("wrote", (SFX / "ui_chime.wav").relative_to(ROOT))
    if "flare" in parts:
        make_flare()
        print("wrote", (SFX / "flare_*.wav").relative_to(ROOT))
    if "music" in parts:
        make_music()
    if "ambience" in parts:
        make_ambience()
    if "rain" in parts:
        make_rain()
    if "hum" in parts:
        make_hum()
    if "voices" in parts:
        make_voices()
        print("wrote", (SFX / "voice_*.wav").relative_to(ROOT))
