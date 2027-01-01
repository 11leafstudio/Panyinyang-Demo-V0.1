#!/usr/bin/env python3
"""把开源中文字体裁小，并固定一个字重。

用法：fonts.py 源字体 字重 输出 新名字 [常用]
不写“常用”裁到 GB2312 全部汉字；写了只留一级常用字，再加上仓库里已经用到的字。
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont as inst

ROOT = Path(__file__).resolve().parents[2]
src, w, out, label = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4]
few = len(sys.argv) > 5
chars = set(chr(i) for i in range(32, 127)) | set('　、。·—…「」『』【】《》（），：；！？“”‘’～×÷±−→←↑↓◆◇●○■□△▽☯☰☷☵☲☳☴☶☱①②③④⑤⑥％＋－／＝')
for a in range(0xB0, 0xD8 if few else 0xF8):
    for b in range(0xA1, 0xFF):
        try:
            chars.add(bytes([a, b]).decode('gb2312'))
        except UnicodeDecodeError:
            pass
chars |= set('傀儡弦蛉鼎祠酉寅卯戌亥仵鸦盏烬魇煞罡倏忽谳黯籁氅斛砚黛琉璃螭魑魅魍魉嗔偈箓箴谶榫卯桁楣匾扉阙隘熔烛灼炽焚燎烙烬扳镇')
for p in [*ROOT.glob('data/**/*.json'), *ROOT.glob('scripts/**/*.gd'), *ROOT.glob('core/**/*.gd')]:
    chars |= set(c for c in p.read_text(encoding='utf-8') if c > '\x7f')
f = TTFont(src)
if 'fvar' in f:
    f = inst(f, {'wght': w})
o = subset.Options()
o.layout_features = ['kern', 'liga', 'locl', 'vert', 'vrt2', 'palt']
o.name_IDs = ['*']
o.notdef_outline = True
o.glyph_names = False
o.hinting = False
s = subset.Subsetter(o)
s.populate(unicodes=[ord(c) for c in chars])
s.subset(f)
# 各家字体的行高不一样。统一成一种，换字体时版面不会跟着动：字身居中，上下留白相同
low = 880 - f['OS/2'].sTypoAscender
up, down = 1160 - low, 288 + low
f['hhea'].ascent, f['hhea'].descent, f['hhea'].lineGap = up, -down, 0
f['OS/2'].usWinAscent, f['OS/2'].usWinDescent = up, down
f['OS/2'].sTypoAscender, f['OS/2'].sTypoDescender, f['OS/2'].sTypoLineGap = up, -down, 0
for n in f['name'].names:
    if n.nameID in (1, 4, 16):
        n.string = label
    if n.nameID == 6:
        n.string = label.replace(' ', '')
f.save(out)
print(out, len(f.getGlyphOrder()))
