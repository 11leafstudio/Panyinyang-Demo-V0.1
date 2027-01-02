class_name Words
extends RefCounted
## 规则文字的唯一出处：词条、提示、要诀、序章都在 data/guide/，里面的数字从调参表里取。

const Tables := preload("res://scripts/tables.gd")
const MARKS := {"[y]": "[color=#ff3b47]", "[/y]": "[/color]", "[n]": "[color=#8ecae6]", "[/n]": "[/color]", "[k]": "[b]", "[/k]": "[/b]"}

static var _cache := {}


static func list(file: String) -> Array:
	if not _cache.has(file): _cache[file] = Tables.doc("res://data/guide/%s.json" % file).values()[0]
	return _cache[file]


static func find(file: String, id: String) -> Dictionary:
	for r in list(file):
		if r.id == id: return r
	return {}


## 眼下用的是哪份调参表。入了更的一卷，说明文字里的数跟着改
static func tune(t := {}) -> Dictionary:
	if not t.is_empty() or not _cache.has("tuning"): _cache["tuning"] = Tables.tuning() if t.is_empty() else t
	return _cache.tuning


## {hand_size} 换成调参表里的数；[y] 阳、[n] 阴、[k] 关键词换成颜色和粗体。
static func fill(text: String) -> String:
	var out := text.format(tune())
	for m in MARKS: out = out.replace(m, MARKS[m])
	return out


## 给一小段字染上阴阳的颜色
static func tone(p: int, text: String) -> String:
	return text if p == 0 else ("[y]%s[/y]" if p > 0 else "[n]%s[/n]") % text


## 带阴阳颜色的数：阳 2、阴 3、0
static func amount(v: int) -> String:
	return tone(signi(v), TiltGauge.amount(v))


## 一卦的效果，n 是它眼下的数（有卦签就翻倍，见 Duel.power）。key 换成 brief 是短写，卦没成时提示用
static func gua(g: Dictionary, n: int, key := "text") -> String:
	return g[key].replace("{n}", str(n))


## 一列名字：只有一个写全名，几个人就写短名。终卷里点了哪个位置，写上去的都是同一个名字
static func names(run, who: Array) -> String:
	if run.file.same(): return run.file.doc.case.sign
	return "、".join(who.map(func(id): return run.people[id].name if who.size() == 1 else run.people[id].short))


## 后案开头说的那句：前案判得怎样。漏掉的是谁不说，只说他必在此案
static func past(run) -> String:
	if run.past == null: return ""
	var loose: int = run.file.loose.size()
	var jailed: String = "、".join(run.file.caught.map(func(id): return run.people[id].short))
	if jailed == "": return "前案真凶俱未归案，必涉此案" if run.past.pardoned().is_empty() else "前案有人漏网，必涉此案"
	return "前案：%s入狱，%s" % [jailed, "此案另有其人" if loose == 0 else ("另一人必涉此案" if loose == 1 else "漏网的人必涉此案")]


## 这一卷是第几更，接在案子的名字后面。平常的夜里不写
static func night(run) -> String:
	return "　" + Tables.watches()[run.t.watch - 1].name if run.t.watch > 0 else ""


## 到手几条真证。听雨亭案一局只查得到其中两条，不写总数，免得以为漏了什么
static func proofs(file) -> String:
	var n: int = file.truth_list(true).size()
	return "真证　%d 条" % n if file.doc.get("split", false) else "真证　%d / %d" % [n, file.truth_list(false).size()]


## 这段字在给定字号和宽度里占几行，说明框按它定高。
static func rows(text: String, px: int, width: float) -> int:
	var n := 0
	for l in plain(text).split("\n"): n += maxi(1, ceili(Pal.BOLD.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / (width - px * 0.7)))
	return n


static func plain(text: String) -> String:
	var out := text.format(tune())
	for m in MARKS: out = out.replace(m, "")
	return out
