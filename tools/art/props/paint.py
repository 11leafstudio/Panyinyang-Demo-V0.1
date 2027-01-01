"""当票和账本的纸面：旧纸底、栏线、毛笔字、朱印，贴到三维底稿上。

用法：paint.py 输出目录 行书字体 思源宋体（可变字重）
"""
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

OUT, ZM, SERIF = sys.argv[1:4]

def noise(w, h, cell, seed=0):
    r = np.random.default_rng(seed)
    g = r.random((h // cell + 3, w // cell + 3)) * 255
    im = Image.fromarray(g.astype("uint8")).resize((w + 2 * cell, h + 2 * cell), Image.BICUBIC)
    return np.asarray(im.crop((cell, cell, cell + w, cell + h))).astype(float) / 255

def old_paper(w, h, base=(226, 208, 168), stain=(150, 104, 58), edge=70, seed=1):
    n = 0.5 * noise(w, h, 160, seed) + 0.3 * noise(w, h, 60, seed + 1) + 0.2 * noise(w, h, 18, seed + 2)
    y, x = np.mgrid[0:h, 0:w]
    d = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)).astype(float)
    k = np.clip(1 - (d + (n - 0.5) * 90) / edge, 0, 1) ** 1.4
    k = np.clip(k + np.clip((n - 0.60) * 2.2, 0, 0.35), 0, 1)[..., None]
    a = np.array(base, float)[None, None] * (0.93 + 0.14 * noise(w, h, 90, seed + 5)[..., None])
    out = a * (1 - k) + np.array(stain, float)[None, None] * k
    burn = np.clip(1 - (d + (n - 0.5) * 60) / (edge * 0.34), 0, 1)[..., None]
    out = out * (1 - 0.72 * burn)
    return Image.fromarray(np.clip(out, 0, 255).astype("uint8"))

def column(im, s, font, size, x, y, step, color, blur=0.0):
    """竖着写一列字，每个字轻重略有不同"""
    lay = Image.new("RGBA", im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(lay)
    f = ImageFont.truetype(font, size)
    if font == SERIF: f.set_variation_by_axes([700])
    for i, c in enumerate(s):
        d.text((x, y + i * step), c, font=f, fill=(*color, 238), anchor="mm")
    if blur: lay = lay.filter(ImageFilter.GaussianBlur(blur))
    im.paste(Image.alpha_composite(im.convert("RGBA"), lay).convert("RGB"))

def seal(im, s, cx, cy, r, color=(176, 34, 38), rot=-6):
    lay = Image.new("L", (4 * r, 4 * r), 0); d = ImageDraw.Draw(lay)
    d.rounded_rectangle((r, r, 3 * r, 3 * r), r // 6, fill=255)
    d.rounded_rectangle((r + r // 9, r + r // 9, 3 * r - r // 9, 3 * r - r // 9), r // 8, outline=0, width=max(2, r // 22))
    f = ImageFont.truetype(SERIF, int(r * 0.80))
    try: f.set_variation_by_axes([800])
    except Exception: pass
    for i, c in enumerate(s):
        d.text((2 * r + (0.46 if i < 2 else -0.46) * r, 2 * r + (-0.46 if i % 2 == 0 else 0.46) * r), c, font=f, fill=0, anchor="mm")
    lay = lay.rotate(rot, resample=Image.BICUBIC)
    n = Image.fromarray((np.clip((noise(4 * r, 4 * r, 9, 3) - 0.18) * 4, 0, 1) * 255).astype("uint8"))
    lay = ImageChops.multiply(lay, n)
    im.paste(Image.new("RGB", lay.size, color), (cx - 2 * r, cy - 2 * r), lay.point(lambda v: int(v * 0.92)))

def circuit(im, paths, color=(92, 178, 190), w=5):
    d = ImageDraw.Draw(im)
    for p in paths:
        d.line(p, fill=color, width=w, joint="curve")
        for q in (p[0], p[-1]): d.ellipse((q[0] - w * 2, q[1] - w * 2, q[0] + w * 2, q[1] + w * 2), outline=color, width=w - 1)

def crack(im, pts, color=(70, 44, 26), w=5):
    d = ImageDraw.Draw(im)
    for i in range(len(pts) - 1): d.line([pts[i], pts[i + 1]], fill=color, width=max(2, int(w * (1 - i / len(pts)) + 1)))

def ticket(path):
    W, H = 760, 1320
    im = old_paper(W, H, edge=84)
    d = ImageDraw.Draw(im)
    blue = (58, 70, 92)
    d.rectangle((84, 96, W - 84, H - 110), outline=blue, width=9)
    d.rectangle((102, 114, W - 102, H - 128), outline=blue, width=3)
    d.line((102, 300, W - 102, 300), fill=blue, width=5)
    for x in (238, W - 238): d.line((x, 300, x, H - 128), fill=blue, width=3)
    f = ImageFont.truetype(ZM, 168)
    d.text((W / 2, 206), "长生", font=f, fill=blue, anchor="mm")
    column(im, "活当一件", ZM, 236, W // 2, 440, 214, (28, 24, 26))
    column(im, "凭票取赎", SERIF, 62, W - 170, 400, 92, blue)
    column(im, "过期不候", SERIF, 62, W - 170, 800, 92, blue)
    column(im, "当期明日", SERIF, 62, 170, 400, 92, blue)
    seal(im, "长生当铺", 196, 1016, 104)
    circuit(im, [[(40, 420), (40, 560), (66, 600), (66, 700)], [(W - 42, 900), (W - 42, 1040), (W - 70, 1080), (W - 70, 1150)], [(470, H - 60), (600, H - 60), (640, H - 92)]])
    crack(im, [(0, 690), (58, 706), (96, 690), (150, 720), (186, 712)])
    crack(im, [(W, 360), (W - 52, 372), (W - 88, 356), (W - 128, 380)])
    im.save(path)

def strip(path):
    """账本封面上的签条"""
    W, H = 300, 880
    im = old_paper(W, H, base=(232, 220, 190), edge=40, seed=9)
    d = ImageDraw.Draw(im)
    d.rectangle((26, 26, W - 26, H - 26), outline=(44, 40, 40), width=6)
    column(im, "长生账", ZM, 236, W // 2, 190, 240, (28, 24, 26))
    im.save(path)

def page(path, seed=21):
    """撕下来的半页：一列列小字，几笔朱批"""
    W, H = 900, 1200
    im = old_paper(W, H, base=(230, 216, 182), edge=46, seed=seed)
    d = ImageDraw.Draw(im)
    for i in range(1, 8): d.line((i * 112, 60, i * 112, H - 60), fill=(150, 74, 62), width=3)
    r = random.Random(4)
    words = "当银死活赎期利本收讫衣箱镜剑铜玉簪琴扇炉"
    for c in range(8):
        n = r.randint(6, 10)
        column(im, "".join(r.choice(words) for _ in range(n)), ZM, 92, 56 + c * 112, 120, 104, (40, 34, 34))
    im.save(path)

if __name__ == "__main__":
    Path(OUT).mkdir(parents=True, exist_ok=True)
    ticket(f"{OUT}/t_ticket.png")
    strip(f"{OUT}/t_strip.png")
    page(f"{OUT}/t_page.png")
