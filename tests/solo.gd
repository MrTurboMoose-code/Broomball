extends SceneTree
## Penalty shots taken by the computer, one line each. godot --headless --path . -s tests/solo.gd -- [n=200] [show]
func _init() -> void:
	var n := 200
	for a in OS.get_cmdline_user_args(): if a.begins_with("n="): n = int(a.substr(2))
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var res := {}
	for sd in n:
		var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[sd % 8], teams[(sd + 3) % 8], sd); w.human_team = []; w.ctrl0 = -1
		var b := Brain.new(sk.medium, sk.medium, sd); w.m.foul_on = sd % 5
		w.m._start_shot(w); var how := "ran out"; var line := ""; var t := 0
		while w.m.phase == Match.Ph.PLAY and t < 1200:
			t += 1; w.step([], b.think(w))
			for e in w.events:
				if e.type in ["goal", "save", "post", "smother"]: how = e.type
				if e.type == "strike": line += " hit at %.1f m z %.1f, goalie z %.1f out %.1f st %d, ball v %.0f to z %.1f" % [27.0 - w.bpos.x, w.bpos.z, w.goalies[1].pos.y, 27.0 - w.goalies[1].pos.x, w.goalies[1].st, w.bvel.length(), w.bpos.z + w.bvel.z / maxf(w.bvel.x, 0.1) * (27.0 - w.bpos.x)]
		if how == "ran out" and line != "": how = "wide"
		res[how] = res.get(how, 0) + 1
		if "show" in OS.get_cmdline_user_args(): print(how, line)
	print(res); quit()
