#!/usr/bin/env python3
"""短片收片：把一支支 MP4 转成游戏能放的两种格式，放进 films/，再把秒数填进 data/film/films.json。

用法：films.py <放原片的目录>
原片按编号命名，例如 film_yuansheng.mp4，编号见 data/film/films.json。只来了几支，就只转那几支。
本机版用 OGV（引擎自带的播放器只认这一种），1080p；网页版用 MP4，720p，跟着网页一起上传，放到哪支才下载哪支。
films/ 不进源码。打包之前先跑这一步；网页版要把 films/*.mp4 一起放到网页旁边的 films/ 里。
"""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE, OUT = ROOT / "data/film/films.json", ROOT / "films"


def ff(*args):
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *args], check=True)


def main():
    src = Path(sys.argv[1])
    doc = json.loads(TABLE.read_text(encoding="utf-8"))
    known = {f["id"] for f in doc["films"]}
    OUT.mkdir(exist_ok=True)
    for path in sorted(src.glob("*.mp4")):
        if path.stem not in known: sys.exit(f"✗ {path.name}：films.json 里没有这个编号")
    lines = TABLE.read_text(encoding="utf-8").split("\n")
    for f in doc["films"]:
        path = src / f"{f['id']}.mp4"
        if not path.exists(): continue
        long = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path], capture_output=True, text=True, check=True).stdout)
        ogv, mp4 = OUT / f"{f['id']}.ogv", OUT / f"{f['id']}.mp4"
        ff("-i", path, "-vf", "scale=-2:1080", "-c:v", "libtheora", "-q:v", "7", "-g", "30", "-c:a", "libvorbis", "-q:a", "4", ogv)
        ff("-i", path, "-vf", "scale=-2:720", "-c:v", "libx264", "-preset", "slow", "-crf", "23", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", mp4)
        i = next(i for i, l in enumerate(lines) if f'"{f["id"]}"' in l)
        lines[i] = lines[i].replace(f'"long": {json.dumps(f["long"])}', f'"long": {round(long, 2)}')
        print(f"✓ {f['name']}：{long:.1f} 秒，本机版 {ogv.stat().st_size / 1e6:.1f} MB，网页版 {mp4.stat().st_size / 1e6:.1f} MB")
    TABLE.write_text("\n".join(lines), encoding="utf-8")


main()
