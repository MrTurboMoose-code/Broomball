extends SceneTree
## Do the defence hold the red line and join the attack, and do forwards get back? Computer against computer, one whole game.
## godot --headless --path . -s tests/positions.gd -- [seed=1] [skill=medium]      Many at once, added up: tests/positions.sh medium 1 24
func _init() -> void:
	var o := {"seed": "1", "skill": "medium"}
	for a in OS.get_cmdline_user_args(): if a.get_slice("=", 0) in o: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var sd := int(o.seed); var teams := Teams.load_all(); var sk := Brain.load_skills()
	var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[sd % 8], teams[(sd + 3) % 8], sd * 77); w.human_team = []; w.ctrl0 = -1
	var br := Brain.new(sk[o.skill], sk[o.skill], sd)
	for a in OS.get_cmdline_user_args():                       # way.line.slot_out=0 or ai.step=0.5 tries another number without changing the file
		var k := a.get_slice("=", 0).split(".")
		if k[0] == "way": br.ways[k[1]][k[2]] = float(a.get_slice("=", 1))
		elif k[0] == "ai": for t in 2: br.skill[t][k[1]] = float(a.get_slice("=", 1))
	var n := {"exits": 0, "carried": 0, "met": 0, "tries": 0, "kept": 0, "att_t": 0, "d_x": 0.0, "d_deep": 0, "d_deepest": 0.0, "rush": 0, "rush_att": 0, "rush_back": 0, "rush_f": 0, "alone": 0,
		"beat_t": 0, "beat_sprint": 0, "beat_speed": 0.0, "lost": 0, "back3": 0, "goals": 0, "shots": 0, "offside": 0, "icing": 0, "stamina": 0.0, "stamina_n": 0, "pen": 0, "ups": 0, "up_won": 0, "up_loose": 0, "up_out": 0, "up_goal": 0, "joins": 0, "in_t": 0, "join_t": 0, "tired": 0}
	var ups: Array = []; var was := [-1, -1]; var joined := [-1, -1]; var before := [0, 0]
	var had := -1; var held := 0; var lost: Array = []; var last_x := 0.0; var coming := false; var near_line := -1; var line_t := 0
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 25:
		w.step([], br.think(w))
		for e in w.events:
			if e.type in ["offside", "icing"]: n[e.type] += 1
			elif e.type in ["foul_seen", "delayed_penalty"]: n.pen += 1
		for t in 2:                                                                        # who stepped up, and what came of it in the next two and a half seconds
			if br._step[t].who >= 0 and was[t] < 0: n.ups += 1; ups.append([t, w.tick, false])
			was[t] = br._step[t].who
			if br._join[t] >= 0 and joined[t] < 0: n.joins += 1
			joined[t] = br._join[t]; n.in_t += int(br._set[t]); n.join_t += int(br._join[t] >= 0)
			if w.m.score[t] > before[t]: n.up_goal += ups.filter(func(u: Array) -> bool: return u[0] != t).size()
			before[t] = w.m.score[t]
		for u: Array in ups.duplicate():
			var x: float = w.bpos.x * w.m.att[u[0]]
			if not u[2] and x > 0.0 and (w.carrier >= 0 and w.runners[w.carrier].team == u[0]): n.up_won += 1; u[2] = true
			elif not u[2] and x <= 0.0: n.up_out += 1; u[2] = true
			if w.tick - u[1] > 720: ups.erase(u)
		if not w.m.live():
			lost.clear(); had = -1; held = 0; near_line = -1; coming = false; last_x = w.bpos.x; continue
		if w.tick % 60 == 0:
			for p: Runner in w.runners: if not p.out: n.stamina += p.stamina; n.stamina_n += 1
		if w.carrier >= 0:
			var c: Runner = w.runners[w.carrier]
			if c.team != had:
				if had >= 0 and held > 60 and w.bpos.x * w.m.att[had] > 6.0: n.lost += 1; lost.append([had, w.tick])
				if had >= 0 and near_line == had: near_line = -1
				if near_line == c.team: n.kept += 1; near_line = -1                      # they had it on its way out and we got it back in there
				had = c.team; held = 0; coming = false
			held += 1
			var bx := w.bpos.x * c.att
			if bx > 12.0:                                                                 # attacking, ball in deep
				var most := -99.0
				for p: Runner in w.runners:
					if p.team == c.team and not p.out and p.back(): n.d_x += p.pos.x * p.att / 2.0; n.d_deep += int(p.pos.x * p.att > 10.0); most = maxf(most, p.pos.x * p.att)
				n.att_t += 1; n.d_deepest += maxf(most, -30.0)
			if bx < 0.0 and bx > -7.0 and c.vel.x * c.att > 1.0 and near_line != 1 - c.team and w.m.live():      # on its way out of their own end
				n.tries += 1; near_line = 1 - c.team
			if bx > 0.0 and bx < 8.0: coming = true
			if coming and bx >= 8.8 and last_x * c.att < 8.8:                               # over the blue line: who's back
				n.rush += 1; coming = false; var back := 0
				for p: Runner in w.runners:
					if p.out: continue
					if p.team == c.team: n.rush_att += int(p.pos.x * c.att > bx - 5.0)
					elif p.pos.x * c.att > bx: back += 1; n.rush_f += int(not p.back())
				n.rush_back += back; n.alone += int(back == 0)
			for p: Runner in w.runners:                                                    # forwards the ball has gone past, while the others carry it up
				if p.team != c.team and not p.out and not p.back() and not p.lying() and c.vel.x * c.att > 2.0 and bx > -12.0 and p.pos.x * c.att < bx - 1.0:
					n.beat_t += 1; n.beat_sprint += int(p.vel.length() > w.n("jog_speed") * 1.1 or br.out[p.idx].sprint); n.beat_speed += p.vel.length()
		for k: Array in lost.duplicate():
			if w.tick - k[1] == 180:                                                       # three seconds after losing it: how many are between the ball and our net
				for p: Runner in w.runners: n.back3 += int(p.team == k[0] and not p.out and p.pos.x * p.att < w.bpos.x * p.att)
				lost.erase(k)
		for t in 2:                                                                        # the ball leaves the end team t attacks
			if last_x * w.m.att[t] > 0.0 and w.bpos.x * w.m.att[t] <= 0.0 and had == 1 - t:
				n.exits += 1; n.carried += int(w.carrier >= 0); near_line = -1; var near := 99.0
				for p: Runner in w.runners: if p.team == t and not p.out: near = minf(near, p.pos.distance_to(w.ball2()))
				n.met += int(near < 2.0)
		last_x = w.bpos.x
	n.goals = w.m.score[0] + w.m.score[1]; n.shots = w.m.shots[0] + w.m.shots[1]
	print("POS ", JSON.stringify(n)); quit()
