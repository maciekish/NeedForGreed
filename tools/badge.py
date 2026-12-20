"""Rasterize an ivory die on an enamel seal into a WoW BGRA texture."""
from math import hypot
from pathlib import Path
from struct import pack

def color(x, y):
    radius = hypot(x,y)
    if radius > 61:
        return None
    if radius > 59 or 53 < radius < 55:
        return 25, 16, 21
    if radius > 55 or 49 < radius < 51:
        return (255, 223, 148) if x+y < 0 else (187, 119, 44)
    u, v = .94*x-.342*y, .342*x+.94*y
    if hypot(max(0,abs(u)-20), max(0,abs(v)-20)) < 10:
        for i, j in ((0,0),(-16,-16),(-16,16),(16,-16),(16,16)):
            if hypot(u-i,v-j)<5:
                return 96, 19, 38
        return 255, int(219-v*.75), int(148-v)
    return int(102-y*.65), 19, int(45-y*.2)

data = bytearray(pack('<BBB5x4xHHBB', 0, 0, 2, 128, 128, 32, 8))
for y in range(128):
    for x in range(128):
        pixels = [color(x-64+(i+.5)/4,64-y-(j+.5)/4) for i in range(4) for j in range(4)]
        rgb = [p for p in pixels if p]
        if rgb:
            data.extend(round(sum(ch)/len(rgb)) for ch in reversed(list(zip(*rgb))))
            data.append(round(255*len(rgb)/16))
        else:
            data.extend(bytes(4))
(Path(__file__).resolve().parents[1]/'NeedForGreed'/'Dice.tga').write_bytes(data)
