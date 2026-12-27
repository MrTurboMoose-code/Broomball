extends SceneTree
## Same team against itself: is home or away favoured? godot --headless --path . -s tests/fair.gd -- [first seed]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]) if a.size() > 0 else 1
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.real_minutes_per_half = 3; r.mercy = 99
	var g := [0, 0]; var s := [0, 0]; var tips := 0; var ones := 0; var tipped_in := 0
	for n in 2:
		var w := Match.create(Sim.load_balance(), r, teams[(sd + n) % 8], teams[(sd + n) % 8], sd * 91 + n); w.human_team = []; w.ctrl0 = -1
		var br := Brain.new(sk.medium, sk.medium, sd * 7 + n); var last := -99
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 700:
			w.step([], br.think(w))
			for e in w.events:
				if e.type == "tip": tips += 1; last = w.tick
				if e.type == "one_timer": ones += 1; last = w.tick
				if e.type == "goal" and w.tick - last < 90: tipped_in += 1
		for k in 2: g[k] += w.m.score[k]; s[k] += w.m.shots[k]
	print("FAIR %d %d %d %d %d %d %d" % [g[0], g[1], s[0], s[1], tips, ones, tipped_in]); quit()
