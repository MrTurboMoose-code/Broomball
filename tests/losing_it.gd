extends SceneTree
## How carriers lose the ball in whole games, and whether they were sprinting, had just stopped, or neither.
## godot --headless --path . -s tests/losing_it.gd -- seed   (tests/losing_it.sh runs several and adds them up)
func _init() -> void:
	var sd := int(OS.get_cmdline_user_args()[0]); var teams := Teams.load_all(); var sk := Brain.load_skills()
	var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[sd % 8], teams[(sd + 3) % 8], sd * 77); w.human_team = []; w.ctrl0 = -1
	var b := Brain.new(sk.medium, sk.medium, sd); var since := []; since.resize(w.runners.size()); since.fill(9.0)
	var n := {}; var had := -1
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 1500:
		var ai := b.think(w); var swung := had >= 0 and w.runners[had].swing_kind != ""
		w.step([], ai)
		for p: Runner in w.runners:
			since[p.idx] = 0.0 if ai[p.idx].sprint and p.vel.length() > 5.6 and not p.winded else since[p.idx] + Sim.DT
		var when := ""
		if had >= 0: when = "sprinting" if since[had] == 0.0 else ("just_after" if since[had] < 1.0 else "jogging")
		if had >= 0: n["time " + when] = n.get("time " + when, 0.0) + Sim.DT
		if had >= 0 and w.carrier != had and w.m.live() and not w.held():
			var c := w.runners[had]; var how := "other"
			if swung: how = ""
			elif c.st != 0: how = "knocked"
			elif w.events.any(func(e: Dictionary) -> bool: return e.type == "poked"): how = "poked"
			elif w.events.any(func(e: Dictionary) -> bool: return e.type == "lost"): how = "ran_away"
			elif w.carrier >= 0 and w.runners[w.carrier].team != c.team: how = "picked_off"
			elif w.carrier >= 0: how = "teammate"
			if how != "": n["%s %s" % [how, when]] = n.get("%s %s" % [how, when], 0.0) + 1.0
		had = w.carrier
	for k: String in n: print("LOSS ", k, " ", n[k])
	quit()
