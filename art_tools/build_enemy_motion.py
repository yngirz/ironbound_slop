"""Build foot-anchored enemy animation sheets from the original enemy artwork."""
from math import cos, exp, pi, sin
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CELL = (128, 112)
BODY = (104, 92)
MOBS = [(10,265,272,175),(284,220,340,216),(643,176,232,264),(933,33,273,407),
        (1214,147,309,293),(8,563,265,366),(293,706,319,222),(612,585,299,345),
        (892,576,322,357),(1221,596,308,338)]
BOSSES = [(4,119,297,312),(299,186,314,245),(609,109,325,323),(924,82,284,350),
          (1209,100,327,336),(4,564,302,349),(308,602,271,309),(580,585,337,324),
          (866,599,354,317),(1225,558,311,359)]


def deform(u, v, frame, body_type):
    """Inverse deformation. Opposed foot phases keep the stride from bobbing as one piece."""
    foot = max(0, (v - .58) / .42)
    upper = 1 - v
    side = cos(u * pi)
    if frame < 8:
        phase = frame * pi / 4
        if body_type == "gel":
            return u + (u - .5) * .10 * cos(phase), v + .095 * sin(phase) * upper
        if body_type == "wing":
            return u + .05 * sin(phase) * side * upper, v + .12 * sin(phase) * abs(side)
        return (u + .095 * sin(phase) * foot * side - .040 * sin(phase) * upper,
                v + .11 * max(0, cos(phase) * side) * foot)
    if frame < 14:
        phase = frame - 8
        lean = [-.02, -.08, -.04, .20, .14, .04][phase]
        dip = [0, .04, .08, -.02, .02, 0][phase]
        return u + lean * upper + .035 * (phase == 3) * side, v - dip * upper
    if frame < 17:
        phase = frame - 14
        return u + [.10, -.065, .035][phase] * upper, v - [.04, .02, -.03][phase] * upper
    return u, v


def build(kind, boxes):
    source = Image.open(ROOT / "assets" / f"{kind}_atlas.png").convert("RGBA")
    atlas = Image.new("RGBA", (CELL[0] * 18, CELL[1] * len(boxes)))
    for row, (x, y, w, h) in enumerate(boxes):
        art = source.crop((x, y, x + w, y + h)).resize(BODY, Image.Resampling.LANCZOS)
        source_pixels = art.load()
        body_type = "gel" if kind == "enemy" and row in (0, 1) else "wing" if row in (7, 9) else "legs"
        for frame in range(18):
            cell = Image.new("RGBA", CELL)
            pixels = cell.load()
            for dy in range(CELL[1]):
                for dx in range(CELL[0]):
                    u, v = deform((dx - 12) / BODY[0], (dy - 12) / BODY[1], frame, body_type)
                    sx, sy = int(u * BODY[0]), int(v * BODY[1])
                    if 0 <= u < 1 and 0 <= v < 1:
                        pixels[dx, dy] = source_pixels[sx, sy]
            atlas.paste(cell, (frame * CELL[0], row * CELL[1]))
    atlas.save(ROOT / "assets" / f"{kind}_motion.png", optimize=True)


if __name__ == "__main__":
    build("enemy", MOBS)
    build("boss", BOSSES)
