extends SceneTree
## Face-offs in your own end (playtest, R31 and again R35): how often does your own goalie end up covering a ball that came from us, and how?
## godot --headless --path . -s tests/own_end.gd -- [n=16] [part=0..3 = what is pressed after it] [show] [foe=medium]
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _init() -> void:
	var many := 16; var show := false; var foe := "medium"; var only := ""
	var part := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="): part = int(a.substr(5))
		if a.begins_with("n="): many = int(a.substr(2))
		elif a == "show": show = true
		elif a.begins_with("foe="): foe = a.substr(4)
		elif a.begins_with("only="): only = a.substr(5)
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var all := 0; var covers := 0; var shots := 0
	# what's held at the draw (x toward their net, y to the right), and what's pressed after it: nothing, tapping Shoot, or holding back and tapping Pass
	for held: Array in [["nothing", 0, 0], ["back", -1, 0], ["up", 1, 0], ["left", 0, -1], ["right", 0, 1], ["back left", -1, -1], ["back right", -1, 1]]:
		for then: String in ["nothing", "shoot", "pass", "run"]:
			if part >= 0 and ["nothing", "shoot", "pass", "run"][part] != then: continue
			if only != "" and only != held[0] + "/" + then: continue
			var won := 0; var how := {}
			for n in many:
				var rules := Match.load_rules(); rules.injuries = false; rules.fights = false
				var w := Match.create(Sim.load_balance(), rules, teams[n % 8], teams[(n + 3) % 8], n * 31 + 5); w.human_team.assign([0]); w.m.draw_skill = [sk[foe].draw, sk[foe].draw]
				w.m.ease = [1.0, float(sk[foe].goalie)]; w.m.close = [{}, sk[foe].goalie_close]
				var br := Brain.new(sk.hard if foe == "hard" else sk.mates, sk[foe], n); var a := w.m.att[0]
				w.m._setup_draw(w, Vector2(-Match.SPOT_X * a, Match.SPOT_Z if n % 2 == 0 else -Match.SPOT_Z)); var i := SimInput.new(); var dir := Vector2(held[1], held[2]).normalized() * a; var story := ""; var was := ""; var before := ""; var skater := 0
				for k in 60 * 9:
					i.wrist = false; i.pass_power = -1.0; i.move = Vector2.ZERO
					var p: Runner = w.runners[w.ctrl0]
					if w.m.phase == Match.Ph.DRAW or not w.m.drawn:
						i.aim = dir; i.move = dir
						if w.m.phase == Match.Ph.PLAY and w.m.since_drop > 0.1: i.wrist = true
					else:
						i.aim = dir if dir != Vector2.ZERO else Vector2(a, 0)
						if then == "shoot" and k % 12 == 0: i.wrist = true
						elif then == "pass" and k % 20 == 0: i.pass_power = 0.2
						elif then == "run": i.move = dir
					w.step([i], br.think(w))
					if w.last_team == 1 and w.last_touch != "goalie": skater = 1      # once they've played it, it isn't our doing
					if show and w.m.drawn:
						var now := "c%d" % w.carrier if w.carrier >= 0 else "free by %d %s" % [w.last_by, w.last_touch]
						if now != before or w.events.any(func(e: Dictionary) -> bool: return e.type in ["strike", "save", "hold"]): before = now; story += "\n        %.2f %s at (%.1f %.1f) v (%.1f %.1f) ctrl %d %s" % [k / 60.0, now, w.bpos.x * a, w.bpos.z * a, w.bvel.x * a, w.bvel.z * a, w.ctrl0, w.events.map(func(e: Dictionary) -> String: return e.type)]
					if w.m.drawn and w.m.won_by == 1: break
					if w.m.phase == Match.Ph.STOP or w.m.phase == Match.Ph.DRAW and k > 200: break
					if w.held() and w.bpos.x * a < -15.0: was = "off us" if skater == 0 else "their shot"; break
				if w.m.won_by != 0 and w.m.phase == Match.Ph.PLAY: continue
				won += 1; all += 1
				if was != "":
					how[was] = how.get(was, 0) + 1; covers += int(was == "off us"); shots += int(was != "off us")
					if show: print("   ", held[0], "/", then, " n ", n, " ", was, story)
			print("      hold %-10s then %-8s won %d of %d, our goalie has it soon after %s" % [held[0], then, won, many, how])
	# the same 20 face-offs seven times over, so one of them going wrong counts seven times: 0.41 to 0.43 all come out between 8 and 19% shots with other seeds (R44)
	check("a face-off won in our own end doesn't go to our own goalie", all > 0 and covers <= all * 0.06, "%d of %d" % [covers, all])
	check("  and they don't get a shot out of it right away", shots <= all * 0.2, "%d of %d" % [shots, all])
	print("OWN END: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
