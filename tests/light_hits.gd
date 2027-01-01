extends SceneTree
## How hard hits away from the ball are, and what becomes of them. tests/h.sh light_hits.gd [seed=1] [mins=5]
## Computer against computer, and one person who presses Shoot next to whoever is close while the ball is elsewhere.
func _init() -> void:
	var sd := 1; var mins := 5.0; var person := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): sd = int(a.get_slice("=", 1))
		if a.begins_with("mins="): mins = float(a.get_slice("=", 1))
		if a.begins_with("person="): person = int(a.get_slice("=", 1))
	var teams := Teams.load_all(); var sk := Brain.load_skills()
	var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[sd % 8], teams[(sd + 3) % 8], sd * 7919)
	if person == 0: w.ctrl0 = -1; w.human_team = []
	var br := Brain.new(sk.medium, sk.medium, sd); var rng := RandomNumberGenerator.new(); rng.seed = sd
	while w.tick < int(mins * 3600.0) and w.m.phase != Match.Ph.OVER:
		var all := br.think(w)
		var mine: Variant = []
		if person and w.ctrl0 >= 0:
			var me := w.runners[w.ctrl0]; var i: SimInput = all[me.idx].copy(); i.wrist = false
			var near: Runner = null
			for q: Runner in w.runners:
				if q.team != me.team and not q.out and q.pos.distance_to(me.pos) < 2.2: near = q
			if near and not me.has_ball and w.ball2().distance_to(near.pos) > 2.5 and rng.randf() < 0.05: i.wrist = true; i.has_point = true; i.point = Vector3(near.pos.x, 0.1, near.pos.y)
			mine = i
		var before := w.m.foul_who
		w.step(mine, all)
		for e in w.events:
			if e.type == "hit":
				var p: Runner = w.runners[e.who]; var q: Runner = null
				for z: Runner in w.runners:
					if z.team != p.team and z.struck == p.team and z.struck_at == w.tick - 1 or z.team != p.team and z.struck_at == w.tick: q = z
				if q == null: continue
				print("HIT power %.1f ball %.1f since %.1f st %d foul %s %s" % [e.power * 9.0 if "power" in e else -1.0, w.ball2().distance_to(q.pos), q.since_ball, q.st, w.m.foul_kind if before < 0 and w.m.foul_who >= 0 else "-", "mine" if p.idx == w.ctrl0 else ""])
	quit()
