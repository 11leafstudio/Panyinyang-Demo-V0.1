#!/usr/bin/env python3
"""用 Real-ESRGAN 的 realesrgan-x4plus-anime 放大四倍，分块跑，每块都和原图核对。

用法：upscale.py <放大模型目录> <原图> <放大后存到哪>
ncnn 在有些机器上，一半的进程会把整块算黑，同一个进程里重算也没有用；换一个进程就好。所以单独成一个脚本，对不上就退出，由 make.py 重来。
"""
import sys

import ncnn
import numpy as np
from PIL import Image

MODELS, SRC, DST = sys.argv[1:4]
T, P, S = 192, 12, 4                    # 每块多大，四周多带几个像素，放大几倍

net = ncnn.Net()
net.opt.use_vulkan_compute = False
net.load_param(f"{MODELS}/realesrgan-x4plus-anime.param")
net.load_model(f"{MODELS}/realesrgan-x4plus-anime.bin")
a = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32) / 255
h, w, _ = a.shape
pad = np.pad(a, ((P, P), (P, P), (0, 0)), "reflect")
out = np.zeros((h * S, w * S, 3), np.float32)
for y in range(0, h, T):
    for x in range(0, w, T):
        th, tw = min(T, h - y), min(T, w - x)
        src = pad[y:y + th + 2 * P, x:x + tw + 2 * P]
        ex = net.create_extractor()
        ex.input("data", ncnn.Mat(np.ascontiguousarray(src.transpose(2, 0, 1))).clone())
        o = np.array(ex.extract("output")[1], copy=True).transpose(1, 2, 0)
        small = o.clip(0, 1).reshape(th + 2 * P, S, tw + 2 * P, S, 3).mean((1, 3))
        off = np.abs(small - src).mean(-1)
        worst = max(off[j:j + 24, i:i + 24].mean() for j in range(0, off.shape[0], 24) for i in range(0, off.shape[1], 24))
        if not worst <= 0.10: sys.exit(3)          # 反着写：算出来不是数（NaN）的，也在这里拦下
        out[y * S:(y + th) * S, x * S:(x + tw) * S] = o[P * S:(P + th) * S, P * S:(P + tw) * S]
Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8)).save(DST)
