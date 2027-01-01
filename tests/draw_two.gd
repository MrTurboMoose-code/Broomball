extends SceneTree
## Two people on one team (or against each other: against) press everything through whole games: does one of them take every face-off? Also counts who's in the box.
## tests/h.sh draw_two.gd games=3 seed=1 [against] [show]
func _init() -> void:
	var o := {"games": "2", "seed": "1", "place": "arena"}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "yes"
	var teams := Teams.load_all(); var skills := Brain.load_skills(); var draws := 0; var bad := 0; var most := 0; var two: bool = not "against" in o
	for n in int(o.games):
		var sd := int(o.seed) + n; var rng := RandomNumberGenerator.new(); rng.seed = sd
		var rules := Match.load_rules(); rules.place = o.place; rules.real_minutes_per_half = 2; rules.contact = ["big", "book", "none"][sd % 3]; rules.ot_minutes = 5.0
		var w := Match.create(Sim.load_balance(), rules, teams[sd % 8], teams[(sd + 3) % 8], sd * 7919); var br := Brain.new(skills.medium, skills.medium, sd)
		w.human_team.assign([0, 0] if two else [0, 1]); w.m._setup_draw(w, Vector2.ZERO); var was := -1; var told := false; var log := []
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 14:
			var out := br.think(w); var hands := []
			for h in 2:
				var at := w.ctrl_of(h); var i: SimInput = out[at].copy() if at >= 0 else SimInput.new()
				if rng.randf() < 0.03: i.swap = true
				if rng.randf() < 0.02: i.pass_power = 0.3
				if rng.randf() < 0.004: i.change = true
				if rng.randf() < 0.002: i.pull = true
				if rng.randf() < 0.03: i.dive = true
				if rng.randf() < 0.02: i.wrist = true
				hands.append(i)
			if "fouls" in o and w.m.live() and rng.randf() < 0.004: w.m.foul(w, w.runners[rng.randi() % 5], "tripping", w.runners[6])
			w.step(hands, out)
			var ph := w.m.phase
			if ph == Match.Ph.DRAW and was != ph: draws += 1; told = false; log = []
			if ph == Match.Ph.DRAW or ph == Match.Ph.PLAY and not w.m.drawn:
				for team in ([0] if two else [0, 1]):
					var c := w.m.centre(w, team)
					if not told and w.ctrl.find(c.idx) < 0:
						told = true; bad += 1
						print("FAIL  game %d, %.0f s: nobody has the centre (%d) of team %d. ctrl %s, phase %d, %.2f to the drop, why %s, on the ice %s, pens %s" % [sd, w.tick / 60.0, c.idx, team, w.ctrl, ph, w.m.drop_t, w.m.why, w.m._on_ice(w, team).map(func(p: Runner) -> int: return p.idx), w.m.pens.map(func(x: Dictionary) -> int: return x.who)])
			was = ph; most = maxi(most, w.m.pens.size())
	print("DRAW TWO: %d face-offs, %d without a person, at most %d penalties at once. %s" % [draws, bad, most, "ALL PASSED" if bad == 0 else "FAILED"]); quit(int(bad > 0))
