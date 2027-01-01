extends RefCounted
## 抽真相：谁动的手（阳凶），谁布的局（阴凶），每处现场各留下哪两道痕迹。
## 只看案子自己的种子：没结案之前，再开多少局都是同一个真相。
##
## 每道痕迹左右两列各有一人留得下。两条规矩保证一定推得出来：
## 同一个人在各处现场的痕迹不重样，两条同色线就只会交在他一个人身上；
## 同一处现场的红痕和银痕不一样，只查了这一处时，听出谁在说谎也能认准。
## 红银两问分开查的案子（split），红线和银线可能来自两处，所以两名真凶的痕迹，隔着现场也不许一样。

const SeededRng := preload("res://core/seeded_rng.gd")


## 返回 {"yang_id", "yin_id", "marks": {现场: [红痕, 银痕]}}。教学的旧卷把真相写死在案件表里。
## 后案要看前案怎么判的：caught 是已经入狱的人，一定不是他；loose 是漏掉的人，两个名字里一定有他。
static func draw(case_seed: int, doc: Dictionary, marks: Dictionary, caught: Array = [], loose: Array = []) -> Dictionary:
	if doc.has("truth"): return doc.truth
	var q := SeededRng.new(case_seed * 131 + 17)
	var yang := ""
	var yin := ""
	while yang == "" or not fits(yang, yin, caught, loose):
		yang = doc.cast_ids[q.next_int(0, doc.cast_ids.size() - 1)]
		yin = doc.cast_ids[q.next_int(0, doc.cast_ids.size() - 1)]
	var all := deals(yang, yin, doc.scenes.size(), marks, doc.get("split", false))
	var pick: Array = all[q.next_int(0, all.size() - 1)]
	var out := {"yang_id": yang, "yin_id": yin, "marks": {}}
	for i in doc.scenes.size(): out.marks[doc.scenes[i].id] = [pick[0][i], pick[1][i]]
	return out


## 前案这样判过之后，后案还说得通的一对真凶
static func fits(yang: String, yin: String, caught: Array, loose: Array) -> bool:
	return not caught.has(yang) and not caught.has(yin) and loose.all(func(x): return x in [yang, yin])


## 两名真凶在 n 处现场留痕的全部摆法，每种是 [各处的红痕, 各处的银痕]
static func deals(yang: String, yin: String, n: int, marks: Dictionary, split := false) -> Array:
	var out: Array = []
	for a in _rows(of(yang, marks), n):
		for b in _rows(of(yin, marks), n):
			if range(n).all(func(i): return not b.has(a[i]) if split and yang != yin else a[i] != b[i]): out.append([a, b])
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
