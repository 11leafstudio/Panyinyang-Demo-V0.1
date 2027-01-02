#!/usr/bin/env python3
"""从观星祠的场景里，把坐在星盘上的判官抠出来，单独存一张。登场演出里，无常机傀要从他身后站起来。

用法：judge.py <仓库根目录>      要 opencv
轮廓先照画描一圈，再由 GrabCut 贴着墨线收紧；画本身一笔不改。
"""
import sys

import cv2
import numpy as np
from PIL import Image

ROOT = sys.argv[1]
BOX = (496, 318, 860, 606)               # 抠哪一块：场景里的左、上、右、下。scripts/view/entrance.gd 里的 JUDGE 照它写
LINE = [(505, 551), (520, 551), (532, 543), (538, 535), (545, 534), (555, 510), (563, 494), (572, 484), (574, 474), (583, 466), (592, 467), (600, 471), (605, 467),
    (613, 472), (621, 480), (633, 485), (648, 477), (656, 479), (658, 466), (664, 446), (663, 439), (670, 428), (684, 423), (692, 428), (660, 394), (648, 386),
    (634, 378), (620, 362), (604, 338), (602, 327), (611, 325), (632, 348), (648, 366), (653, 378), (690, 418), (699, 419), (707, 415), (713, 420), (716, 414), (713, 408), (718, 401), (720, 394),
    (712, 386), (724, 391), (731, 383), (741, 381), (748, 377), (759, 381), (766, 387), (767, 399), (762, 405), (779, 411), (775, 418), (757, 411), (748, 421), (757, 420),
    (770, 433), (778, 421), (773, 437), (783, 447), (790, 430), (798, 418), (806, 415), (814, 419), (819, 434), (819, 452), (813, 476), (805, 481), (807, 498), (820, 513),
    (832, 531), (841, 526), (850, 548), (846, 560), (790, 572), (735, 586), (700, 575), (612, 580), (592, 600), (578, 598), (572, 572), (560, 566), (520, 566), (505, 558)]
SWORD = [(645, 385), (655, 378), (704, 441), (696, 450)]          # 剑身比背景还亮，GrabCut 会把它当成天光，单独钉住

im = Image.open(f"{ROOT}/assets/03_Stages_and_Scenes/observatory.webp").convert("RGB").crop(BOX)
a = cv2.cvtColor(np.asarray(im), cv2.COLOR_RGB2BGR)
at = lambda line: np.array([[(x - BOX[0], y - BOX[1]) for x, y in line]], np.int32)
solid = np.zeros(a.shape[:2], np.uint8)
cv2.fillPoly(solid, at(LINE), 255)
core = cv2.erode(solid, np.ones((7, 7), np.uint8))
rim = cv2.dilate(solid, np.ones((7, 7), np.uint8))
mask = np.where(core > 0, cv2.GC_FGD, np.where(rim == 0, cv2.GC_BGD, np.where(solid > 0, cv2.GC_PR_FGD, cv2.GC_PR_BGD))).astype(np.uint8)
cv2.fillPoly(mask, at(SWORD), cv2.GC_FGD)
cv2.grabCut(a, mask, None, np.zeros((1, 65)), np.zeros((1, 65)), 4, cv2.GC_INIT_WITH_MASK)
keep = np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)
keep = cv2.morphologyEx(keep, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
soft = cv2.GaussianBlur(keep, (0, 0), 0.9)
out = im.convert("RGBA")
out.putalpha(Image.fromarray(soft))
out.save(f"{ROOT}/assets/02_Characters_and_Enemies/judge_seated.webp", quality=90, method=6)
print(out.size, int((keep > 0).sum()))
