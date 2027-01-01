#!/usr/bin/env python3
"""给角色图版生成抠图蒙版。用法：python tools/art/matte.py <图集解压目录> <模型.onnx> <输出目录>

模型用 rembg 项目发布的 isnet-general-use.onnx，不进仓库。
"""
import glob
import sys
from pathlib import Path

import cv2
import numpy as np
import onnxruntime as ort

src, model, out = sys.argv[1:4]
Path(out).mkdir(parents=True, exist_ok=True)
net = ort.InferenceSession(model)
name = net.get_inputs()[0].name
for no in ["03", "04", "05", "06", "07", "08", "09"]:
    im = cv2.imread(glob.glob(f"{src}/**/{no}_*.jpg", recursive=True)[0])[..., ::-1].copy()
    x = (cv2.resize(im, (1024, 1024), interpolation=cv2.INTER_AREA) / 255.0 - 0.5).transpose(2, 0, 1)[None].astype(np.float32)
    y = net.run(None, {name: x})[0].reshape(1024, 1024)
    y = (y - y.min()) / (y.max() - y.min())
    cv2.imwrite(f"{out}/{no}.png", (cv2.resize(y, (im.shape[1], im.shape[0])).clip(0, 1) * 255).astype(np.uint8))
