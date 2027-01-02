extends RefCounted
## 抽真相：谁动的手（阳凶），谁布的局（阴凶），每处现场各留下哪两道痕迹。
## 只看案子自己的种子：没结案之前，再开多少局都是同一个真相。
##
## 每道痕迹左右两列各有一人留得下。两条规矩保证一定推得出来：
## 同一个人在各处现场的痕迹不重样，两条同色线就只会交在他一个人身上；
## 同一处现场的红痕和银痕不一样，只查了这一处时，听出谁在说谎也能认准。
## 红银两问分开查的案子（split），红线和银线可能来自两处，所以两名真凶的痕迹，隔着现场也不许一样。
## 动手的可能是四个人的案子（crowd），四人同谋时两道红痕牵着四个不同的人；一个人动手，两道红痕必有他。所以是一人还是四人，查过两处一看便知。

##
## 六席里有一席会换人：每桩案子有一名专属嫌疑人，和原来的某一人轮流入座。新人坐谁的席，就留谁的三种痕迹，所以推法不变。

const SeededRng := preload("res://core/seeded_rng.gd")
const GUEST := 1000000              ## 种子过了这个数，专属嫌疑人入座。早先存档里的种子都不到这个数，接着办不会换人


## 翻开一桩案子：先排席位，再抽真相。tables 里要有人物表和痕迹表。held 是前案换过的席位，一局之内不再变。
## 返回 {"seats" 谁的席换了谁, "doc" 名单换好的案件表, "marks" 换好的痕迹表, "truth"}
static func open(case_seed: int, doc: Dictionary, tables: Dictionary, caught: Array = [], loose: Array = [], held := {}) -> Dictionary:
	var at := seats(case_seed, doc, tables.people, caught, loose, held)
	var d := doc.merged({"cast_ids": doc.get("cast_ids", []).map(func(id): return at.get(id, id))}, true)
	var m := {}
	for id in tables.marks:
		var x: Dictionary = tables.marks[id]
		m[id] = x.merged({"left_id": at.get(x.left_id, x.left_id), "right_id": at.get(x.right_id, x.right_id)}, true)
	return {"seats": at, "doc": d, "marks": m, "truth": draw(case_seed, d, m, caught, loose)}


## {原来那一席的人: 替他入座的人}。前案有人漏网时，后案不再换新人：少了谁，等于说漏网的不是谁
static func seats(case_seed: int, doc: Dictionary, people: Dictionary, caught: Array = [], loose: Array = [], held := {}) -> Dictionary:
	var out := held.duplicate()
	if case_seed <= GUEST or not doc.has("guest_id") or not loose.is_empty(): return out
	var seat: String = people[doc.guest_id].seat_id
	if not out.has(seat) and not caught.has(seat): out[seat] = doc.guest_id
	return out


## 返回 {"yang_id", "yin_id", "marks": {现场: [红痕, 银痕]}}；四人同谋时 yang_id 空着，名字在 "crowd_ids" 里。
## 教学的旧卷把真相写死在案件表里。后案要看前案怎么判的，见 fits。
static func draw(case_seed: int, doc: Dictionary, marks: Dictionary, caught: Array = [], loose: Array = []) -> Dictionary:
	if doc.has("truth"): return doc.truth
	var q := SeededRng.new(case_seed * 131 + 17)
	if doc.get("crowd", false) and q.next_int(0, 1) == 1: return _crowd(q, doc, marks)
	var yang := ""
	var yin := ""
	while yang == "" or not fits(yang, yin, caught, loose):
		yang = doc.cast_ids[q.next_int(0, doc.cast_ids.size() - 1)]
		yin = doc.cast_ids[q.next_int(0, doc.cast_ids.size() - 1)]
	var all := deals(yang, yin, doc.scenes.size(), marks, doc.get("split", false))
	var pick: Array = all[q.next_int(0, all.size() - 1)]
	return {"yang_id": yang, "yin_id": yin, "marks": _lay(doc, pick)}


## 四人同谋：先定布局的人，再从他的全部摆法里抽一种，动手的四个人跟着就定了
static func _crowd(q, doc: Dictionary, marks: Dictionary) -> Dictionary:
	var yin: String = doc.cast_ids[q.next_int(0, doc.cast_ids.size() - 1)]
	var all := crowds(yin, marks)
	var pick: Array = all[q.next_int(0, all.size() - 1)]
	var four: Array = []
	for m in pick[0]: four.append_array([marks[m].left_id, marks[m].right_id])
	return {"yang_id": "", "crowd_ids": doc.cast_ids.filter(func(x): return four.has(x)), "yin_id": yin, "marks": _lay(doc, pick)}


static func _lay(doc: Dictionary, pick: Array) -> Dictionary:
	var out := {}
	for i in doc.scenes.size(): out[doc.scenes[i].id] = [pick[0][i], pick[1][i]]
	return out


## 前案这样判过之后，后案还说得通的一对真凶：caught 是已经入狱的，一定不是他；loose 是漏掉的，两个名字里一定有他。
## 四人同谋的案子可能漏掉不止两个，那时两个名字都从漏掉的人里出。
static func fits(yang: String, yin: String, caught: Array, loose: Array) -> bool:
	if caught.has(yang) or caught.has(yin): return false
	return loose.all(func(x): return x in [yang, yin]) if loose.size() <= 2 else loose.has(yang) and loose.has(yin)


## 两名真凶在 n 处现场留痕的全部摆法，每种是 [各处的红痕, 各处的银痕]
static func deals(yang: String, yin: String, n: int, marks: Dictionary, split := false) -> Array:
	var out: Array = []
	for a in _rows(of(yang, marks), n):
		for b in _rows(of(yin, marks), n):
			if range(n).all(func(i): return not b.has(a[i]) if split and yang != yin else a[i] != b[i]): out.append([a, b])
	return out


## 四个人动手、yin 布局，两处现场留痕的全部摆法。两道红痕牵着的四个人，没有一个重样
static func crowds(yin: String, marks: Dictionary) -> Array:
	var out: Array = []
	for a in marks:
		for b in marks:
			if marks[a].left_id == marks[b].left_id or marks[a].right_id == marks[b].right_id: continue
			for c in _rows(of(yin, marks), 2): if c[0] != a and c[1] != b: out.append([[a, b], c])
	return out


## 某人留得下的痕迹
static func of(who: String, marks: Dictionary) -> Array:
	return marks.keys().filter(func(m): return marks[m].left_id == who or marks[m].right_id == who)


## 从 from 里挑 n 个不重样的，排成一列
static func _rows(from: Array, n: int) -> Array:
	if n == 0: return [[]]
	var out: Array = []
	for x in from:
		for rest in _rows(from.filter(func(y): return y != x), n - 1): out.append([x] + rest)
	return out
