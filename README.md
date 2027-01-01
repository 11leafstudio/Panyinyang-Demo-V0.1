# 判阴阳 · Demo V0.1

赛博武侠 × 阴阳水墨的轻量探案肉鸽，用 Godot 4.8 做。一局一桩案子：推两扇门，在天平上博弈，在勘案桌上拉线，最后写下一个名字。（名字是暂定的。）

## 怎么玩

- **网页直接玩**：https://11leafstudio.github.io/Panyinyang-Demo-V0.1/ 。用电脑浏览器，第一次打开要下载约 35 MB。
- **用源码**：装 [Godot 4.8 标准版](https://godotengine.org/download)，导入本文件夹的 `project.godot`，按 F5。
- **用试玩包**：Windows 双击 `Panyinyang.exe`；Mac 解压后右键点应用，选“打开”。

全程鼠标。牌可以拖进卦槽，也可以点一下；点槽里的牌收回；点红印“落定”结束回合。

## 规则，三句话

1. 敌方先往天平一边压。你出最多三张牌，天平马上动给你看，没有隐藏的数。
2. 往反方向压翻它，叫**倾覆**，破 3 印，但心劫往那边偏；阴阳都出、正好归零，叫**太极**，破 1 印，心劫拉回来。
3. 心劫顶到头会**走火入魔**或**冰心化傀**：丢 1 神识，换两回合的爆发。神识空了再失控就输。

封面的**动作台**能把每个角色的动作单独看一遍。

## 改哪里

| 想改什么 | 打开 |
|---|---|
| 规则里的各种数 | `data/tuning/tuning.json` |
| 牌 | `data/cards/cards.json` |
| 敌人 | `data/foes/foes.json` |
| 案情、口供、结局 | `data/case/yuansheng.json` |
| 颜色和字体 | `scripts/view/pal.gd` |
| 动作 | `scripts/view/actor.gd` |
| 规则本身 | `core/duel.gd`（博弈）、`core/case_run.gd`（一局的流程） |

设计说明和待拍板的事在 [docs/玩法核心与机制建议.md](docs/玩法核心与机制建议.md)。代理开工前先读 [AGENTS.md](AGENTS.md)。

## 更新网页版

网页版的成品放在仓库的 `gh-pages` 分支，不在源码分支里。Godot 里点“项目 → 导出”，选“网页版”，存到 `build/web/index.html`，再把那个分支的内容换成 `build/web/` 里的文件，过一两分钟链接就会更新。

## 美术怎么来的

`assets/` 由 24 张原创设定图版切出，脚本在 `tools/art/`。`assets/atlas/` 里每个小件是一个 AtlasTexture，可以直接拖进场景。主标题字形由 `tools/art/logo.py` 生成。

## 字体授权

思源宋体、思源黑体、Chakra Petch、JetBrains Mono，都是 SIL OFL 1.1，授权书在 `assets/fonts/`。中文字体只留了常用字，按授权要求改了名字（YY Serif、YY Sans）。遇到缺字，用 `tools/art/fonts.py` 重新裁。
