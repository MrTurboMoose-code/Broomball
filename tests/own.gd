extends SceneTree
## Goals where the team that let it in touched it last: who, how, and what happened just before. Computer against computer.
## godot --headless --path . -s tests/own.gd -- [games=2] [seed=1] [skill=medium] [style=mixed|man|house] [say]

func _init() -> void:
	var o := {"games": "2", "seed": "1", "skill": "medium", "style": "", "say": ""}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "yes"
	var bal := Sim.load_balance()
	var rules := Match.load_rules()
	var skills := Brain.load_skills()
	var teams := Teams.load_all()
	var all := 0
	var own := {}
	var sides := [0, 0, 0, 0]             # goals by the home team, the visitors, and at the +x end, the -x end
	for g in int(o.games):
		var sd := int(o.seed) + g
		var w := Match.create(bal, rules, teams[sd % 8], teams[(sd + 3) % 8], sd * 7919)
		w.ctrl0 = -1
		w.human_team = []
		if o.style != "":
			for t in 2: w.m.set_defence(t, o.style)
		var br := Brain.new(skills[o.skill], skills[o.skill], sd)
		var log: Array[String] = []
		var was := ""
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 25:
			var before := w.m.score.duplicate()
			w.step([], br.think(w))
			var c: Runner = w.runners[w.carrier] if w.carrier >= 0 else null
			var by: Runner = w.runners[w.last_by] if w.last_by >= 0 else null
			var now := "%s/%s/%s" % [c.idx if c else -1, w.last_by, w.last_touch]
			var ev := w.events.filter(func(e: Dictionary) -> bool: return e.type not in ["step", "slide"]).map(func(e: Dictionary) -> String: return "%s%s" % [e.type, ":%d" % e.who if e.who >= 0 else ""])
			if now != was or not ev.is_empty() or w.tick % 10 == 0:
				var s := "  %6.2f ball (%.1f %.1f %.1f) v(%.1f %.1f %.1f) carrier %d last %d %s team %d %s" % [w.tick / 60.0, w.bpos.x, w.bpos.y, w.bpos.z, w.bvel.x, w.bvel.y, w.bvel.z, w.carrier, w.last_by, w.last_touch, w.last_team, ev]
				if c: s += " | c at %s face %.1f v %s st %d swing %s to %s held %.1f" % [c.pos.snapped(Vector2(0.1, 0.1)), c.face, c.vel.snapped(Vector2(0.1, 0.1)), c.st, c.swing_kind, br.plans[c.idx].to.snapped(Vector2(0.1, 0.1)), br.plans[c.idx].held]
				log.append(s)
				if log.size() > 40: log.pop_front()
			was = now
			for t in 2:
				if w.m.score[t] > before[t]:
					all += 1
					sides[t] += 1
					sides[2 if w.m.att[t] > 0.0 else 3] += 1
					if w.last_team == 1 - t:
						var k := w.last_touch + ("" if by == null else (" by the defence" if by.back() else " by a forward"))
						own[k] = own.get(k, 0) + 1
						print("OWN seed %d at %.1f, %s, net of team %d at x %d" % [sd, w.tick / 60.0, k, 1 - t, -27 * int(w.m.att[1 - t])])
						if o.say != "":
							for l in log.slice(-22): print(l)
		print("GAME seed %d: %d - %d, so far by end %d - %d" % [sd, w.m.score[0], w.m.score[1], sides[2], sides[3]])
	print("GOALS %d (home %d, visitors %d, +x end %d, -x end %d) OWN %s" % ([all] + sides + [own]))
	quit()
