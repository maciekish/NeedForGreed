"""Validate the die and build the journal and warning icons in WoW TGA format."""
from pathlib import Path
from struct import pack, unpack_from

root = Path(__file__).resolve().parents[1] / "NeedForGreed"
die = (root / "Dice.tga").read_bytes()
assert die[2] == 2 and unpack_from("<HHB", die, 12) == (256, 256, 32)
assert len(die) >= 18 + 256 * 256 * 4


city = (root / "DrownedCity.tga").read_bytes()
assert city[2] == 2 and unpack_from("<HHB", city, 12) == (128, 128, 32)


def ink(x, y):
    """Two bowed pages, a clear gutter, rounded edges and a split binding."""
    x = abs(x)
    top = 4 + 4.7 * ((x - 22) / 20) ** 2
    foot = 41 + 5.4 * ((x - 22) / 20) ** 2
    if 2 < x < 25 and top < y < foot:
        return x < 23 or (x-23)**2 + (y-max(top+2, min(y, foot-2)))**2 <= 4
    base = 50 + 6.4 * ((x-27)/27)**2
    return (28 < x < 31.5 and 11 < y < 52) or (x < 30 and base-4.5 < y < base)


size = 128
data = bytearray(pack("<BBB5x4xHHBB", 0, 0, 2, size, size, 32, 8))
for row in range(size):
    for col in range(size):
        hits = sum(ink((col+(i+.5)/4)/2-32, 64-(row+(j+.5)/4)/2)
                   for i in range(4) for j in range(4))
        data.extend((255, 255, 255, round(hits*255/16)))
(root / "Journal.tga").write_bytes(data)

# A small, unfilled red ring and exclamation. Store the color in the
# texture so inline tooltips do not inherit the player's class color.
size = 64
data = bytearray(pack("<BBB5x4xHHBB", 0, 0, 2, size, size, 32, 8))
for row in range(size):
    for col in range(size):
        x, y = col - 31.5, row - 31.5
        ring = abs((x*x + y*y)**.5 - 27) - 4
        stem = (x*x + (y - max(-2, min(y, 12)))**2)**.5 - 4
        dot = (x*x + (y + 13)**2)**.5 - 4.5
        alpha = max(0, min(1, .5 - min(ring, stem, dot)))
        data.extend((60, 62, 255, round(255 * alpha)))
# TGA origin is bottom-left: the dot must be below the gap and stem.
assert [data[18 + 4*(y*size + 32) + 3] for y in (18, 24, 32, 43)] == [255, 0, 255, 255]
(root / "Warning.tga").write_bytes(data)
# TGA rows rise from the bottom. A hard diagonal separates the two colors.
both = data.copy()
for i in range(18, len(data), 4):
    row, col = divmod((i - 18) // 4, size)
    if row < col:
        both[i:i+3] = bytes((25, 191, 255))
    data[i:i+3] = bytes((25, 191, 255))
(root / "Frequent.tga").write_bytes(data)
(root / "Both.tga").write_bytes(both)

# A white Wi-Fi symbol tinted by the active UI theme.
data = bytearray(pack("<BBB5x4xHHBB", 0, 0, 2, size, size, 32, 8))
for row in range(size):
    for col in range(size):
        x, y = col - 31.5, row - 12
        radius = (x*x + y*y)**.5
        distance = min(radius - 5, max(abs(x) - y, abs(radius - 17) - 3.5),
                       max(abs(x) - y, abs(radius - 29) - 3.5),
                       max(abs(x) - y, abs(radius - 41) - 3.5))
        data.extend((255, 255, 255, round(255 * max(0, min(1, .5 - distance)))))
(root / "Shared.tga").write_bytes(data)
