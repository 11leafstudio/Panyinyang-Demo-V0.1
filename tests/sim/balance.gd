extends SceneTree
## 粗测难度：godot --headless --path . -s tests/sim/balance.gd -- [每种打多少场]
const Tables := preload("res://scripts/tables.gd")
const Duel := preload("res://core/duel.gd")
const Rng := preload("res://core/seeded_rng.gd")
const Log := preload("res://core/event_log.gd")
const Bot := preload("res://tests/bot.gd")

func _initialize() -> void:
	var n := 30
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: n = int(args[0])
	var cards := Tables.table("res://data/cards/cards.json")
	var foes := Tables.table("res://data/foes/foes.json")
	var t := Tables.tuning()
	for level in [0, 1, 2]:
		for f in foes:
			var c := {"win": 0, "turns": 0, "overturn": 0, "taiji": 0, "struck": 0, "carry": 0, "form": 0, "saved": 0, "spirit": 0}
			for s in n:
				var deck := Tables.start_deck(cards)
				if int(foes[f].seals) >= 6: deck += ["ev_poison", "ev_mask"]
				if f == "wuchang": deck += ["stele", "ev_wire"]
				var log := Log.new()
				var d := Duel.new(log, Rng.new(s * 7 + 1), t, cards, foes[f], deck, 0, int(t.spirit))
				Bot.play(d, level, Rng.new(s))
				c.win += int(d.over == "win"); c.turns += d.turn; c.spirit += d.spirit
				for e in log.events:
					if e.type == "settle": c[e.payload.result] += 1
					if e.type == "form": c.form += 1
					if e.type == "form_end" and e.payload.saved: c.saved += 1
			print("L%d %-12s 胜%3d%% 回合%.1f 神识%.1f | 倾覆%.1f 太极%.1f 被翻%.1f 余势%.1f | 入魔%.2f 翻盘%.2f" % [level, f, c.win * 100 / n, c.turns / float(n), c.spirit / float(n), c.overturn / float(n), c.taiji / float(n), c.struck / float(n), c.carry / float(n), c.form / float(n), c.saved / float(n)])
	quit()
