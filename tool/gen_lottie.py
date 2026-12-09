"""Generates the app's Lottie animations into assets/lottie/.

The animations are authored in code (no third-party assets), so they are
small, license-free and easy to tweak. Run:  python3 tool/gen_lottie.py
"""
import json
import math
import os
import random

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'lottie')
EASE_OUT = {'x': [0.2], 'y': [1]}
EASE_IN = {'x': [0.6], 'y': [0]}


def rgb(hex_color, a=1):
    h = hex_color.lstrip('#')
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [a]


def static(v):
    return {'a': 0, 'k': v}


def anim(frames):
    """frames: list of (t, value). value is a number or list."""
    keys = []
    for i, (t, v) in enumerate(frames):
        s = v if isinstance(v, list) else [v]
        key = {'t': t, 's': s}
        if i < len(frames) - 1:
            n = len(s)
            key['i'] = {'x': [0.25] * n, 'y': [1] * n}
            key['o'] = {'x': [0.5] * n, 'y': [0] * n}
        keys.append(key)
    return {'a': 1, 'k': keys}


def transform(p=(0, 0), s=None, r=None, o=None, a=(0, 0)):
    return {
        'ty': 'tr',
        'p': p if isinstance(p, dict) else static(list(p)),
        'a': static(list(a)),
        's': s if isinstance(s, dict) else static(s or [100, 100]),
        'r': r if isinstance(r, dict) else static(r or 0),
        'o': o if isinstance(o, dict) else static(100 if o is None else o),
        'sk': static(0),
        'sa': static(0),
        'nm': 'Transform',
    }


def group(items, tr=None, nm='g'):
    return {'ty': 'gr', 'nm': nm, 'it': items + [tr or transform()]}


def star(outer, inner, points=5):
    return {
        'ty': 'sr', 'sy': 1, 'd': 1, 'nm': 'star',
        'pt': static(points), 'p': static([0, 0]), 'r': static(0),
        'ir': static(inner), 'is': static(0),
        'or': static(outer), 'os': static(0),
    }


def ellipse(size):
    return {'ty': 'el', 'd': 1, 'nm': 'ellipse',
            'p': static([0, 0]),
            's': size if isinstance(size, dict) else static([size, size])}


def rect(w, h, r=2):
    return {'ty': 'rc', 'd': 1, 'nm': 'rect', 'p': static([0, 0]),
            's': static([w, h]), 'r': static(r)}


def fill(color, opacity=100):
    return {'ty': 'fl', 'nm': 'fill', 'c': static(color),
            'o': opacity if isinstance(opacity, dict) else static(opacity),
            'r': 1}


def gradient_fill(c1, c2, start, end):
    stops = c1[:3] + c2[:3]
    return {'ty': 'gf', 'nm': 'gfill', 'o': static(100), 'r': 1, 't': 1,
            's': static(list(start)), 'e': static(list(end)),
            'g': {'p': 2, 'k': static([0] + stops[:3] + [1] + stops[3:])}}


def stroke(color, width, opacity=100):
    return {'ty': 'st', 'nm': 'stroke', 'c': static(color),
            'o': opacity if isinstance(opacity, dict) else static(opacity),
            'w': width if isinstance(width, dict) else static(width),
            'lc': 2, 'lj': 2}


def layer(ind, shapes, op, p=(100, 100), s=None, r=None, o=None, nm='layer'):
    return {
        'ddd': 0, 'ind': ind, 'ty': 4, 'nm': nm, 'sr': 1, 'ao': 0,
        'ks': {
            'o': o if isinstance(o, dict) else static(100 if o is None else o),
            'r': r if isinstance(r, dict) else static(r or 0),
            'p': p if isinstance(p, dict) else static(list(p) + [0]),
            'a': static([0, 0, 0]),
            's': s if isinstance(s, dict) else static(s or [100, 100, 100]),
        },
        'shapes': shapes, 'ip': 0, 'op': op, 'st': 0, 'bm': 0,
    }


def comp(name, op, layers, w=200, h=200, fr=60):
    # Lottie draws the first layer on top, so callers list top-most first.
    return {'v': '5.7.4', 'fr': fr, 'ip': 0, 'op': op, 'w': w, 'h': h,
            'nm': name, 'ddd': 0, 'assets': [], 'layers': layers}


GOLD = rgb('#FFD54F')
GOLD_DARK = rgb('#FFA000')
WHITE = rgb('#FFFFFF')
PALETTE = ['#FF6B9D', '#6C63FF', '#4ECDC4', '#FFD54F', '#FF8A65', '#00E5FF']


def star_pop():
    op = 70
    layers = []
    ind = 1
    # Main star: overshoots then settles, with a quarter spin.
    layers.append(layer(
        ind,
        [group([star(62, 28), gradient_fill(rgb('#FFF59D'), GOLD_DARK,
                                            (0, -60), (0, 60)),
                stroke(rgb('#FFFFFF', 1), 4, 70)])],
        op,
        s=anim([(0, [0, 0, 100]), (16, [125, 125, 100]),
                (26, [92, 92, 100]), (34, [100, 100, 100])]),
        r=anim([(0, -72), (26, 6), (34, 0)]),
        nm='star'))
    ind += 1
    # Shine sweep inside the star.
    layers.append(layer(
        ind, [group([star(30, 12), fill(WHITE)])], op,
        s=anim([(18, [0, 0, 100]), (30, [60, 60, 100]), (44, [0, 0, 100])]),
        o=anim([(18, 0), (28, 80), (44, 0)]), nm='shine'))
    ind += 1
    # Sparks flying out.
    for i in range(10):
        ang = i * (2 * math.pi / 10)
        d = 88
        end = [100 + math.cos(ang) * d, 100 + math.sin(ang) * d, 0]
        layers.append(layer(
            ind, [group([ellipse(10 if i % 2 else 7),
                         fill(rgb(PALETTE[i % len(PALETTE)]))])], op,
            p=anim([(8, [100, 100, 0]), (40, end)]),
            s=anim([(8, [0, 0, 100]), (16, [120, 120, 100]),
                    (40, [0, 0, 100])]),
            nm=f'spark{i}'))
        ind += 1
    # Expanding ring behind everything.
    layers.append(layer(
        ind, [group([ellipse(anim([(6, [40, 40]), (36, [190, 190])])),
                     stroke(GOLD, anim([(6, 14), (36, 1)]),
                            anim([(6, 90), (36, 0)]))])], op, nm='ring'))
    return comp('star_pop', op, layers)


def level_pulse():
    # Two rings half a loop apart; each layer is only visible while its own
    # ring is expanding, so the loop restarts seamlessly.
    op = 90
    layers = []
    for i, start in enumerate((0, 45)):
        end = start + 45
        lyr = layer(
            i + 1,
            [group([ellipse(anim([(start, [80, 80]), (end, [196, 196])])),
                    stroke(WHITE, anim([(start, 9), (end, 1)]),
                           anim([(start, 90), (end, 0)]))])],
            op, nm=f'ring{i}')
        lyr['ip'], lyr['op'] = start, end
        layers.append(lyr)
    return comp('level_pulse', op, layers)


def confetti():
    op = 120
    rnd = random.Random(7)
    layers = []
    for i in range(36):
        ang = rnd.uniform(-math.pi, 0)  # upward hemisphere
        speed = rnd.uniform(90, 190)
        x0, y0 = 200, 230
        peak = [x0 + math.cos(ang) * speed * 1.3, y0 + math.sin(ang) * speed, 0]
        land = [peak[0] + rnd.uniform(-30, 30), 430, 0]
        color = rgb(PALETTE[i % len(PALETTE)])
        shape = rect(rnd.choice([10, 12, 8]), rnd.choice([18, 6, 12]), 2) \
            if i % 3 else ellipse(10)
        spin = rnd.choice([-1, 1]) * rnd.uniform(360, 900)
        layers.append(layer(
            i + 1, [group([shape, fill(color)])], op,
            p=anim([(0, [x0, y0, 0]), (28, peak), (op, land)]),
            r=anim([(0, 0), (op, spin)]),
            o=anim([(0, 100), (90, 100), (op, 0)]),
            s=anim([(0, [20, 20, 100]), (12, [100, 100, 100])]),
            nm=f'c{i}'))
    return comp('confetti', op, layers, w=400, h=400)


def sparkles():
    op = 120
    rnd = random.Random(3)
    layers = []
    for i in range(7):
        x, y = rnd.uniform(25, 175), rnd.uniform(25, 175)
        start = rnd.randint(0, 80)
        size = rnd.uniform(9, 18)
        layers.append(layer(
            i + 1, [group([star(size, size * 0.28, 4), fill(WHITE)])], op,
            p=(x, y),
            s=anim([(start, [0, 0, 100]), (start + 20, [100, 100, 100]),
                    (start + 40, [0, 0, 100])]),
            r=anim([(start, 0), (start + 40, 90)]), nm=f'sp{i}'))
    return comp('sparkles', op, layers)


def trophy():
    op = 90
    layers = []
    cup = group([
        {'ty': 'sh', 'nm': 'cup', 'ks': static({
            'c': True,
            'v': [[-40, -50], [40, -50], [30, 10], [0, 25], [-30, 10]],
            'i': [[0, 0], [0, 0], [10, -10], [12, 0], [0, 0]],
            'o': [[0, 0], [0, 0], [-10, 10], [-12, 0], [0, 0]],
        })},
        gradient_fill(rgb('#FFF59D'), GOLD_DARK, (0, -50), (0, 25)),
    ])
    stem = group([rect(14, 30, 2), fill(GOLD_DARK)],
                 transform(p=(0, 38)))
    base = group([rect(56, 14, 5), fill(rgb('#8D6E63'))],
                 transform(p=(0, 58)))
    handles = group([ellipse(static([34, 34])), stroke(GOLD, 7)],
                    transform(p=(-40, -28)))
    handles2 = group([ellipse(static([34, 34])), stroke(GOLD, 7)],
                     transform(p=(40, -28)))
    layers.append(layer(
        1, [cup, stem, base], op,
        s=anim([(0, [0, 0, 100]), (18, [118, 118, 100]), (30, [100, 100, 100])]),
        r=anim([(0, -20), (18, 6), (30, 0)]), nm='trophy'))
    layers.append(layer(2, [handles, handles2], op,
                        s=anim([(0, [0, 0, 100]), (18, [118, 118, 100]),
                                (30, [100, 100, 100])]), nm='handles'))
    layers.append(layer(
        3, [group([star(90, 40, 12), fill(rgb('#FFF8E1'), 35)])], op,
        r=anim([(0, 0), (op, 120)]),
        s=anim([(10, [0, 0, 100]), (30, [100, 100, 100])]), nm='rays'))
    return comp('trophy', op, layers)


def chest():
    op = 100
    layers = []
    ind = 1
    wobble = anim([(0, -6), (6, 6), (12, -6), (18, 5), (24, 0)])
    pop = anim([(0, [100, 100, 100]), (22, [100, 100, 100]),
                (28, [112, 88, 100]), (36, [100, 100, 100])])
    # Coins bursting out (top-most).
    rnd = random.Random(11)
    for i in range(14):
        ang = rnd.uniform(-math.pi * 0.85, -math.pi * 0.15)
        d = rnd.uniform(60, 95)
        peak = [100 + math.cos(ang) * d, 100 + math.sin(ang) * d, 0]
        start = 28 + rnd.randint(0, 8)
        layers.append(layer(
            ind, [group([ellipse(static([16, 16])), fill(GOLD),
                         stroke(GOLD_DARK, 2)])], op,
            p=anim([(start, [100, 112, 0]), (start + 18, peak),
                    (start + 46, [peak[0], peak[1] + 30, 0])]),
            s=anim([(start, [0, 0, 100]), (start + 8, [100, 100, 100]),
                    (start + 46, [60, 60, 100])]),
            o=anim([(start, 100), (start + 36, 100), (start + 50, 0)]),
            nm=f'coin{i}'))
        layers[-1]['ip'] = start
        ind += 1
    # Lid, hinged on its left-bottom corner.
    lid = group([rect(84, 24, 6),
                 gradient_fill(rgb('#FFCA28'), rgb('#E65100'), (0, -12), (0, 12)),
                 stroke(rgb('#5D4037'), 3)],
                transform(p=(42, -12)))
    layers.append(layer(
        ind, [lid], op, p=(58, 112),
        r=anim([(0, 0), (24, 0), (34, -118), (42, -100), (48, -108)]),
        nm='lid'))
    ind += 1
    # Body with a gold band and lock.
    body = [
        group([rect(18, 16, 3), fill(rgb('#FFF59D')), stroke(rgb('#5D4037'), 2)],
              transform(p=(0, -16))),
        group([rect(84, 10, 0), fill(rgb('#FFB300'))], transform(p=(0, -8))),
        group([rect(84, 52, 8),
               gradient_fill(rgb('#A1887F'), rgb('#4E342E'), (0, -26), (0, 26)),
               stroke(rgb('#3E2723'), 3)]),
    ]
    layers.append(layer(ind, body, op, p=(100, 138), r=wobble, s=pop, nm='body'))
    ind += 1
    # Light rays behind the chest.
    rays = layer(
        ind, [group([star(95, 30, 14), fill(rgb('#FFF8E1'), 55)])], op,
        p=(100, 108),
        s=anim([(26, [0, 0, 100]), (40, [100, 100, 100])]),
        r=anim([(26, 0), (op, 90)]), nm='rays')
    rays['ip'] = 26
    layers.append(rays)
    return comp('chest', op, layers)


def main():
    os.makedirs(OUT, exist_ok=True)
    files = {
        'star_pop.json': star_pop(),
        'level_pulse.json': level_pulse(),
        'confetti.json': confetti(),
        'sparkles.json': sparkles(),
        'trophy.json': trophy(),
        'chest.json': chest(),
    }
    for name, data in files.items():
        with open(os.path.join(OUT, name), 'w') as f:
            json.dump(data, f, separators=(',', ':'))
        print('wrote', name)


if __name__ == '__main__':
    main()
