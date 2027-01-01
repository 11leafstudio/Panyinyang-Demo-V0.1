class_name Lesson
extends RefCounted
## 一场教学对决：先讲解，再等玩家亲手完成这一回合，做对了才放行落定。
## 每一步写在 data/guide/prologue.json：没有 goal 的是讲解，有 goal 的是操作。

const Advisor := preload("res://core/advisor.gd")
const STALL := 12.0                ## 多久没动静就亮出该用的牌

var doc: Dictionary
var s: DuelScreen
var guide := Guide.new()
var clock := Timer.new()
var step := {}                     ## 正在等玩家完成的那一步
var ready := false
var helped := false


func _init(p_doc: Dictionary, screen: DuelScreen) -> void:
	doc = p_doc
	s = screen
	s.stage.add_child(guide)
	Pal.button(guide, "跳过序章", Rect2(48, 988, 220, 60), func(): s.done.emit("skip"))
	clock.one_shot = true
	clock.timeout.connect(_help)
	guide.add_child(clock)


## 依次讲完这一回合的讲解，停在要玩家动手的那一步。
func begin(turn: int) -> void:
	helped = false
	for x in doc.steps:
		if int(x.turn) != turn: continue
		if x.has("goal"):
			step = x
			return
		guide.say(x.title, x.text, s.spots(x.focus), x.at, "点击继续")
		await guide.tapped
	guide.rest()


## 牌每动一次就重新看一遍局面，换上对应的说明。
func refresh() -> void:
	ready = step.is_empty()
	if ready: return
	var f: Dictionary = s.d.forecast()
	var used: Array = s.d.slots.filter(func(x): return x != null)
	ready = Advisor.meets(step.goal, f)
	var title: String = step.title
	var text: String = step.text
	var focus: Array = step.focus
	if ready:
		title = "落定"
		text = step.ready
		focus = step.get("ready_focus", ["settle", "slots", "gauge"])
	elif step.has("wrong") and _wrong(f, used): text = step.wrong
	elif helped and step.has("help"): text = step.help
	elif used.size() >= s.d.slots.size(): text = "卦槽已满，尚未达成目标。\n点击卦槽中的牌，即可收回。"
	elif used.size() > 0 and step.has("more"): text = step.more[mini(used.size(), step.more.size()) - 1]
	guide.say(title, text, s.spots(focus), step.at, "", true)
	# 讲究次序的那几步，只亮下一张
	var ids: Array = step.play_ids.slice(used.size(), used.size() + 1) if step.get("order", false) else step.play_ids
	s.glow(ids if not ready and (helped or step.get("show", false)) else [])
	clock.start(STALL)


## 成卦那几步，“走错”是指放满了却不是要的卦；太极那一步，是指摆成了倾覆；其余的，是指把牌放到了敌方那一侧。
func _wrong(f: Dictionary, used: Array) -> bool:
	if step.goal.has("gua"): return used.size() == s.d.slots.size()
	if step.goal.get("result", "") == "taiji": return f.result == "overturn"
	return used.any(func(x): return int(s.d.cards[x.id].pol) == s.d.pol)


func _help() -> void:
	if step.is_empty() or s.busy or ready: return
	helped = true
	refresh()


## 目标还没达成就按了落定
func nudge() -> void:
	helped = true
	refresh()
	guide.bump()


func settled() -> void:
	step = {}
	clock.stop()
	guide.rest()
