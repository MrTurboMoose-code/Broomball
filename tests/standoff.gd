extends SceneTree
## Somebody who does nothing with the ball can't keep it for long: how long does the other team take to get it off them, wherever they stand?
## godot --headless --path . -s tests/standoff.gd [-- foe=hard]
var bad := 0
func _init() -> void:
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("foe="): only = a.substr(4)
	for foe: String in ["medium", "hard"]:
		if only != "" and foe != only: continue
		var longest := []; var stuck := 0
		for n in 12:
			var rules := Match.load_rules(); rules.injuries = false; rules.fights = false; rules.penalties = false
			var w := Match.create(Sim.load_balance(), rules, teams[n % 8], teams[(n + 3) % 8], n * 7 + 5); w.human_team.assign([0])
			var br := Brain.new(sk.mates, sk[foe], n); var i := SimInput.new(); var run := 0.0; var most := 0.0; var where := Vector2.ZERO
			for k in 60 * 100:
				w.step([i], br.think(w))
				if w.carrier >= 0 and w.carrier == w.ctrl0 and w.m.phase == Match.Ph.PLAY: run += 1 / 60.0
				else: run = 0.0
				if run > most: most = run; where = w.runners[w.ctrl0].pos
			longest.append(snappedf(most, 0.1)); stuck += int(most > 25.0)
			if most > 25.0: print("      seed ", n, " kept it ", snappedf(most, 0.1), " s at ", where)
		print("%s  %s take it off somebody who stands still  longest per game %s" % ["ok  " if stuck == 0 else "FAIL", foe, longest]); bad += int(stuck > 0)
	print("STANDOFF: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
