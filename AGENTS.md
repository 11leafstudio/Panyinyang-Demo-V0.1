# AGENTS.md · 在本仓库工作的代理守则

项目：11Leaf 工作室《判阴阳》（暂名），赛博武侠 × 阴阳水墨的轻量探案肉鸽。流程沿用《禁武城》仓库，只在下面写明的地方不同。

## 和制作人沟通

1. 说白话，先给结论，不讲函数名和文件路径。
2. 要拍板时给选项、后果和推荐，或一个能直接玩的版本。
3. 设计没定的地方（见 `docs/玩法核心与机制建议.md` 的“待拍板”）只指出，不擅自定。

## 分支与 PR

- main 只通过 PR 合入，压缩合并，一个 PR 只做一件事，CI 要全绿。
- 合并由制作人拍板。版本号、更新说明、Tag 只在制作人要发版时动。

## 架构

- `core/` 是规则：只继承 RefCounted，不碰画面、声音、时间。发生了什么，按顺序写进事件流（`core/event_log.gd`）。
- `scripts/view/` 是画面：读事件流来演，不改规则。天平上看到的全部来自 `duel.preview()`，所见就是落定的结果。
- 随机只走 `core/seeded_rng.gd`。同种子加同操作，整局事件流必须逐条一致。
- 数值在 `data/`，不写死在代码里。

## 美术与排版（制作人定的规范）

- 四色：玄墨 #0B0D12、霜白 #E8ECEF、朱砂 #E61E2A、寒银 #8ECAE6。正文用霜白，次要说明 #9AA5B4，不用纯白；小字的阳系词条用 #FF3B47。
- 三级字体：大字用思源宋体 Heavy，界面用 Chakra Petch 加思源黑体，数值用 JetBrains Mono。口供、残卷用思源宋体 Medium。全部收在 `scripts/view/pal.gd`。
- 竖排只给 2 到 4 个字的招牌，正文一律横排左对齐。
- 贴图不开 mipmap；水墨噪声要能重复平铺。立绘不画逐帧，动作全靠补间和着色器。
- 泛光只给关键反馈：普通文字亮度不超过 1.0，大字、刀光、印章推到 1.3 以上。

## 和《禁武城》仓库不同的地方

- 切好的美术和裁过的字体**进仓库**，这样克隆下来就能跑。体积闸照旧拦，例外登记在 `tools/size_allowlist.txt`。24 张原始图版不进仓库。
- Godot 版本是 4.8，和《逆塔》一致，写在 `.github/workflows/ci.yml`。

## 本地检查

```bash
python3 tools/check_sizes.py && python3 tools/check_data.py && python3 tools/check_core_purity.py
GODOT=godot bash tools/run_godot_tests.sh
godot --headless --path . -s tests/play/play.gd -- yang     # 从封面自动玩到结局
godot --headless --path . -s tests/sim/runs.gd -- 20        # 整局胜率
godot --headless --path . -s tests/sim/balance.gd -- 30     # 每种敌人的难度
```
