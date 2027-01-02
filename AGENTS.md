# AGENTS.md · 在本仓库工作的代理守则

项目：11Leaf 工作室《判阴阳》，赛博武侠 × 阴阳水墨的轻量探案肉鸽。流程沿用《禁武城》仓库，只在下面写明的地方不同。

## 和制作人沟通

1. 说白话，先给结论，不讲函数名和文件路径。
2. 要拍板时给选项、后果和推荐，或一个能直接玩的版本。
3. 已经拍板的做法记在 `docs/玩法核心与机制建议.md` 的“已拍板”；没定的地方只指出，不擅自定。

## 分支与 PR

- main 只通过 PR 合入，压缩合并，一个 PR 只做一件事，CI 要全绿。
- 合并由制作人拍板。版本号、更新说明、Tag 只在制作人要发版时动。

## 架构

- `core/` 是规则：只继承 RefCounted，不碰画面、声音、时间。发生了什么，按顺序写进事件流（`core/event_log.gd`）。
- `scripts/view/` 是画面：读事件流来演，不改规则。天平照 `duel.preview()` 摆，标尺、心劫、定印的预告照 `duel.forecast()` 写，所见就是落定的结果。
- 随机只走 `core/seeded_rng.gd`。同种子加同操作，整局事件流必须逐条一致。
- 数值在 `data/`，不写死在代码里。
- 更次（`data/tuning/watches.json`）只改调参表：`Tables.tuning(watch)` 把前几更的数依次叠上去，规则里只认 `plant`、`mute` 这些数，不问是第几更。
- 终卷（`data/case/zishen.json`）的真相写死在案件表里，`same_ids` 表示六个位置是同一个人，一律用 `file.same()` 判断。它的人物和痕迹写在自己的表里，不进痕迹谱；证物取自存档里的 `falls`（玩家失控过的回合，见 `CaseRun.falls`）。四桩案子的 id 都进了存档的 `solved` 才开。
- 存档只记 `scripts/main.gd` 里 `SAVED` 列出的几项，添了新的要同时进这张单子；动作台的「全部开启」（`peek`）只在内存里，不进存档。
- 一局连审两桩案子：前案从 `scripts/tables.gd` 的 `FRONTS` 里挑，后案固定。一桩案子的状态全在 `core/case_file.gd`（真相、真证、口供、当期、时辰、判决），两案共有的在 `core/case_run.gd`（牌组、心劫、神识、走到第几道门）。画面里 `run.file` 是眼下这一桩，`run.past` 是前案。
- 一桩案子的真凶由 `core/truth.gd` 照案子的种子抽，整桩案子不变；后案抽的时候排除入狱的、必含漏网的。一局的种子只管发牌和次序。加旧案：写一份 `data/case/*.json`（接在哪一案后面写 `then_id`，自己的规矩写 `rule_id` 和 `brief`），再登记进 `FRONTS`；动手的可能是四个人的案子写 `crowd`，这时 `truth.yang_id` 空着，名字在 `truth.crowd_ids`，一律用 `file.culprits(pol)` 取；人物和痕迹共用 `people.json`。每种真相都必须推得出来：`tests/unit/test_case_run.gd` 会把所有真相和留痕的摆法过一遍，`tests/unit/test_record.gd` 会把每一篇判录拼一遍。
- 专属嫌疑人换座不加座：写进 `people.json` 的 `guests`（`seat_id` 是他坐谁的席），案件表里写 `guest_id`、`guest_line` 和他的 `parts`，前案的人还要在后案的表里备一份 `parts`。案子的种子过了 `Truth.GUEST` 就是他到场，早先存档的种子都不到这个数，不许改小。谁坐在桌边、谁留哪种痕迹，一律取 `run.file.doc.cast_ids` 和 `run.file.marks`，不要直接读 `people.json`。画像用 `tools/art/props/make.py` 的 `guests`，名字的笔顺重跑 `tools/art/strokes.py`。制作人在动作台的「试案」里试，试案期间不写存档。
- 死者写进 `people.json` 的 `dead`，案件表用 `dead_id` 指过去，画面里一律用 `Victim`（`scripts/view/victim.gd`）取，不要自己拼。

## 声音

- 要响一声，写 `Sound.play("编号")`；编号、响度、什么时候响，登记在 `data/sound/sounds.json`。按钮自带一声，翻页的钮把 `cue` 换成 `page`。演出写 `cue`，声音和画面一样长。每处地方的环境声写在 `places.json` 的 `air`。
- 声音由 `tools/sound/make.py` 合成，不从别处取录音。加了新的，要登记进 `tools/size_allowlist.txt`（制作人已同意声音进仓库），环境声的 `.import` 里把 `loop` 打开。
- 代理听不见。做完用波形、频谱和响度核对，再请制作人在动作台的「听声」里听过，才算数。

## 美术与排版（制作人定的规范）

- 四色：玄墨 #0B0D12、霜白 #E8ECEF、朱砂 #E61E2A、寒银 #8ECAE6。正文用霜白，次要说明 #9AA5B4，不用纯白；小字的阳系词条用 #FF3B47。
- 界面只用五样东西搭：**墨**（笔触、飞白、压暗）、**纸**（宣纸，放证物和记录）、**线**（细线、卦爻、四角括号）、**光**（红为阳，银为阴）、**印**（方印，只给不能撤回的动作）。不用金属边框、描金、渐变按钮、圆角卡片。
- 笔触收尾处接出电路走线和碎像素，这是本作的笔迹。这些件由 `tools/art/ink.py` 画出，要新样式就改它再重画，不从别处贴图。
- 晕染是一整套，都照 `bleed.webp` 这张图洇（全局着色器变量 `bleed`，由 `tools/art/ink.py` 算出）：场景上盖一层 `Pal.soak`（`backdrop` 自动铺，演出里的镜头和追光也在它底下），人物身边的淡墨在 `actor.gdshader`，换页在 `wipe.gdshader`，牌和纸的湿边在各自的着色器，笔触的湿边直接画在图里。洇的是画，不洇字：新页面的文字一律放在 `stage`。嫌重嫌轻，调 `soak.gdshader` 里的 `wet`（洇开）和 `haze`（淡墨）。
- 字体分级：2 到 6 个字的招牌用钟齐志莽行书，小标题用思源宋体 SemiBold，正文和界面小字用朱雀仿宋（加粗一点，暗底上才清楚），数值用 JetBrains Mono，英文小标用 Chakra Petch，口供、残卷用思源宋体 Medium。不用黑体：制作人嫌它方方正正，没有古风。全部收在 `scripts/view/pal.gd`，页面里不另写。
- 竖排只给 2 到 4 个字的招牌，正文一律横排左对齐。
- 要缩小了画的贴图（界面件、牌面、证物、画像）开 mipmap，其余不开；水墨噪声要能重复平铺。立绘不画逐帧，动作全靠补间和着色器。
- 泛光只给关键反馈：普通文字亮度不超过 1.0，大字、刀光、印章推到 1.3 以上。
- 图版里没有的物件由 `tools/art/props/` 生成：Blender 建模加描线，`paint.py` 上墨和纸纹，再照旧图的明暗压一遍。新物件接着在那里加，不从别处贴图，做完和旧物件摆在一起比对。
- 本地版和网页版混色方式不同，半透明的深色在网页上会更黑。压暗整页一律用 `Pal.dark`，它会自动折算；新页面两种渲染都要看一眼（加 `--rendering-method gl_compatibility` 就是网页的样子）。

## 文案

- 游戏里的规则文字用书面语：动词起句，一句一事，数字用阿拉伯数字。不用口语（“压翻”“想走随时走”），也不用生僻的文言。故事文字（案情、口供、结局）另有语气，不受此限。
- 一个概念只用一个词，以 `data/guide/terms.json` 的词条为准。不许出现的写法列在 `data/rules/glossary.json`，闸二会拦。
- 说明里的数字写成 `{hand_size}` 这样的占位，自动取调参表的值；颜色和粗体用 `[y]`阳、`[n]`阴、`[k]`关键词。
- 新牌一张一张加，每张单独提交，规则、测试、强弱都核对过再加下一张；制作人在动作台的「试牌」里单独试手感。
- 新机制先让玩家动手，再解释；一次只讲一件事。改了规则，序章、旧卷（`data/guide/casebook.json`）和词条要一起改：`tests/unit/test_guide.gd` 会照着序章打一遍，核对说的是不是真的；`tests/play/play.gd` 会把旧卷做一遍，包括故意做错。

## 和《禁武城》仓库不同的地方

- 切好的美术和裁过的字体**进仓库**，这样克隆下来就能跑。体积闸照旧拦，例外登记在 `tools/size_allowlist.txt`。24 张原始图版不进仓库。
- Godot 版本是 4.8，和《逆塔》一致，写在 `.github/workflows/ci.yml`。

## 本地检查

```bash
python3 tools/check_sizes.py && python3 tools/check_data.py && python3 tools/check_core_purity.py
GODOT=godot bash tools/run_godot_tests.sh
godot --headless --path . -s tests/play/play.gd -- yang     # 先打序章，再从封面自动玩到结局；加 skip 跳过序章，both 两处现场都查，miss 前案漏一名，wrong 前案判错，case=tingyu、case=changqiao 换一桩旧案，watch=5 挑第五更，last 直接打终卷
godot --headless --path . -s tests/sim/runs.gd -- 20        # 整局胜率
godot --headless --path . -s tests/sim/balance.gd -- 30     # 每种敌人的难度
```
