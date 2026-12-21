#!/usr/bin/env python3
"""NETA KHEL — original sound synthesis (no samples, no external audio).

Every .wav in assets/audio/ is generated from scratch with the Python
standard library only (wave, math, random, struct, os): oscillators,
gliding sines and filtered noise, arranged into short game effects plus a
seamless dhol-flavoured music loop. All melodies and patterns here are
written for this game.

Format: 22050 Hz, mono, 16-bit PCM WAV.
Deterministic: a fixed random seed means re-running produces identical
files.

Usage:  python3 tool/generate_audio.py
"""

import math
import os
import random
import struct
import wave

SR = 22050  # sample rate (Hz)
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "..", "assets", "audio")

rng = random.Random(20261220)  # fixed seed -> deterministic output


# ---------------------------------------------------------------------------
# Small DSP helpers
# ---------------------------------------------------------------------------

def count(seconds):
    return int(round(seconds * SR))


def blank(seconds):
    return [0.0] * count(seconds)


def decay_env(t, attack=0.003, decay=0.15):
    """Fast attack followed by an exponential decay, evaluated at time t."""
    if t < 0.0:
        return 0.0
    if t < attack:
        return t / attack if attack > 0 else 1.0
    return math.exp(-(t - attack) / decay)


def gate_env(t, dur, attack=0.01, release=0.08):
    """Attack / sustain / release envelope over a note of length dur."""
    if t < 0.0 or t >= dur:
        return 0.0
    if t < attack:
        return t / attack
    if t > dur - release:
        return max(0.0, (dur - t) / release)
    return 1.0


class LowPass:
    """One-pole low-pass filter with a settable cutoff."""

    def __init__(self, cutoff_hz):
        self.set_cutoff(cutoff_hz)
        self.state = 0.0

    def set_cutoff(self, cutoff_hz):
        self.coeff = 1.0 - math.exp(-2.0 * math.pi * cutoff_hz / SR)

    def step(self, x):
        self.state += self.coeff * (x - self.state)
        return self.state


def lowpass(samples, cutoff_hz):
    filt = LowPass(cutoff_hz)
    return [filt.step(s) for s in samples]


def highpass(samples, cutoff_hz):
    return [s - low for s, low in zip(samples, lowpass(samples, cutoff_hz))]


def bandpass(samples, lo_hz, hi_hz):
    return lowpass(highpass(samples, lo_hz), hi_hz)


def circular_lowpass(samples, cutoff_hz, passes=4):
    """Low-pass a buffer as if it loops forever.

    Running the filter around the buffer several times settles its state
    into the periodic regime, so the end flows into the start with no
    click. Used for the loopable engine sound.
    """
    filt = LowPass(cutoff_hz)
    out = list(samples)
    for _ in range(passes):
        out = [filt.step(s) for s in out]
    return out


def white_noise(seconds):
    return [rng.uniform(-1.0, 1.0) for _ in range(count(seconds))]


def glide(seconds, f_start, f_end, curve=1.0):
    """Sine whose frequency slides from f_start to f_end."""
    out = []
    phase = 0.0
    total = count(seconds)
    for i in range(total):
        p = i / max(1, total - 1)
        freq = f_start + (f_end - f_start) * (p ** curve)
        phase += 2.0 * math.pi * freq / SR
        out.append(math.sin(phase))
    return out


def harmonic_tone(seconds, freq, harmonics=((1, 1.0),), glide_to=None):
    """Tone built from (multiple, amplitude) harmonic pairs."""
    out = []
    phase = 0.0
    total = count(seconds)
    for i in range(total):
        p = i / max(1, total - 1)
        f = freq if glide_to is None else freq + (glide_to - freq) * p
        phase += 2.0 * math.pi * f / SR
        out.append(sum(amp * math.sin(phase * mult)
                       for mult, amp in harmonics))
    return out


def shaped(samples, env_fn):
    return [s * env_fn(i / SR) for i, s in enumerate(samples)]


def gain(samples, factor):
    return [s * factor for s in samples]


def summed(*tracks):
    length = max(len(t) for t in tracks)
    out = [0.0] * length
    for track in tracks:
        for i, s in enumerate(track):
            out[i] += s
    return out


def add_at(buffer, clip, start_seconds, wrap=False):
    """Add clip into buffer at start_seconds.

    With wrap=True, anything past the end re-enters at the beginning —
    that is what makes the music loop seamless, because decay tails that
    cross the loop point are still heard, just at the top of the loop.
    """
    start = count(start_seconds)
    for i, s in enumerate(clip):
        idx = start + i
        if wrap:
            buffer[idx % len(buffer)] += s
        elif idx < len(buffer):
            buffer[idx] += s


def fade_edges(samples, fade_ms=4.0):
    """Tiny fades at both ends so one-shot effects never click."""
    n = min(count(fade_ms / 1000.0), len(samples) // 2)
    out = list(samples)
    for i in range(n):
        g = i / n
        out[i] *= g
        out[-1 - i] *= g
    return out


def normalize(samples, peak=0.85):
    top = max((abs(s) for s in samples), default=0.0)
    if top <= 0.0:
        return samples
    factor = peak / top
    return [s * factor for s in samples]


def soft_clip(samples, drive=1.4):
    return [math.tanh(s * drive) / math.tanh(drive) for s in samples]


def midi_freq(note):
    return 440.0 * (2.0 ** ((note - 69) / 12.0))


def pluck_note(freq, dur, decay=0.16, brightness=3200):
    """Short bright plucked-string-ish note (melody / arpeggio voice)."""
    body = harmonic_tone(dur, freq,
                         ((1, 1.0), (2, 0.42), (3, 0.20), (4.01, 0.08)))
    body = lowpass(body, brightness)
    return shaped(body, lambda t: decay_env(t, 0.002, decay))


def sequence(notes, total_dur, note_dur=0.34, decay=0.14, level=1.0):
    """Place plucked notes [(start_seconds, freq), ...] into a buffer."""
    buf = blank(total_dur)
    for start, freq in notes:
        add_at(buf, gain(pluck_note(freq, note_dur, decay=decay), level),
               start)
    return buf


# ---------------------------------------------------------------------------
# Interface sounds
# ---------------------------------------------------------------------------

def sfx_click():
    dur = 0.08
    blip = harmonic_tone(dur, 1320, ((1, 1.0), (2, 0.28), (3, 0.10)))
    blip = shaped(blip, lambda t: decay_env(t, 0.001, 0.016))
    tick = shaped(highpass(white_noise(dur), 3500),
                  lambda t: decay_env(t, 0.001, 0.006))
    return fade_edges(normalize(summed(blip, gain(tick, 0.35)), 0.55))


def sfx_select():
    # Rising three-note confirmation: C5 - E5 - G5.
    buf = sequence([(0.00, midi_freq(72)),
                    (0.07, midi_freq(76)),
                    (0.14, midi_freq(79))],
                   total_dur=0.36, note_dur=0.22, decay=0.09)
    return fade_edges(normalize(buf, 0.62))


def sfx_pop():
    dur = 0.14
    body = glide(dur, 720, 175, curve=0.55)
    body = shaped(body, lambda t: decay_env(t, 0.002, 0.038))
    snap = shaped(bandpass(white_noise(dur), 900, 3400),
                  lambda t: decay_env(t, 0.001, 0.010))
    return fade_edges(normalize(summed(body, gain(snap, 0.30)), 0.72))


def sfx_correct():
    # Cheerful major arpeggio up to the octave: C5 E5 G5 C6.
    buf = sequence([(0.00, midi_freq(72)),
                    (0.09, midi_freq(76)),
                    (0.18, midi_freq(79)),
                    (0.27, midi_freq(84))],
                   total_dur=0.58, note_dur=0.32, decay=0.13)
    return fade_edges(normalize(buf, 0.70))


def sfx_wrong():
    dur = 0.50
    # Two descending buzzy notes (saw-ish harmonics through a low-pass).
    buf = blank(dur)
    for start, f0, f1 in ((0.0, 233.0, 220.0), (0.20, 196.0, 174.0)):
        buzz = harmonic_tone(0.28, f0,
                             ((1, 1.0), (2, 0.55), (3, 0.34), (4, 0.20),
                              (5, 0.12)),
                             glide_to=f1)
        buzz = lowpass(buzz, 1100)
        buzz = shaped(buzz, lambda t: gate_env(t, 0.28, 0.008, 0.07))
        add_at(buf, buzz, start)
    return fade_edges(normalize(buf, 0.66))


def sfx_coin():
    # Bright two-tone ding: D6 then G6, the second ringing longer.
    buf = blank(0.40)
    for start, note, decay in ((0.0, 86, 0.05), (0.09, 91, 0.16)):
        ding = harmonic_tone(0.31, midi_freq(note),
                             ((1, 1.0), (2, 0.38), (3.02, 0.14)))
        ding = shaped(ding, lambda t, d=decay: decay_env(t, 0.001, d))
        add_at(buf, ding, start)
    return fade_edges(normalize(buf, 0.68))


# ---------------------------------------------------------------------------
# Action sounds
# ---------------------------------------------------------------------------

def sfx_jump():
    dur = 0.32
    body = glide(dur, 315, 895, curve=0.72)
    sparkle = glide(dur, 630, 1790, curve=0.72)
    voice = shaped(summed(body, gain(sparkle, 0.22)),
                   lambda t: gate_env(t, dur, 0.018, 0.10))
    air = shaped(bandpass(white_noise(dur), 700, 2600),
                 lambda t: math.sin(math.pi * t / dur) * 0.16)
    return fade_edges(normalize(summed(voice, air), 0.62))


def sfx_bounce():
    dur = 0.36
    # "Boing": pitch wobbles with a damped oscillation while it falls.
    out = []
    phase = 0.0
    for i in range(count(dur)):
        t = i / SR
        freq = 205 + 260 * math.exp(-4.2 * t) * math.cos(2.0 * math.pi * 8.5 * t)
        freq = max(70.0, freq)
        phase += 2.0 * math.pi * freq / SR
        out.append((math.sin(phase) + 0.25 * math.sin(2.0 * phase))
                   * decay_env(t, 0.003, 0.13))
    thud = shaped(glide(dur, 130, 62, curve=0.6),
                  lambda t: decay_env(t, 0.002, 0.035))
    return fade_edges(normalize(summed(out, gain(thud, 0.45)), 0.78))


def _impact(dur, f_start, f_end, decay, noise_cutoff, noise_level,
            body_freq=None, body_level=0.0):
    """Shared recipe for thumps: falling sine + filtered noise burst."""
    thump = shaped(glide(dur, f_start, f_end, curve=0.58),
                   lambda t: decay_env(t, 0.002, decay))
    burst = shaped(lowpass(white_noise(dur), noise_cutoff),
                   lambda t: decay_env(t, 0.001, decay * 0.45))
    tracks = [thump, gain(burst, noise_level)]
    if body_freq is not None:
        body = shaped(harmonic_tone(dur, body_freq,
                                    ((1, 0.6), (2, 0.28))),
                      lambda t: decay_env(t, 0.002, decay * 0.6))
        tracks.append(gain(body, body_level))
    return summed(*tracks)


def sfx_hit():
    out = _impact(0.22, 148, 58, decay=0.055, noise_cutoff=1500,
                  noise_level=0.65, body_freq=265, body_level=0.35)
    return fade_edges(normalize(out, 0.88))


def sfx_punch():
    # Snappier and higher than hit, with a bright smack on top.
    out = _impact(0.18, 205, 72, decay=0.040, noise_cutoff=2600,
                  noise_level=0.75, body_freq=395, body_level=0.40)
    return fade_edges(normalize(out, 0.90))


def sfx_kick():
    # Deeper and heavier than punch, with a sub sine underneath.
    dur = 0.30
    out = _impact(dur, 112, 41, decay=0.078, noise_cutoff=1050,
                  noise_level=0.55)
    sub = shaped(glide(dur, 74, 37), lambda t: decay_env(t, 0.004, 0.10))
    return fade_edges(normalize(summed(out, gain(sub, 0.65)), 0.92))


def sfx_block():
    dur = 0.16
    # Wooden knock: short inharmonic partials, quickly damped.
    knock = harmonic_tone(dur, 415,
                          ((1, 1.0), (2.41, 0.52), (3.87, 0.24),
                           (5.63, 0.10)))
    knock = shaped(lowpass(knock, 2600),
                   lambda t: decay_env(t, 0.001, 0.030))
    tap = shaped(bandpass(white_noise(dur), 800, 3200),
                 lambda t: decay_env(t, 0.001, 0.009))
    thud = shaped(glide(dur, 185, 92), lambda t: decay_env(t, 0.002, 0.026))
    return fade_edges(normalize(
        summed(knock, gain(tap, 0.45), gain(thud, 0.40)), 0.80))


def sfx_whoosh():
    dur = 0.38
    # Band-passed noise whose band sweeps up and back down (a swing).
    raw = white_noise(dur)
    lp = LowPass(900)
    hp_lp = LowPass(250)
    out = []
    for i, s in enumerate(raw):
        p = i / len(raw)
        sweep = math.sin(math.pi * p)          # 0 -> 1 -> 0
        lp.set_cutoff(850 + 2600 * sweep)
        hp_lp.set_cutoff(240 + 950 * sweep)
        out.append((lp.step(s) - hp_lp.step(s)) * (sweep ** 1.4))
    return fade_edges(normalize(out, 0.58))


def sfx_crash():
    dur = 0.78
    # Noise burst whose brightness collapses, over a low rumble, with a
    # couple of delayed secondary thuds as debris settles.
    raw = white_noise(dur)
    lp = LowPass(6500)
    burst = []
    for i, s in enumerate(raw):
        p = i / len(raw)
        lp.set_cutoff(6500 - 5900 * (p ** 0.7))
        burst.append(lp.step(s) * decay_env(i / SR, 0.002, 0.17))
    rumble = shaped(glide(dur, 82, 34, curve=0.55),
                    lambda t: decay_env(t, 0.003, 0.24))
    clang = shaped(harmonic_tone(dur, 612,
                                 ((1, 0.5), (2.71, 0.30), (4.33, 0.16))),
                   lambda t: decay_env(t, 0.001, 0.07))
    buf = summed(gain(burst, 0.95), rumble, gain(clang, 0.35))
    for start, level in ((0.19, 0.50), (0.34, 0.32)):
        thud = shaped(glide(0.20, 118, 46, curve=0.6),
                      lambda t: decay_env(t, 0.002, 0.05))
        add_at(buf, gain(thud, level), start)
    return fade_edges(normalize(soft_clip(buf, 1.5), 0.92), fade_ms=8)


def sfx_splash():
    dur = 0.62
    # Darkening noise wash plus a scatter of little droplet blips.
    raw = white_noise(dur)
    lp = LowPass(3200)
    wash = []
    for i, s in enumerate(raw):
        p = i / len(raw)
        lp.set_cutoff(3200 - 2500 * p)
        wash.append(lp.step(s)
                    * gate_env(i / SR, dur, 0.035, 0.30)
                    * (1.0 - 0.45 * p))
    buf = list(wash)
    for _ in range(14):
        f0 = rng.uniform(750, 1450)
        drop = shaped(glide(0.07, f0, f0 * 0.55, curve=0.7),
                      lambda t: decay_env(t, 0.002, 0.020))
        add_at(buf, gain(drop, rng.uniform(0.06, 0.16)),
               rng.uniform(0.03, dur - 0.12))
    return fade_edges(normalize(buf, 0.74), fade_ms=8)


def sfx_engine():
    """1.5 s loopable putter: low saw + exhaust noise, amplitude-chopped.

    Loop safety by construction: the fundamental (56 Hz) completes exactly
    84 cycles in 1.5 s, the 12 Hz putter chop completes exactly 18, and
    the noise is filtered circularly, so the last sample flows into the
    first with no click.
    """
    dur = 1.5
    total = count(dur)
    saw = []
    phase = 0.0
    for i in range(total):
        t = i / SR
        phase += 2.0 * math.pi * 56.0 / SR
        harmonics = sum(math.sin(phase * k) / k for k in range(1, 9))
        chop = 0.62 + 0.38 * math.sin(2.0 * math.pi * 12.0 * t)
        saw.append(harmonics * chop)
    exhaust = circular_lowpass(white_noise(dur), 720)
    exhaust = [s * (0.55 + 0.45 * math.sin(2.0 * math.pi * 12.0 * (i / SR)))
               for i, s in enumerate(exhaust)]
    sub = [0.55 * math.sin(2.0 * math.pi * 56.0 * (i / SR))
           for i in range(total)]
    out = summed(gain(saw, 0.55), gain(exhaust, 0.55), sub)
    # No edge fades: they would break the loop. Normalize only.
    return normalize(out, 0.72)


# ---------------------------------------------------------------------------
# Crowd / referee / result stingers
# ---------------------------------------------------------------------------

def _clap():
    dur = 0.13
    raw = bandpass(white_noise(dur), 1050, 3700)
    out = []
    for i, s in enumerate(raw):
        t = i / SR
        bursts = sum(decay_env(t - off, 0.001, 0.015) if t >= off else 0.0
                     for off in (0.0, 0.017, 0.039))
        out.append(s * min(1.0, bursts))
    return out


def sfx_cheer():
    dur = 0.80
    # Crowd swell: band-passed noise rising and falling, scattered claps,
    # and two faint whistles riding on top.
    crowd = bandpass(white_noise(dur), 420, 2500)
    out = []
    wobble_phase = rng.uniform(0.0, 6.28)
    for i, s in enumerate(crowd):
        t = i / SR
        swell = gate_env(t, dur, 0.20, 0.28)
        wobble = 0.82 + 0.18 * math.sin(2.0 * math.pi * 3.1 * t
                                        + wobble_phase)
        out.append(s * swell * wobble)
    for _ in range(30):
        add_at(out, gain(_clap(), rng.uniform(0.22, 0.62)),
               rng.uniform(0.06, dur - 0.20))
    for start, f0 in ((0.16, 2380.0), (0.44, 2650.0)):
        chirp = shaped(glide(0.26, f0, f0 * 1.18),
                       lambda t: gate_env(t, 0.26, 0.045, 0.10))
        add_at(out, gain(chirp, 0.10), start)
    return fade_edges(normalize(out, 0.80), fade_ms=10)


def sfx_whistle():
    dur = 0.56
    # Referee whistle: two blasts at different pitches, each with the
    # rapid trill a pea whistle makes.
    buf = blank(dur)
    for start, freq, length in ((0.0, 2280.0, 0.20), (0.28, 2620.0, 0.26)):
        blast = []
        for i in range(count(length)):
            t = i / SR
            trill = 0.72 + 0.28 * math.sin(2.0 * math.pi * 34.0 * t)
            tone = (math.sin(2.0 * math.pi * freq * t)
                    + 0.18 * math.sin(4.0 * math.pi * freq * t))
            blast.append(tone * trill
                         * gate_env(t, length, 0.012, 0.045))
        add_at(buf, blast, start)
    return fade_edges(normalize(buf, 0.62))


def sfx_gameover():
    # Descending line in C major, ending low: G4 - E4 - C4 - G3.
    buf = blank(0.80)
    for start, note in ((0.00, 67), (0.18, 64), (0.36, 60), (0.54, 55)):
        voice = harmonic_tone(0.30, midi_freq(note),
                              ((1, 1.0), (2, 0.30), (3, 0.12)))
        voice = shaped(lowpass(voice, 1900),
                       lambda t: gate_env(t, 0.30, 0.010, 0.12))
        add_at(buf, voice, start)
    return fade_edges(normalize(buf, 0.72), fade_ms=10)


def sfx_win():
    # Fanfare arpeggio C5 E5 G5 C6, then a held major chord to finish.
    buf = sequence([(0.00, midi_freq(72)),
                    (0.10, midi_freq(76)),
                    (0.20, midi_freq(79)),
                    (0.30, midi_freq(84))],
                   total_dur=0.80, note_dur=0.30, decay=0.12)
    for note in (72, 76, 79, 84):
        chord_note = harmonic_tone(0.38, midi_freq(note),
                                   ((1, 1.0), (2, 0.34), (3, 0.14)))
        chord_note = shaped(lowpass(chord_note, 2600),
                            lambda t: gate_env(t, 0.38, 0.012, 0.20))
        add_at(buf, gain(chord_note, 0.42), 0.42)
    return fade_edges(normalize(buf, 0.78), fade_ms=10)


# ---------------------------------------------------------------------------
# Music loop: 16.0 s seamless (120 BPM, 8 bars of 4/4).
# Dhol-style percussion (low dha / mid na / bright tin), a bouncing bass
# line and an original cheerful melody in C major. Every clip is placed
# with wrap-around, so tails crossing the end re-enter at the start and
# the loop point is click-free.
# ---------------------------------------------------------------------------

def _dha():
    """Low dhol side: pitched membrane thump with a skin slap."""
    dur = 0.36
    body = shaped(glide(dur, 138, 63, curve=0.55),
                  lambda t: decay_env(t, 0.002, 0.092))
    ring = shaped(harmonic_tone(dur, 181, ((1, 0.48), (1.51, 0.26),
                                           (2.23, 0.14))),
                  lambda t: decay_env(t, 0.002, 0.064))
    slap = shaped(bandpass(white_noise(dur), 650, 3000),
                  lambda t: decay_env(t, 0.001, 0.021))
    return summed(body, ring, gain(slap, 0.48))


def _na():
    """Mid dhol side: shorter, higher slap."""
    dur = 0.20
    body = shaped(glide(dur, 386, 274, curve=0.6),
                  lambda t: decay_env(t, 0.001, 0.038))
    ring = shaped(harmonic_tone(dur, 577, ((1, 0.42), (1.48, 0.24))),
                  lambda t: decay_env(t, 0.001, 0.030))
    slap = shaped(bandpass(white_noise(dur), 1400, 5000),
                  lambda t: decay_env(t, 0.001, 0.013))
    return summed(gain(body, 0.82), ring, gain(slap, 0.52))


def _tin():
    """Bright rim tick that answers the na."""
    dur = 0.11
    body = shaped(glide(dur, 690, 520, curve=0.6),
                  lambda t: decay_env(t, 0.001, 0.020))
    tick = shaped(highpass(white_noise(dur), 4200),
                  lambda t: decay_env(t, 0.001, 0.008))
    return summed(gain(body, 0.55), gain(tick, 0.42))


def _bass_note(freq, dur=0.24):
    body = harmonic_tone(dur, freq, ((1, 1.0), (2, 0.40), (3, 0.15)))
    body = lowpass(body, 720)
    return shaped(body, lambda t: gate_env(t, dur, 0.007, 0.09))


def _melody_note(freq, dur):
    # Soft square-ish lead: odd harmonics through a gentle low-pass.
    body = harmonic_tone(dur, freq,
                         ((1, 1.0), (3, 0.20), (5, 0.06), (2, 0.12)))
    body = lowpass(body, 2900)
    return shaped(body, lambda t: gate_env(t, dur, 0.012,
                                           min(0.14, dur * 0.45)))


def _shaker(accent=False):
    dur = 0.08
    raw = highpass(white_noise(dur), 5400)
    level = 0.34 if accent else 0.19
    return gain(shaped(raw, lambda t: decay_env(t, 0.004, 0.026)), level)


def music_loop():
    beat = 0.5            # 120 BPM
    bars = 8
    dur = beat * 4 * bars  # exactly 16.0 s
    buf = blank(dur)

    # Chord roots per bar (MIDI): C  G  Am F | C  G  F  G  (cheerful pop)
    roots = [48, 43, 45, 41, 48, 43, 41, 43]
    # Bass rhythm within a bar: (beat, semitones above the root).
    bass_steps = [(0.0, 0), (0.5, 0), (1.0, 7), (1.5, 0),
                  (2.0, 0), (2.5, 12), (3.0, 7), (3.5, 10)]
    # Dhol pattern within a bar: (beat, voice) — dha anchors the beat,
    # na and tin chatter in between.
    dhol_steps = [(0.0, "dha"), (0.75, "na"), (1.25, "tin"),
                  (1.5, "dha"), (2.0, "dha"), (2.75, "na"),
                  (3.25, "tin"), (3.5, "na"), (3.75, "tin")]
    drum_voices = {"dha": (_dha, 0.88), "na": (_na, 0.52),
                   "tin": (_tin, 0.44)}

    # Original melody, one list per bar: (beat, MIDI note, length in beats).
    # C-major pentatonic, sing-song and upbeat; the last bar walks back
    # down to C so it loops into the opening E.
    melody = [
        [(0.0, 76, 0.5), (0.5, 79, 0.5), (1.0, 81, 0.5), (1.5, 79, 0.5),
         (2.0, 76, 0.5), (2.5, 74, 0.5), (3.0, 76, 1.0)],
        [(0.0, 72, 0.5), (0.5, 74, 0.5), (1.0, 76, 0.5), (1.5, 79, 0.5),
         (2.0, 81, 1.0), (3.0, 79, 0.5), (3.5, 76, 0.5)],
        [(0.0, 77, 0.5), (0.5, 81, 0.5), (1.0, 79, 0.5), (1.5, 77, 0.5),
         (2.0, 76, 0.5), (2.5, 77, 0.5), (3.0, 74, 1.0)],
        [(0.0, 76, 0.5), (0.5, 74, 0.5), (1.0, 72, 0.5), (1.5, 74, 0.5),
         (2.0, 76, 1.5), (3.5, 79, 0.5)],
        [(0.0, 81, 0.5), (0.5, 79, 0.5), (1.0, 76, 0.5), (1.5, 79, 0.5),
         (2.0, 84, 0.5), (2.5, 83, 0.5), (3.0, 81, 0.5), (3.5, 79, 0.5)],
        [(0.0, 76, 0.5), (0.5, 79, 0.5), (1.0, 81, 0.5), (1.5, 84, 0.5),
         (2.0, 83, 0.5), (2.5, 81, 0.5), (3.0, 79, 1.0)],
        [(0.0, 77, 0.5), (0.5, 76, 0.5), (1.0, 74, 0.5), (1.5, 77, 0.5),
         (2.0, 81, 0.5), (2.5, 79, 0.5), (3.0, 77, 0.5), (3.5, 76, 0.5)],
        [(0.0, 74, 0.5), (0.5, 76, 0.5), (1.0, 72, 2.0),
         (3.0, 67, 0.5), (3.5, 72, 0.5)],
    ]

    for bar in range(bars):
        bar_start = bar * 4 * beat
        root = roots[bar]

        for step_beat, semis in bass_steps:
            freq = midi_freq(root + semis)
            add_at(buf, gain(_bass_note(freq), 0.60),
                   bar_start + step_beat * beat, wrap=True)

        for step_beat, voice in dhol_steps:
            make, level = drum_voices[voice]
            add_at(buf, gain(make(), level),
                   bar_start + step_beat * beat, wrap=True)

        # Shaker on every 8th note, leaning on the off-beats.
        for eighth in range(8):
            add_at(buf, _shaker(accent=(eighth % 2 == 1)),
                   bar_start + eighth * beat / 2.0, wrap=True)

        # Little dhol roll into the next phrase, end of bars 4 and 8.
        if bar % 4 == 3:
            for j, voice in enumerate(("na", "tin", "na", "dha")):
                make, level = drum_voices[voice]
                add_at(buf, gain(make(), level * 0.85),
                       bar_start + (3.0 + j * 0.25) * beat, wrap=True)

        for step_beat, note, length in melody[bar]:
            clip = _melody_note(midi_freq(note), length * beat + 0.06)
            add_at(buf, gain(clip, 0.30),
                   bar_start + step_beat * beat, wrap=True)

    # Gentle glue, modest level so it sits under the effects.
    return normalize(soft_clip(buf, 1.22), 0.72)


# ---------------------------------------------------------------------------
# Writing
# ---------------------------------------------------------------------------

SOUNDS = [
    ("click.wav", sfx_click),
    ("select.wav", sfx_select),
    ("jump.wav", sfx_jump),
    ("coin.wav", sfx_coin),
    ("hit.wav", sfx_hit),
    ("punch.wav", sfx_punch),
    ("kick.wav", sfx_kick),
    ("block.wav", sfx_block),
    ("whoosh.wav", sfx_whoosh),
    ("crash.wav", sfx_crash),
    ("cheer.wav", sfx_cheer),
    ("whistle.wav", sfx_whistle),
    ("pop.wav", sfx_pop),
    ("correct.wav", sfx_correct),
    ("wrong.wav", sfx_wrong),
    ("gameover.wav", sfx_gameover),
    ("win.wav", sfx_win),
    ("engine.wav", sfx_engine),
    ("bounce.wav", sfx_bounce),
    ("splash.wav", sfx_splash),
    ("music_loop.wav", music_loop),
]


def write_wav(path, samples):
    frames = b"".join(
        struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767))
        for s in samples)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)      # mono
        wf.setsampwidth(2)      # 16-bit
        wf.setframerate(SR)     # 22050 Hz
        wf.writeframes(frames)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    total = 0
    print(f"Generating {len(SOUNDS)} sounds -> {os.path.normpath(OUT_DIR)}")
    for name, make in SOUNDS:
        samples = make()
        path = os.path.join(OUT_DIR, name)
        write_wav(path, samples)
        size = os.path.getsize(path)
        total += size
        print(f"  {name:<16} {len(samples) / SR:6.2f}s  {size:>8,} bytes")
    print(f"TOTAL: {total:,} bytes ({total / 1024 / 1024:.2f} MB)")


if __name__ == "__main__":
    main()
