extends SceneTree
## Does any way of defending win too much? Team 0 plays one, team 1 another. godot --headless --path . -s tests/styles.gd -- [first seed] [team 0's] [team 1's] [skill 0] [skill 1]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0])
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.real_minutes_per_half = 2; r.mercy = 99; r.ot_can_tie = true; r.ot_minutes = 0.01
	var g := [0, 0]; var s := [0, 0]
	for n in 4:
		var x := n % 2; var t: Dictionary = teams[(sd * 2 + n / 2) % 8]
		var w := Match.create(Sim.load_balance(), r, t, t, sd * 91 + n); w.human_team = []; w.ctrl0 = -1
		w.m.set_defence(x, a[1]); w.m.set_defence(1 - x, a[2])
		var kinds := [sk[a[3] if a.size() > 3 else "medium"], sk[a[4] if a.size() > 4 else "medium"]]
		var br := Brain.new(kinds[x], kinds[1 - x], sd * 7 + n)
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 500: w.step([], br.think(w))
		for k in 2: g[k] += w.m.score[(k + x) % 2]; s[k] += w.m.shots[(k + x) % 2]
	print("STYLES %d %d %d %d" % [g[0], g[1], s[0], s[1]]); quit()
