#!/usr/bin/env python3
"""定案落笔：把每个人的名字按笔顺写出来要用的图和表。

用法：strokes.py <笔顺数据包 hanzi-writer-data 的 tgz>
字形取自 assets/fonts/YYBrush.ttf，人名取自 data/case/people.json。添了人，重跑一遍就有他的字。

出两样东西：
  assets/07_Ink_Kit/strokes.webp   一格一个字，透明度是字形，亮度是这一点写到第几成
  assets/07_Ink_Kit/strokes.json   每个字在第几格，笔尖走哪条路：[写到第几成, 横, 竖]，横竖按一格算

笔顺取自 Make Me a Hanzi（Arphic Public License）的楷书中线。中线只用来认出哪一笔在先：
先套到行书字形的笔画当中，行书上的每一点再归给离它最近的一笔。仓库里不带原数据。
"""
import json
import sys
import tarfile
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/07_Ink_Kit"
HERO = "织墨行者今日"                       # 终卷的署名和日期
N, CELL, COLS = 384, 200, 9             # 先在大图上算，再缩进格子；一行几格
EM = 0.86                               # 字占一格的几成


def glyph(c, font):
    im = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(im)
    b = d.textbbox((0, 0), c, font=font)
    d.text(((N - b[0] - b[2]) / 2, (N - b[1] - b[3]) / 2), c, font=font, fill=255)
    return np.asarray(im, float) / 255


def spine(g):
    """字形笔画的正中，取距离场的脊"""
    m = (g > 0.5).astype(np.uint8)
    far = cv2.distanceTransform(m, cv2.DIST_L2, 5).astype(np.float64)
    ridge = cv2.Laplacian(cv2.GaussianBlur(far, (0, 0), 1.2), cv2.CV_64F)
    return np.argwhere((m > 0) & (ridge < -0.18) & (far > 1.5))[:, ::-1].astype(float)


def even(p, step):
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    q = np.linspace(0, s[-1], max(2, int(s[-1] / step) + 1))
    return np.c_[np.interp(q, s, p[:, 0]), np.interp(q, s, p[:, 1])]


def fit(g, medians):
    """楷书的中线套到行书上：先对齐四边，再一点点挪过去，同一笔、离得近的一起挪"""
    goal = spine(g)
    lines = [np.c_[np.asarray(s, float)[:, 0], 900 - np.asarray(s, float)[:, 1]] for s in medians]
    every = np.vstack(lines)
    lo, hi = every.min(0), every.max(0)
    a, b = np.percentile(goal, 1, axis=0), np.percentile(goal, 99, axis=0)
    lines = [even((s - lo) / (hi - lo) * (b - a) + a, 9.0) for s in lines]
    p, who = np.vstack(lines), np.concatenate([[i] * len(s) for i, s in enumerate(lines)])
    goal = goal[np.random.RandomState(1).permutation(len(goal))[:1500]]
    near = ((p[:, None] - p[None]) ** 2).sum(-1)
    same = 1 + 2.0 * (who[:, None] == who[None])
    for k in np.linspace(0, 1, 70):
        d = ((p[:, None] - goal[None]) ** 2).sum(-1)
        w = np.exp(-d / (2 * (N * (0.16 * (1 - k) + 0.03 * k)) ** 2))
        w /= w.sum(0, keepdims=True) + 1e-6                    # 字形上的每一点，分给附近的几笔
        s = w.sum(1, keepdims=True)
        pull = np.where(s > 1e-3, (w @ goal) / np.maximum(s, 1e-6), p) - p
        move = 0.65 * pull * np.minimum(1, s / (len(goal) / len(p) * 0.5)) + 0.35 * (goal[d.argmin(1)] - p)
        tie = np.exp(-near / (2 * (N * (0.20 * (1 - k) + 0.035 * k)) ** 2)) * same
        p = p + 0.6 * (tie / tie.sum(1, keepdims=True) @ move)
    return [p[who == i] for i in range(len(lines))]


def timed(lines):
    """每一点写到第几成。提笔挪到下一笔也要工夫，按三成路程算"""
    out, t, last = [], 0.0, None
    for s in lines:
        if last is not None: t += 0.30 * np.hypot(*(s[0] - last)) + 6.0
        u = t + np.r_[0, np.cumsum(np.hypot(*np.diff(s, axis=0).T))]
        out.append(u)
        t, last = u[-1], s[-1]
    return [u / t for u in out], t


def spread(g, lines, times):
    """字形上的每一点归给最近的一笔。边外多铺几个像素，缩放取样时边上才不会提前露出来"""
    pts, when = [], []
    for s, u in zip(lines, times):
        q = np.linspace(0, 1, 60)
        k = np.linspace(0, 1, len(s))
        pts.append(np.c_[np.interp(q, k, s[:, 0]), np.interp(q, k, s[:, 1])])
        when.append(np.interp(q, k, u))
    pts, when = np.vstack(pts), np.concatenate(when)
    ys, xs = np.nonzero(cv2.dilate((g > 0.01).astype(np.uint8), np.ones((9, 9), np.uint8)))
    out = np.zeros((N, N), np.float32)
    for a in range(0, len(xs), 4000):
        d = (xs[a:a + 4000, None] - pts[None, :, 0]) ** 2 + (ys[a:a + 4000, None] - pts[None, :, 1]) ** 2
        out[ys[a:a + 4000], xs[a:a + 4000]] = when[d.argmin(1)]
    return out


def main():
    people = json.loads((ROOT / "data/case/people.json").read_text(encoding="utf-8"))
    chars = sorted(set("".join(p["name"] for p in people["people"] + people["guests"]) + HERO))
    font = ImageFont.truetype(str(ROOT / "assets/fonts/YYBrush.ttf"), round(N * EM))
    want = {f"package/{c}.json": c for c in chars}
    data = {}
    with tarfile.open(sys.argv[1]) as tar:
        for m in tar:
            if m.name in want: data[want[m.name]] = json.loads(tar.extractfile(m).read())["medians"]
    assert not set(chars) - set(data), "数据包里没有这几个字：" + "".join(set(chars) - set(data))
    sheet = np.zeros((CELL * -(-len(chars) // COLS), CELL * COLS, 4), np.uint8)
    table = {}
    for i, c in enumerate(chars):
        g = glyph(c, font)
        lines = fit(g, data[c])
        times, long = timed(lines)
        when = cv2.resize(spread(g, lines, times), (CELL, CELL), interpolation=cv2.INTER_NEAREST)
        shape = cv2.resize(g, (CELL, CELL), interpolation=cv2.INTER_AREA)
        y, x = i // COLS * CELL, i % COLS * CELL
        sheet[y:y + CELL, x:x + CELL] = np.dstack([(when * 63).round() * 4] * 3 + [shape * 255]).clip(0, 255).astype(np.uint8)
        path = []
        for s, u in zip(lines, times):
            n = max(2, round(len(s) / 4))
            k = np.linspace(0, len(s) - 1, n).round().astype(int)
            path += [[round(float(u[j]), 3), round(float(s[j, 0] / N), 3), round(float(s[j, 1] / N), 3)] for j in k]
        table[c] = {"at": i, "long": round(float(long / N), 2), "path": path}
    Image.fromarray(sheet).save(OUT / "strokes.webp", lossless=True, exact=True, method=6)
    (OUT / "strokes.json").write_text(json.dumps({"cols": COLS, "rows": -(-len(chars) // COLS), "chars": table}, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(len(chars), "个字", sheet.shape, (OUT / "strokes.webp").stat().st_size // 1024, "KB", (OUT / "strokes.json").stat().st_size // 1024, "KB")


main()
