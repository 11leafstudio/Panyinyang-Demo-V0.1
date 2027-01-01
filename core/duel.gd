extends RefCounted
## 天平对决的全部规则。不碰画面，只往事件流里记发生了什么。
##
## 一根横梁说清所有数值：正数偏阳（左盘沉），负数偏阴（右盘沉）。
## 每回合敌方先施压，玩家把手牌置入卦槽，落定时看天平停在哪：
##   倾覆 overturn　越过敌方对侧的倾覆线 → 破印，心劫也往那侧偏
##   太极 taiji　恰好归零，且阴牌阳牌都出过 → 破 1 印，心劫回落；连着用，敌方下一回合压得更重
##   失衡 struck　越过敌方一侧的倾覆线 → 心劫大偏
##   余势 carry　都不是 → 倾斜留到下回合
## 三个卦槽放满，自左至右的阴阳次序合成一卦（data/cards/trigrams.json），多得一种效果；有卦签的卦效果加倍。
## 心劫抵达一端就失控，丢 1 神识，入魔（极阳）或化傀（极阴）：两回合里倒向哪侧都算倾覆，
## 而且破得更多，以此击败对手还能把神识拿回来。神识已经空了还失控，或者最后一次失控没能倾覆，就输。

const EventLog := preload("res://core/event_log.gd")

const YANG := 1
const YIN := -1
## 一场对决里会变的东西。推演（forecast）靠它存档、退回。
const STATE := ["seals", "pol", "carry", "push", "heart", "spirit", "form", "form_left", "turn", "draw_pile", "hand",
	"discard", "slots", "jammed", "over", "strain", "_calm", "_ease", "_bonus_draw", "_overturned", "_fury"]

var log: EventLog
var rng
var t: Dictionary            ## 调参表
var cards: Dictionary        ## id -> 牌
var foe: Dictionary
var trigrams: Dictionary     ## 八卦表；空的就是还没教成卦
var signs: Array             ## 有卦签的卦

var seals: int
var pol: int                 ## 敌方现在站哪边
var carry := 0               ## 上回合留下的倾斜
var push := 0                ## 敌方这回合压了多少（带正负号）
var strain := 0              ## 其中有多少是连用太极招来的
var heart := 0
var spirit: int
var form := 0                ## 0 平常，1 走火入魔，-1 冰心化傀
var form_left := 0
var turn := 0
var draw_pile: Array = []
var hand: Array = []
var discard: Array = []
var slots: Array = []        ## 每格 null 或 {"id", "flip"}
var jammed := -1
var over := ""               ## "" / "win" / "lose"

var _calm := 0               ## 连着用了几回合太极
var _ease := 0               ## 坎卦让敌方下回合少压多少
var _bonus_draw := 0
var _overturned := 0
var _fury := false
var _hands: Array = []       ## 教学对决排定的手牌，第几回合拿第几手；用完照常抽牌


func _init(p_log: EventLog, p_rng, tuning: Dictionary, card_table: Dictionary, p_foe: Dictionary, deck: Array, p_heart: int, p_spirit: int, broken := 0, hands := [], p_trigrams := {}, p_signs := []) -> void:
	log = p_log
	rng = p_rng
	t = tuning
	cards = card_table
	foe = p_foe
	trigrams = p_trigrams
	signs = p_signs
	seals = maxi(1, int(foe.seals) - broken)
	pol = int(foe.pol)
	heart = p_heart
	spirit = p_spirit
	draw_pile = rng.shuffled(deck)
	slots.resize(int(t.slot_count))
	_hands = hands
	log.push("duel_start", {"foe": foe.id, "seals": seals, "broken": broken, "heart": heart})
	_check_form()
	_begin_turn()


func limit() -> int:
	return int(foe.limit)


# ---------- 玩家能做的几件事 ----------

func can_place(id: String) -> bool:
	return over == "" and not (form != 0 and int(cards[id].pol) == -form)


func place(hand_index: int, slot: int) -> bool:
	if over != "" or hand_index < 0 or hand_index >= hand.size() or slot < 0 or slot >= slots.size():
		return false
	if slots[slot] != null or slot == jammed or not can_place(hand[hand_index]):
		return false
	slots[slot] = {"id": hand[hand_index], "flip": false}
	hand.remove_at(hand_index)
	return true


func take_back(slot: int) -> bool:
	if over != "" or slots[slot] == null:
		return false
	hand.append(slots[slot].id)
	slots[slot] = null
	return true


## 两个卦槽里的牌对调；有一格空着，就是挪过去。次序变了，卦也跟着变
func swap(a: int, b: int) -> bool:
	if over != "" or a == b or jammed in [a, b] or slots[a] == null: return false
	var x = slots[a]
	slots[a] = slots[b]
	slots[b] = x
	return true


func flip(slot: int) -> bool:
	if over != "" or form != 0 or slots[slot] == null or cards[slots[slot].id].effect != "flip":
		return false
	slots[slot].flip = not slots[slot].flip
	return true


## 现在落定会怎样。画面上的天平就是照它摆的，没有藏起来的数。
func preview() -> Dictionary:
	var list: Array = []
	for s in slots:
		list.append(null)
	var now_push := push
	var yang := false
	var yin := false
	for i in slots.size():
		if slots[i] == null: continue
		var c: Dictionary = cards[slots[i].id]
		var p := int(c.pol)
		if slots[i].flip: p = -p
		var w := int(c.weight)
		if c.effect == "echo" and i > 0 and list[i - 1] != null: w = list[i - 1].w
		if p == form and form != 0: w = w * 2 if form == YANG else w + 1
		list[i] = {"p": p, "w": w}
		if c.effect == "boost" and i > 0 and list[i - 1] != null and list[i - 1].p != 0: list[i - 1].w += 2
		if c.effect == "dampen": now_push = signi(now_push) * maxi(0, absi(now_push) - 2)
		if c.effect == "turn": now_push = -now_push
		if p == YANG or c.effect == "both": yang = true
		if p == YIN or c.effect == "both": yin = true
	var tilt := carry + now_push
	for x in list:
		if x != null: tilt += x.p * x.w
	var gua := _gua(list)
	tilt += (YANG if yang else YIN) * power(gua, "lean")      # 乾与坤：三张同色，再压一把
	return {"tilt": tilt, "push": now_push, "chips": list, "gua": gua, "result": _judge(tilt, yang and yin)}


## 三张牌合成哪一卦。没有放满，或有一张不分阴阳，都不成卦。
func _gua(list: Array) -> String:
	var lines := ""
	for x in list: lines += "" if x == null or x.p == 0 else ("1" if x.p == YANG else "0")
	for id in trigrams: if trigrams[id].lines == lines: return id
	return ""


## 只差一张牌时，补上阳牌、阴牌各成哪一卦：{1: 卦, -1: 卦}。封锁了的那种牌不算
func ahead() -> Dictionary:
	var out := {}
	var list: Array = preview().chips
	var at := list.find(null)
	if list.count(null) != 1 or at == jammed: return out
	for p in [YANG, YIN]:
		list[at] = {"p": p}
		var g := _gua(list)
		if g != "" and form != -p: out[p] = g
	return out


## 这一卦的效果有多大。写了 effect 的，不是这种效果就算 0。
func power(gua: String, effect := "") -> int:
	if gua == "" or effect not in ["", trigrams[gua].effect]: return 0
	return int(trigrams[gua].amount) * (int(t.sign_times) if signs.has(gua) else 1)


func _judge(tilt: int, both: bool) -> String:
	if absi(tilt) >= limit():
		return "overturn" if form != 0 or signi(tilt) != pol else "struck"
	if tilt == 0 and both:
		return "taiji"
	return "carry"


## 现在落定，这一回合会收在哪里：破几印、心劫到哪、失不失控、敌方下回合压多少。
## 做法是真的落定一次再退回来，所以和实际结果不会有出入。
func forecast() -> Dictionary:
	var v := preview()
	var keep := pack()
	var real := log
	var dice: int = rng.get_state()
	log = EventLog.new()
	settle()
	var out := {"result": v.result, "tilt": v.tilt, "gua": v.gua, "start": pol * (carry + push), "draw": maxi(0, hand.size() - int(t.hand_size)), "broken": int(keep.seals) - seals, "seals": seals, "heart": heart,
		"form": form, "spirit": spirit, "carry": carry, "push": push, "strain": strain, "over": over}
	log = real
	rng.set_state(dice)
	unpack(keep)
	return out


func pack() -> Dictionary:
	var keep := {}
	for k in STATE: keep[k] = get(k).duplicate(true) if get(k) is Array else get(k)
	return keep


func unpack(keep: Dictionary) -> void:
	for k in STATE: set(k, keep[k])


func settle() -> void:
	if over != "": return
	var v := preview()
	var used: Array = []
	for s in slots:
		if s != null: used.append(s.id)
	log.push("settle", {"tilt": v.tilt, "result": v.result, "used": used, "gua": v.gua})
	var was := seals
	carry = v.tilt
	_calm = _calm + 1 if v.result == "taiji" else 0
	match v.result:
		"overturn": _overturn(v.tilt, used, power(v.gua, "strike"))
		"taiji":
			_break(int(t.taiji_seals) + power(v.gua, "light"), "taiji")
			if form == 0: _move_heart(-signi(heart) * mini(absi(heart), int(t.taiji_calm)))
		"struck":
			carry = 0
			log.push("struck", {"pol": pol})
			_move_heart(pol * int(t.struck_heart))
		"carry": carry += signi(carry) * power(v.gua, "hold")
	_ease = power(v.gua, "ease")
	_bonus_draw += power(v.gua, "draw")
	if over == "": _trade(power(v.gua, "trade"))
	if over == "": _after(used, v.tilt)
	if over == "" and foe.quirk == "swap" and seals < was:
		pol = -pol
		log.push("swap", {"pol": pol})
	for s in slots.size():
		if slots[s] != null: discard.append(slots[s].id)
		slots[s] = null
	discard.append_array(hand)       # 没用的也弃掉：手里不会攒一堆反色牌
	hand = []
	if over == "": _check_form()
	if over == "": _begin_turn()


# ---------- 结算细节 ----------

func _overturn(tilt: int, used: Array, more: int) -> void:
	var n := int(t.overturn_seals) + more
	if absi(tilt) - limit() >= int(t.overturn_extra): n += 1
	for id in used:
		if cards[id].effect == "heavy": n += 1
	if form == YANG: n += 1
	if guarded(): n = 1
	_overturned += 1
	_fury = true
	carry = 0
	var was := form
	if was != 0:                 # 绝境翻盘：心劫归零
		form = 0
		heart = 0
	_break(n, "overturn", was != 0)
	if over != "": return
	if was != 0: log.push("form_end", {"form": was, "saved": true})
	else: _move_heart(signi(tilt) * int(t.overturn_heart))


## 墨伞还撑着：第一次倾覆只破 1 印
func guarded() -> bool:
	return foe.quirk == "guard" and _overturned == 0


## wild：失控期间的倾覆。以此击败对手，丢掉的神识拿回来
func _break(n: int, by: String, wild := false) -> void:
	n = mini(n, seals)
	seals -= n
	log.push("break", {"count": n, "left": seals, "by": by})
	if seals <= 0:
		over = "win"
		if wild:
			spirit = mini(spirit + int(t.form_refund), int(t.spirit))
			log.push("spirit", {"left": spirit, "back": true})
		log.push("duel_end", {"win": true, "heart": heart, "spirit": spirit})


## 兑卦：拿心劫换定印。最多回落 n 格，每 2 格破 1 印
func _trade(n: int) -> void:
	if form != 0: return
	n = mini(n, absi(heart))
	_move_heart(-signi(heart) * n)
	if n >= 2: _break(n / 2, "trade")


func _after(used: Array, tilt: int) -> void:
	for id in used:
		match cards[id].effect:
			"calm": _move_heart(-signi(heart))
			"toxin": _move_heart(1)
			"draw": _bonus_draw += 2
	if foe.quirk == "smoke" and tilt != 0: _move_heart(1)
	if foe.quirk == "slide": carry -= 1
	if form != 0:
		form_left -= 1
		if form_left <= 0:
			heart = form * 2
			log.push("form_end", {"form": form, "saved": false})
			form = 0
			if spirit <= 0: _lose()


func _move_heart(d: int) -> void:
	if d == 0 or form != 0: return
	heart = clampi(heart + d, -int(t.heart_max), int(t.heart_max))
	log.push("heart", {"now": heart, "move": d})


func _check_form() -> void:
	if form != 0 or absi(heart) < int(t.heart_max): return
	if spirit <= 0:
		_lose()
		return
	spirit -= 1
	log.push("spirit", {"left": spirit})
	form = signi(heart)
	form_left = int(t.form_turns)
	log.push("form", {"form": form, "turns": form_left})


func _lose() -> void:
	over = "lose"
	log.push("duel_end", {"win": false, "heart": heart, "spirit": spirit})


func _begin_turn() -> void:
	turn += 1
	if turn >= int(t.long_turn):           # 久战伤神：心劫跟着敌方偏，拖不成僵局
		_move_heart(pol)
		_check_form()
		if over != "": return
	var want := int(t.hand_size) + _bonus_draw
	_bonus_draw = 0
	if turn <= _hands.size(): hand = _hands[turn - 1].duplicate()
	while hand.size() < want:
		if draw_pile.is_empty():
			if discard.is_empty(): break
			draw_pile = rng.shuffled(discard)
			discard = []
		hand.append(draw_pile.pop_back())
	var w := int(foe.push[(turn - 1) % foe.push.size()])
	if foe.quirk == "chase" and signi(carry) == pol: w += 1
	if foe.quirk == "weight" and _fury: w += 2
	_fury = false
	strain = int(t.taiji_press) if _calm > 1 else 0
	if form == YIN:                                                           # 冰心：敌方被冻住
		w = 0
		strain = 0
	w = maxi(0, w + strain - _ease)
	push = pol * w
	jammed = rng.next_int(0, slots.size() - 1) if foe.quirk == "jam" else -1
	log.push("turn", {"turn": turn, "push": push, "carry": carry, "hand": hand.duplicate(), "jam": jammed})
