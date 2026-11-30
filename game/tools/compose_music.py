#!/usr/bin/env python3
"""Composes and renders Verdant's music: every note and instrument is made
here with numpy (no samples, no third-party audio). Writes stereo OGG files
to game/audio/music/.

    python3 game/tools/compose_music.py            # all tracks
    python3 game/tools/compose_music.py morning    # one track

Each piece has a real form (intro, theme, answer, bridge, return, coda),
chord progressions with voice-led strings, a melody built from motifs that
are repeated and varied, and a light convolution reverb. Battle tracks are
rendered as seamless loops (the reverb tail wraps round to the start).
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "audio", "music")

# --- Music theory ---------------------------------------------------------------

MODES = {
    "major": [0, 2, 4, 5, 7, 9, 11],
    "minor": [0, 2, 3, 5, 7, 8, 10],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "mixo": [0, 2, 4, 5, 7, 9, 10],
    "harm": [0, 2, 3, 5, 7, 8, 11],  # harmonic minor (raised 7th for the V chord)
}


class Key:
    def __init__(self, root, mode):
        self.root = root
        self.steps = MODES[mode]

    def degree(self, d):
        """MIDI note of scale degree d (0 = tonic, may be negative or > 6)."""
        o, i = divmod(d, 7)
        return self.root + 12 * o + self.steps[i]

    def chord(self, deg, seventh=False):
        tones = [self.degree(deg), self.degree(deg + 2), self.degree(deg + 4)]
        if seventh:
            tones.append(self.degree(deg + 6))
        return tones

    def nearest_degree(self, midi):
        best, bd = 0, 999
        for d in range(-14, 22):
            dd = abs(self.degree(d) - midi)
            if dd < bd:
                best, bd = d, dd
        return best


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


# --- Instruments (all vectorised numpy) -------------------------------------------

RNG = np.random.default_rng(7)


def _env(n, attack, release_start, release, sr=SR):
    t = np.arange(n) / sr
    e = np.minimum(t / max(attack, 1e-4), 1.0)
    rel = np.clip(1.0 - (t - release_start) / max(release, 1e-4), 0.0, 1.0)
    return e * np.where(t > release_start, rel, 1.0)


def additive(f, dur, amps, decays=None, attack=0.01, release=0.2, vib=0.0, vib_delay=0.25,
             vib_rate=5.3, detune=0.0, inharm=0.0):
    n = int((dur + release) * SR)
    t = np.arange(n) / SR
    f = f * 2 ** (detune / 1200.0)
    v = vib * np.clip((t - vib_delay) / 0.4, 0.0, 1.0)
    phase = 2 * np.pi * f * t + (f * v / vib_rate) * (1 - np.cos(2 * np.pi * vib_rate * t))
    out = np.zeros(n)
    for h, a in enumerate(amps, start=1):
        if a == 0 or f * h > SR * 0.45:
            continue
        stretch = h * (1 + inharm * h * h)
        w = np.sin(phase * stretch + h * 1.3)
        if decays is not None:
            w *= np.exp(-decays[h - 1] * t)
        out += a * w
    return out * _env(n, attack, dur, release)


def bandnoise(n, lo, hi, seed=None):
    rng = np.random.default_rng(seed) if seed is not None else RNG
    x = rng.standard_normal(n)
    X = np.fft.rfft(x)
    fr = np.fft.rfftfreq(n, 1 / SR)
    X[(fr < lo) | (fr > hi)] = 0
    y = np.fft.irfft(X, n)
    return y / (np.max(np.abs(y)) + 1e-9)


def guitar(f, dur, vel):
    h = np.arange(1, 13)
    amps = (1 / h ** 1.25) * np.array([1, 1.3, 1.1, .8, .7, .55, .45, .35, .3, .25, .2, .15])
    dec = 1.2 + 0.85 * h
    s = additive(f, min(dur, 2.5), amps, dec, attack=0.003, release=0.35, inharm=0.0002)
    click = bandnoise(int(0.012 * SR), 1500, 7000) * np.linspace(1, 0, int(0.012 * SR)) * 0.08
    s[:click.size] += click
    return s * vel


def harp(f, dur, vel):
    h = np.arange(1, 10)
    amps = 1 / h ** 1.9
    dec = 0.55 + 0.45 * h
    return additive(f, min(dur, 3.0), amps, dec, attack=0.004, release=0.9) * vel


def pizz(f, dur, vel):
    h = np.arange(1, 8)
    return additive(f, min(dur, 0.6), 1 / h ** 1.6, 4 + 2.0 * h, attack=0.004, release=0.15) * vel


def strings(f, dur, vel, bright=1.0):
    """Section strings: three detuned voices, slow bow, vibrato."""
    h = np.arange(1, 11)
    amps = (1 / h ** (1.25 / bright)) * np.exp(-np.maximum(h - 6, 0) * 0.5)
    out = None
    for det in (-7, 0, 6):
        s = additive(f, dur, amps, None, attack=0.35, release=0.6, vib=0.0045, vib_delay=0.3,
                     vib_rate=5.0 + det * 0.03, detune=det)
        out = s if out is None else out[:s.size] + s[:out.size]
    return out * vel / 3


def fiddle(f, dur, vel):
    h = np.arange(1, 15)
    amps = (1 / h ** 0.95) * np.exp(-np.maximum(h - 8, 0) * 0.35)
    s = additive(f, dur, amps, None, attack=0.03, release=0.12, vib=0.007, vib_delay=0.12, vib_rate=5.8)
    return s * vel * 0.5


def flute(f, dur, vel):
    s = additive(f, dur, [1, .32, .12, .05, .02], None, attack=0.05, release=0.12, vib=0.006,
                 vib_delay=0.2, vib_rate=5.2)
    n = s.size
    breath = bandnoise(n, 1800, 6500) * _env(n, 0.04, dur, 0.1) * 0.035
    return (s + breath) * vel


def horn(f, dur, vel):
    h = np.arange(1, 10)
    amps = (1 / h ** 1.5) * (0.45 + 0.55 * vel) ** (h * 0.35)
    n = int((dur + 0.3) * SR)
    t = np.arange(n) / SR
    scoop = 1 - 0.012 * np.exp(-t * 18)  # a little lip scoop up to the note
    phase = 2 * np.pi * np.cumsum(f * scoop) / SR
    out = np.zeros(n)
    for k, a in zip(h, amps):
        out += a * np.sin(phase * k)
    return out * _env(n, 0.07, dur, 0.3) * vel


def timpani(f, vel):
    n = int(2.2 * SR)
    t = np.arange(n) / SR
    glide = 1 + 0.03 * np.exp(-t * 20)
    out = np.zeros(n)
    for ratio, a, d in ((1, 1, 2.4), (1.5, .5, 3.5), (1.98, .3, 5), (2.44, .2, 7)):
        out += a * np.sin(2 * np.pi * np.cumsum(f * ratio * glide) / SR) * np.exp(-d * t)
    thump = bandnoise(n, 40, 400) * np.exp(-t * 30) * 0.5
    return (out + thump) * vel * 0.7


def snare(vel, short=False):
    n = int((0.12 if short else 0.3) * SR)
    t = np.arange(n) / SR
    rattle = bandnoise(n, 1500, 9000) * np.exp(-t * (40 if short else 16))
    body = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 30) * 0.6
    return (rattle * 0.8 + body) * vel * 0.5


def kick(vel):
    n = int(0.5 * SR)
    t = np.arange(n) / SR
    f = 48 + 60 * np.exp(-t * 25)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7) * vel


def frame_drum(vel, low=True):
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    f = (75 if low else 140) + 50 * np.exp(-t * 30)
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * (8 if low else 14))
    skin = bandnoise(n, 200, 2500) * np.exp(-t * 35) * 0.3
    return (tone + skin) * vel * 0.6


def shaker(vel):
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    return bandnoise(n, 5000, 11000) * np.sin(np.pi * t / t[-1]) * vel * 0.25


LEADS = ("flute", "horn", "fiddle")
HUMAN = np.random.default_rng(2024)

INSTR = {"guitar": guitar, "harp": harp, "pizz": pizz, "strings": strings, "fiddle": fiddle,
         "flute": flute, "horn": horn}


# --- Mixer ----------------------------------------------------------------------

class Mix:
    def __init__(self, secs):
        self.n = int(secs * SR)
        self.L = np.zeros(self.n + 5 * SR)
        self.R = np.zeros(self.n + 5 * SR)

    def add(self, sig, at, pan=0.0, gain=1.0):
        i = int(at * SR)
        if i >= self.L.size:
            return
        sig = sig[: self.L.size - i]
        a = (pan + 1) * np.pi / 4  # constant power pan
        self.L[i:i + sig.size] += sig * np.cos(a) * gain
        self.R[i:i + sig.size] += sig * np.sin(a) * gain

    def note(self, inst, at, midi, dur, vel, pan=0.0, gain=1.0):
        # Leads sit on top of the accompaniment; small human timing and
        # velocity drift keeps it from sounding mechanical.
        if inst in LEADS:
            gain *= 1.55
        at = max(0.0, at + float(HUMAN.normal(0, 0.006)))
        vel = vel * (1 + float(HUMAN.normal(0, 0.06)))
        self.add(INSTR[inst](hz(midi), dur, vel), at, pan, gain)


def reverb_ir(secs=2.4, decay=2.6, seed=3):
    n = int(secs * SR)
    t = np.arange(n) / SR
    rng = np.random.default_rng(seed)
    irs = []
    for ch in range(2):
        x = rng.standard_normal(n) * np.exp(-decay * t)
        # Darker as it decays: blend towards a smoothed copy over time.
        k = 24
        sm = np.convolve(x, np.ones(k) / k, mode="same")
        mix = np.clip(t / secs * 2, 0, 1)
        x = x * (1 - mix) + sm * mix
        x[: int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
        irs.append(x / np.sqrt(np.sum(x ** 2)))
    return irs


def fft_conv(x, h):
    n = x.size + h.size - 1
    m = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(h, m), m)[:n]


def finish(mix, wet=0.22, loop=False, name="track"):
    irL, irR = reverb_ir()
    L, R = mix.L, mix.R
    wl = fft_conv(L, irL)
    wr = fft_conv(R, irR)
    n = mix.n if loop else mix.L.size
    outL = L[:n] * (1 - wet * 0.4) + wl[:n] * wet
    outR = R[:n] * (1 - wet * 0.4) + wr[:n] * wet
    if loop:
        # The tail (and any notes ringing past the end) wraps to the start.
        tailL = L[n:] * (1 - wet * 0.4) + wl[n:L.size] * wet
        tailR = R[n:] * (1 - wet * 0.4) + wr[n:R.size] * wet
        k = min(tailL.size, n)
        outL[:k] += tailL[:k]
        outR[:k] += tailR[:k]
    else:
        # Trim silence at the end and fade out the last second.
        e = np.abs(outL) + np.abs(outR)
        last = np.nonzero(e > 1e-3)[0]
        end = min(int(last[-1]) + int(0.5 * SR), outL.size) if last.size else outL.size
        outL, outR = outL[:end], outR[:end]
        f = np.linspace(1, 0, min(SR, end)) ** 2
        outL[-f.size:] *= f
        outR[-f.size:] *= f
    # Gentle master: normalise loudness, then soft-clip the peaks.
    rms = np.sqrt(np.mean(outL ** 2 + outR ** 2) / 2)
    g = 0.16 / max(rms, 1e-6)
    outL = np.tanh(outL * g * 1.1) / 1.1
    outR = np.tanh(outR * g * 1.1) / 1.1
    return outL, outR


def write_ogg(L, R, path, quality=4):
    pcm = np.stack([L, R], axis=1)
    pcm = np.clip(pcm, -1, 1)
    data = (pcm * 32000).astype(np.int16).tobytes()
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        wav_path = tmp.name
    with wave.open(wav_path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis",
                    "-q:a", str(quality), path], check=True)
    os.remove(wav_path)


# --- Composition helpers ------------------------------------------------------------

class Song:
    def __init__(self, key, bpm, beats_per_bar, seed):
        self.key = key
        self.beat = 60.0 / bpm
        self.bpb = beats_per_bar
        self.rng = np.random.default_rng(seed)
        self.bar = 0  # current bar while writing
        self.events = []  # (kind, args)
        self.voicing = None

    def t(self, bar, beat=0.0):
        return (bar * self.bpb + beat) * self.beat

    def voice(self, chord, low=55, high=74):
        """Voice-led triad/7th: the inversion nearest the previous voicing."""
        best, bs = None, 1e9
        pcs = sorted(set(n % 12 for n in chord))
        cands = []
        for base in range(low, high - 6):
            v = []
            for pc in pcs:
                m = base + ((pc - base) % 12)
                v.append(m)
            v.sort()
            if v[-1] <= high:
                cands.append(v)
        for v in cands:
            s = 0 if self.voicing is None else sum(min(abs(a - b) for b in self.voicing) for a in v)
            s += abs(np.mean(v) - (low + high) / 2) * 0.15
            if s < bs:
                best, bs = v, s
        self.voicing = best
        return best


def make_motif(song, n_beats, rng, density=0.6, start_deg=4):
    """A short rhythmic-melodic cell: list of (beat_offset, dur, degree_step)."""
    cells = []
    b = 0.0
    deg = 0
    patterns_3 = [[1, 1, 1], [1.5, .5, 1], [2, 1], [1, .5, .5, 1], [.5, .5, 1, 1]]
    patterns_4 = [[1, 1, 1, 1], [1.5, .5, 1, 1], [2, 1, 1], [1, .5, .5, 2], [.5, .5, 1, 2], [1, 1, 2]]
    pats = patterns_3 if song.bpb == 3 else patterns_4
    if song.bpb == 6:
        pats = [[1.5, 1.5, 1.5, 1.5], [1, .5, 1, .5, 1.5, 1.5], [1.5, 1, .5, 3], [1, .5, 1, .5, 1, .5, 1, .5]]
    while b < n_beats - 1e-6:
        pat = pats[rng.integers(len(pats))]
        for d in pat:
            if b >= n_beats - 1e-6:
                break
            d = min(d, n_beats - b)
            step = int(rng.choice([-2, -1, -1, 1, 1, 2, 0, 3, -3], p=[.1, .2, .1, .2, .15, .1, .05, .05, .05]))
            deg += step
            deg = max(-3, min(6, deg))
            cells.append((b, d, deg))
            b += d
    return cells


def realise_melody(song, motif, bar0, bars, chords, transpose=0, center=None, rng=None, tail=True):
    """Fits a motif over chords: strong-beat notes snap to chord tones."""
    key = song.key
    notes = []
    center = center if center is not None else key.root + 12
    total = bars * song.bpb
    span = motif[-1][0] + motif[-1][1]
    reps = int(np.ceil(total / span))
    base_deg = key.nearest_degree(center) + transpose
    for r in range(reps):
        for (b, d, deg) in motif:
            beat = r * span + b
            if beat >= total - 1e-6:
                break
            bar = bar0 + int(beat // song.bpb)
            chord = chords[(bar - bar0) % len(chords)]
            m = key.degree(base_deg + deg + (r % 2) * (1 if r > 0 else 0))
            strong = abs(beat % song.bpb) < 1e-6 or (song.bpb == 4 and abs(beat % 4 - 2) < 1e-6) \
                or (song.bpb == 6 and abs(beat % 6 - 3) < 1e-6)
            if strong:
                pcs = [c % 12 for c in chord]
                cands = [m + k for k in range(-4, 5) if (m + k) % 12 in pcs]
                m = min(cands, key=lambda x: abs(x - m)) if cands else m
            notes.append([bar0 * song.bpb + beat, d, m])
    if tail and notes:
        # Phrase end: hold a chord tone through the last bar.
        last_chord = chords[(bars - 1) % len(chords)]
        end_beat = (bar0 + bars) * song.bpb
        while notes and notes[-1][0] >= end_beat - song.bpb:
            notes.pop()
        m = notes[-1][2] if notes else center
        pcs = [c % 12 for c in last_chord]
        cands = [m + k for k in range(-5, 6) if (m + k) % 12 in pcs]
        m = min(cands, key=lambda x: abs(x - m)) if cands else m
        notes.append([end_beat - song.bpb, song.bpb * 0.95, m])
    return notes


def prog(key, degs, sevenths=()):
    return [key.chord(d, i in sevenths) for i, d in enumerate(degs)]


# --- The pieces -------------------------------------------------------------------

def track_morning():
    """'Verdant Morning': a 3/4 folk waltz in D. Guitar, harp, flute, strings."""
    key = Key(62, "major")
    s = Song(key, 96, 3, 11)
    A = prog(key, [0, 4, 5, 3, 0, 4, 3, 4])          # I V vi IV I V IV V
    B = prog(key, [5, 3, 0, 4, 5, 1, 4, 4], (7,))     # vi IV I V vi ii V V7
    form = [("intro", A[:4], 1), ("A", A, 2), ("B", B, 2), ("A", A, 2), ("bridge", B[:4], 1), ("A", A, 2), ("coda", A[:4], 1)]
    bars = sum(len(c) * r for _, c, r in form)
    mix = Mix(s.t(bars) + 2)
    rng = s.rng
    motif_a = make_motif(s, 6, rng)
    motif_b = make_motif(s, 6, rng)
    bar = 0
    for name, chords, reps in form:
        for r in range(reps):
            for k, ch in enumerate(chords):
                t0 = s.t(bar)
                root = ch[0] - 24
                # Waltz guitar: bass on 1, chord on 2 and 3.
                v = s.voice(ch, 57, 72)
                mix.note("guitar", t0, root, s.beat * 1.2, 0.36, -0.3)
                for b in (1, 2):
                    for j, n in enumerate(v):
                        mix.note("guitar", s.t(bar, b) + j * 0.012, n, s.beat * 0.8, 0.22, -0.2)
                if name in ("A", "bridge", "coda") or (name == "B" and r == 1):
                    # Harp arpeggio up and down the chord in eighths.
                    arp = [v[0], v[1], v[2], v[0] + 12, v[2], v[1]]
                    for j, n in enumerate(arp):
                        mix.note("harp", s.t(bar, j * 0.5), n + 12, s.beat * 0.9, 0.18 if name != "coda" else 0.12, 0.35)
                if name not in ("intro",):
                    mix.note("strings", t0, root + 12, s.beat * 3, 0.16 if name != "B" else 0.24, 0.1)
                    for n in v:
                        mix.note("strings", t0, n, s.beat * 3, 0.07 if name != "B" else 0.11, 0.0)
                bar += 1
            # Melody for this pass.
            b0 = bar - len(chords)
            if name == "A":
                mel = realise_melody(s, motif_a, b0, len(chords), chords, transpose=0 if r == 0 else 2,
                                     center=key.root + 12, rng=rng)
                for beat, d, m in mel:
                    mix.note("flute", beat * s.beat, m, d * s.beat * 0.95, 0.32, 0.15)
            elif name == "B":
                mel = realise_melody(s, motif_b, b0, len(chords), chords, transpose=-1 if r == 0 else 1,
                                     center=key.root + 7, rng=rng)
                inst = "fiddle" if r == 0 else "flute"
                for beat, d, m in mel:
                    mix.note(inst, beat * s.beat, m, d * s.beat * 0.95, 0.34 if inst == "fiddle" else 0.3, -0.15)
            elif name == "bridge":
                mel = realise_melody(s, motif_a, b0, len(chords), chords, transpose=4, center=key.root + 12, rng=rng)
                for beat, d, m in mel:
                    mix.note("strings", beat * s.beat, m, d * s.beat, 0.22, 0.0)
    return finish(mix, wet=0.26, name="morning")


def track_road():
    """'The Long Road': a 6/8 jig in G. Fiddle lead, guitar, frame drum, bass."""
    key = Key(55, "mixo")
    s = Song(key, 116, 6, 23)  # 6 eighth-notes per bar, beat = eighth
    s.beat = 60.0 / 116 / 2 * 1.0
    A = prog(key, [0, 0, 6, 6, 0, 3, 6, 0])           # G G F F G C F G
    B = prog(key, [3, 0, 6, 4, 3, 0, 4, 4])           # C G F D C G D D
    form = [("intro", A[:4], 1), ("A", A, 2), ("B", B, 2), ("drums", A[:4], 1), ("A", A, 2), ("B", B, 1), ("A", A, 1)]
    bars = sum(len(c) * r for _, c, r in form)
    mix = Mix(s.t(bars) + 2)
    rng = s.rng
    motif_a = make_motif(s, 12, rng)
    motif_b = make_motif(s, 12, rng)
    bar = 0
    for name, chords, reps in form:
        for r in range(reps):
            for ch in chords:
                v = s.voice(ch, 55, 70)
                root = ch[0] - 24
                # Drum: dotted-quarter pulse with a skip.
                if name != "intro" or True:
                    for b, vel, low in ((0, 0.9, True), (2, 0.35, False), (3, 0.6, True), (5, 0.35, False)):
                        mix.add(frame_drum(vel, low), s.t(bar, b), 0.0, 0.55 if name != "intro" else 0.35)
                if name != "drums":
                    # Guitar strums on 1 and 4, bass on 1 and 4.
                    for b in (0, 3):
                        for j, n in enumerate(v):
                            mix.note("guitar", s.t(bar, b) + j * 0.01, n, s.beat * 2.5, 0.25, -0.25)
                        mix.note("pizz", s.t(bar, b), root + (0 if b == 0 else 7), s.beat * 2, 0.5, 0.0)
                    if name in ("A", "B") and r == 1:
                        for b in range(6):
                            mix.add(shaker(0.6 if b % 3 == 0 else 0.35), s.t(bar, b), 0.4)
                else:
                    mix.note("strings", s.t(bar), root + 12, s.beat * 6, 0.15)
                bar += 1
            b0 = bar - len(chords)
            if name in ("A", "B"):
                mel = realise_melody(s, motif_a if name == "A" else motif_b, b0, len(chords), chords,
                                     transpose=0 if r == 0 else 2, center=key.root + (12 if name == "A" else 16), rng=rng)
                for beat, d, m in mel:
                    mix.note("fiddle", beat * s.beat, m, d * s.beat * 0.9, 0.36, 0.2)
                if r == 1:
                    for beat, d, m in mel:
                        mix.note("flute", beat * s.beat, m + 12, d * s.beat * 0.9, 0.14, -0.3)
                mix.note("strings", s.t(b0), chords[0][0] - 12, s.beat * 6 * len(chords), 0.08)
    return finish(mix, wet=0.2, name="road")


def track_campfire():
    """'Campfire Under the Pines': slow A dorian. Harp, low strings, flute, horn."""
    key = Key(57, "dorian")
    s = Song(key, 72, 4, 37)
    A = prog(key, [0, 3, 0, 6, 0, 3, 4, 0], (1,))     # i IV i VII i IV v i
    B = prog(key, [2, 6, 3, 0, 5, 3, 6, 6])           # III VII IV i VI IV VII VII
    form = [("intro", A[:4], 1), ("A", A, 2), ("B", B, 1), ("A", A, 1), ("B", B, 1), ("coda", A[:4], 1)]
    bars = sum(len(c) * r for _, c, r in form)
    mix = Mix(s.t(bars) + 3)
    rng = s.rng
    motif = make_motif(s, 8, rng)
    motif2 = make_motif(s, 8, rng)
    bar = 0
    for name, chords, reps in form:
        for r in range(reps):
            for ch in chords:
                v = s.voice(ch, 52, 69)
                root = ch[0] - 24
                arp = [v[0], v[1], v[2], v[1] + 12 if len(v) > 1 else v[0] + 12, v[2], v[1], v[0] + 12, v[2]]
                for j, n in enumerate(arp):
                    mix.note("harp", s.t(bar, j * 0.5), n, s.beat * 1.5, 0.2, -0.35 + 0.1 * (j % 3))
                mix.note("strings", s.t(bar), root + 12, s.beat * 4, 0.2, 0.0)
                if name != "intro":
                    for n in v:
                        mix.note("strings", s.t(bar), n - 12 if n > 60 else n, s.beat * 4, 0.06, 0.1)
                if name == "B":
                    for b in range(8):
                        mix.add(shaker(0.4 if b % 2 == 0 else 0.25), s.t(bar, b * 0.5), 0.5)
                bar += 1
            b0 = bar - len(chords)
            if name == "A":
                mel = realise_melody(s, motif, b0, len(chords), chords, transpose=0 if r == 0 else -2,
                                     center=key.root + 12, rng=rng)
                for beat, d, m in mel:
                    mix.note("flute", beat * s.beat, m, d * s.beat * 0.98, 0.3, 0.2)
            elif name == "B":
                mel = realise_melody(s, motif2, b0, len(chords), chords, center=key.root + 7, rng=rng)
                for beat, d, m in mel:
                    mix.note("horn", beat * s.beat, m - 12, d * s.beat * 0.98, 0.3, -0.1)
    return finish(mix, wet=0.32, name="campfire")


def _march_bar(mix, s, bar, root, intensity, fill=False):
    """Snare march, kick and timpani for one 4/4 bar."""
    for b in range(4):
        mix.add(kick(0.7 if b in (0, 2) else 0.0), s.t(bar, b), 0.0, 0.6)
    pattern = [0, 1.5, 2, 2.25, 2.5, 3] if not fill else [0, .5, 1, 1.5, 2, 2.25, 2.5, 2.75, 3, 3.25, 3.5, 3.75]
    for b in pattern:
        acc = 1.0 if b in (1, 3) else 0.55
        mix.add(snare(acc * intensity, short=b % 1 != 0), s.t(bar, b), 0.15, 0.55)
    mix.add(timpani(hz(root), 0.8 * intensity), s.t(bar, 0), -0.1)
    if fill:
        for b in (3, 3.5):
            mix.add(timpani(hz(root + 7), 0.7), s.t(bar, b), -0.1)


def track_muskets():
    """'Muskets at Dawn' (battle loop): D minor march. Snare, timpani, strings, horns, fife."""
    key = Key(50, "harm")
    s = Song(key, 132, 4, 51)
    A = prog(key, [0, 0, 5, 4, 0, 3, 4, 4], (7,))     # i i VI V i iv V V7
    B = prog(key, [3, 0, 5, 2, 3, 0, 4, 4])
    form = [("A", A, 2), ("B", B, 2), ("A", A, 1), ("break", A[:4], 1), ("A", A, 1)]
    bars = sum(len(c) * r for _, c, r in form)
    mix = Mix(s.t(bars))
    rng = s.rng
    motif = make_motif(s, 8, rng)
    motif_b = make_motif(s, 8, rng)
    bar = 0
    for name, chords, reps in form:
        for r in range(reps):
            for k, ch in enumerate(chords):
                root = ch[0] - 12
                v = s.voice(ch, 50, 67)
                inten = 0.7 if name == "break" else 1.0
                _march_bar(mix, s, bar, root - 12, inten, fill=(k == len(chords) - 1))
                if name != "break":
                    # Driving low strings in eighths.
                    for b in range(8):
                        n = root - 12 if b % 4 != 3 else root - 5
                        mix.add(pizz(hz(n), s.beat * 0.45, 0.55), s.t(bar, b * 0.5), -0.2)
                        mix.add(strings(hz(n + 12), s.beat * 0.4, 0.12, 1.4), s.t(bar, b * 0.5), 0.2)
                    for n in v:
                        mix.note("strings", s.t(bar), n, s.beat * 4, 0.09, 0.0)
                bar += 1
            b0 = bar - len(chords)
            if name == "A":
                mel = realise_melody(s, motif, b0, len(chords), chords, transpose=0 if r == 0 else 2,
                                     center=key.root + 12, rng=rng)
                for beat, d, m in mel:
                    mix.note("horn", beat * s.beat, m, d * s.beat * 0.9, 0.42, -0.15)
                    if r == 1:
                        mix.note("flute", beat * s.beat, m + 12, d * s.beat * 0.85, 0.16, 0.35)
            elif name == "B":
                mel = realise_melody(s, motif_b, b0, len(chords), chords, center=key.root + 19, rng=rng)
                for beat, d, m in mel:
                    mix.note("flute", beat * s.beat, m, d * s.beat * 0.85, 0.3, 0.3)
                    mix.note("strings", beat * s.beat, m - 12, d * s.beat, 0.16, -0.2)
    return finish(mix, wet=0.18, loop=True, name="muskets")


def track_charge():
    """'The Charge' (battle loop): galloping 6/8 in E minor. Timpani, strings, horn calls."""
    key = Key(52, "harm")
    s = Song(key, 150, 6, 67)
    s.beat = 60.0 / 150 / 2
    A = prog(key, [0, 0, 5, 4, 0, 5, 3, 4])
    B = prog(key, [5, 3, 0, 4, 5, 3, 4, 4])
    form = [("A", A, 2), ("B", B, 2), ("A", A, 1), ("B", B, 1)]
    bars = sum(len(c) * r for _, c, r in form)
    mix = Mix(s.t(bars))
    rng = s.rng
    motif = make_motif(s, 12, rng)
    bar = 0
    for name, chords, reps in form:
        for r in range(reps):
            for k, ch in enumerate(chords):
                root = ch[0] - 12
                v = s.voice(ch, 52, 69)
                # Gallop: long-short-short in each half bar.
                for half in (0, 3):
                    for b, vel in ((0, 1.0), (2, 0.55)):
                        mix.add(timpani(hz(root - 12), 0.55 * vel), s.t(bar, half + b), -0.1, 0.8)
                    for b in (0, 1, 2):
                        mix.add(pizz(hz(root - (0 if b == 0 else 12)), s.beat * 0.8, 0.5), s.t(bar, half + b), 0.1)
                        mix.add(snare(0.35 if b else 0.6, short=True), s.t(bar, half + b), 0.25, 0.6)
                for n in v:
                    mix.note("strings", s.t(bar), n, s.beat * 6, 0.1 if name == "A" else 0.14, 0.0)
                bar += 1
            b0 = bar - len(chords)
            mel = realise_melody(s, motif, b0, len(chords), chords, transpose=0 if name == "A" else 3,
                                 center=key.root + 12, rng=rng)
            for beat, d, m in mel:
                mix.note("horn", beat * s.beat, m, d * s.beat * 0.9, 0.45, -0.1)
                if name == "B":
                    mix.note("fiddle", beat * s.beat, m + 12, d * s.beat * 0.9, 0.22, 0.3)
    return finish(mix, wet=0.18, loop=True, name="charge")


def track_title():
    """'Verdant' (title): broad theme in C. Horn and strings, harp, timpani swells."""
    key = Key(60, "major")
    s = Song(key, 76, 4, 89)
    A = prog(key, [0, 5, 3, 4, 0, 5, 1, 4], (7,))
    B = prog(key, [3, 4, 2, 5, 3, 0, 1, 4], (7,))
    form = [("intro", A[:4], 1), ("A", A, 1), ("B", B, 1), ("A2", A, 1), ("coda", [A[0], A[3], A[4], A[0]], 1)]
    bars = sum(len(c) * r for _, c, r in form)
    mix = Mix(s.t(bars) + 4)
    rng = s.rng
    motif = make_motif(s, 8, rng)
    bar = 0
    for name, chords, reps in form:
        for ch in chords:
            v = s.voice(ch, 52, 72)
            root = ch[0] - 24
            mix.note("strings", s.t(bar), root + 12, s.beat * 4, 0.24, 0.0)
            for n in v:
                mix.note("strings", s.t(bar), n, s.beat * 4, 0.1 if name != "A2" else 0.14, 0.0)
            for j, n in enumerate([v[0], v[1], v[2], v[1] + 12 if len(v) > 1 else v[0]]):
                mix.note("harp", s.t(bar, j), n + 12, s.beat * 2, 0.15, 0.4)
            if name in ("A2", "coda"):
                mix.add(timpani(hz(root), 0.4), s.t(bar), -0.1)
            bar += 1
        b0 = bar - len(chords)
        if name in ("A", "A2"):
            mel = realise_melody(s, motif, b0, len(chords), chords, center=key.root + 7, rng=rng)
            for beat, d, m in mel:
                mix.note("horn", beat * s.beat, m, d * s.beat, 0.4, -0.15)
                if name == "A2":
                    mix.note("strings", beat * s.beat, m + 12, d * s.beat, 0.18, 0.2)
        elif name == "B":
            mel = realise_melody(s, motif, b0, len(chords), chords, transpose=2, center=key.root + 14, rng=rng)
            for beat, d, m in mel:
                mix.note("flute", beat * s.beat, m, d * s.beat, 0.3, 0.25)
    return finish(mix, wet=0.3, name="title")


TRACKS = {
    "morning": track_morning,
    "road": track_road,
    "campfire": track_campfire,
    "muskets": track_muskets,
    "charge": track_charge,
    "title": track_title,
}


def main():
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or list(TRACKS)
    for n in names:
        L, R = TRACKS[n]()
        path = os.path.join(OUT, n + ".ogg")
        write_ogg(L, R, path)
        print("%-9s %5.1f s  %4d KB" % (n, L.size / SR, os.path.getsize(path) // 1024))


if __name__ == "__main__":
    main()
