extends "res://core/duel.gd"
## 试牌：单独摸一摸某一张牌的手感。规则和正式对决一样，只是这张牌每回合必在手里；
## 敌方是一只印多、压得轻的墨蛉，够打上许多回合。

const FOE := {"seals": 20, "push": [2, 1, 2]}         ## 它站在这张牌的对面，牌才使得上劲

var id := ""                         ## 试的是哪张牌


func _init(run, p_id: String) -> void:
	id = p_id
	var foe_now: Dictionary = run.foes.inkmite.merged(FOE, true)
	if int(run.cards[id].pol) > 0: foe_now.pol = YIN
	super(run.log, run.rng, run.t, run.cards, foe_now, run.deck + [id], 0, run.spirit, 0, [], run.trigrams)


## 没抽到，就从牌堆里拿它换掉最后抽到的一张。留在卦槽里的那张也算
func _begin_turn() -> void:
	super()
	if over != "" or hand.has(id) or hand.is_empty() or slots.any(func(x): return x != null and x.id == id): return
	for pile in [draw_pile, discard]:
		if not pile.has(id): continue
		pile.erase(id)
		pile.append(hand.pop_back())
		hand.append(id)
		return


## 心劫直接拨动一格，不拨到失控
func lean(d: int) -> void:
	if form == 0: heart = clampi(heart + d, 1 - int(t.heart_max), int(t.heart_max) - 1)
