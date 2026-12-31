extends SceneTree
## The soft ones a goalie should have, and what they do with the ball once they have it (playtest, R22).
## godot --headless --path . -s tests/smart.gd -- [show] [n=400] [part=soft|lurking|far|near]      no part = everything
var bal := Sim.load_balance()
var bad := 0


func check(what: String, ok: bool, info := "") -> void:
	bad += int(not ok); print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, info])


## A ball let go from far out, along the ice or dropping in, with nobody near. How many go in, out of how many on net.
func soft(kind: String, from_x: Vector2, speed: Vector2, n: int, show: bool) -> float:
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var goals := 0; var on := 0; var how := {}
	for s in n:
		var g := Sim.new(bal, s * 13 + 1)
		g.rpos = Vector2(-20, 11); g.goalies[0].hold = 0.0
		var from := Vector2(rng.randf_range(from_x.x, from_x.y), rng.randf_range(-8, 8))
		g.bpos = Vector3(from.x, 0.073, from.y); g.bvel = Vector3.ZERO
		for k in 40: g.bpos = Vector3(from.x, 0.073, from.y); g.bvel = Vector3.ZERO; g.step(SimInput.new())
		var to := Vector2(27.0, rng.randf_range(-0.8, 0.8))
		var d := (to - from).normalized(); var sp := rng.randf_range(speed.x, speed.y)
		var up := 0.0
		if kind == "scoop":
			up = rng.randf_range(0.35, 0.9); sp = g.speed_for(from.distance_to(to) * rng.randf_range(0.45, 0.95), 0.0, up)
		g.bvel = Vector3(d.x * cos(up), sin(up), d.y * cos(up)) * sp
		g.last_by = 0; g.last_team = 0; g.last_touch = "broom"
		var st := 0; var v := 0.0; var y := 0.0; var gz := 0.0; var bz := 0.0; var gone := false
		for k in 900:
			if g.bpos.x < 25.5: st = g.goalies[0].st; v = g.bvel.length(); y = g.bpos.y; gz = g.goalies[0].pos.y; bz = g.bpos.z
			g.step(SimInput.new())
			if g.goals > 0: goals += 1; on += 1; gone = true; break
			if g.last_touch == "goalie": on += 1; break
			if g.bvel.length() < 0.1 or g.bpos.x > 27.3: break
		if gone: var key := "st %d, %.0f m/s, high %.1f, off %.1f" % [st, v, y, snappedf(absf(gz - bz), 0.2)]; how[key] = how.get(key, 0) + 1
	if show: print("      ", how)
	print("      %-7s from %.0f to %.0f: %d of %d on net went in" % [kind, from_x.x, from_x.y, goals, on])
	return goals * 100.0 / maxi(on, 1)


## They cover it, and an opponent (who may still be on the way) stands somewhere in front. What happens to the ball?
func cover(when_near: String, n: int) -> Dictionary:
	var rules := Match.load_rules(); var teams := Teams.load_all(); var out := {}
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	for s in n:
		var w := Match.create(bal, rules, teams[0], teams[1], s * 77 + 1); w.human_team = []; w.ctrl0 = -1
		var b := Brain.new(Brain.load_skills().medium, Brain.load_skills().medium, s)
		while not w.m.live(): w.step([], b.think(w))
		for k in 60: w.step([], b.think(w))
		if not w.m.live(): continue
		var g: Goalie = w.goalies[s % 2]; g.reset()
		for p: Runner in w.runners:
			if p.out: continue
			p.has_ball = false
			p.pos = Vector2(g.side * rng.randf_range(12.0, 20.0), rng.randf_range(-9, 9)) if p.team == g.team else Vector2(g.side * rng.randf_range(4.0, 14.0), rng.randf_range(-9, 9))
		w.free_ball(null)
		if when_near == "lurking":                          # three of them hanging about, all between 5 and 9 m off, and they go for whatever comes out
			var k := 0
			for p: Runner in w.runners:
				if p.team != g.team and not p.out and k < 3: p.pos = g.pos + Vector2(-g.side * rng.randf_range(4.6, 8.5), rng.randf_range(-6.0, 6.0)); k += 1
		var foe: Runner = null
		for p: Runner in w.runners:
			if p.team != g.team and not p.out: foe = p; break
		var gap: float = {"close": 2.0, "coming": 6.0, "far": 14.0, "lurking": 0.0}[when_near]
		if when_near != "lurking": foe.pos = g.pos + Vector2(-g.side * gap, rng.randf_range(-1.2, 1.2))
		w.bpos = Vector3(g.pos.x - g.side * 0.6, 0.073, g.pos.y + 0.1); w.bvel = Vector3.ZERO; w.last_team = foe.team; w.last_by = foe.idx; w.last_touch = "broom"; w.shot_live = false
		g._hold(w)
		var end := ""; var t := 0; var thrown := false
		while end == "" and t < 60 * 6:
			var br: Array = b.think(w)
			if t < 80 and when_near == "coming":            # they skate in and stand right there
				var i := SimInput.new(); var go := g.pos + Vector2(-g.side * 2.0, 0) - foe.pos; i.move = go.limit_length(1.0); br[foe.idx] = i
			if when_near == "lurking" and not thrown:
				for p: Runner in w.runners:
					if p.team != g.team: br[p.idx] = SimInput.new()
			w.step([], br); t += 1
			for e in w.events:
				if e.type == "frozen": end = "whistle"
				if e.type == "goalie_throw": thrown = true
				if e.type == "goal" and w.m.won_by == foe.team: end = "GOAL AGAINST"
			if thrown and end == "" and w.carrier >= 0: end = "to a teammate" if w.runners[w.carrier].team == g.team else "GIVEN AWAY"
		if end == "whistle":                                # they don't throw it out after that
			for k in 150:
				if w.m.phase == Match.Ph.PLAY or w.m.phase == Match.Ph.DRAW: break
				w.step([], b.think(w))
				for e in w.events:
					if e.type == "goalie_throw": end = "GIVEN AWAY"
		if end == "to a teammate":                          # and two seconds later?
			for k in 120:
				w.step([], b.think(w))
				if w.carrier >= 0 and w.runners[w.carrier].team != g.team and w.dead_t <= 0.0: end = "lost right after"; break
		if end == "": end = "loose" if thrown else "never let go"
		out[end] = out.get(end, 0) + 1
	print("      an opponent %s: %s" % [when_near, out])
	return out


func _init() -> void:
	var a := OS.get_cmdline_user_args(); var show := "show" in a; var n := 300; var part := ""
	for x in a:
		if x.begins_with("n="): n = int(x.substr(2))
		if x.begins_with("part="): part = x.substr(5)
	if part in ["", "soft"]: _soft(n, show)
	if part != "soft": _cover(part)
	if part in ["", "near"]: _home()
	print("SMART: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))


func _soft(n: int, show: bool) -> void:
	print("\n-- soft ones from far out")
	check("rolling from far out", soft("roll", Vector2(-10, 9), Vector2(9, 16), n, show) <= 1.0)
	check("rolling slowly from nearer", soft("roll", Vector2(9, 18), Vector2(5, 9), n, show) <= 2.0)
	check("scooped down the ice", soft("scoop", Vector2(-10, 9), Vector2(0, 0), n, show) <= 1.5)


func _cover(part: String) -> void:
	print("\n-- once they've got it")
	for w: String in ["close", "coming", "lurking", "far"]:
		if part != "" and part != ("near" if w in ["close", "coming"] else w): continue
		var o := cover(w, 160 if w == "lurking" else (120 if w == "far" else 60)); var sum := 0      # those two are shares, and 60 goes is mostly luck. Lurking is 12 to 13% over 680 goes, before round 40 and after. 16% since round 46: their defence stands on its red line now and takes more of them
		for k: String in o: sum += o[k]
		if w == "far":                                  # nobody close: they have to play it (D198), so out of the ones they play. Over 300: 21%, and 20% before that rule
			sum -= o.get("whistle", 0)
		check("ball is safe with an opponent " + w, o.get("GOAL AGAINST", 0) + o.get("GIVEN AWAY", 0) + o.get("lost right after", 0) <= sum * ({"far": 0.3, "lurking": 0.20}.get(w, 0.0) as float))


func _home() -> void:
	print("\n-- staying in the net")
	for c: Array in [["somebody near it", 5.0, false], ["nobody around", 16.0, true]]:       # a loose ball lying 2.8 m out
		var g := Sim.new(bal, 3); g.rpos = Vector2(24.3 - c[1], 0); g.bpos = Vector3(24.3, 0.073, 0.6); g.bvel = Vector3.ZERO; var far := 0.0
		g.last_team = 0
		for k in 100:
			g.rpos = Vector2(24.3 - c[1], 0); g.step(SimInput.new()); far = maxf(far, g.goalies[0].pos.distance_to(Vector2(27, 0)))
		check("a loose ball in front of the crease, %s: %s" % [c[0], "goes and gets it" if c[2] else "stays home"], (far > 1.9) == c[2], "%.1f m from the goal" % far)
