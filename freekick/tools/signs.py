# Writes the lettering of the grounds, the airport and the street into
# art/signs.webp, one line in each row, and how long each line is into signs.as.
#   pip install pillow; python3 tools/signs.py
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROW, WIDE = 64, 1024
SIGNS = [
    ("home", "HOME TOWN"), ("stamford", "STAMFORD BRIDGE"), ("harding", "MATTHEW HARDING STAND"), ("shed", "THE SHED END"),
    ("etihad", "ETIHAD STADIUM"), ("moon", "BLUE MOON"), ("anfield", "ANFIELD"), ("kop", "THE KOP"),
    ("alone", "YOU'LL NEVER WALK ALONE"), ("trafford", "OLD TRAFFORD"), ("united", "MANCHESTER UNITED"), ("stretford", "STRETFORD END"),
    ("emirates", "EMIRATES STADIUM"), ("arsenal", "ARSENAL"), ("clockEnd", "CLOCK END"), ("chelsea", "CHELSEA"),
    ("city", "MANCHESTER CITY"), ("liverpool", "LIVERPOOL"), ("arrivals", "ARRIVALS"), ("police", "POLICE"),
    ("welcome", "WELCOME"), ("blues", "COME ON CHELSEA"), ("gunners", "COME ON YOU GUNNERS"), ("glory", "GLORY GLORY"),
    ("mamak", "MAMAK 24 JAM"), ("roti", "ROTI CANAI"), ("kopi", "KOPITIAM"), ("gunting", "KEDAI GUNTING"),
    ("klinik", "KLINIK"), ("pasar", "PASAR MINI"), ("boots", "KEDAI BUT"), ("autos", "AUTO CITY"),
    ("training", "TRAINING GROUND"), ("runcit", "KEDAI RUNCIT"),
]
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

big = Image.new("L", (WIDE * 4, ROW * 4 * len(SIGNS)), 0)
draw = ImageDraw.Draw(big)
spans = []
for i, (_, text) in enumerate(SIGNS):
    size = 250
    while True:
        font = ImageFont.truetype(FONT, size)
        box = draw.textbbox((0, 0), text, font=font)
        if box[2] - box[0] <= WIDE * 4 - 32 and box[3] - box[1] <= ROW * 4 - 40:
            break
        size -= 2
    high = box[3] - box[1]
    draw.text((16 - box[0], i * ROW * 4 + (ROW * 4 - high) / 2 - box[1]), text, 255, font=font)
    spans.append((box[2] - box[0] + 32) / (WIDE * 4))
out = big.resize((WIDE, ROW * len(SIGNS)), Image.LANCZOS)
Image.merge("RGB", (out, out, out)).save(os.path.join(HERE, "../art/signs.webp"), lossless=True)
with open(os.path.join(HERE, "../signs.as"), "w") as f:
    f.write("// Made by tools/signs.py: the rows of art/signs.webp, and how much of its row each fills.\n")
    f.write("export enum Sign { none = -1, " + ", ".join(f"{n} = {i}" for i, (n, _) in enumerate(SIGNS)) + " }\n")
    f.write("export const kSignSpan: StaticArray<f32> = [" + ", ".join(f"{s:.4f}" for s in spans) + "];\n")
    f.write(f"export const kSignRatio: f32 = {WIDE / ROW:.0f}; // width to height of a full row\n")
