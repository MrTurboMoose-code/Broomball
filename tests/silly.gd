extends SceneTree
## The modes behind the secret button: a game of each without a picture. Nothing may break, the ball stays where it should, somebody scores now and then,
## and a normal game afterwards is a normal game again. Run: tests/h.sh silly.gd [mode] [seconds] [games]
var bad := 0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("  WRONG: ", what)


func _init() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(x: String) -> bool: return not x.begins_with("--"))
	var ran := 0
	var all := Teams.load_all()
	var s := Brain.load_skills()
	var only: String = args[0] if args.size() > 0 and args[0] != "all" else ""
	var secs := int(args[1]) if args.size() > 1 else 150
	var games := int(args[2]) if args.size() > 2 else 2
	for m: Dictionary in ([{"id": "normal"}] if only in ["", "normal"] else []) + Silly.modes:
		if only != "" and m.id != only:
			continue
		ran += 1
		var n := {"goals": 0, "shots": 0, "falls": 0, "keeper_falls": 0, "had": 0, "high": 0, "play": 0, "why": {}, "saves": 0, "pens": 0, "passes": 0}
		var fastest := 0.0
		for game in games:
			var r := Match.load_rules()
			r.real_minutes_per_half = 5.0
			if m.id != "normal":
				Silly.rules_for(r, m.id)
			var w := Match.create(Sim.load_balance(), r, all[game], all[game + 3], 5 + game)
			w.human_team = []
			w.ctrl = []
			var b := Silly.brain(s.medium, s.medium, 5 + game)
			var was := {}
			for k in 60 * secs:
				w.step([], b.think(w))
				ok(w.bpos.is_finite() and absf(w.bpos.x) < 60.0, "the ball is nowhere")
				if bad > 3:
					break
				if w.dome > 0.0 and w.m.phase == Match.Ph.PLAY:
					ok(Rink.edge(w.ball2()) < 0.1 and w.bpos.y < Rink.GLASS_TOP + w.dome + 0.1, "the ball got out of the dome at %s" % w.bpos)
				for e: Dictionary in w.events:
					if e.type in ["out", "roof", "offside", "icing", "frozen", "no_goal_kick", "no_goal_crease", "net_off", "high_broom", "ball_broke"]:
						n.why[e.type] = n.why.get(e.type, 0) + 1
					elif e.type == "save":
						n.saves += 1
				if w.m.phase != Match.Ph.PLAY or w.dead_t > 0.0:
					continue
				n.play += 1
				n.had += int(w.carrier >= 0)
				n.high += int(w.bpos.y > 2.0)
				fastest = maxf(fastest, w.bvel.length())
				var on := [0, 0]
				for p: Runner in w.runners:
					if p.out:
						continue
					on[p.team] += 1
					ok(Rink.edge(p.pos) < 0.05 or p.over != 0.0 or p.on_t > 0.0 or w.m.leaving(w, p), "%s: somebody is outside the boards at %s" % [m.id, p.pos])
					if p.st == Sim.St.DOWN and was.get(p.idx, 0) != p.st:
						n.falls += 1
					was[p.idx] = p.st
				for g: Goalie in w.goalies:
					if g.flat_t > 0.0 and not was.get(20 + g.team, false):
						n.keeper_falls += 1
					was[20 + g.team] = g.flat_t > 0.0
				ok(maxi(on[0], on[1]) <= int(r.get("skaters", 5)) + 1, "%s: too many on the ice: %s" % [m.id, on])
			n.goals += w.m.score[0] + w.m.score[1]
			n.shots += w.m.shots[0] + w.m.shots[1]
			n.pens += w.m.pens.size()
			ok(r.get("offside", true) or not n.why.has("offside"), "offside in a mode without it")
			ok(r.get("icing", true) or not n.why.has("icing"), "icing in a mode without it")
			ok(r.penalties or n.pens == 0, "a penalty in a mode without them")
		var mins: float = n.play / 3600.0
		print("%-8s a minute of play: goals %.2f shots %.1f falls %.1f goalies down %.1f | had %d%% high %d%% top %.0f m/s play %d%% | %s" % [m.id, n.goals / mins, n.shots / mins, n.falls / mins, n.keeper_falls / mins, 100 * n.had / n.play, 100 * n.high / n.play, fastest, 100 * n.play / (3600 * games * secs / 60), n.why])
	var w2 := Match.create(Sim.load_balance(), Match.load_rules(), all[0], all[1], 3)
	ok(Rink.HALF_LEN == 30.0 and Rink.GOAL_X == 27.0 and w2.dome == 0.0 and w2.n("accel") == Sim.load_balance().accel and Match.SPOT_X == 21.0, "a normal game isn't normal any more")
	ok(ran > 0, "no such mode: %s" % only)
	print("silly: ", "ok" if bad == 0 else "%d WRONG" % bad)
	quit(1 if bad else 0)
