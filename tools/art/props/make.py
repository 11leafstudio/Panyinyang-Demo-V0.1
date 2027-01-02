#!/usr/bin/env python3
"""后加的美术件：证物、判决牌的人物特写、墨蛉群、当铺背景。全部出自原有图版或本目录的底稿，画风才对得上。

用法：make.py <能 import bpy 的 python> <放大模型目录> <行书字体> <思源宋体> <临时目录> [只做这几样…]
放大模型用 Real-ESRGAN 发布的 realesrgan-x4plus-anime（ncnn 版），不进仓库。
"""
import subprocess
import sys
from pathlib import Path

import ncnn
import numpy as np
from PIL import Image, ImageEnhance, ImageOps

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ART, ATLAS = ROOT / "assets", ROOT / "assets/atlas"
BPY, MODELS, ZM, SERIF, TMP = sys.argv[1:6]
TMP = Path(TMP)
PROPS = ["chest", "keys", "ticket", "ledger",         # 当铺案，后面一行是听雨亭案
         "stone", "rope", "incense", "clock"]
CELL = 300                              # 证物图版每格多大
PLACES = {"shop": (27, 21, 660, 364),   # 几处场景在图版里的位置
          "stage_pavilion": (684, 22, 1316, 366)}


def upscale(im):
    """放大四倍，分块跑。原有图版的线条就是这样补清楚的"""
    a = np.asarray(im.convert("RGB")).astype(np.float32) / 255
    h, w, _ = a.shape
    net = ncnn.Net()
    net.opt.use_vulkan_compute = False
    net.load_param(f"{MODELS}/realesrgan-x4plus-anime.param")
    net.load_model(f"{MODELS}/realesrgan-x4plus-anime.bin")
    t, p, s = 192, 12, 4
    pad = np.pad(a, ((p, p), (p, p), (0, 0)), "reflect")
    out = np.zeros((h * s, w * s, 3), np.float32)
    for y in range(0, h, t):
        for x in range(0, w, t):
            th, tw = min(t, h - y), min(t, w - x)
            ex = net.create_extractor()
            ex.input("data", ncnn.Mat(np.ascontiguousarray(pad[y:y + th + 2 * p, x:x + tw + 2 * p].transpose(2, 0, 1))).clone())
            o = np.array(ex.extract("output")[1], copy=True).transpose(1, 2, 0)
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


if __name__ == "__main__":
    TMP.mkdir(parents=True, exist_ok=True)
    for job in [props, persons, swarm, places]:
        if len(sys.argv) < 7 or job.__name__ in sys.argv[6:]: job()
