#!/usr/bin/env python3
"""Synthesizes every sound in yamanoze-line from scratch (no samples, no licenses needed).

Usage:  python3 tools/gen_audio.py  [output_dir]   (default: assets/audio)
Needs:  numpy, scipy; ffmpeg (for .ogg loops)
All output is original work released with the project.
"""
import os
import subprocess
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
rng = np.random.default_rng(1234)
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)


def t_axis(sec):
    return np.arange(int(SR * sec)) / SR


def env_adsr(n, a=0.01, d=0.1, s=0.6, r=0.2):
    a_n, d_n, r_n = int(a * SR), int(d * SR), int(r * SR)
    s_n = max(n - a_n - d_n - r_n, 0)
    e = np.concatenate([
        np.linspace(0, 1, a_n, endpoint=False),
        np.linspace(1, s, d_n, endpoint=False),
        np.full(s_n, s),
        np.linspace(s, 0, r_n),
    ])
    return np.pad(e, (0, max(0, n - len(e))))[:n]


def exp_env(n, tau):
    return np.exp(-np.arange(n) / (SR * tau))


def lp(x, f, order=2):
    b, a = butter(order, f / (SR / 2), btype="low")
    return lfilter(b, a, x)


def hp(x, f, order=2):
    b, a = butter(order, f / (SR / 2), btype="high")
    return lfilter(b, a, x)


def bp(x, lo, hi, order=2):
    b, a = butter(order, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def bell(freq, sec, partials=((1, 1.0), (2.76, 0.35), (5.4, 0.15)), tau=0.5):
    t = t_axis(sec)
    x = sum(a * np.sin(2 * np.pi * freq * m * t) * exp_env(len(t), tau / m ** 0.5) for m, a in partials)
    return x * env_adsr(len(t), 0.003, 0.05, 1.0, 0.05)


def note(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def norm(x, peak=0.85):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def save_wav(name, x, peak=0.85):
    wavfile.write(os.path.join(OUT, name), SR, (norm(x, peak) * 32767).astype(np.int16))


def save_ogg(name, x, peak=0.8):
    tmp = os.path.join(OUT, "_tmp.wav")
    wavfile.write(tmp, SR, (norm(x, peak) * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4",
                    os.path.join(OUT, name)], check=True)
    os.remove(tmp)


def seq(notes, bpm, maker):
    """notes: list of (midi or None, beats)."""
    beat = 60.0 / bpm
    total = sum(b for _, b in notes) * beat
    out = np.zeros(int(SR * (total + 1.5)))
    pos = 0.0
    for m, b in notes:
        if m is not None:
            s = maker(note(m), b * beat)
            i = int(pos * SR)
            out[i:i + len(s)] += s[: len(out) - i]
        pos += b * beat
    return out


# ------------------------------------------------------------------ SFX

def click():
    n = int(0.05 * SR)
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * 1800 * t) * exp_env(n, 0.008) + 0.3 * rng.standard_normal(n) * exp_env(n, 0.003)


def joint():
    """'katan-koton': two metallic thumps of a wheel over a rail joint."""
    out = np.zeros(int(0.5 * SR))
    for offset, gain in ((0.0, 1.0), (0.16, 0.8)):
        n = int(0.18 * SR)
        noise = rng.standard_normal(n)
        thump = lp(noise, 300) * exp_env(n, 0.03) * 3
        t = np.arange(n) / SR
        ring = (np.sin(2 * np.pi * 420 * t) + 0.5 * np.sin(2 * np.pi * 1130 * t)) * exp_env(n, 0.04) * 0.25
        i = int(offset * SR)
        out[i:i + n] += gain * (thump + ring)
    return out


def door():
    """pneumatic door: short hiss + soft clunk."""
    n = int(0.45 * SR)
    hiss = bp(rng.standard_normal(n), 2500, 7000) * env_adsr(n, 0.02, 0.1, 0.5, 0.2) * 0.5
    m = int(0.15 * SR)
    clunk = lp(rng.standard_normal(m), 200) * exp_env(m, 0.03) * 4
    out = hiss.copy()
    out[int(0.25 * SR):int(0.25 * SR) + m] += clunk
    return out


def chime():
    """original station-arrival chime (own melody)."""
    melody = [(76, 0.5), (79, 0.5), (84, 0.5), (83, 0.5), (79, 0.5), (81, 1.0), (None, 0.25)]
    return seq(melody, 132, lambda f, d: bell(f, d + 0.6, tau=0.35))


def depart():
    """original departure jingle."""
    melody = [(72, 0.25), (76, 0.25), (79, 0.25), (84, 0.75)]
    return seq(melody, 150, lambda f, d: bell(f, d + 0.5, tau=0.3))


def star():
    n = int(0.5 * SR)
    t = np.arange(n) / SR
    f = 880 + 900 * t
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * exp_env(n, 0.15) + 0.5 * bell(1760, 0.5, tau=0.2)


def clear():
    melody = [(72, 0.25), (76, 0.25), (79, 0.25), (84, 0.25), (79, 0.25), (84, 1.0)]
    return seq(melody, 160, lambda f, d: bell(f, d + 0.4, tau=0.3) + 0.3 * bell(f * 2, d + 0.4, tau=0.2))


def fall():
    n = int(0.9 * SR)
    t = np.arange(n) / SR
    f = 600 * np.exp(-3 * t) + 80
    slide = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_adsr(n, 0.01, 0.2, 0.6, 0.3) * 0.6
    m = int(0.3 * SR)
    thud = lp(rng.standard_normal(m), 150) * exp_env(m, 0.06) * 5
    slide[int(0.45 * SR):int(0.45 * SR) + m] += thud
    return slide


def heartbeat():
    out = np.zeros(int(0.6 * SR))
    for off, g in ((0.0, 1.0), (0.18, 0.7)):
        n = int(0.15 * SR)
        t = np.arange(n) / SR
        b = np.sin(2 * np.pi * 55 * t) * exp_env(n, 0.04) * g
        i = int(off * SR)
        out[i:i + n] += b
    return out


def whoosh():
    n = int(2.0 * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    env = np.exp(-((t - 0.9) ** 2) / 0.12)
    x = bp(noise, 300, 2500) * env
    # passing train rumble
    x += lp(rng.standard_normal(n), 120) * env * 2
    return x


def bump():
    n = int(0.25 * SR)
    return lp(rng.standard_normal(n), 250) * exp_env(n, 0.05) * 3 + 0.2 * bp(rng.standard_normal(n), 800, 2000) * exp_env(n, 0.02)


def warning():
    out = np.zeros(int(0.5 * SR))
    for off in (0.0, 0.2):
        n = int(0.12 * SR)
        t = np.arange(n) / SR
        tone = np.sign(np.sin(2 * np.pi * 988 * t)) * 0.3 * env_adsr(n, 0.005, 0.02, 0.8, 0.03)
        i = int(off * SR)
        out[i:i + n] += lp(tone, 3000)
    return out


# ------------------------------------------------------------------ loops

def train_loop(sec=8.0):
    """motor hum + wind, seamless loop (crossfaded)."""
    total = sec + 1.0
    n = int(total * SR)
    t = np.arange(n) / SR
    hum = (0.5 * np.sin(2 * np.pi * 92 * t) + 0.25 * np.sin(2 * np.pi * 184 * t + 1) +
           0.12 * np.sin(2 * np.pi * 276 * t)) * (0.8 + 0.2 * np.sin(2 * np.pi * 0.5 * t))
    wind = lp(rng.standard_normal(n), 500) * 1.5
    rumble = lp(rng.standard_normal(n), 90) * 3
    x = 0.25 * hum + wind + rumble
    loop_n = int(sec * SR)
    fade_n = n - loop_n
    out = x[:loop_n].copy()
    fade = np.linspace(0, 1, fade_n)
    out[:fade_n] = x[:fade_n] * fade + x[loop_n:] * (1 - fade)
    return out


def bgm_menu():
    """original calm city-pop-ish loop, 8 bars at 96 bpm."""
    bpm = 96
    beat = 60 / bpm
    bars = 8
    total = bars * 4 * beat
    n = int(total * SR)
    out = np.zeros(n + SR * 2)
    chords = [[60, 64, 67, 71], [57, 60, 64, 67], [62, 65, 69, 72], [55, 59, 62, 65]] * 2  # Cmaj7 Am7 Dm7 G7

    def pad(f, d):
        t = t_axis(d)
        x = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * 2 * f * t)
        return lp(x, 1500) * env_adsr(len(t), 0.2, 0.3, 0.6, 0.6) * 0.18

    def pluck(f, d):
        t = t_axis(d)
        return (np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * 3 * f * t)) * exp_env(len(t), 0.25) * 0.3

    for bar, ch in enumerate(chords):
        start = int(bar * 4 * beat * SR)
        for m in ch:
            s = pad(note(m), 4 * beat)
            out[start:start + len(s)] += s
        bass = pluck(note(ch[0] - 24), 1.8 * beat) * 1.6
        for b in (0, 2):
            i = start + int(b * beat * SR)
            out[i:i + len(bass)] += bass
    melody = [76, 79, 81, 79, 76, 74, 72, 74, 72, 69, 72, 74, 76, 74, 71, 67,
              76, 79, 81, 83, 84, 83, 81, 79, 77, 76, 74, 72, 74, 71, 72, None]
    for i, m in enumerate(melody):
        if m is None:
            continue
        s = pluck(note(m), beat * 1.5) * 0.9 + 0.06 * bell(note(m) * 2, beat * 1.5, tau=0.2)
        p = int(i * beat * SR)
        out[p:p + len(s)] += s
    # seamless: fold the tail into the start
    tail = out[n:]
    out = out[:n]
    out[:len(tail)] += tail
    return out


# ------------------------------------------------------------------ Kakekomi!

def step():
    """soft shoe step on station tiles."""
    n = int(0.12 * SR)
    thump = lp(rng.standard_normal(n), 400) * exp_env(n, 0.018) * 3
    scuff = bp(rng.standard_normal(n), 1500, 5000) * exp_env(n, 0.01) * 0.4
    return thump + scuff


def hop():
    n = int(0.18 * SR)
    t = np.arange(n) / SR
    f = 380 + 900 * t / t[-1]
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env_adsr(n, 0.005, 0.05, 0.6, 0.08) * 0.6


def ic_ok():
    """'pi': the IC card reader accepts."""
    n = int(0.11 * SR)
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * 2350 * t) * env_adsr(n, 0.003, 0.02, 0.9, 0.02)


def ic_error():
    """'pin-pon pin-pon': the gate closes (original tones)."""
    out = np.zeros(int(1.0 * SR))
    for i, (f, off) in enumerate(((1318.5, 0.0), (1046.5, 0.2), (1318.5, 0.45), (1046.5, 0.65))):
        b = bell(f, 0.3, partials=((1, 1.0), (2.0, 0.2)), tau=0.25)
        k = int(off * SR)
        out[k:k + len(b)] += b[: len(out) - k]
    return out


def door_close():
    """door chime (own two-tone pattern) + soft hiss."""
    out = np.zeros(int(1.6 * SR))
    for f, off in ((784.0, 0.0), (659.3, 0.28), (784.0, 0.56), (659.3, 0.84)):
        b = bell(f, 0.45, tau=0.2)
        k = int(off * SR)
        out[k:k + len(b)] += 0.7 * b[: len(out) - k]
    n = int(0.6 * SR)
    hiss = bp(rng.standard_normal(n), 2500, 7000) * env_adsr(n, 0.05, 0.1, 0.5, 0.3) * 0.25
    out[int(1.0 * SR):int(1.0 * SR) + n] += hiss
    return out


def melody_depart():
    """original departure melody: bright 4 bars at 120 bpm (8 s), loops seamlessly."""
    bpm = 120
    beat = 60 / bpm
    total = 16 * beat
    n = int(total * SR)
    out = np.zeros(n + SR * 2)
    mel = [(72, .5), (76, .5), (79, .5), (84, .5), (83, .5), (79, .5), (76, .5), (79, .5),
           (81, .5), (77, .5), (74, .5), (77, .5), (79, 1.0), (None, 1.0),
           (72, .5), (76, .5), (79, .5), (84, .5), (86, .5), (84, .5), (81, .5), (79, .5),
           (77, .5), (76, .5), (74, .5), (71, .5), (72, 1.5), (None, .5)]

    def voice(f, d):
        return bell(f, d + 0.3, partials=((1, 1.0), (2, 0.4), (3, 0.15), (4.2, 0.06)), tau=0.35) + \
            0.25 * np.sin(2 * np.pi * f * t_axis(d + 0.3)) * env_adsr(int((d + 0.3) * SR), 0.01, 0.1, 0.5, 0.2)

    pos = 0.0
    for m, b in mel:
        if m is not None:
            x = voice(note(m), b * beat)
            k = int(pos * SR)
            out[k:k + len(x)] += x
        pos += b * beat
    # light chords underneath
    for bar, ch in enumerate([[60, 64, 67], [65, 69, 72], [60, 64, 67], [67, 71, 74]]):
        k = int(bar * 4 * beat * SR)
        for c in ch:
            t = t_axis(4 * beat)
            x = (np.sin(2 * np.pi * note(c) * t) + 0.3 * np.sin(4 * np.pi * note(c) * t)) * \
                env_adsr(len(t), 0.05, 0.4, 0.4, 0.4) * 0.12
            out[k:k + len(x)] += x
        for b in range(4):
            x = step() * 0.15 if b % 2 else lp(rng.standard_normal(int(0.08 * SR)), 200) * exp_env(int(0.08 * SR), 0.02) * 0.6
            kk = k + int(b * beat * SR)
            out[kk:kk + len(x)] += x
    tail = out[n:]
    out = out[:n]
    out[:len(tail)] += tail
    return out


def _seamless(x, loop_sec):
    loop_n = int(loop_sec * SR)
    fade_n = len(x) - loop_n
    out = x[:loop_n].copy()
    fade = np.linspace(0, 1, fade_n)
    out[:fade_n] = x[:fade_n] * fade + x[loop_n:] * (1 - fade)
    return out


def station_loop(sec=10.0):
    """crowd murmur + footsteps + a far, wordless PA hum."""
    n = int((sec + 1.0) * SR)
    t = np.arange(n) / SR
    murmur = bp(rng.standard_normal(n), 250, 1800) * (0.6 + 0.4 * lp(np.abs(rng.standard_normal(n)), 3) * 4)
    x = murmur * 0.8 + lp(rng.standard_normal(n), 120) * 1.5
    for _ in range(int(sec * 5)):
        k = rng.integers(0, n - SR // 4)
        s = step() * rng.uniform(0.05, 0.2)
        x[k:k + len(s)] += s
    pa = np.sin(2 * np.pi * 220 * t) * 0.03 * (np.sin(2 * np.pi * 0.21 * t) > 0.6)
    x += lp(pa, 600)
    return _seamless(x, sec)


def rain_loop(sec=8.0):
    n = int((sec + 1.0) * SR)
    x = hp(rng.standard_normal(n), 800) * 0.5 + bp(rng.standard_normal(n), 200, 900) * 0.6
    drops = np.zeros(n)
    for _ in range(int(sec * 60)):
        k = rng.integers(0, n - 2000)
        m = 600
        drops[k:k + m] += bp(rng.standard_normal(m), 2000, 6000) * exp_env(m, 0.003) * rng.uniform(0.2, 0.8)
    return _seamless(x + drops, sec)


# ------------------------------------------------------------------ Seat Hunter!

def sit():
    """soft cushion thump + a little relieved rising tone ('fuu')."""
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    thump = lp(rng.standard_normal(n), 180) * exp_env(n, 0.05) * 2.5
    f = 520 + 260 * t / t[-1]
    sigh = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_adsr(n, 0.06, 0.1, 0.5, 0.2) * 0.35
    return thump + sigh


def seat_lost():
    """short falling two-note sting."""
    return seq([(67, 0.5), (62, 1.0)], 200, lambda f, d: np.sign(np.sin(2 * np.pi * f * t_axis(d + 0.1))) * 0.25
               * env_adsr(int(SR * (d + 0.1)), 0.005, 0.05, 0.6, 0.08))


def fooled():
    """little 'boing'."""
    n = int(0.4 * SR)
    t = np.arange(n) / SR
    f = 300 + 120 * np.sin(2 * np.pi * 9 * t) * np.exp(-5 * t)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * exp_env(n, 0.15)


def kind():
    """warm three-note chime for どうぞ / ありがとう."""
    return seq([(76, 0.5), (79, 0.5), (84, 1.0)], 180, lambda f, d: bell(f, d + 0.6, tau=0.45) + 0.4 * bell(f / 2, d + 0.6, tau=0.5))


def seat_hunter():
    save_wav("sit.wav", sit(), 0.6)
    save_wav("seat_lost.wav", seat_lost(), 0.45)
    save_wav("fooled.wav", fooled(), 0.5)
    save_wav("kind.wav", kind(), 0.55)


def snap():
    """tiny wooden 'tick' when the route snaps to the next station."""
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    tone = np.sin(2 * np.pi * 1350 * t) * exp_env(n, 0.018)
    knock = bp(rng.standard_normal(n), 1800, 4200) * exp_env(n, 0.006) * 0.6
    return tone + knock


def stamp():
    """rubber stamp on paper (遅延証明書): thud + paper slap."""
    n = int(0.35 * SR)
    thud = lp(rng.standard_normal(n), 220) * exp_env(n, 0.04) * 3.0
    slap = bp(rng.standard_normal(n), 900, 5000) * exp_env(n, 0.012)
    return thud + slap


def paper():
    """soft paper rustle (announcement board flip)."""
    n = int(0.5 * SR)
    t = np.arange(n) / SR
    noise = bp(rng.standard_normal(n), 2500, 9000)
    flutter = 0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 11 * t))
    return noise * flutter * env_adsr(n, 0.03, 0.1, 0.6, 0.25) * 0.6


def norikae():
    save_wav("snap.wav", snap(), 0.4)
    save_wav("stamp.wav", stamp(), 0.8)
    save_wav("paper.wav", paper(), 0.4)


def main():
    save_wav("click.wav", click(), 0.5)
    save_wav("joint.wav", joint(), 0.8)
    save_wav("door.wav", door(), 0.5)
    save_wav("chime.wav", chime(), 0.6)
    save_wav("depart.wav", depart(), 0.6)
    save_wav("star.wav", star(), 0.55)
    save_wav("clear.wav", clear(), 0.6)
    save_wav("fall.wav", fall(), 0.8)
    save_wav("heartbeat.wav", heartbeat(), 0.9)
    save_wav("whoosh.wav", whoosh(), 0.8)
    save_wav("bump.wav", bump(), 0.8)
    save_wav("warning.wav", warning(), 0.5)
    save_ogg("train_loop.ogg", train_loop(), 0.6)
    save_ogg("bgm_menu.ogg", bgm_menu(), 0.7)
    save_wav("step.wav", step(), 0.6)
    save_wav("hop.wav", hop(), 0.5)
    save_wav("ic_ok.wav", ic_ok(), 0.5)
    save_wav("ic_error.wav", ic_error(), 0.55)
    save_wav("door_close.wav", door_close(), 0.6)
    save_ogg("melody_depart.ogg", melody_depart(), 0.7)
    save_ogg("station_loop.ogg", station_loop(), 0.5)
    save_ogg("rain_loop.ogg", rain_loop(), 0.55)
    seat_hunter()
    norikae()
    print("audio written to", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
