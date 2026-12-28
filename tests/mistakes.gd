extends SceneTree
## The computer's mistakes (R44): how many of each in some minutes of play. tests/mistakes.sh runs a lot of them at once and adds up.
## tests/h.sh mistakes.gd [seed=1] [skill=medium] [mins=5]
func _init() -> void:
	var sd := 1; var lv := "medium"; var mins := 5.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): sd = int(a.get_slice("=", 1))
		if a.begins_with("skill="): lv = a.get_slice("=", 1)
		if a.begins_with("mins="): mins = float(a.get_slice("=", 1))
	var teams := Teams.load_all(); var sk := Brain.load_skills()
	var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[sd % 8], teams[(sd + 3) % 8], sd * 7919); w.ctrl0 = -1; w.human_team = []
	var br := Brain.new(sk[lv], sk[lv], sd); var n := {}; var lost := 0.0; var live := 0.0
	while w.tick < int(mins * 3600.0) and w.m.phase != Match.Ph.OVER:
		w.step([], br.think(w))
		for e in w.events:
			if e.type in ["from_behind", "boarding", "high_broom", "hand_pass", "tripping", "interference", "goal", "hit", "air_hit"]: n[e.type] = n.get(e.type, 0) + 1
		if w.m.live():
			live += Sim.DT
			for p: Runner in w.runners: if not p.out and w.tick < int(br.plans[p.idx].get("lost_to", 0)) and w.carrier >= 0 and w.runners[w.carrier].team != p.team: lost += Sim.DT
	n.lost = snappedf(lost, 0.1); n.live = snappedf(live, 0.1); n.mins = w.tick / 3600.0
	print("MISTAKES ", JSON.stringify(n)); quit()
