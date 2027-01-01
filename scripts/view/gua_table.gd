class_name GuaTable
extends RefCounted
## 八卦表：规则页上的整页，和对决里悬停卦象时弹出的那张，都从这里画。

const Tables := preload("res://scripts/tables.gd")
const SONG := {"gua_qian": "乾三连", "gua_kun": "坤六断", "gua_zhen": "震仰盂", "gua_gen": "艮覆碗", "gua_li": "离中虚", "gua_kan": "坎中满", "gua_dui": "兑上缺", "gua_xun": "巽下断"}


## "100" 自左至右就是由下至上，换成 Hairline.draw_gua 认的位
static func bits(lines: String) -> int:
	var n := 0
	for i in lines.length(): n += int(lines[i]) << i
	return n


## 两列四行。cell 是一格多大，px 是正文字号；signs 是已有的卦签
static func draw(parent: Control, at: Vector2, cell: Vector2, px: int, signs: Array, song := false) -> void:
	var all := Tables.table("res://data/cards/trigrams.json")
	var times: int = Tables.tuning().sign_times
	var i := 0
	for id in all:
		var g: Dictionary = all[id]
		var p := at + Vector2((i / 4) * cell.x, (i % 4) * cell.y)
		var mine := signs.has(id)
		Hairline.trigram(parent, Rect2(p + Vector2(0, 4), Vector2(px * 2.2, px * 1.7)), bits(g.lines), Pal.YANG_TEXT if mine else Color(Pal.FROST, 0.85))
		Pal.label(parent, g.name, p + Vector2(px * 2.7, -px * 0.75), px * 2, Pal.DISPLAY)
		Pal.rich(parent, Words.gua(g, int(g.amount) * (times if mine else 1)), p + Vector2(px * 5.2, px * 0.25), px, cell.x - px * 5.2)
		if song: Pal.label(parent, SONG[id], p + Vector2(px * 5.2, px * 1.75), px - 3, Pal.UI, Pal.DIM)
		if mine: Pal.ink(parent, "seal_sign", Rect2(p + Vector2(-px * 0.7, px * 1.2), Vector2(px, px) * 1.2), Pal.SEAL)
		i += 1
