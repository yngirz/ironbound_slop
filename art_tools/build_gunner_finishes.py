"""Build the two weapon palettes as overlays over Gunner's original sprites."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1] / "assets"
# Muzzle and receiver sections for the 16 weapon poses in a 210 px layout.
POSES = [
    [(124,108),(188,114),(194,137),(126,136)],
    [(125,108),(182,113),(193,136),(124,137)],
    [(121,110),(186,115),(197,137),(120,136)],
    [(123,111),(185,115),(194,139),(125,136)],
    [(115,113),(185,139),(184,165),(113,141)],
    [(120,72),(194,70),(202,96),(118,102)],
    [(119,74),(199,70),(208,97),(117,105)],
    [(115,61),(183,32),(198,53),(123,86)],
    [(109,68),(134,23),(155,32),(131,86)],
    [(118,100),(189,107),(196,131),(119,130)],
    [(112,101),(179,112),(188,136),(113,132)],
    [(130,92),(198,84),(207,113),(129,114)],
    [(111,57),(177,27),(189,51),(119,85)],
    [(116,98),(189,107),(197,133),(116,130)],
    [(110,122),(194,132),(202,160),(113,149)],
    [(126,132),(195,141),(204,166),(126,155)],
]
# Weapon-only strip per 105 px thumbnail of the Gunner motion row.
MOTION = [
    [(64,54),(82,64),(81,73),(62,63)],
    [(63,53),(81,58),(85,68),(62,63)],
    [(62,41),(90,33),(92,44),(64,52)],
    [(59,43),(83,21),(88,30),(64,51)],
    [(61,53),(81,62),(81,70),(60,62)],
    [(59,46),(69,29),(76,34),(66,53)],
    [(61,48),(80,38),(85,45),(66,54)],
    [(62,48),(87,47),(89,58),(63,57)],
]
RAMP = [
    ("#22151f","#9f414a","#f2cd88"),
    ("#2b2428","#cbb39a","#ffebc4"),
]


def make(source_name, polygons, source_cell, output_cell, columns, strip_offset, out_prefix):
    source = Image.open(ROOT / source_name).convert("RGBA")
    if strip_offset:
        x, y = strip_offset
        source = source.crop((x,y,x+output_cell[0]*columns,y+output_cell[1]))
    mask = Image.new("L",source.size)
    pen = ImageDraw.Draw(mask)
    for index, polygon in enumerate(polygons):
        column, row = index % columns, index // columns
        pen.polygon([(round((u/source_cell[0]+column)*output_cell[0]),
                      round((v/source_cell[1]+row)*output_cell[1])) for u,v in polygon],fill=255)
    original = source.load()
    coverage = mask.load()
    for y in range(source.height):
        for x in range(source.width):
            if coverage[x,y]:
                r,g,b,a = original[x,y]
                # Metal stays eligible; strongly warm red fabric and skin do not pick up a finish.
                skin = r > 112 and r-g > 26 and g > b*1.14
                coverage[x,y] = 0 if skin else a
    gray = ImageOps.grayscale(source)
    for index,(shadow,mid,highlight) in enumerate(RAMP,1):
        paint=ImageOps.colorize(gray,shadow,highlight,midpoint=115,mid=mid)
        paint.putalpha(mask)
        paint.save(ROOT / f"{out_prefix}_{index}.png",optimize=True)


if __name__ == "__main__":
    make("gunner_atlas.png",POSES,(210,210),(313.5,313.5),4,None,"gunner_weapon_pose")
    make("hero_motion.png",MOTION,(105,90),(192,164),8,(0,164),"gunner_weapon_motion")
