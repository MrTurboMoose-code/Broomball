extends SceneTree
## How often do goals have a helper? Prints who played the ball before each goal. godot --headless --path . -s tests/helpers.gd -- seed
func _init() -> void:
	var sd := int(OS.get_cmdline_user_args()[0]); var teams := Teams.load_all(); var sk := Brain.load_skills()
	var r := Match.load_rules(); r.real_minutes_per_half = 5; r.mercy = 99
	var w := Match.create(Sim.load_balance(), r, teams[sd % 8], teams[(sd + 3) % 8], sd * 77); w.human_team = []; w.ctrl0 = -1
	var b := Brain.new(sk.medium, sk.medium, sd); var t := Tally.new(); var log: Array[String] = []; var last := -1; var ps := 0; var pulled := 0
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 1500:
		w.step([], b.think(w)); t.watch(w, w.events)
		if w.touches != last:
			last = w.touches; log.append("%s%d %s" % ["HA"[w.last_team] if w.last_team >= 0 else "?", w.last_by, w.last_touch])
		for e in w.events:
			if e.type == "goal": print("GOAL by %d, helpers %s, before: %s" % [e.who, t.last_help, ", ".join(log.slice(-7))])
			if e.type == "penalty_shot": ps += 1
			if e.type == "goalie_off": pulled += 1
	print("TOTAL goals %d assists %d penalty_shots %d pulled %d score %s" % [t.total(0, "g") + t.total(1, "g"), t.total(0, "a") + t.total(1, "a"), ps, pulled, w.m.score]); quit()
