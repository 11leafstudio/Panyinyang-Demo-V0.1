class_name CaseLesson
extends RefCounted
## 教学案件：带着连线、盖印、定案。每一步写在 data/guide/casebook.json：
## 没有 goal 的是讲解，有 goal 的等玩家亲手做到为止。页面要会回答 met（做到了没有）和 off（是不是做错了）。

signal reached

var steps: Array
var s: Screen
var guide := Guide.new()
var step := {}


func _init(p_steps: Array, screen: Screen) -> void:
	steps = p_steps
	s = screen
	s.hush = true
	s.stage.add_child(guide)
	Pal.button(guide, "跳过序章", Rect2(1600, 40, 220, 56), func(): s.done.emit("skip"))


func run() -> void:
	for x in steps:
		step = x
		if x.has("goal"):
			refresh()
			if not step.is_empty(): await reached
		else:
			guide.say(x.title, x.text, s.spots(x.focus), x.at, "点击继续")
			await guide.tapped
	guide.rest()


## 局面每动一次就重新看一遍
func refresh() -> void:
	if not step.has("goal"): return
	if s.met(step.goal):
		step = {}
		reached.emit()
		return
	var text: String = step.wrong if s.off(step.goal) else step.text
	if s.off(step.goal) and guide.shown == step.title + text: return guide.bump()
	guide.say(step.title, text, s.spots(step.focus), step.at, "", true)


## 还没轮到这一步，或者眼下是错的，就不放行：说明牌晃一下
func allows(goal: String) -> bool:
	if step.get("goal", "") == goal and not s.off(goal): return true
	guide.bump()
	return false
