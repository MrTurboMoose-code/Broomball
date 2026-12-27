extends SceneTree
## A stand-in for somebody new to the game: slow to react, runs straight at the ball, shoots roughly at the net. How do they do?
## godot --headless --path . -s tests/novice.gd -- [first seed] [skill]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]); var lv: String = a[1]
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.real_minutes_per_half = 2; r.mercy = 99; r.ot_can_tie = true; r.ot_minutes = 0.01
	var g := [0, 0]; var s := [0, 0]; var had := 0.0; var lost := 0; var live := 0.0
	for n in 3:
		var w := Match.create(Sim.load_balance(), r, teams[(sd + n) % 8], teams[(sd + n * 3 + 1) % 8 if n * 2 + 1 != 0 else 0], sd * 57 + n)
		w.human_team.assign([0]); w.m._setup_draw(w, Vector2.ZERO)
		w.m.draw_skill = [sk[lv].draw, sk[lv].draw]
		w.m.ease = [1.0, float(sk[lv].goalie)]; w.m.close = [{}, sk[lv].goalie_close]
		var br := Brain.new(sk.hard if lv == "hard" else sk.mates, sk[lv], sd * 7 + n); var rng := RandomNumberGenerator.new(); rng.seed = sd * 13 + n
		var i := SimInput.new(); var next := 0; var was := -1; var since := 0
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 330:
			i.wrist = false; i.swap = false; i.pass_power = -1.0; i.poke = false; i.dive = false
			var p: Runner = w.runners[w.ctrl0] if w.ctrl0 >= 0 else w.runners[0]
			if w.tick >= next:                               # they look again about three times a second
				next = w.tick + rng.randi_range(16, 28)
				var b := w.ball2(); var goal := Vector2(Rink.GOAL_X * p.att, 0)
				if p.has_ball:
					since += 1
					i.move = (goal + Vector2(-3.0 * p.att, rng.randf_range(-3, 3)) - p.pos).normalized(); i.sprint = rng.randf() < 0.3
					i.has_point = true; i.point = Vector3(goal.x, rng.randf_range(0.1, 1.5), rng.randfn() * 0.8)
					if p.pos.distance_to(goal) < 11.0 and rng.randf() < 0.35: i.wrist = true
					elif since > 5 and rng.randf() < 0.3:
						var best: Runner = null
						for q: Runner in w.runners:
							if q.team == 0 and q != p and not q.out and (best == null or q.pos.distance_to(p.pos) < best.pos.distance_to(p.pos)): best = q
						if best: i.point = Vector3(best.pos.x + rng.randfn(), 0.1, best.pos.y + rng.randfn()); i.pass_power = 0.2
				else:
					since = 0
					i.move = (b - p.pos).normalized(); i.sprint = rng.randf() < 0.4; i.has_point = false
					if p.pos.distance_to(b) < 1.8 and rng.randf() < 0.3: i.poke = true
					if p.pos.distance_to(b) > 7.0 and rng.randf() < 0.4: i.swap = true
				i.aim = i.move
			w.step([i], br.think(w))
			if w.m.live() and w.carrier >= 0:
				live += Sim.DT; var t: int = w.runners[w.carrier].team
				if t == 0: had += Sim.DT
				if was == 0 and t == 1: lost += 1
				was = t
		for k in 2: g[k] += w.m.score[k]; s[k] += w.m.shots[k]
	print("NOVICE %d %d %d %d %d %d" % [g[0], g[1], s[0], s[1], had * 100 / maxf(live, 1), lost]); quit()
