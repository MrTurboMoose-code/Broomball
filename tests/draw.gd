extends SceneTree
## Face-offs the way people take them: who wins, does the defence get it, and is it still ours a moment later?
## godot --headless --path . -s tests/draw.gd -- how=mash|timed|none|early|late|asleep|shoot [mouse] [skill=medium] [n=60]
## early = one press just before the drop, and another once they can. late = half a second after the drop. none = timed, without holding a direction. shoot = win it, then tap Shoot five times a second: how long is the button dead once a teammate has the ball?
var bad := 0
var skill := "medium"
var many := 60
var how := "mash"
var mouse := false


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


var waits: Array[float] = []


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("skill="): skill = a.get_slice("=", 1)
		if a.begins_with("how="): how = a.get_slice("=", 1)
		if a == "mouse": mouse = true
		if a.begins_with("n="): many = int(a.get_slice("=", 1))
	var k := how + (", mouse" if mouse else ", stick")
	var g := _many()
	print("      %-28s won %3d%%   first to it after a win: ours %3d%%   ours 2.5 s later %3d%%   sent on by a mashed press %3d%%   whole thing ours %3d%%" % [k, g.won, g.first, g.kept, g.back, g.ours])
	match how:
		"mash": check("%s: mashing loses (playtest, R44)" % k, g.won <= {"easy": 25, "medium": 5, "hard": 3}[skill], "%d%%" % g.won)
		"timed", "none":
			var want: Array = {"easy": [78, 100], "medium": [52, 80], "hard": [30, 62]}[skill]      # hard: close to 50/50, and only if they time it right (playtest, R44)
			check("%s: one press as it drops, by level" % k, g.won >= want[0] and g.won <= want[1], "%d%%" % g.won)
		"early": check("%s: too early costs them most of it" % k, g.won <= {"easy": 65, "medium": 30, "hard": 10}[skill], "%d%%" % g.won)
		"late": check("%s: slow only works on easy" % k, g.won <= {"easy": 60, "medium": 25, "hard": 3}[skill], "%d%%" % g.won)
		"asleep": check("%s: no press, no win" % k, g.won <= 5, "%d%%" % g.won)
	if how == "shoot":
		waits.sort()
		var mid: float = waits[waits.size() / 2] if waits else 99.0
		print("      shot after a teammate got it: %d of them, half within %.2f s, the slowest %.2f s" % [waits.size(), mid, waits.back() if waits else 99.0])
		check("Shoot works soon after a won face-off", waits.size() >= 20 and mid <= 0.75 and waits.back() <= 1.3)
	elif g.won >= 20:
		check("%s: a win goes to a teammate, who keeps it" % k, g.first >= 85 and g.kept >= 75 and g.back <= 10, "%d%%, %d%%, sent on %d%%" % [g.first, g.kept, g.back])
	print("DRAW: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	quit(int(bad > 0))


func _many() -> Dictionary:
	var bal := Sim.load_balance(); var rules := Match.load_rules(); var skills := Brain.load_skills(); var teams := Teams.load_all()
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var won := 0; var first := 0; var kept := 0; var back := 0; var ours := 0
	for n in many:
		var w := Match.create(bal, rules, teams[n % 8], teams[(n + 3) % 8], n * 7919 + 1)
		w.human_team = [0]
		w.m.draw_skill[1] = skills[skill].draw
		w.m._setup_draw(w, [Vector2.ZERO, Vector2(20, 7), Vector2(-20, -7)][n % 3] if how != "shoot" else Vector2(20.0 * w.m.att[0], 7.0 if n % 2 else -7.0))
		var br := Brain.new(skills["mates"], skills[skill], n + 1)
		var every := 6 + rng.randi() % 6; var held := 0; var eaten := false; var at := rng.randi() % every
		var react := 0.22 + rng.randf() * 0.12; var drop := -1.0; var pressed := false; var t := 0.0
		var win := -1; var got := -1; var sent := false; var since := 0.0; var ours_end := false; var got_at := 0.0
		for k in 60 * 7:
			var i := SimInput.new()
			var c := w.runners[w.ctrl0]
			var a := w.m.att[0]
			if how != "none" or got == 0: i.move = Vector2(-a, 0)
			i.aim = i.move
			if mouse:                                     # resting somewhere up the ice
				i.has_point = true; i.point = Vector3(w.m.spot.x + a * 6.0, 0.073, w.m.spot.y + 1.5)
			var has := c.has_ball or w.carrier < 0 and c.in_reach(w, 0.3) and w.bpos.y < 1.5
			var down := false
			if how == "mash": down = (k + at) % every < 3 and (got < 0 or t - got_at < 0.55)      # they see it arrive and stop
			elif how == "early" and w.m.phase == Match.Ph.DRAW: down = w.m.drop_t < 0.35 and w.m.drop_t > 0.25
			elif how != "asleep": var on := react + (0.22 if how == "late" else 0.15 if how == "early" else 0.0); down = drop >= 0.0 and t - drop > on - 0.08 and t - drop < on
			if down and held == 0 and not has:
				i.swap = true; eaten = true
			if not down and held > 0 and not eaten: i.pass_power = clampf((held / 60.0 - 0.08) / 0.45, 0.0, 1.0)
			if how == "shoot" and win == 0 and k % 12 == 0:
				i.wrist = true; i.pass_power = -1.0
			held = held + 1 if down else 0
			if not down: eaten = false
			w.step([i], br.think(w))
			t += Sim.DT
			for e: Dictionary in w.events:
				if e.type == "drop": drop = t
				if e.type == "draw_won": win = w.runners[e.who].team; since = t
				if how == "shoot" and e.type == "strike" and got == 0 and not sent and e.who >= 0 and w.runners[e.who].team == 0: waits.append(t - got_at); sent = true
				if e.type == "strike" and win == 0 and t > since and t - since < 2.5 and e.who >= 0 and w.runners[e.who].team == 0 and got == 0: sent = true
			if win >= 0 and got < 0 and w.carrier >= 0 and w.carrier != w.m.centre(w, win).idx: got = w.runners[w.carrier].team; got_at = t
			if drop >= 0.0 and t - drop > 3.2:
				ours_end = w.last_team == 0 if w.carrier < 0 else w.runners[w.carrier].team == 0
				break
		won += int(win == 0); ours += int(ours_end)
		if win == 0:
			first += int(got == 0); kept += int(ours_end); back += int(sent)
	return {"won": won * 100 / many, "first": first * 100 / maxi(won, 1), "kept": kept * 100 / maxi(won, 1), "back": back * 100 / maxi(won, 1), "ours": ours * 100 / many}
