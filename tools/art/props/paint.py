"""当票、账本、戏单、画像的纸面：旧纸底、栏线、毛笔字、朱印，贴到三维底稿上。

用法：paint.py 输出目录 行书字体 思源宋体（可变字重）
"""
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageOps

OUT, ZM, SERIF = sys.argv[1:4]
ART = Path(__file__).resolve().parents[3] / "assets"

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

def tear(v):
    """戏单撕口离左边多远（占纸宽几成），v 是从下往上。bill.py 照着它剪"""
    return 0.120 + 0.034 * np.sin(v * 9.0 + 0.4) + 0.020 * np.sin(v * 23.0 + 1.0) + 0.012 * np.sin(v * 61.0) + 0.006 * np.sin(v * 149.0)

def bill(path):
    """半张戏单：右边是今晚的戏，左边明晚那半截撕走了，只剩半边字"""
    W, H = 940, 1240
    im = old_paper(W, H, base=(190, 204, 196), stain=(104, 112, 100), edge=52, seed=31)
    d = ImageDraw.Draw(im)
    deep, ink = (44, 74, 82), (24, 26, 30)
    d.rectangle((-20, 62, W - 62, H - 62), outline=deep, width=9)
    d.rectangle((-20, 82, W - 82, H - 82), outline=deep, width=3)
    d.line((0, 252, W - 82, 252), fill=deep, width=5)
    f = ImageFont.truetype(ZM, 150)
    d.text((540, 168), "长桥灯会", font=f, fill=deep, anchor="mm")
    for x in (322, 690): d.line((x, 252, x, H - 82), fill=deep, width=3)
    column(im, "今晚", ZM, 150, 774, 350, 136, (168, 34, 38))
    column(im, "末折灭灯", SERIF, 58, 774, 700, 84, ink)
    column(im, "无面戏", ZM, 330, 506, 424, 292, ink)
    column(im, "班主", SERIF, 50, 264, 330, 64, deep)
    column(im, "刀客　无名", SERIF, 50, 264, 540, 64, ink)
    column(im, "提线", SERIF, 50, 264, 930, 64, deep)
    column(im, "四人", SERIF, 50, 264, 1060, 60, ink)
    column(im, "明晚", ZM, 260, 120, 420, 250, ink)
    column(im, "判官", ZM, 260, 120, 940, 230, ink)
    seal(im, "长桥灯会", 774, 1096, 74)
    a = np.asarray(im).astype(float)          # 撕口露出发白的纸芯
    y, x = np.mgrid[0:H, 0:W]
    k = np.clip(1 - (x / W - tear(1 - y / H)) / (0.022 + 0.014 * noise(W, H, 14, 8)), 0, 1)[..., None] * 0.9
    Image.fromarray((a * (1 - k) + np.array([232, 236, 228.]) * k).astype("uint8")).save(path)

FACES = {"songstress": (590, 58, 770, 300), "monk": (968, 424, 1136, 650), "coroner": (968, 72, 1136, 298), "judge": (186, 412, 378, 670), "blank": (206, 50, 374, 276)}

def portrait(path, who, word, seed):
    """照口述画下的人像：原画像去色，洇进旧纸。blank 那张没有五官"""
    W, H = 640, 860
    im = old_paper(W, H, base=(226, 214, 186), stain=(140, 104, 66), edge=44, seed=seed)
    src = Image.open(ART / "02_Characters_and_Enemies/portraits.webp").convert("L").crop(FACES[who])
    if who == "blank":
        m = Image.new("L", src.size, 0)
        ImageDraw.Draw(m).ellipse((48, 66, 116, 152), fill=255)
        src.paste(206, (0, 0), m.filter(ImageFilter.GaussianBlur(2.5)))
    w, h = 520, 700
    face = np.asarray(ImageOps.fit(src, (w, h), Image.LANCZOS).filter(ImageFilter.UnsharpMask(3, 120, 2))).astype(float) / 255
    y, x = np.mgrid[0:h, 0:w]
    r = np.hypot((x / w - 0.5) / 0.52, (y / h - 0.47) / 0.54) + (noise(w, h, 90, seed + 3) - 0.5) * 0.35 + (noise(w, h, 22, seed + 4) - 0.5) * 0.12
    k = (np.clip((1.0 - r) / 0.30, 0, 1) * (1 - np.clip(face * 1.25 - 0.06, 0, 1)) * 0.96)[..., None]
    a = np.asarray(im).astype(float)
    a[60:60 + h, 60:60 + w] = a[60:60 + h, 60:60 + w] * (1 - k) + np.array([22, 24, 30.]) * k
    im = Image.fromarray(a.clip(0, 255).astype("uint8"))
    ImageDraw.Draw(im).rectangle((26, 26, W - 26, H - 26), outline=(60, 52, 48), width=5)
    column(im, word, ZM, 74, W - 74, 92, 70, (34, 30, 32))
    seal(im, "长桥灯会", 92, H - 92, 48)
    if who == "blank":
        for p in ([(190, 300), (190, 236), (254, 236)], [(386, 236), (450, 236), (450, 300)], [(450, 470), (450, 534), (386, 534)], [(254, 534), (190, 534), (190, 470)]): ImageDraw.Draw(im).line(p, fill=(64, 160, 178), width=7)
    im.save(path)

def moon(path):
    """戏台上的画幕：桥景里那轮月，画在旧绢上"""
    a = Image.open(ART / "03_Stages_and_Scenes/stage_bridge.webp").convert("L").crop((560, 20, 1060, 358))
    ImageOps.colorize(a, (38, 32, 28), (226, 210, 176), mid=(128, 112, 90)).save(path)

if __name__ == "__main__":
    Path(OUT).mkdir(parents=True, exist_ok=True)
    ticket(f"{OUT}/t_ticket.png")
    strip(f"{OUT}/t_strip.png")
    page(f"{OUT}/t_page.png")
    bill(f"{OUT}/t_bill.png")
    for who, word, seed in (("songstress", "其七", 41), ("monk", "廿三", 43), ("coroner", "卅一", 47), ("judge", "六十", 53), ("blank", "百人", 59)): portrait(f"{OUT}/t_{who}.png", who, word, seed)
    moon(f"{OUT}/t_moon.png")
