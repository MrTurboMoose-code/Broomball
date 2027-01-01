extends SceneTree
## Whole games without a picture, and exactly how they ended. Run it before and after a change that shouldn't touch normal games: the lines must be the same.
func _init() -> void:
	var t0 := Time.get_ticks_msec()
	for seed_value: int in [11, 12, 13, 14]:
		var r := Match.load_rules()
		r.place = ["arena", "lake", "old", "arena"][seed_value - 11]
		r.rink = ["cold", "snowy", "humid", "freezing"][seed_value - 11]
		r.real_minutes_per_half = 1.0
		var all := Teams.load_all()
		var w := Match.create(Sim.load_balance(), r, all[0], all[seed_value % 5 + 1], seed_value)
		w.human_team = []
		w.ctrl = []
		var s := Brain.load_skills()
		var b := Brain.new(s.medium, s.hard, seed_value)
		for k in 60 * 110:
			w.step([], b.think(w))
		print("same ", seed_value, " ", w.m.score, " ", w.fingerprint().md5_text())
	print("took ", Time.get_ticks_msec() - t0, " ms")
	quit()
