"""Synthesizes the game sound effects into assets/sounds/sfx_*.wav.

Pure Python (no dependencies): oscillators, noise, envelopes, filters and a
small echo, mixed to 44.1 kHz mono 16-bit. Run:  python3 tool/gen_sfx.py
"""
import math
import os
import random
import struct
import wave

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')
rnd = random.Random(1234)


# ── building blocks ──────────────────────────────────────────────────────

def silence(sec):
    return [0.0] * int(SR * sec)


def env_adsr(n, a=0.005, d=0.05, s=0.6, r=0.1):
    a_n, d_n, r_n = int(a * SR), int(d * SR), int(r * SR)
    s_n = max(0, n - a_n - d_n - r_n)
    out = []
    for i in range(n):
        if i < a_n:
            v = i / max(1, a_n)
        elif i < a_n + d_n:
            v = 1 - (1 - s) * (i - a_n) / max(1, d_n)
        elif i < a_n + d_n + s_n:
            v = s
        else:
            v = s * max(0.0, 1 - (i - a_n - d_n - s_n) / max(1, r_n))
        out.append(v)
    return out


def env_exp(n, decay):
    return [math.exp(-i / (decay * SR)) for i in range(n)]


def osc(freq_fn, sec, shape='sine', duty=0.5):
    """freq_fn: float or f(t) -> Hz."""
    n = int(SR * sec)
    phase = 0.0
    out = []
    for i in range(n):
        t = i / SR
        f = freq_fn(t) if callable(freq_fn) else freq_fn
        phase += f / SR
        p = phase % 1.0
        if shape == 'sine':
            v = math.sin(2 * math.pi * p)
        elif shape == 'square':
            v = 1.0 if p < duty else -1.0
        elif shape == 'saw':
            v = 2 * p - 1
        elif shape == 'tri':
            v = 4 * abs(p - 0.5) - 1
        else:
            raise ValueError(shape)
        out.append(v)
    return out


def noise(sec):
    return [rnd.uniform(-1, 1) for _ in range(int(SR * sec))]


def lowpass(sig, cutoff_fn):
    out, y = [], 0.0
    for i, x in enumerate(sig):
        c = cutoff_fn(i / SR) if callable(cutoff_fn) else cutoff_fn
        a = 1 - math.exp(-2 * math.pi * c / SR)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(sig, cutoff):
    lp = lowpass(sig, cutoff)
    return [x - l for x, l in zip(sig, lp)]


def mul(a, b):
    return [x * y for x, y in zip(a, b)]


def gain(sig, g):
    return [x * g for x in sig]


def mix(*tracks):
    """tracks: (signal, start_seconds) or signal."""
    norm = [(t, 0.0) if isinstance(t, list) else t for t in tracks]
    length = max(int(st * SR) + len(sig) for sig, st in norm)
    out = [0.0] * length
    for sig, st in norm:
        o = int(st * SR)
        for i, x in enumerate(sig):
            out[o + i] += x
    return out


def echo(sig, delay=0.11, fb=0.35, wet=0.35, tail=0.4):
    d = int(delay * SR)
    out = sig + [0.0] * int(tail * SR)
    buf = list(out)
    for i in range(d, len(buf)):
        buf[i] += buf[i - d] * fb
    return [o * (1 - wet) + b * wet for o, b in zip(out, buf)]


def softclip(sig, drive=1.0):
    return [math.tanh(x * drive) for x in sig]


def tone(freq, sec, shape='square', a=0.003, d=0.04, s=0.5, r=0.06, duty=0.5):
    sig = osc(freq, sec, shape, duty)
    return mul(sig, env_adsr(len(sig), a, d, s, r))


def note(n):
    """MIDI note -> Hz."""
    return 440.0 * 2 ** ((n - 69) / 12)


def write(name, sig, peak=0.85):
    m = max(1e-9, max(abs(x) for x in sig))
    scale = peak / m
    # Fade the last 5ms to avoid clicks.
    fade = int(0.005 * SR)
    for i in range(1, fade + 1):
        sig[-i] *= i / fade
    path = os.path.join(OUT, f'sfx_{name}.wav')
    with wave.open(path, 'w') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b''.join(
            struct.pack('<h', int(max(-1, min(1, x * scale)) * 32767)) for x in sig))
    print('wrote', os.path.basename(path), f'{len(sig) / SR:.2f}s')


# ── sounds ───────────────────────────────────────────────────────────────

def laser():
    sig = osc(lambda t: 1800 * math.exp(-t * 28) + 300, 0.11, 'square', 0.3)
    sig = mul(sig, env_exp(len(sig), 0.035))
    return lowpass(sig, 5000)


def explosion(sec=0.55, low=55):
    n = noise(sec)
    n = lowpass(n, lambda t: 3500 * math.exp(-t * 7) + 150)
    n = mul(n, env_exp(len(n), sec * 0.28))
    thump = osc(lambda t: low + 90 * math.exp(-t * 18), sec * 0.7, 'sine')
    thump = mul(thump, env_exp(len(thump), sec * 0.22))
    return softclip(mix(gain(n, 0.9), gain(thump, 1.1)), 1.6)


def hurt():
    sig = osc(lambda t: 420 * math.exp(-t * 6), 0.32, 'saw')
    sig = mul(sig, env_exp(len(sig), 0.12))
    crunch = mul(noise(0.32), env_exp(int(0.32 * SR), 0.05))
    return softclip(mix(lowpass(sig, 2200), gain(crunch, 0.6)), 2.0)


def powerup():
    parts = []
    for i, m in enumerate([60, 64, 67, 72, 76, 79, 84]):
        parts.append((tone(note(m), 0.07, 'square', s=0.6, r=0.03, duty=0.25), i * 0.045))
    return echo(mix(*parts), 0.09, 0.3, 0.3, 0.25)


def shield():
    ping = mix(tone(1320, 0.45, 'sine', d=0.2, s=0.2, r=0.2),
               gain(tone(1980, 0.35, 'sine', d=0.1, s=0.1, r=0.2), 0.5))
    return echo(ping, 0.07, 0.4, 0.4, 0.3)


def combo(level):
    """Bright chime, one semitone-step higher per combo level."""
    base = 72 + level * 2
    parts = [
        (tone(note(base), 0.18, 'tri', d=0.08, s=0.3, r=0.08), 0.0),
        (gain(tone(note(base + 7), 0.18, 'tri', d=0.08, s=0.3, r=0.08), 0.8), 0.05),
        (gain(tone(note(base + 12), 0.26, 'sine', d=0.12, s=0.25, r=0.12), 0.7), 0.1),
    ]
    sparkle = mul(highpass(noise(0.2), 6000), env_exp(int(0.2 * SR), 0.05))
    parts.append((gain(sparkle, 0.25), 0.1))
    return echo(mix(*parts), 0.08, 0.3, 0.3, 0.25)


def pop():
    sig = osc(lambda t: 520 + 900 * (1 - math.exp(-t * 40)), 0.09, 'sine')
    return mul(sig, env_exp(len(sig), 0.03))


def swap():
    n = lowpass(noise(0.14), lambda t: 600 + 5000 * math.sin(math.pi * t / 0.14))
    n = mul(n, env_adsr(len(n), 0.03, 0.05, 0.4, 0.05))
    return gain(n, 0.6)


def special():
    sweep = lowpass(noise(0.5), lambda t: 300 + 7000 * min(1, t / 0.15) * math.exp(-t * 4))
    sweep = mul(sweep, env_adsr(len(sweep), 0.02, 0.15, 0.5, 0.3))
    zap = osc(lambda t: 200 + 2400 * min(1, t / 0.12), 0.25, 'saw')
    zap = mul(lowpass(zap, 3000), env_exp(len(zap), 0.08))
    return echo(softclip(mix(sweep, gain(zap, 0.5)), 1.3), 0.1, 0.35, 0.35, 0.35)


def nova():
    boom = explosion(0.6, 70)
    shimmer = []
    for i, m in enumerate([84, 88, 91, 96, 100]):
        shimmer.append((gain(tone(note(m), 0.25, 'sine', d=0.1, s=0.2, r=0.12), 0.35), 0.05 + i * 0.04))
    return echo(mix(boom, *shimmer), 0.1, 0.35, 0.3, 0.4)


def eat():
    sig = osc(lambda t: 300 + 700 * (t / 0.08), 0.08, 'square', 0.35)
    return lowpass(mul(sig, env_exp(len(sig), 0.03)), 3500)


def golden():
    parts = [(tone(note(m), 0.4, 'sine', d=0.2, s=0.2, r=0.2), i * 0.06)
             for i, m in enumerate([88, 91, 96])]
    return echo(mix(*parts), 0.12, 0.4, 0.4, 0.5)


def crash():
    thud = osc(lambda t: 140 * math.exp(-t * 8) + 40, 0.4, 'sine')
    thud = mul(thud, env_exp(len(thud), 0.1))
    n = mul(lowpass(noise(0.3), 1200), env_exp(int(0.3 * SR), 0.06))
    return softclip(mix(gain(thud, 1.2), gain(n, 0.7)), 1.8)


def place():
    knock = osc(lambda t: 180 * math.exp(-t * 12) + 90, 0.14, 'sine')
    knock = mul(knock, env_exp(len(knock), 0.04))
    click = mul(lowpass(noise(0.03), 4000), env_exp(int(0.03 * SR), 0.006))
    return mix(gain(knock, 1.0), gain(click, 0.5))


def slice_():
    n = highpass(noise(0.22), 2500)
    n = lowpass(n, lambda t: 9000 * math.exp(-t * 9) + 800)
    return mul(n, env_adsr(len(n), 0.002, 0.04, 0.3, 0.15))


def star(i):
    m = [79, 83, 86][i]
    parts = [(tone(note(m), 0.35, 'tri', d=0.12, s=0.25, r=0.15), 0.0),
             (gain(tone(note(m + 12), 0.35, 'sine', d=0.15, s=0.2, r=0.15), 0.5), 0.02)]
    sparkle = mul(highpass(noise(0.25), 7000), env_exp(int(0.25 * SR), 0.06))
    parts.append((gain(sparkle, 0.2), 0.0))
    return echo(mix(*parts), 0.1, 0.35, 0.35, 0.4)


def fanfare():
    seq = [(60, 0.0, 0.12), (64, 0.12, 0.12), (67, 0.24, 0.12), (72, 0.36, 0.5)]
    parts = []
    for m, st, dur in seq:
        parts.append((tone(note(m), dur, 'square', s=0.55, r=0.08, duty=0.25), st))
        parts.append((gain(tone(note(m - 12), dur, 'tri', s=0.6, r=0.08), 0.6), st))
    for m in (76, 79):  # final chord
        parts.append((gain(tone(note(m), 0.5, 'square', s=0.5, r=0.2, duty=0.25), 0.5), 0.36))
    sparkle = mul(highpass(noise(0.6), 6500), env_exp(int(0.6 * SR), 0.2))
    parts.append((gain(sparkle, 0.15), 0.36))
    return echo(mix(*parts), 0.13, 0.3, 0.3, 0.5)


def game_over():
    parts = []
    for i, m in enumerate([67, 66, 65]):
        parts.append((tone(note(m), 0.22, 'saw', s=0.5, r=0.06), i * 0.24))
    wob = osc(lambda t: note(62) * (1 + 0.03 * math.sin(2 * math.pi * 7 * t)), 0.7, 'saw')
    wob = mul(wob, env_adsr(len(wob), 0.01, 0.1, 0.6, 0.35))
    parts.append((wob, 0.72))
    return lowpass(mix(*parts), 1800)


def chest_open():
    creak = osc(lambda t: 140 + 80 * math.sin(2 * math.pi * 3 * t), 0.35, 'saw')
    creak = mul(lowpass(creak, 900), env_adsr(int(0.35 * SR), 0.05, 0.1, 0.5, 0.15))
    coins = []
    for i in range(9):
        m = rnd.choice([88, 91, 93, 95, 96, 100])
        coins.append((gain(tone(note(m), 0.12, 'square', s=0.3, r=0.05, duty=0.5), 0.35),
                      0.35 + i * 0.06 + rnd.uniform(0, 0.02)))
    whoosh = mul(lowpass(noise(0.4), lambda t: 500 + 6000 * t / 0.4), env_adsr(int(0.4 * SR), 0.2, 0.05, 0.5, 0.15))
    return echo(mix(gain(creak, 0.6), (gain(whoosh, 0.4), 0.2), *coins), 0.09, 0.3, 0.3, 0.4)


def boss_alarm():
    parts = []
    for k in range(3):
        sig = osc(lambda t: 520 + 260 * math.sin(2 * math.pi * 2.5 * t), 0.4, 'square', 0.4)
        sig = mul(lowpass(sig, 2500), env_adsr(len(sig), 0.02, 0.05, 0.8, 0.08))
        parts.append((sig, k * 0.45))
    return mix(*parts)


def unlock():
    sweep = osc(lambda t: 300 + 1500 * (t / 0.3) ** 2, 0.3, 'tri')
    sweep = mul(sweep, env_adsr(len(sweep), 0.01, 0.05, 0.6, 0.1))
    ding = tone(note(84), 0.35, 'sine', d=0.15, s=0.2, r=0.15)
    return echo(mix(sweep, (ding, 0.26)), 0.1, 0.35, 0.3, 0.35)


def whoosh():
    n = lowpass(noise(0.35), lambda t: 400 + 4000 * math.sin(math.pi * t / 0.35))
    return mul(n, env_adsr(len(n), 0.12, 0.05, 0.6, 0.15))


def countdown_tick():
    return tone(note(81), 0.09, 'square', s=0.4, r=0.04, duty=0.25)


def hop():
    sig = osc(lambda t: 380 + 520 * math.sin(math.pi * min(1, t / 0.09)), 0.1, 'sine')
    body = mul(sig, env_adsr(len(sig), 0.004, 0.03, 0.5, 0.05))
    tick = mul(lowpass(noise(0.015), 3000), env_exp(int(0.015 * SR), 0.004))
    return mix(body, gain(tick, 0.3))


def splash():
    n = lowpass(noise(0.7), lambda t: 2500 * math.exp(-t * 4) + 300)
    n = mul(n, env_adsr(len(n), 0.005, 0.1, 0.4, 0.5))
    bubbles = []
    for i in range(6):
        f0 = rnd.uniform(500, 1100)
        b = osc(lambda t, f0=f0: f0 + 900 * t / 0.06, 0.06, 'sine')
        bubbles.append((gain(mul(b, env_exp(len(b), 0.02)), 0.35), 0.08 + i * 0.07))
    return mix(n, *bubbles)


def train():
    def horn(sec):
        a = osc(note(62), sec, 'saw')
        b = osc(note(66), sec, 'saw')
        c = osc(note(69), sec, 'saw')
        sig = lowpass(mix(a, gain(b, 0.8), gain(c, 0.7)), 1400)
        return mul(sig, env_adsr(len(sig), 0.03, 0.05, 0.85, 0.08))
    rumble = mul(lowpass(noise(1.1), 220), env_adsr(int(1.1 * SR), 0.2, 0.1, 0.8, 0.3))
    return softclip(mix((horn(0.35), 0.0), (horn(0.55), 0.45), gain(rumble, 0.9)), 1.2)


def main():
    os.makedirs(OUT, exist_ok=True)
    write('laser', laser(), 0.55)
    write('explosion', explosion(), 0.9)
    write('big_explosion', echo(explosion(1.2, 40), 0.14, 0.3, 0.3, 0.5), 0.95)
    write('hurt', hurt())
    write('powerup', powerup())
    write('shield', shield(), 0.7)
    for i in range(1, 7):
        write(f'combo_{i}', combo(i), 0.75)
    write('pop', pop(), 0.6)
    write('swap', swap(), 0.5)
    write('special', special())
    write('nova', nova(), 0.9)
    write('eat', eat(), 0.6)
    write('golden', golden(), 0.75)
    write('crash', crash(), 0.9)
    write('place', place(), 0.75)
    write('slice', slice_(), 0.6)
    for i in range(3):
        write(f'star_{i + 1}', star(i), 0.75)
    write('fanfare', fanfare(), 0.85)
    write('game_over', game_over(), 0.75)
    write('chest_open', chest_open(), 0.8)
    write('boss_alarm', boss_alarm(), 0.7)
    write('unlock', unlock(), 0.7)
    write('whoosh', whoosh(), 0.5)
    write('tick', countdown_tick(), 0.5)
    write('hop', hop(), 0.45)
    write('splash', splash(), 0.8)
    write('train', train(), 0.75)


if __name__ == '__main__':
    main()
