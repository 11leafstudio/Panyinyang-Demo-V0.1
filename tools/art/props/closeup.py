#!/usr/bin/env python3
"""近景用的立绘：登场和化形时，镜头推到脸上，原来的立绘放大两三倍会糊，这里照原图放大一份，只留镜头里看得见的上半截。

用法：closeup.py <装了 ncnn 的 python> <放大模型目录> <仓库根目录> [只做哪几张]
"""
import os
import subprocess
import sys
import tempfile

import cv2
import numpy as np
from PIL import Image

NCNN, MODELS, ROOT = sys.argv[1:4]
HERE = os.path.dirname(os.path.abspath(__file__))
DIR = f"{ROOT}/assets/02_Characters_and_Enemies"
# 名字：留上面几分之几，放大几倍。留多少要和 scripts/view/limelight.gd 里的 NEAR 一致
JOBS = {"censer": (1.0, 2.6), "hero_yang": (0.48, 3.0), "hero_yin": (0.48, 3.0), "wuchang": (0.54, 2.0), "froststring": (0.46, 2.0)}


def big(im, tmp):
    src, dst = f"{tmp}/src.png", f"{tmp}/dst.png"
    im.convert("RGB").save(src)
    for _ in range(12):
        if subprocess.run([NCNN, f"{HERE}/upscale.py", MODELS, src, dst]).returncode == 0: return Image.open(dst).convert("RGB")
    sys.exit("放大一直对不上")


def bleed(a):
    """透明的地方填上近旁的颜色，放大时边上才不会带出黑边"""
    rgb, m = a[..., :3].astype(float), (a[..., 3:] > 24).astype(float)
    out, have = rgb * m, m.copy()
    for r in (2, 4, 8, 16, 32, 64):
        w = cv2.blur(have, (r * 2 + 1, r * 2 + 1))[..., None]
        fill = cv2.blur(out * have, (r * 2 + 1, r * 2 + 1)) / np.maximum(w, 1e-4)
        new = (have < 0.5) & (w > 1e-3)
        out = np.where(new, fill, out)
        have = np.where(new, 1.0, have)
    return out.clip(0, 255).astype(np.uint8)


with tempfile.TemporaryDirectory() as tmp:
    for name in sys.argv[4:] or JOBS:
        part, k = JOBS[name]
        im = Image.open(f"{DIR}/{name}.webp").convert("RGBA")
        im = im.crop((0, 0, im.width, round(im.height * part)))
        a = np.asarray(im)
        size = (round(im.width * k), round(im.height * k))
        rgb = big(Image.fromarray(bleed(a)), tmp).resize(size, Image.LANCZOS)
        alpha = big(Image.merge("RGB", [im.getchannel("A")] * 3), tmp).convert("L").resize(size, Image.LANCZOS)
        rgb.putalpha(alpha)
        rgb.save(f"{DIR}/near_{name}.webp", quality=70, alpha_quality=60, method=6)
        print(name, rgb.size, os.path.getsize(f"{DIR}/near_{name}.webp") // 1024, "KB")
