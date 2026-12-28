extends SceneTree
func _init() -> void:
	var sd := int(OS.get_cmdline_user_args()[2]); var bal := Sim.load_balance(); var rules := Match.load_rules(); var sk := Brain.load_skills(); var teams := Teams.load_all()
	var tot := {}; var out: Array = []
	var w := Match.create(bal, rules, teams[sd % 8], teams[(sd + 3) % 8], sd * 7919); w.ctrl0 = -1; w.human_team = []
	var br := Brain.new(sk.mates, sk.medium, sd); var was := 0.0; var pend := {}
	var arm := -1; var held_by := -1; var held_t := 0.0
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 5:
		var cz := w.m._zone
		var ins := br.think(w)
		var lazy := w.runners[1]                       # hangs about just past the line, when they haven't got the ball
		if OS.get_cmdline_user_args().has("lazy") and not lazy.out and not lazy.has_ball and w.tick % 1800 < 1200:
			var i := SimInput.new(); i.move = (Vector2(5.0 * w.m.att[0], lazy.pos.y) - lazy.pos).limit_length(1.0); ins[1] = i
		w.step([], ins)
		if not w.m.live() or not w.m.drawn: was = 0.0; pend = {}; continue
		if w.carrier >= 0:
			var ct := w.runners[w.carrier].team
			held_t = held_t + Sim.DT if ct == held_by else 0.0; held_by = ct
		var x := w.bpos.x; var s := signf(x) if absf(x) > 0.1 else was
		if not pend.is_empty():
			if w.m.off_up == pend.t: tot.flag = tot.get("flag", 0) + 1; pend = {}
			elif s != pend.s: pend = {}; tot.backout = tot.get("backout", 0) + 1
			elif w.tick - pend.k > 25: tot[pend.why] = tot.get(pend.why, 0) + 1; out.append(pend); pend = {}
		if was != 0.0 and s != was:
			var t := 0 if w.m.att[0] == s else 1; var who := []
			for p: Runner in w.runners:
				if p.team == t and not p.out and p.pos.x * s > 0.35 and p.idx != w.carrier: who.append("%d@%.1f%s" % [p.idx, p.pos.x * s, "L" if p.idx == w.last_by else ""])
			if who: pend = {"t": t, "s": s, "k": w.tick, "why": "%s/%s/had %s/ctl %s%s" % ["same" if w.last_team == t else "other", w.last_touch, "same" if w.m.kept == t else "other", "same" if held_by == t else "other", " carrier" if w.carrier >= 0 else ""], "who": who, "ht": snappedf(held_t, 0.1), "zone": cz}
		if w.m.off_up >= 0:
			tot.arm_secs = tot.get("arm_secs", 0.0) + Sim.DT
			if arm < 0: tot.arms = tot.get("arms", 0) + 1; tot.arms_real = tot.get("arms_real", 0) + int(w.m.offs[0] or w.m.offs[1])
		arm = w.m.off_up
		if w.m.live() and s != 0.0:
			for t in 2:
				if w.m.att[t] == -s and held_by == t:
					for p: Runner in w.runners:
						if p.team == t and not p.out and p.pos.x * -s > 0.5: tot["ahead_secs"] = tot.get("ahead_secs", 0.0) + Sim.DT; break
		was = s
	print("TOT ", tot)
	for o in out: print("  ", o)
	quit()
