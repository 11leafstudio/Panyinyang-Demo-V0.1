extends RefCounted
## 抽真相：谁动的手（阳凶），谁布的局（阴凶），每处现场各留下哪两道痕迹。
## 只看案子自己的种子：没结案之前，再开多少局都是同一个真相。
##
## 每道痕迹左右两列各有一人留得下。两条规矩保证一定推得出来：
## 同一个人在各处现场的痕迹不重样，两条同色线就只会交在他一个人身上；
## 同一处现场的红痕和银痕不一样，只查了这一处时，听出谁在说谎也能认准。

const SeededRng := preload("res://core/seeded_rng.gd")


## 返回 {"yang_id", "yin_id", "marks": {现场: [红痕, 银痕]}}。教学的旧卷把真相写死在案件表里。
static func draw(case_seed: int, doc: Dictionary, marks: Dictionary) -> Dictionary:
	if doc.has("truth"): return doc.truth
	var q := SeededRng.new(case_seed * 131 + 17)
	var yang: String = doc.cast_ids[q.next_int(0, doc.cast_ids.size() - 1)]
	var yin: String = doc.cast_ids[q.next_int(0, doc.cast_ids.size() - 1)]
	var all := deals(yang, yin, doc.scenes.size(), marks)
	var pick: Array = all[q.next_int(0, all.size() - 1)]
	var out := {"yang_id": yang, "yin_id": yin, "marks": {}}
	for i in doc.scenes.size(): out.marks[doc.scenes[i].id] = [pick[0][i], pick[1][i]]
	return out


## 两名真凶在 n 处现场留痕的全部摆法，每种是 [各处的红痕, 各处的银痕]
static func deals(yang: String, yin: String, n: int, marks: Dictionary) -> Array:
	var out: Array = []
	for a in _rows(of(yang, marks), n):
		for b in _rows(of(yin, marks), n):
			if range(n).all(func(i): return a[i] != b[i]): out.append([a, b])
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
