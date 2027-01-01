#!/usr/bin/env python3
"""把开源中文字体裁成常用字，并固定一个字重。用法：fonts.py 源字体 字重 输出 新名字"""
import sys
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont as inst
from fontTools import subset
src,w,out,label=sys.argv[1],int(sys.argv[2]),sys.argv[3],sys.argv[4]
chars=set(chr(i) for i in range(32,127))|set('　、。·—…「」『』【】《》（），：；！？“”‘’～×÷±−→←↑↓◆◇●○■□△▽☯☰☷☵☲☳☴☶☱①②③④⑤⑥％＋－／＝')
for a in range(0xB0,0xF8):           # GB2312 全部汉字
    for b in range(0xA1,0xFF):
        try: chars.add(bytes([a,b]).decode('gb2312'))
        except: pass
chars|=set('傀儡弦蛉鼎祠酉寅卯戌亥仵鸦盏烬魇煞罡倏忽谳黯籁氅斛砚黛琉璃螭魑魅魍魉嗔偈箓箴谶榫卯桁楣匾扉阙隘熔烛灼炽焚燎烙烬扳镇')
f=TTFont(src)
f=inst(f,{'wght':w}) if 'fvar' in f else f
o=subset.Options(); o.layout_features=['kern','liga','locl','vert','vrt2','palt']; o.name_IDs=['*']; o.notdef_outline=True; o.glyph_names=False; o.hinting=False
s=subset.Subsetter(o); s.populate(unicodes=[ord(c) for c in chars]); s.subset(f)
for n in f['name'].names:
    if n.nameID in(1,4,16): n.string=label
    if n.nameID==6: n.string=label.replace(' ','')
f.save(out); print(out,len(f.getGlyphOrder()))
