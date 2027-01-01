#!/usr/bin/env python3
"""后加的美术件：证物、判决牌的人物特写、墨蛉群、当铺和听雨亭的背景、桥头戏台。全部出自原有图版或本目录的底稿，画风才对得上。

用法：make.py <能 import bpy 的 python> <放大模型目录> <行书字体> <思源宋体> <临时目录> [只做这几样…]
放大模型用 Real-ESRGAN 发布的 realesrgan-x4plus-anime（ncnn 版），不进仓库。
"""
import subprocess
import sys
from pathlib import Path

import ncnn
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
    """放大四倍，分块跑。原有图版的线条就是这样补清楚的"""
    a = np.asarray(im.convert("RGB")).astype(np.float32) / 255
    h, w, _ = a.shape
    net = ncnn.Net()
    net.opt.use_vulkan_compute = False
    net.opt.use_winograd_convolution = False        # 开着它，有时会整块算黑
    net.load_param(f"{MODELS}/realesrgan-x4plus-anime.param")
    net.load_model(f"{MODELS}/realesrgan-x4plus-anime.bin")
    t, p, s = 192, 12, 4
    pad = np.pad(a, ((p, p), (p, p), (0, 0)), "reflect")
    out = np.zeros((h * s, w * s, 3), np.float32)
    for y in range(0, h, t):
        for x in range(0, w, t):
            th, tw = min(t, h - y), min(t, w - x)
            src = pad[y:y + th + 2 * p, x:x + tw + 2 * p]
            ex = net.create_extractor()
            ex.input("data", ncnn.Mat(np.ascontiguousarray(src.transpose(2, 0, 1))).clone())
            o = np.array(ex.extract("output")[1], copy=True).transpose(1, 2, 0)
            off = np.abs(o.clip(0, 1).reshape(th + 2 * p, s, tw + 2 * p, s, 3).mean((1, 3)) - src).mean(-1)
            assert max(off[j:j + 24, i:i + 24].mean() for j in range(0, off.shape[0], 24) for i in range(0, off.shape[1], 24)) < 0.10, f"放大之后和原图对不上：{x}, {y}"
            out[y * s:(y + th) * s, x * s:(x + tw) * s] = o[p * s:(p + th) * s, p * s:(p + tw) * s]
    return Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8))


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


if __name__ == "__main__":
    TMP.mkdir(parents=True, exist_ok=True)
    for job in [props, persons, swarm, places, theatre]:
        if len(sys.argv) < 7 or job.__name__ in sys.argv[6:]: job()
