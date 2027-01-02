#!/usr/bin/env python3
"""后加的美术件：证物、毛笔、判决牌的人物特写、夜访的半身像、专属嫌疑人、死者、主角的半身像、墨蛉群、当铺和听雨亭的背景、桥头戏台、终卷的镜中长街。全部出自原有图版或本目录的底稿，画风才对得上。

用法：make.py <能 import bpy 的 python> <放大模型目录> <行书字体> <思源宋体> <临时目录> [只做这几样…]
放大模型用 Real-ESRGAN 发布的 realesrgan-x4plus-anime（ncnn 版），不进仓库。
"""
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ART, ATLAS = ROOT / "assets", ROOT / "assets/atlas"
BPY, MODELS, ZM, SERIF, TMP = sys.argv[1:6]
TMP = Path(TMP)
PROPS = ["chest", "keys", "ticket", "ledger",         # 一行一案：当铺案、听雨亭案、长桥案
         "stone", "rope", "incense", "clock",
         "bill", "faces"]
CELL = 300                              # 证物图版每格多大
PLACES = {"shop": (27, 21, 660, 364),   # 几处场景在图版里的位置
          "stage_pavilion": (684, 22, 1316, 366)}


def upscale(im):
    """放大四倍。原有图版的线条就是这样补清楚的"""
    src, dst = TMP / "up_src.png", TMP / "up_dst.png"
    im.convert("RGB").save(src)
    for _ in range(16):
        code = subprocess.run([sys.executable, HERE / "upscale.py", MODELS, src, dst]).returncode
        if code == 0: return Image.open(dst).convert("RGB")
        assert code == 3, "放大没有跑起来"
    raise RuntimeError("放大之后一直和原图对不上")


def atlas(name, sheet, x, y, w, h):
    (ATLAS / f"{name}.tres").write_text(
        f'[gd_resource type="AtlasTexture" format=3]\n\n[ext_resource type="Texture2D" path="res://assets/{sheet}" id="1"]\n\n'
        f'[resource]\natlas = ExtResource("1")\nregion = Rect2({x}, {y}, {w}, {h})\n', encoding="utf-8")


def finish(path):
    """渲染稿缩小再放大，线和色块就和原图版一样干净"""
    im = Image.open(path).convert("RGBA")
    im = im.crop(im.getbbox())
    k = 300 / max(im.size)
    small = ImageOps.expand(im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS), 12, (0, 0, 0, 0))
    flat = Image.new("RGBA", small.size, (38, 42, 50, 255))
    flat.alpha_composite(small)
    up = ImageEnhance.Contrast(upscale(flat)).enhance(1.04).convert("RGBA")
    a = Image.new("L", up.size, 0)
    a.paste(im.resize(((small.width - 24) * 4, (small.height - 24) * 4), Image.LANCZOS).getchannel("A"), (48, 48))
    up.putalpha(a)
    up = up.crop(up.getbbox())
    k = (CELL - 10) / max(up.size)
    return up.resize((round(up.width * k), round(up.height * k)), Image.LANCZOS)


def props():
    subprocess.run([sys.executable, HERE / "paint.py", TMP, ZM, SERIF], check=True)
    name = "06_Godot_VFX_and_Slicing/props_evidence_2.webp"
    sheet = Image.new("RGBA", (CELL * 4, CELL * -(-len(PROPS) // 4)), (0, 0, 0, 0))
    for i, n in enumerate(PROPS):
        raw = TMP / f"{n}.png"
        if not raw.exists():                # 渲染最慢，渲过的留着；改了哪一件，删掉它的底稿再来
            subprocess.run([BPY, HERE / f"{n}.py", raw, TMP, ZM, "64", "1024"], check=True, stdout=subprocess.DEVNULL)
        im = finish(raw)
        x, y = CELL * (i % 4) + (CELL - im.width) // 2, CELL * (i // 4) + (CELL - im.height) // 2
        sheet.alpha_composite(im, (x, y))
        atlas(f"ev_{n}", name, x, y, *im.size)
    sheet.save(ART / name, quality=90, method=6)


def persons():
    """判决牌：从画像里取一处特写，都避开画框"""
    src = Image.open(ART / "02_Characters_and_Enemies/portraits.webp").convert("RGB")
    name, w, h = "05_Cards_UI_and_Icons/persons.webp", 324, 458
    at = {"pawnbroker": (612, 480, 768, 701), "coroner": (1087, 118, 1205, 285), "diviner": (140, 116, 262, 289),
          "songstress": (606, 70, 758, 285), "monk": (1090, 536, 1204, 697), "judge": (188, 414, 374, 677)}
    sheet = Image.new("RGB", (w * 3, h * 2))
    for i, (n, box) in enumerate(at.items()):
        x, y = w * (i % 3), h * (i // 3)
        sheet.paste(ImageOps.fit(upscale(src.crop(box)), (w, h), Image.LANCZOS), (x, y))
        atlas(f"pn_{n}", name, x, y, w, h)
    sheet.save(ART / name, quality=86, method=6)


def visitors():
    """夜访时的半身像：画像去掉画框，放大。桌面上的小画像仍用原图版"""
    src = Image.open(ART / "02_Characters_and_Enemies/portraits.webp").convert("RGB")
    name, n = "02_Characters_and_Enemies/visitors.webp", 480
    at = {"pawnbroker": (527, 408), "coroner": (916, 57), "diviner": (138, 57), "songstress": (527, 57), "monk": (916, 408), "judge": (138, 408)}
    sheet = Image.new("RGB", (n * 3, n * 2))
    for i, (who, (x, y)) in enumerate(at.items()):
        to = n * (i % 3), n * (i // 3)
        sheet.paste(upscale(src.crop((x + 12, y + 12, x + 279, y + 279))).resize((n, n), Image.LANCZOS), to)
        atlas(f"hd_{who}", name, *to, n, n)
    sheet.save(ART / name, quality=84, method=6)


def framed(im):
    """给方方正正的一幅画像套上原图版的画框"""
    a = np.asarray(Image.open(ART / "02_Characters_and_Enemies/portraits.webp").convert("RGB")).astype(float)
    frame = np.median([a[y:y + 291, x:x + 291] for x in (138, 527, 916) for y in (57, 408)], 0)        # 六幅叠在一起取中数，剩下的就是画框
    frame[145:] = frame[145::-1]                                       # 六个人的衣摆都压在下边框上，下半截照上半截翻过来
    y, x = np.mgrid[0:291, 0:291]
    x, y = np.minimum(x, 290 - x), np.minimum(y, 290 - y)
    edge = np.clip(np.maximum(np.maximum(3.2 - np.minimum(x, y), 13 - x - y), (5.5 - np.minimum(x, y)) * (np.maximum(x, y) < 46)), 0, 1)[..., None]
    return Image.fromarray((np.asarray(im.resize((291, 291), Image.LANCZOS)) * (1 - edge) + frame * edge).clip(0, 255).astype(np.uint8))


def guests():
    """专属嫌疑人，还有重画过的瓷面歌姬：一人一张图版，从左到右是夜访的半身像、判决牌的特写、桌面上带框的小画像。
    画像存成临时目录里的 guest_<谁>.png，正方形，背景纯灰墨，没有边框；目录里没有的人，这次不做。
    歌姬的三样盖过 persons 和 visitors 从原图版裁的，所以排在它们后面；单独重跑那两样，这一样也要跟着跑"""
    at = {"scribe": (.34, .56, .74), "timekeeper": (.28, .15, .78), "painter": (.28, .15, .90), "songstress": (.24, .14, .74)}    # 特写取在画像的哪里：左、上、右，按整幅的几成算。要紧的东西放在上半截，下半截压着字
    for who, (left, top, right) in at.items():
        raw, name = TMP / f"guest_{who}.png", f"02_Characters_and_Enemies/guest_{who}.webp"
        if not raw.exists():
            print(f"没有 {raw.name}，这次不做")
            continue
        im = Image.open(raw).convert("RGB")
        n = im.width
        sheet = Image.new("RGB", (480 + 324 + 291, 480))
        sheet.paste(im.crop((round(n * 12 / 291), round(n * 12 / 291), round(n * 279 / 291), round(n * 279 / 291))).resize((480, 480), Image.LANCZOS), (0, 0))
        tall = Image.fromarray(np.pad(np.asarray(im), ((0, n // 4), (0, 0), (0, 0)), "reflect"))               # 特写越过下沿的那一段在字底下，翻一截过去补上
        sheet.paste(tall.crop((round(n * left), round(n * top), round(n * right), round(n * (top + (right - left) * 458 / 324)))).resize((324, 458), Image.LANCZOS), (480, 0))
        sheet.paste(framed(im), (804, 0))
        sheet.save(ART / name, quality=88, method=6)
        for part, *box in [("hd", 0, 0, 480, 480), ("pn", 480, 0, 324, 458), ("face", 804, 0, 291, 291)]: atlas(f"{part}_{who}", name, *box)


def dead():
    """三桩旧案的死者：只用小画像，三人拼成一张。画像存成临时目录里的 dead_<谁>.png，要求同上，取头和肩"""
    name, at = "02_Characters_and_Enemies/dead.webp", {"bookkeeper": (.10, .01, .90), "ringer": (.10, .05, .90), "headman": (.10, .02, .90)}
    sheet = Image.new("RGB", (291 * 3, 291))
    for i, (who, (left, top, right)) in enumerate(at.items()):
        im = Image.open(TMP / f"dead_{who}.png").convert("RGB")
        n = im.width
        sheet.paste(framed(im.crop((round(n * left), round(n * top), round(n * right), round(n * (top + right - left))))), (291 * i, 0))
        atlas(f"face_{who}", name, 291 * i, 0, 291, 291)
    sheet.save(ART / name, quality=88, method=6)


def selves():
    """主角的半身像：取自四张立绘的上半身，底色照六人画像调成一片灰墨。终卷里六个位置上坐的都是他"""
    name, n = "02_Characters_and_Enemies/selves.webp", 480
    at = {"calm": (82, 2, 348, 268), "guard": (206, 0, 620, 414), "yang": (160, 22, 440, 302), "yin": (64, 12, 350, 298)}
    sheet = Image.new("RGB", (n * 2, n * 2))
    for i, (who, box) in enumerate(at.items()):
        m = 267
        y, x = np.mgrid[0:m, 0:m] / m
        smoke = 0.55 * noise(m, m, 64, 21 + i) + 0.30 * noise(m, m, 24, 31 + i) + 0.15 * noise(m, m, 8, 41 + i)
        low = np.clip((y - 0.28) / 0.72, 0, 1)                         # 上暗下亮，两边暗角
        v = 32 + 185 * np.clip((smoke - 0.50 + 0.42 * low) / 0.5, 0, 1) * (0.28 + 0.72 * low) * (1 - 0.55 * np.clip(np.hypot(x - .5, y - .62) * 1.5 - .35, 0, 1))
        back = Image.fromarray(np.repeat(v[..., None], 3, -1).clip(0, 255).astype(np.uint8)).convert("RGBA")
        body = Image.open(ART / f"02_Characters_and_Enemies/hero_{who}.webp").convert("RGBA")
        if who == "guard": ImageDraw.Draw(body).polygon([(0, 0), (300, 0), (300, 100), (235, 226), (0, 226)], fill=(0, 0, 0, 0))  # 悬在一旁的折扇会被切掉半边，不要它
        body = body.crop(box).resize((m, m), Image.LANCZOS)
        ink = Image.new("RGBA", (m, m), (12, 13, 16, 0))               # 人身后垫一圈淡墨，和底色分开
        ink.putalpha(body.getchannel("A").filter(ImageFilter.GaussianBlur(7)).point(lambda a: a * 7 // 10))
        back.alpha_composite(ink)
        back.alpha_composite(body)
        to = n * (i % 2), n * (i // 2)
        sheet.paste(upscale(back).resize((n, n), Image.LANCZOS), to)
        atlas(f"self_{who}", name, *to, n, n)
    sheet.save(ART / name, quality=86, method=6)


def mirror():
    """终卷的长街：桥头那条街沿着月亮对折，左边照旧是朱灯，右边的灯一律换成寒银"""
    src = Image.open(ART / "03_Stages_and_Scenes/stage_bridge.webp").convert("RGB")
    mid = 853                                                          # 月亮的正中，当作镜面
    w = 1344 - 2 * (1344 - mid) if mid < 672 else 672
    left = src.crop((mid - w, 0, mid, src.height))
    a = np.asarray(ImageOps.mirror(left)).astype(float)
    red = np.clip((a[..., 0] - np.maximum(a[..., 1], a[..., 2]) - 14) / 46, 0, 1)[..., None]
    cold = np.stack([a[..., 0] * .46 + a[..., 1] * .2, a[..., 0] * .80 + a[..., 1] * .2, a[..., 0] * .93 + a[..., 2] * .2], -1)
    right = Image.fromarray((a * (1 - red) + cold * red).clip(0, 255).astype(np.uint8))
    both = Image.new("RGB", (w * 2, src.height))
    both.paste(left, (0, 0))
    both.paste(right, (w, 0))
    ImageOps.fit(upscale(both), (1600, 900), Image.LANCZOS).save(ART / "03_Stages_and_Scenes/stage_mirror.webp", quality=84, method=6)


def swarm():
    """同一只墨蛉按远近摆成一群：远的小而淡，近的大而实，红眼不压暗"""
    mite = Image.open(ART / "02_Characters_and_Enemies/inkmite.webp").convert("RGBA")
    out = Image.new("RGBA", (1240, 920), (0, 0, 0, 0))
    for x, y, k, flip, turn, dim, alpha in [      # 脚底中点、大小、翻面、歪几度、明暗、浓淡
            (640, 330, .29, False, -5, .46, .74), (905, 395, .33, False, 4, .52, .82), (395, 405, .33, True, 6, .52, .82),
            (1000, 655, .44, False, -4, .74, .96), (250, 690, .43, False, 5, .74, .96), (745, 840, .52, True, -3, .90, 1), (500, 905, .62, False, 0, 1, 1)]:
        m = (ImageOps.mirror(mite) if flip else mite).resize((round(mite.width * k), round(mite.height * k)), Image.LANCZOS).rotate(turn, Image.BICUBIC, expand=True)
        a = np.asarray(m).astype(float)
        red = np.clip((a[..., 0] - np.maximum(a[..., 1], a[..., 2])) / 90, 0, 1)[..., None]
        a[..., :3] *= dim + (1 - dim) * red * .8
        a[..., 3] *= alpha
        out.alpha_composite(Image.fromarray(a.clip(0, 255).astype(np.uint8)), (max(0, round(x - m.width / 2)), max(0, y - m.height)))
    out.crop(out.getbbox()).save(ART / "02_Characters_and_Enemies/swarm.webp", quality=88, method=6)


def places():
    """当铺内景、听雨亭：取场景图版里的那一格，放大。已经有的不重做"""
    src = Image.open(ART / "03_Stages_and_Scenes/locations.webp").convert("RGB")
    for name, box in PLACES.items():
        to = ART / f"03_Stages_and_Scenes/{name}.webp"
        if not to.exists(): ImageOps.fit(upscale(src.crop(box)), (1600, 900), Image.LANCZOS).save(to, quality=84, method=6)


def noise(w, h, cell, seed):
    g = (np.random.default_rng(seed).random((h // cell + 3, w // cell + 3)) * 255).astype(np.uint8)
    return np.asarray(Image.fromarray(g).resize((w + 2 * cell, h + 2 * cell), Image.BICUBIC).crop((cell, cell, cell + w, cell + h))).astype(float) / 255


def theatre():
    """桥头戏台：三维底稿叠在原有桥景的天上，去色上雾，放大清线，再补灯的光晕和雨丝。匾和对联的字不过放大模型，免得笔画变形"""
    w, h, mist = 1600, 900, np.array([112, 125, 133.])
    raw = TMP / "theatre.png"
    if not raw.exists(): subprocess.run([BPY, HERE / "theatre.py", raw, TMP, ZM, "24", "1600"], check=True, stdout=subprocess.DEVNULL)
    f = np.asarray(Image.open(raw).convert("RGBA")).astype(float)
    far = np.asarray(Image.open(TMP / "theatre_far.png").convert("L")).astype(float)[..., None] / 255
    sky = np.asarray(ImageOps.mirror(Image.open(ART / "03_Stages_and_Scenes/stage_bridge.webp").convert("RGB")).resize((w, h), Image.LANCZOS)).astype(float)
    sky = np.concatenate([sky, sky[:, ::-1]], 1)[:, 350:350 + w]      # 月亮挪到戏台左边
    y = np.linspace(0, 1, h)[:, None, None]
    k = np.clip((y - 0.30) / 0.36, 0, 1) ** 1.2 * 0.88
    sky = sky * (1 - k) + mist * k
    rgb, a = f[..., :3], f[..., 3:] / 255
    r, g, b = rgb[..., :1], rgb[..., 1:2], rgb[..., 2:]
    keep = np.maximum(np.clip((r - np.maximum(g, b) * 1.35 - 6) / 50, 0, 1), np.clip((np.minimum(g, b) - r - 25) / 50, 0, 1))      # 红和青留着，其余褪成墨色
    t = np.clip((rgb * [.3, .55, .15]).sum(-1, keepdims=True) / 255 * 1.18 - 0.02, 0, 1)
    grey = (t * t * (3 - 2 * t) * 0.55 + t * 0.45) * 255 * np.array([.90, 1.0, 1.06])
    rgb = (0.34 * rgb + 0.66 * grey) * (1 - keep) + rgb * keep
    a = a * (1 - np.clip((far - 0.14) / 0.62, 0, 1) ** 0.9)           # 越远越淡进天色里
    im = sky * (1 - a) + rgb * a
    cloud = (0.5 * noise(w, h, 190, 1) + 0.3 * noise(w, h, 80, 2) + 0.2 * noise(w, h, 34, 3))[..., None]
    band = 0.62 * np.exp(-((y - 0.665) / 0.055) ** 2) * np.clip((cloud - 0.34) * 2.6, 0, 1) * np.clip((far - 0.09) * 9, 0, 1)
    flat = Image.fromarray((im * (1 - band) + mist * 1.06 * band).clip(0, 255).astype(np.uint8))
    im = upscale(flat.resize((1066, 600), Image.LANCZOS)).resize((w, h), Image.LANCZOS)
    signs = Image.new("L", (w, h), 0)
    for box in [(884, 300, 1096, 368), (656, 368, 690, 582), (1242, 380, 1270, 582)]: ImageDraw.Draw(signs).rectangle(box, fill=255)
    im.paste(flat, (0, 0), signs.filter(ImageFilter.GaussianBlur(3)))
    im = np.asarray(im).astype(float)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    hot = (np.clip((r - np.maximum(g, b) - 70) / 90, 0, 1) * np.clip((r - 120) / 100, 0, 1))[..., None] * np.array([255, 70, 42.])
    hot = Image.fromarray(hot.astype(np.uint8))
    for blur, much in ((7, .35), (22, .45), (60, .55)): im = 255 - (255 - im) * (255 - much * np.asarray(hot.filter(ImageFilter.GaussianBlur(blur))).astype(float)) / 255
    q, rain = np.random.default_rng(4), Image.new("L", (w, h), 0)
    for _ in range(150):
        x, top, l = q.uniform(-60, w), q.uniform(-40, h * .92), q.uniform(26, 92)
        ImageDraw.Draw(rain).line((x, top, x + l * .24, top + l), fill=int(q.uniform(26, 88)), width=1 if q.random() < .75 else 2)
    rain = np.asarray(rain.filter(ImageFilter.GaussianBlur(.6))).astype(float)[..., None] / 255
    im = im * (1 - rain) + np.array([205, 218, 224.]) * rain
    yy, xx = np.mgrid[0:h, 0:w]
    im *= (1 - 0.42 * np.clip((np.hypot((xx / w - .5) * 1.15, (yy / h - .47) * 1.1) - .47) / .40, 0, 1) ** 1.4)[..., None]
    Image.fromarray(im.clip(0, 255).astype(np.uint8)).save(ART / "03_Stages_and_Scenes/stage_opera.webp", quality=84, method=6)


def puppet():
    """无面戏傀：它学的是你，所以用主角那张没有用过的守势立绘翻过来改。脸换成主角自己的无面银盔，红光换成青光，几根线从暗处提着，腿往下散成墨"""
    who = ART / "02_Characters_and_Enemies"
    src = Image.open(who / "hero_guard.webp").convert("RGBA")
    w, h = src.size
    rgb, a = np.asarray(src).astype(float)[..., :3], src.getchannel("A")
    lum = (rgb * [.3, .55, .15]).sum(-1, keepdims=True)
    r, g, b = rgb[..., :1], rgb[..., 1:2], rgb[..., 2:]
    hot, ice = np.clip((r - np.maximum(g, b) - 10) / 50, 0, 1), np.clip((np.minimum(g, b) - r - 10) / 50, 0, 1)
    grey = np.clip(lum / 255 * 0.99 - 0.02, 0, 1) ** 1.18 * 246 * np.array([.94, 1.0, 1.04])
    cold = grey * (1 - hot) + (lum * 0.5 + r * np.array([.20, .66, .74])) * hot
    cold = cold * (1 - ice) + rgb * ice
    im = Image.fromarray(cold.clip(0, 255).astype(np.uint8)).convert("RGBA")
    hood = Image.new("L", (w * 4, h * 4), 0)                                   # 兜帽里面涂黑，再放进银盔
    ImageDraw.Draw(hood).polygon([(x * 4, y * 4) for x, y in [(379, 96), (394, 80), (412, 71), (428, 66), (446, 61), (461, 72), (468, 92), (471, 112), (466, 132), (454, 150), (440, 168), (420, 176), (400, 170), (386, 152), (378, 128), (375, 110)]], fill=255)
    im.paste((13, 15, 20), (0, 0), hood.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.2)))
    calm = Image.open(who / "hero_calm.webp").convert("RGBA")
    dark = Image.new("RGBA", calm.size, (20, 22, 28, 255))
    dark.alpha_composite(calm)
    face = ImageEnhance.Brightness(ImageEnhance.Color(upscale(dark.crop((196, 28, 260, 108)))).enhance(0.4)).enhance(1.16)
    cut = Image.new("L", face.size, 0)
    ImageDraw.Draw(cut).polygon([((140 + x / 7 - 196) * 4, (y / 7 - 28) * 4) for x, y in [(700, 262), (748, 290), (778, 345), (776, 440), (742, 560), (692, 682), (655, 714), (600, 706), (540, 672), (468, 612), (436, 560), (478, 500), (556, 392), (620, 306)]], fill=255)
    for line in ([(706, 300), (690, 368), (722, 430), (700, 500), (716, 560)], [(722, 430), (752, 448)], [(690, 368), (660, 396)]):       # 银盔上的裂纹
        ImageDraw.Draw(face).line([((140 + x / 7 - 196) * 4, (y / 7 - 28) * 4) for x, y in line], fill=(120, 232, 246), width=4)
    k = 1.66 / 4
    face.putalpha(cut.filter(ImageFilter.GaussianBlur(2)))
    face = face.resize((round(face.width * k), round(face.height * k)), Image.LANCZOS).rotate(-2, Image.BICUBIC, expand=True)
    im.alpha_composite(face, (430 - face.width // 2, 117 - face.height // 2))
    im.putalpha(a)
    im = ImageOps.mirror(im)
    # 提线：拴在兜帽、两肩、两腕、两膝上
    top, s = 176, 3
    big = Image.new("RGBA", (w, h + top), (0, 0, 0, 0))
    line = Image.new("L", (w * s, (h + top) * s), 0)
    knots = [(352, 12, 372), (262, 176, 318), (474, 186, 430), (92, 214, 214), (640, 292, 560), (196, 676, 268), (588, 640, 500)]
    for x, y, up in knots: ImageDraw.Draw(line).line((up * s, 0, x * s, (y + top) * s), fill=255, width=4)
    fade = np.clip(np.linspace(0, 1, h + top) / 0.20, 0, 1)[:, None, None]
    strings = np.asarray(line.resize(big.size, Image.LANCZOS)).astype(float)[..., None] / 255 * fade
    behind = Image.fromarray(np.concatenate([np.ones((h + top, w, 3)) * [150, 236, 248], strings * 235], -1).astype(np.uint8))
    big.alpha_composite(im, (0, top))
    front = np.asarray(behind).astype(float)
    front[..., 3] *= 0.78
    big.alpha_composite(Image.fromarray(front.astype(np.uint8)))
    for x, y, _ in knots:
        dot = Image.new("RGBA", (26 * s, 26 * s), (0, 0, 0, 0))
        ImageDraw.Draw(dot).ellipse((5 * s, 5 * s, 21 * s, 21 * s), fill=(20, 24, 30, 255), outline=(9, 11, 14, 255), width=4)
        ImageDraw.Draw(dot).ellipse((9 * s, 9 * s, 17 * s, 17 * s), outline=(140, 236, 248, 255), width=5)
        big.alpha_composite(dot.resize((26, 26), Image.LANCZOS), (x - 13, y + top - 13))
    # 腿往下散成墨：先碎成片，再淡掉，碎边发黑
    v = np.asarray(big).astype(float)
    H = h + top
    grain = 0.50 * noise(w, H, 70, 5) + 0.32 * noise(w, H, 26, 6) + 0.18 * noise(w, H, 9, 7)
    low = np.clip((np.arange(H) / H - 0.72) / 0.26, 0, 1)[:, None]
    left = np.clip((grain - low * 0.86 + 0.02) / 0.05, 0, 1)
    left = np.where(low > 0, left, 1)
    v[..., :3] *= np.where(low > 0, np.clip((grain - low * 0.86 - 0.01) / 0.10, 0.12, 1), 1)[..., None]
    v[..., 3] *= left
    # 青光的晕
    lit = (np.clip((np.minimum(v[..., 1], v[..., 2]) - v[..., 0] - 42) / 60, 0, 1) * v[..., 3]).astype(np.uint8)
    halo = sum(np.asarray(Image.fromarray(lit).filter(ImageFilter.GaussianBlur(n))).astype(float) * m for n, m in ((4, .35), (13, .55), (30, .60)))[..., None] / 255
    halo = np.clip(halo, 0, 1)
    a = v[..., 3:] / 255
    c = 255 - (255 - v[..., :3]) * (1 - 0.50 * halo * np.array([.25, .80, .92]))
    out = a + halo * 0.60 * (1 - a)
    c = (c * a + np.array([78, 196, 220.]) * halo * 0.60 * (1 - a)) / np.maximum(out, 1e-4)
    im = Image.fromarray(np.concatenate([c.clip(0, 255), out.clip(0, 1) * 255], -1).astype(np.uint8))
    im.crop(im.point(lambda x: 255 if x > 14 else 0).getbbox()).save(who / "puppet.webp", quality=88, method=6)


def brush():
    """定案落笔的那支笔。笔尖朝下，正好在图的底边当中"""
    raw = TMP / "brush.png"
    if not raw.exists(): subprocess.run([BPY, HERE / "brush.py", raw, TMP, ZM, "64", "2048"], check=True, stdout=subprocess.DEVNULL)
    im = Image.open(raw).convert("RGBA")
    im = im.crop(im.getbbox())
    k = 620 / im.height
    small = ImageOps.expand(im.resize((round(im.width * k), 620), Image.LANCZOS), 12, (0, 0, 0, 0))
    flat = Image.new("RGBA", small.size, (38, 42, 50, 255))
    flat.alpha_composite(small)
    up = upscale(flat).convert("RGBA")
    a = Image.new("L", up.size, 0)
    a.paste(im.resize(((small.width - 24) * 4, (small.height - 24) * 4), Image.LANCZOS).getchannel("A"), (48, 48))
    up.putalpha(a)
    up = up.crop(up.getbbox())
    up.resize((round(up.width * 1080 / up.height), 1080), Image.LANCZOS).save(ART / "07_Ink_Kit/brush.webp", quality=88, method=6)


if __name__ == "__main__":
    TMP.mkdir(parents=True, exist_ok=True)
    for job in [props, persons, visitors, guests, dead, selves, mirror, swarm, places, theatre, puppet, brush]:
        if len(sys.argv) < 7 or job.__name__ in sys.argv[6:]: job()
