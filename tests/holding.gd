extends SceneTree
## Holding the red line, joining the attack and getting back (playtest, R34). Set-up moments, both ways round. godot --headless --path . -s tests/holding.gd [-- part=a|b|c]
var bad := 0
func check(what: String, ok: bool, info := "") -> void:
	bad += int(not ok); print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, info])

## Everyone at a place, x toward the net team t attacks. Team t = who.us, the others = who.them. The ball goes to `ball`: 0-4 us, 5-9 them.
func scene(sd: int, t: int, us: Array, them: Array, ball: int, skill := "hard", score := [0, 0]) -> Array:
	var rules := Match.load_rules(); rules.injuries = false; var teams := Teams.load_all(); var sk := Brain.load_skills()
	var w := Match.create(Sim.load_balance(), rules, teams[0], teams[1], sd); w.human_team = []; w.ctrl0 = -1; w.m.phase = Match.Ph.PLAY; w.m.drawn = true
	w.m.score.assign([score[0], score[1]] if t == 0 else [score[1], score[0]])
	var a := w.m.att[t]
	for k in 5:
		for side in 2:
			var p: Runner = w.runners[(t if side == 0 else 1 - t) * 5 + k]; var at: Array = (us if side == 0 else them)[k]
			p.pos = Vector2(at[0], at[1]) * a; p.vel = Vector2(at[2] if at.size() > 2 else 0.0, 0) * a; p.face = 0.0 if p.vel.x > 0.0 or p.vel.x == 0.0 and p.att > 0.0 else PI
	var c: Runner = w.runners[(t if ball < 5 else 1 - t) * 5 + ball % 5]
	w.free_ball(null); w.bpos = Vector3(c.pos.x + 0.6 * c.att, 0.073, c.pos.y); w.bvel = Vector3(c.vel.x, 0, 0)
	w.m._zone = signf(w.bpos.x)                          # it's been in this end a while: nobody's offside
	return [w, Brain.new(sk[skill], sk[skill], sd), a, c]

func run(g: Array, secs: float, each: Callable) -> void:
	for k in int(secs * 60):
		g[0].step([], g[1].think(g[0]))
		if not g[0].m.live() or each.call(k): return

const N := 16
## Out of N goes: how often did somebody step up, and how often didn't the ball get out within three seconds
func line(us: Array, them: Array, skill := "hard", score := [0, 0]) -> Array:
	var up := 0; var kept := 0
	for s in N:
		var g := scene(s + 1, s % 2, us, them, 6, skill, score); var o := {"up": false, "out": false}
		run(g, 3.0, func(_k: int) -> bool:
			o.up = o.up or g[1]._step[s % 2].who >= 0; o.out = o.out or g[0].bpos.x * g[2] < 0.0; return o.out)
		up += int(o.up); kept += int(not o.out)
	return [up, kept]

func _init() -> void:
	var part := ""
	for x in OS.get_cmdline_user_args(): part = x.trim_prefix("part=")
	if part in ["", "a"]: _line()
	if part in ["", "b"]: _rest()
	if part in ["", "c"]: _press()
	print("HOLDING: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))

func _line() -> void:
	# their wing brings it out along the boards, our defence is at the line
	var us := [[13, -2], [15, -6], [14, 5], [2, -5], [2, 6]]; var them := [[12, 0, -2], [9, 9.5, -3.5], [15, -8, -2], [20, -4], [20, 4]]
	var on := line(us, them); check("a defender steps up on a ball coming out along the boards", on[0] >= N * 3 / 4, "%d of %d, stayed in %d" % [on[0], N, on[1]])
	var easy := line(us, them, "easy"); check("  Easy ones do it less", easy[0] < on[0], "%d of %d" % [easy[0], N])
	# the same, but two of theirs are already up the ice behind our defence
	var cherry := them.duplicate(true); cherry[0] = [-6, -2, -2]; cherry[2] = [-5, -7, -2]
	var no := line(us, cherry); check("  not with two of theirs already behind them", no[0] <= N / 4, "%d of %d" % [no[0], N])
	# one teammate back: fine when it's level, not when we're protecting a lead
	var alone := [[16, -2], [17, -6], [17, 5], [1, -4], [2, 6]]
	var level := line(alone, them); var ahead := line(alone, them, "hard", [3, 1])
	check("  less of it when we're two goals up", ahead[0] < level[0], "%d of %d, level %d" % [ahead[0], N, level[0]])

## They've just got it in their own end (playtest, R35). With a person of ours standing beside the ball too, doing nothing: the others don't leave them to it
func _press() -> void:
	var us := [[16, -1], [19, -6], [15, 6], [9, -4], [9, 4]]; var them := [[14, 2], [12, -7], [12, 7], [21, -5], [21, 3]]
	for lv: String in ["hard", "mates", "easy", "person"]:
		var close := 0; var tried := 0; var stay := 0; var got := 0
		for s in N:
			var t := s % 2; var g := scene(s + 1, t, us, them, 8, "mates" if lv == "person" else lv); var w: Sim = g[0]; var o := {"near": 99.0, "tried": false, "back": true, "got": false}
			if lv == "person": w.human_team = [t]; w.set_ctrl(0, t * 5 + 1)
			run(g, 2.5, func(k: int) -> bool:
				if w.carrier >= 0 and w.runners[w.carrier].team == t: o.got = true; return true
				var c := w.runners[w.carrier].pos if w.carrier >= 0 else w.ball2(); var behind := 0
				for q: Runner in w.runners:
					if q.team == t and not w.person(q.idx): o.near = minf(o.near, q.pos.distance_to(c)); o.tried = o.tried or q.pos.distance_to(c) < 2.4 and (q.poke_t > 0.0 or q.hit_t > 0.0)
					if q.team == t and q.pos.x * g[2] < c.x * g[2] - 1.0: behind += 1
				if k == 90: o.back = behind >= 2
				return false)
			close += int(o.near < 2.0 or o.got); tried += int(o.tried or o.got); stay += int(o.back); got += int(o.got)
		var info := "%d of %d up close, %d poked, hit or got it, %d won it, two still behind %d" % [close, N, tried, got, stay]
		if lv == "easy": print("      Easy: ", info)
		else: check({"hard": "Hard: they go at the ball when it's lost in there", "mates": "  so do your own teammates", "person": "  also when you're the one beside it"}[lv], close >= N * 3 / 4 and tried >= N / 2 and stay >= N * 3 / 4, info)

func _rest() -> void:
	# we have it in deep
	for way in 2:
		var joins := 0; var behind := 0; var seen := 0
		for s in N:
			var t := s % 2; var foes := [[14, 0], [17, 6], [17, -5], [23, 2], [23, -3]]
			if way == 1: foes[0] = [-4, 0]
			var g := scene(s + 1, t, [[20, 3], [22, 8], [24, -1], [6, -5], [7, 5]], foes, 1); var o := {"in": -1, "back": true, "wait": false}
			run(g, 5.0, func(_k: int) -> bool:
				if g[1]._join[t] >= 0:
					if o["in"] < 0: o.wait = g[0].runners[(1 - t) * 5].pos.x * g[2] < 4.0      # the one up the ice was still there
					o["in"] = g[1]._join[t]; o.back = o.back and range(5).any(func(j: int) -> bool: return g[0].runners[t * 5 + j].pos.x * g[2] < 13.0)      # whoever it is: they fill in for each other
				return false)
			joins += int(o["in"] >= 0 and (way == 0 or o.wait))
			if o["in"] >= 0: seen += 1; behind += int(o.back)
		if way == 0:
			check("one defender comes in when we have it in deep", joins >= N / 4, "%d of %d" % [joins, N]); check("  and somebody is behind the whole time", behind == seen, "%d of %d" % [behind, seen])
		else: check("  not with one of theirs waiting up the ice", joins == 0, "%d of %d" % [joins, N])
	# they've got it and are off, our forwards are caught in deep and still running the wrong way
	for lv: String in ["easy", "hard"]:
		var gained := 0.0; var flat := 0; var turned := 0.0
		for s in N:
			var t := s % 2; var g := scene(s + 1, t, [[17, -2, 2], [19, -6, 2], [16, 6, 2], [1, -4], [1, 5]], [[12, 0, -4], [9, 6, -4], [10, -8, -4], [18, -4], [20, 4]], 5, lv); var o := {"t": 3.0, "flat": 0}
			var from := 0.0; for k in 3: from += g[0].runners[t * 5 + k].pos.x * g[2] / 3.0
			run(g, 3.0, func(k: int) -> bool:
				var v := 0.0
				for j in 3: v += g[0].runners[t * 5 + j].vel.x * g[2] / 3.0; o.flat += int(g[0].runners[t * 5 + j].vel.length() > g[0].n("jog_speed") * 1.1)
				if v < -3.0: o.t = minf(o.t, k / 60.0)
				return false)
			var to := 0.0; for k in 3: to += g[0].runners[t * 5 + k].pos.x * g[2] / 3.0
			gained += (from - to) / N; flat += o.flat; turned += o.t / N
		if lv == "hard": check("forwards run back when it's lost", turned < 1.4 and gained > 9.0, "going back after %.1f s, %.1f m in 3 s" % [turned, gained])
		else: print("      Easy: going back after %.1f s, %.1f m in 3 s" % [turned, gained])
