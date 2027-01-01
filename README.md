# 判阴阳 · Demo V0.1

赛博武侠 × 阴阳水墨的轻量探案肉鸽，用 Godot 4.8 做。一局一桩案子：五道门、几场天平对决、一张勘案桌，最后写下一个名字。（名字是暂定的。）

## 怎么玩

- **网页直接玩**：https://11leafstudio.github.io/Panyinyang-Demo-V0.1/ 。用电脑浏览器，第一次打开要下载约 35 MB。
- **用源码**：装 [Godot 4.8 标准版](https://godotengine.org/download)，导入本文件夹的 `project.godot`，按 F5。
- **用试玩包**：Windows 双击 `Panyinyang.exe`；Mac 解压后右键点应用，选“打开”。

全程鼠标操作。第一次开卷会先进入**序章**：三场教学对决，依次讲解倾覆、太极和失控，可随时跳过，也可从封面重温。正式对决中，「规则」可查阅各项说明，「指点」会给出本回合的出牌建议和理由。

## 规则

敌方每回合先手，向天平一侧施压；随后从 5 张手牌中置入至多 3 张，按「落定」结算。击破敌方全部**定印**，即可获胜。

| 落定的结果 | 条件 | 效果 |
|---|---|---|
| **倾覆** | 越过敌方对侧的倾覆线 | 击破 3 枚定印，超出 3 点再破 1 枚；心劫向该侧偏移 2 |
| **太极** | 阴牌与阳牌均已打出，且天平归零 | 击破 1 枚定印，心劫回落 1 |
| **余势** | 未越线，也未成太极 | 倾斜保留至下一回合 |
| **失衡** | 越过敌方一侧的倾覆线 | 心劫向该侧偏移 3，天平归零 |

心劫达到 6 即**失控**：损失 1 点神识，进入走火入魔或冰心化傀，持续两回合，完成一次倾覆即恢复。神识耗尽仍失控，对决失败。

封面的**动作台**可单独查看每个角色的动作。

## 改哪里

| 想改什么 | 打开 |
|---|---|
| 规则里的各种数 | `data/tuning/tuning.json` |
| 牌 | `data/cards/cards.json` |
| 敌人 | `data/foes/foes.json` |
| 案情、口供、结局 | `data/case/yuansheng.json` |
| 序章、首次提示、词条、要诀 | `data/guide/`（数字会自动从上面那张数值表里取） |
| 颜色和字体 | `scripts/view/pal.gd` |
| 动作 | `scripts/view/actor.gd` |
| 规则本身 | `core/duel.gd`（对决）、`core/case_run.gd`（一局的流程）、`core/advisor.gd`（出牌建议） |

设计说明和待拍板的事在 [docs/玩法核心与机制建议.md](docs/玩法核心与机制建议.md)。代理开工前先读 [AGENTS.md](AGENTS.md)。

## 更新网页版

网页版的成品放在仓库的 `gh-pages` 分支，不在源码分支里。Godot 里点“项目 → 导出”，选“网页版”，存到 `build/web/index.html`，再把那个分支的内容换成 `build/web/` 里的文件，过一两分钟链接就会更新。

## 美术怎么来的

`assets/` 由 24 张原创设定图版切出，脚本在 `tools/art/`。`assets/atlas/` 里每个小件是一个 AtlasTexture，可以直接拖进场景。主标题字形由 `tools/art/logo.py` 生成。界面用的笔触、圆圈、方印和宣纸在 `assets/07_Ink_Kit/`，由 `tools/art/ink.py` 一笔笔画出来，不取自任何图片。

## 字体授权

思源宋体、思源黑体、钟齐志莽行书、Chakra Petch、JetBrains Mono，都是 SIL OFL 1.1，授权书在 `assets/fonts/`。中文字体只留了常用字，按授权要求改了名字（YY Serif、YY Sans、YY Brush）。遇到缺字，用 `tools/art/fonts.py` 重新裁。
