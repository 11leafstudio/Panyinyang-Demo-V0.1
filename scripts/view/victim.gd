class_name Victim
extends RefCounted
## 死者的画像，让人看得见自己在替谁查案：开卷、勘案、夜访、定案和判录都有。

const Tables := preload("res://scripts/tables.gd")


## 这桩案子的死者。终卷没有死者，给的是空的
static func of(doc: Dictionary) -> Dictionary:
	var who := Tables.doc("res://data/case/people.json")
	return Tables.rows(who.people + who.dead).get(doc.get("dead_id", ""), {})


## 一幅遗像：压暗，角上盖一方「殁」字小印。那一刻他还在世的，照原样挂着
static func put(parent: Node, p: Dictionary, r: Rect2, alive := false) -> TextureRect:
	var t := Pal.pic(parent, Pal.tex(p.face), r)
	if alive: return t
	t.self_modulate = Color(0.74, 0.76, 0.82)
	mark(t, r.size.x)
	return t


static func mark(face: Control, wide: float) -> void:
	var k := maxf(34.0, wide * 0.24)
	Pal.ink(face, "seal_dead", Rect2(wide - k - wide * 0.04, wide * 0.04, k, k), Pal.SEAL * 1.1)
