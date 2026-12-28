extends SceneTree
## Full swings by each kind of shooter: how many leave the rink, and how many go in against a goalie on his own.
## tests/h.sh full_shots.gd who=steady|medium|hard|wild [n=60] [golf] [any number from balance.json=...]     One shooter at a time: run the four side by side. check = fail if too many go out
func _init() -> void:
	var b := Sim.load_balance(); var id := "steady"; var many := 60; var golf := false; var check := false; var own := {}
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0)
		if k == "who": id = a.get_slice("=", 1)
		elif k == "n": many = int(a.get_slice("=", 1))
		elif k == "golf": golf = true
		elif k == "check": check = true
		elif b.has(k): b[k] = float(a.get_slice("=", 1))
		elif a.contains("="): own[k] = float(a.get_slice("=", 1))      # clean=0.6 power=1.1: tried on this shooter
	var who: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/shooters.json"))[id] as Dictionary).duplicate()
	who.merge(own, true)
	var line := ""; var out := 0; var all := 0; var goals := 0; var kept := 0
	for from: Array in [[2.0, 4.0], [10.0, 0.0], [10.0, 7.0], [15.0, 3.0], [18.0, 0.0], [18.0, 6.0], [20.5, 2.5]]:
		var o := 0; var got := 0
		for s in many:
			var run := s % 2 == 1
			var g := Sim.new(b, s * 13 + 1 + int(from[0] * 700.0 + from[1] * 90.0))
			g.shooter = who; g.runners[0].golf_style = golf
			g.rpos = Vector2(from[0] - (3.5 if run else 0.0), from[1]); g.bpos = Vector3(g.rpos.x + 0.8, 0.073, from[1] + 0.3)
			var i := SimInput.new()
			if run: i.move = Vector2(1, 0)
			for k in 18: g.step(i)
			i.aim = [Vector2(1, 1), Vector2(1, -1), Vector2(-0.3, 1), Vector2(-0.3, -1)][s / 2 % 4]
			i.windup = true
			for k in (60 if golf else 36): g.step(i)
			i.windup = false; i.release_shot = true
			g.step(i); i = SimInput.new()
			for k in 150:
				g.step(i)
				if g.goals > 0: got += 1; break
				var e := Rink.edge(g.ball2())
				if e > 0.4 or g.bpos.y > Rink.GLASS_TOP and e > -0.1: o += 1; break
		all += many; out += o; goals += got
		line += "  %.0f,%.0f: out %d%% in %d%%" % [27.0 - from[0], from[1], o * 100 / many, got * 100 / many]
	print("%-9s%s out %.1f%%  goals %.1f%%  |%s" % [id, " golf" if golf else "", out * 100.0 / all, goals * 100.0 / all, line])
	quit(int(check and out * 100.0 / all > 6.0))
