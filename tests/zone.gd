extends SceneTree
## Do they use all of their end, from the red line in? Where the ball and the players are while a team has it past centre. Computer against computer.
## godot --headless --path . -s tests/zone.gd -- [games=1] [seed=1] [skill=medium]
func _init() -> void:
	var o := {"games": "1", "seed": "1", "skill": "medium"}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var n := {"t": 0, "ball_high": 0, "any_high": 0, "option_high": 0, "f_high": 0, "f": 0, "d_high": 0, "d": 0, "deep3": 0, "spread": 0.0, "goals": 0, "shots": 0, "offside": 0, "delayed_offside": 0, "pass_high": 0, "pass_zone": 0, "stays": 0, "stay_t": 0, "set": 0, "set_ball": 0, "set_any": 0, "set_open": 0, "set_d": 0, "set_f": 0, "set_n": 0, "set_pass": 0, "set_back": 0}
	for g in int(o.games):
		var sd := int(o.seed) + g
		var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[sd % 8], teams[(sd + 3) % 8], sd * 77); w.human_team = []; w.ctrl0 = -1
		var br := Brain.new(sk[o.skill], sk[o.skill], sd); var was_for := -1; var been := false; var zone := -1
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 25:
			w.step([], br.think(w))
			for e in w.events: if n.has(e.type): n[e.type] += 1
			if zone < 0 or w.last_team != zone: been = false
			elif w.bpos.x * w.m.att[zone] > 12.0: been = true             # settled: it has been in deep and they still have it
			if w.pass_for >= 0 and was_for != w.pass_for:
				var q: Runner = w.runners[w.pass_for]
				if w.bpos.x * q.att > 0.5:
					n.pass_zone += 1; n.pass_high += int(q.pos.x * q.att < 9.0)
					if been: n.set_pass += 1; n.set_back += int(q.pos.x * q.att < 9.0)
			was_for = w.pass_for
			var in_zone: int = w.last_team if w.m.live() and w.last_team >= 0 and w.bpos.x * w.m.att[w.last_team] > 0.3 else -1
			if in_zone >= 0:
				n.stay_t += 1
				if zone != in_zone: n.stays += 1
			zone = in_zone
			if not w.m.live() or w.carrier < 0: continue
			var c: Runner = w.runners[w.carrier]; var bx := c.pos.x * c.att
			if bx < 1.0: continue
			n.t += 1; n.ball_high += int(bx < 9.0); var high := 0; var open := false; var deep := 0; var lo := 99.0; var hi := -99.0
			for p: Runner in w.runners:
				if p.team != c.team or p.out: continue
				var x := p.pos.x * p.att; var up := x > 0.0 and x < 9.0
				lo = minf(lo, x); hi = maxf(hi, x)
				if p.back(): n.d += 1; n.d_high += int(up)
				else: n.f += 1; n.f_high += int(up); deep += int(x >= 9.0)
				if p != c and up: high += 1; open = open or br._pass_room(w, c, w.ball2(), p.pos) > 0.3
			if been:
				n.set += 1; n.set_ball += int(bx < 9.0); n.set_any += int(high > 0); n.set_open += int(open)
				for p: Runner in w.runners:
					if p.team == c.team and not p.out and p.pos.x * p.att < 9.0:
						if p.back(): n.set_d += 1
						else: n.set_f += 1
			n.any_high += int(high > 0); n.option_high += int(open); n.deep3 += int(deep >= 3); n.spread += hi - lo
		n.goals += w.m.score[0] + w.m.score[1]; n.shots += w.m.shots[0] + w.m.shots[1]
	print("ZONE ", JSON.stringify(n)); quit()
