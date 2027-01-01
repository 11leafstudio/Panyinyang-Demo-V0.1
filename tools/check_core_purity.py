#!/usr/bin/env python3
"""规则核心纯净检查：守住“逻辑与表现解耦”和“种子可复现”。

core/ 下的 .gd 脚本：
- 只能继承 RefCounted（或 Object / Resource），不能挂节点；
- 不能使用全局随机、时间、系统信息；
- 不能直接碰画面、声音、输入、场景树。
"""
import re
import sys
from pathlib import Path

ALLOWED_BASES = {"RefCounted", "Object", "Resource"}

FORBIDDEN = [
    (r"(?<![\w.])rand[if](_range)?\s*\(", "使用了全局随机，请改用 core/seeded_rng.gd"),
    (r"(?<![\w.])randomize\s*\(", "使用了全局随机，请改用 core/seeded_rng.gd"),
    (r"\.shuffle\s*\(", "Array.shuffle() 走全局随机，请改用 seeded_rng 的 shuffled()"),
    (r"\.pick_random\s*\(", "pick_random() 走全局随机，请改用 seeded_rng"),
    (r"\bTime\.", "读取了时间，会破坏可复现"),
    (r"\bOS\.", "读取了系统信息，会破坏可复现"),
    (r"\bEngine\.get_(process|physics)_frames", "读取了帧数，会破坏可复现"),
    (r"\bget_tree\s*\(", "碰了场景树，规则核心不能挂节点"),
    (r"\b(Input|DisplayServer|RenderingServer|AudioServer)\.", "碰了输入 / 画面 / 声音，规则核心只能吐事件流"),
    (r"\b(load|preload)\s*\(\s*\"res://(?!core/)", "规则核心引用了 core/ 以外的文件"),
]


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    core = root / "core"
    scripts = sorted(core.rglob("*.gd")) if core.exists() else []
    problems = []
    for path in scripts:
        rel = path.relative_to(root)
        lines = path.read_text(encoding="utf-8").splitlines()
        base = None
        for line in lines:
            m = re.match(r"\s*extends\s+(\w+)", line)
            if m:
                base = m.group(1)
                break
        if base is None or base not in ALLOWED_BASES:
            problems.append(f"{rel}：必须写明 extends RefCounted（现在是 {base or '没写'}）")
        for no, line in enumerate(lines, 1):
            code = line.split("#", 1)[0]
            for pattern, why in FORBIDDEN:
                if re.search(pattern, code):
                    problems.append(f"{rel} 第 {no} 行：{why}")
    if problems:
        print("✗ 规则核心纯净检查未通过：")
        for p in problems:
            print("  - " + p)
        return 1
    print(f"✓ 规则核心纯净检查通过（{len(scripts)} 个脚本）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
