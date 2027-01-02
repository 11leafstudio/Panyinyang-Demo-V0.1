extends RefCounted
## 一桩案子的卷宗：真相、现场、真证、口供、定案。不管牌和心劫，那些在 case_run.gd。不碰画面。
## 一局办两桩。前案怎么判，决定后案的真凶可能是谁，见 caught 和 loose。

const SeededRng := preload("res://core/seeded_rng.gd")
const Truth := preload("res://core/truth.gd")

var doc: Dictionary                 ## 案件表。六席的名单已经照 seats 换好
var people: Dictionary              ## 人物表
var marks: Dictionary               ## 痕迹表。左右两列写的是眼下坐着的人
var seats: Dictionary               ## 换了人的席位，见 core/truth.gd
var endings: Dictionary             ## 各种结局的名字和通用的写法
var case_seed: int                  ## 真凶是谁，由它定
var truth: Dictionary               ## 见 core/truth.gd
var caught: Array = []              ## 前案判中、已经入狱的人
var loose: Array = []               ## 前案漏掉的人

var truths: Array = []              ## 本局连对的线，也就是真证
var known: Array = []               ## 这桩案子以前几局得到的真证
var tries := {}                     ## 每处现场盖过几次印
var been: Array = []                ## 去过的现场
var hours := {}                     ## 听雨亭案：每处现场是哪一刻去的。1 子时之前，只查得到红线；-1 子时之后，只查得到银线
var due: Array = []                 ## 当期：每过一道门，依次被人赎走的证物
var gone: Array = []                ## 已经赎走的
var picks: Array = [[], []]         ## 定案写下的名字：[阳凶, 阴凶]，空着就是没写。长桥案的阳凶可以写几个
var over := ""                      ## 这桩案子的结局
var later: Array = []               ## 前案漏掉、到后案才判中的人
var planted := ""                   ## 栽赃的那件证物。没有就是空的，下同
var mute := ""                      ## 不肯开口的那个人
var asked := {}                     ## 夜访问过谁、问了什么：人 -> ["self" 随身之物, "yin" 布局之人]
var _desks := {}                    ## 每处现场。证物的次序每局重排


## order 是本局的种子，只管证物怎么排、哪几件有当期。past 是前案的卷宗，没有就是 null。t 是调参表，入了更才有栽赃和缄口
func _init(tables: Dictionary, p_doc: Dictionary, p_seed: int, order: int, p_known: Array = [], past = null, t := {}) -> void:
	people = tables.people
	endings = tables.endings
	case_seed = p_seed
	known = p_known.duplicate()
	if past != null:
		caught = past.jailed()
		loose = past.escaped()
	var o := Truth.open(case_seed, p_doc, tables, caught, loose, past.seats if past != null else {})
	doc = o.doc
	marks = o.marks
	seats = o.seats
	truth = o.truth
	# 证物的次序若是固定的，答案总在同一行。另起一串随机数来排，不搅动别处
	var q := SeededRng.new(order * 31 + 7)
	for s in doc.scenes: _desks[s.id] = _desk(s, q.shuffled(s.items))
	if doc.get("redeem", false): due = _terms(q)
	if int(t.get("plant", 0)) > 0: _plant(SeededRng.new(case_seed * 53 + 29))
	if int(t.get("mute", 0)) > 0: _hush(SeededRng.new(case_seed * 59 + 31))


## 一处现场：真凶在哪件证物上留了痕，这道痕迹左右各是谁留得下
func _desk(s: Dictionary, items: Array) -> Dictionary:
	var desk := {"id": s.id, "name": s.name, "evidence": [], "answers": []}
	for e in items:
		var out: Dictionary = e.duplicate()
		out.trace = ""
		if int(e.pol) != 0:
			var m: Dictionary = marks[truth.marks[s.id][0 if int(e.pol) > 0 else 1]]
			out.trace = "%s%s。" % [e.spot, m.trace]
			desk.answers.append({"id": "%s_%s" % [s.id, "yang" if int(e.pol) > 0 else "yin"], "pol": int(e.pol), "from_id": e.id, "card_id": e.get("card_id", ""), "mark_id": m.id, "to_ids": truth.get("same_ids", [m.left_id, m.right_id])})
		desk.evidence.append(out)
	desk.answers.sort_custom(func(a, b): return a.pol > b.pol)
	return desk


## 当期：先走一件与案情无关的，再走一处的一件，最后走另一处、另一种颜色的一件。
## 所以不管先查哪一处，都还凑得齐三条真证：一种颜色交汇，另一种凭口供分辨。
func _terms(q) -> Array:
	var s: Array = q.shuffled(doc.scenes)
	var pol: int = q.next_int(0, 1) * 2 - 1
	return [_item(s[q.next_int(0, 1)], 0), _item(s[0], pol), _item(s[1], -pol)]


func _item(s: Dictionary, pol: int) -> String:
	return s.items.filter(func(e): return int(e.pol) == pol)[0].id


## 栽赃：一件与案情无关的证物，也留了一道痕迹，尽量指着两个清白、又不在狱中的人。
## 它的记录照旧写着许久没有人动过，破绽就在这里。当期最先到的那一件不用，免得还没看见就被赎走。
func _plant(q) -> void:
	var s: Dictionary = q.shuffled(doc.scenes.filter(func(x): return not due.has(_item(x, 0))))[0]
	planted = _item(s, 0)
	var least := 9
	var pick: Array = []
	for m in marks:
		if truth.marks[s.id].has(m): continue
		var n: int = [marks[m].left_id, marks[m].right_id].filter(func(who): return lies(who) or caught.has(who)).size()
		if n < least:
			least = n
			pick = []
		if n == least: pick.append(m)
	var e: Dictionary = _desks[s.id].evidence.filter(func(x): return x.id == planted)[0]
	e.trace = "%s%s。" % [e.spot, marks[pick[q.next_int(0, pick.size() - 1)]].trace]


## 缄口：真证牵得出来的人里，有一个不肯开口。狱中的人、已经成了画像的死者不算
func _hush(q) -> void:
	var from: Array = []
	for a in truth_list(false): for who in a.to_ids:
		if not from.has(who) and not caught.has(who) and not doc.get("visits", {}).has(who): from.append(who)
	if not from.is_empty(): mute = from[q.next_int(0, from.size() - 1)]


## 又走完一程：到今天为止，当期已满的都被赎走了
func redeem(legs: int) -> void:
	gone = due.slice(0, legs)


## 这桩案子怎么开场。前案判中的人若就是这一桩的死者，另有一种说法；换了人入座，开头一句报明是谁
func tell(key: String):
	var out = doc.case[key]
	for v in doc.get("variants", []): if caught.has(v.who_id): out = v[key]
	if key == "intro": for who in doc.cast_ids: out = [out[0] + doc.get("guest_lines", {}).get(who, "")] + out.slice(1)
	return out


## 这桩案子的专属嫌疑人。没有来，就是空的
func guest() -> String:
	return doc.get("guest_id", "") if doc.cast_ids.has(doc.get("guest_id", "")) else ""


# ---------- 勘案 ----------

## 一处现场眼下的样子：赎走的证物标着 gone，它那一问也就没有了；去的时辰不对，证物上看不出痕迹，那一问也没有
func desk(id: String) -> Dictionary:
	var d: Dictionary = _desks[id].duplicate()
	var hour: int = hours.get(id, 0)
	d.evidence = d.evidence.map(func(e): return e.merged({"gone": gone.has(e.id)}).merged({"note": e.other, "trace": ""} if hour * int(e.pol) < 0 else {}, true))
	d.answers = d.answers.filter(func(a): return not gone.has(a.from_id) and hour * a.pol >= 0)
	return d


## 一件证物原本的样子，连着痕迹
func item(id: String) -> Dictionary:
	for s in _desks: for e in _desks[s].evidence: if e.id == id: return e
	return {}


## 还没得出真证的那几问，返回线的颜色
func unsolved(scene: String) -> Array:
	return desk(scene).answers.filter(func(a): return not truths.has(a.id)).map(func(a): return a.pol)


func can_retry(scene: String, most: int) -> bool:
	return tries.get(scene, 0) < most and not unsolved(scene).is_empty()


## 盖印。links = [{"pol", "from": 证物, "to": [左列的人, 右列的人]}]，返回每条线的结果：
## {"ok", "fresh" 头一回连对, "answer", "item" 证物对不对, "who" 对了几个人}
func check(scene: String, links: Array) -> Array:
	tries[scene] = tries.get(scene, 0) + 1
	var out: Array = []
	for l in links:
		var a: Dictionary = desk(scene).answers.filter(func(x): return x.pol == int(l.pol))[0]
		var who: int = l.to.filter(func(x): return a.to_ids.has(x)).size()
		var ok: bool = a.from_id == l.from and who == 2
		var fresh := ok and not truths.has(a.id)
		if fresh: truths.append(a.id)
		out.append({"ok": ok, "fresh": fresh, "answer": a, "item": a.from_id == l.from, "who": who})
	return out


func has_truth(id: String) -> bool:
	return truths.has(id) or known.has(id)


## 整桩案子的真证，照案卷的次序排；got 只要已经到手的
func truth_list(got: bool) -> Array:
	var out: Array = []
	for s in doc.scenes: out.append_array(_desks[s.id].answers.filter(func(a): return not got or has_truth(a.id)))
	return out


# ---------- 口供 ----------

## 真凶必说谎，旁人说的都是实话。不肯开口的人，登门问过才有话
func say(who: String) -> String:
	if who == mute: return reply(who, "self") if "self" in asked.get(who, []) else "（闭口不答。）"
	return part(who)["lie" if lies(who) else "truth"]


func lies(who: String) -> bool:
	return who in culprits(1) + culprits(-1)


func part(who: String) -> Dictionary:
	return doc.parts.filter(func(x): return x.who_id == who)[0]


## 真证牵出来的人，都已经录过口供
func heard() -> Array:
	var out: Array = []
	for a in truth_list(true):
		for who in a.to_ids: if not out.has(who): out.append(who)
	return out


## 听过他说话的人：录过口供的，加上夜访时问过随身之物的。是不是真凶，凭这句话就看得出
func told() -> Array:
	var out: Array = heard().filter(func(who): return who != mute)
	return out + asked.keys().filter(func(who): return "self" in asked[who] and not out.has(who))


## 夜访时的回答。问随身之物，说谎的人所答与画像不符；问布局之人，说谎的人指反的一列
func reply(who: String, what: String) -> String:
	var l: Dictionary = doc.get("visits", {}).get(who, people[who].visit)
	if what == "self": return l["lie" if lies(who) else "truth"]
	return l.point.format({"side": "左边" if points(who) == "left" else "右边"}) if points(who) != "" else l.truth


## 问他布局的人在哪一列，他指的是 left 还是 right。画像不会作答，就是空的
func points(who: String) -> String:
	var at: String = people[truth.yin_id].wing
	if lies(who): return "right" if at == "left" else "left"
	return "" if doc.get("visits", {}).has(who) else at


# ---------- 定案 ----------

## 这个名字能不能写进这一栏：同色的真证里要有他，而且不在狱中
func backed(pol: int, who: String) -> bool:
	return not caught.has(who) and truth_list(true).any(func(a): return a.pol == pol and a.to_ids.has(who))


## 写下名字，盖印。每一栏传一列名字；只有一个的也可以直接传那个名字，空字符串就是空着。两栏都空是悬案，不算结案。
## 终卷的两栏写的是同一个人，少了一栏就还没有写完。
func accuse(yang, yin) -> String:
	picks = [_names(yang), _names(yin)]
	if picks == [[], []] or (same() and not (hit(1) and hit(-1))): over = "end_open"
	elif named(1) and named(-1): over = "end_crowd" if crowd() else ("end_alone" if culprits(1) == culprits(-1) else "end_both")
	else: over = "end_one" if hit(1) or hit(-1) else "end_wrong"
	return over


static func _names(x) -> Array:
	return x if x is Array else ([] if x == "" else [x])


func written(pol: int) -> Array:
	return picks[0 if pol > 0 else 1]


## 这一栏真正的名字。四人同谋的案子，阳凶有四个；终卷的六个位置都是一个人，写哪一个都对
func culprits(pol: int) -> Array:
	if same(): return truth.same_ids
	return [truth.yin_id] if pol < 0 else truth.get("crowd_ids", [truth.yang_id])


## 终卷·自审：六个位置上坐着的是同一个人
func same() -> bool:
	return truth.has("same_ids")


func crowd() -> bool:
	return truth.has("crowd_ids")


## 这一栏写下的全是真凶。写进一个无辜的人，整栏作废；没有真证撑着，蒙对了也不算
func hit(pol: int) -> bool:
	return not written(pol).is_empty() and written(pol).all(func(who): return culprits(pol).has(who) and backed(pol, who))


## 这一栏写对了，而且写全了
func named(pol: int) -> bool:
	return hit(pol) and (same() or written(pol).size() == culprits(pol).size())


## 这一栏是不是已经归案：当时就写全了，或者到后案才判中。四个人里落网一个，就供出了其余的人
func solved(pol: int) -> bool:
	return named(pol) or culprits(pol).any(func(who): return later.has(who))


## 判中的人，已经带走。法不责众：四人同谋，动手的不收监
func jailed() -> Array:
	return _each(func(pol, _who): return named(pol) and not (pol > 0 and crowd()))


## 四人同谋里写中了名字的，具结放还
func pardoned() -> Array:
	return written(1).filter(func(who): return not jailed().has(who)) if crowd() and hit(1) else []


## 漏掉的真凶：不在狱中，当时也没有写中他
func escaped() -> Array:
	return _each(func(pol, who): return not jailed().has(who) and not (hit(pol) and written(pol).has(who)))


func _each(ok: Callable) -> Array:
	var out: Array = []
	for pol in [1, -1]:
		for who in culprits(pol): if ok.call(pol, who) and not out.has(who): out.append(who)
	return out


## 结了案，下一桩才换真凶。倒在半路和悬案都不算。
func closed() -> bool:
	return over in ["end_both", "end_alone", "end_crowd", "end_one", "end_wrong"]


func ending() -> Dictionary:
	var e: Dictionary = endings[over].duplicate()
	e.text = doc.get("ends", {}).get("end_part" if hit(1) and not named(1) else over, e.text)      # 四个人只写出几个，另有说法
	return e
