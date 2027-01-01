#!/usr/bin/env python3
"""体积闸：重资产不进仓库。

检查仓库里所有被 git 跟踪的文件：
- 重资产格式（原画源文件、模型、音视频、压缩包、安装包等）一律拒收；
- 普通图片超过 IMAGE_LIMIT 拒收（白盒只允许小占位图）；
- 任何文件超过 FILE_LIMIT 拒收。
确需例外的文件，由制作人同意后把路径写进 tools/size_allowlist.txt（一行一个）。
"""
import subprocess
import sys
from pathlib import Path

FILE_LIMIT = 1 * 1024 * 1024      # 任何文件：1 MB
IMAGE_LIMIT = 300 * 1024          # 普通图片：300 KB

HEAVY_EXTENSIONS = {
    # 美术源文件 / 模型
    ".psd", ".psb", ".kra", ".clip", ".sai", ".ai", ".blend", ".fbx", ".obj",
    ".glb", ".gltf", ".max", ".ma", ".mb", ".spp", ".sbsar", ".exr", ".hdr", ".tif", ".tiff",
    # 音视频
    ".wav", ".mp3", ".ogg", ".flac", ".aif", ".aiff", ".mp4", ".mov", ".avi", ".mkv", ".webm",
    # 压缩包 / 安装包 / 导出包
    ".zip", ".7z", ".rar", ".tar", ".gz", ".exe", ".dmg", ".apk", ".pck", ".dll", ".so", ".dylib",
    # 办公文档原件（规则文档请转成文本再进仓库）
    ".docx", ".xlsx", ".pptx", ".pdf",
}
IMAGE_EXTENSIONS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg"}


def human(n: int) -> str:
    return f"{n / 1024 / 1024:.2f} MB" if n >= 1024 * 1024 else f"{n / 1024:.0f} KB"


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    allow_file = root / "tools" / "size_allowlist.txt"
    allow = set()
    if allow_file.exists():
        for line in allow_file.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line and not line.startswith("#"):
                allow.add(line)

    out = subprocess.run(["git", "ls-files", "-z"], cwd=root, capture_output=True, check=True)
    files = [f for f in out.stdout.decode("utf-8").split("\0") if f]

    problems = []
    for rel in files:
        path = root / rel
        if rel in allow or not path.is_file():
            continue
        size = path.stat().st_size
        ext = path.suffix.lower()
        if ext in HEAVY_EXTENSIONS:
            problems.append(f"{rel}：{ext} 属于重资产格式，请放云盘资产库")
        elif ext in IMAGE_EXTENSIONS and size > IMAGE_LIMIT:
            problems.append(f"{rel}：图片 {human(size)}，超过 {human(IMAGE_LIMIT)}，请放云盘资产库")
        elif size > FILE_LIMIT:
            problems.append(f"{rel}：{human(size)}，超过 {human(FILE_LIMIT)}，请放云盘")

    if problems:
        print("✗ 体积闸未通过：")
        for p in problems:
            print("  - " + p)
        print("如确需例外，请制作人同意后写进 tools/size_allowlist.txt")
        return 1
    print(f"✓ 体积闸通过（检查了 {len(files)} 个文件）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
