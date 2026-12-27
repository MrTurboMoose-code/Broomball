extends SceneTree
## In front of the net (playtest, R30): mashing isn't a sure goal, levels differ, defenders clear people out, brooms get knocked away, little shoves.
## godot --headless --path . -s tests/net_front.gd [-- part=a|b|c]
const Mash := preload("res://tests/mash_net.gd")
const N := 110
var bad := 0
func check(what: String, ok: bool, info := "") -> void:
	bad += int(not ok); print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, info])

func share(skill: String, how: String) -> float:
	var o := {"near": "2.6", "far": "3.8", "low": "0.1", "high": "1.2", "move": "in", "aim": "mouse", "say": ""}; var goals := 0
	for s in N: goals += int(Mash.go(Sim.load_balance(), skill, s + 1, 9, how, false, o).end == "goal")
	return goals * 100.0 / N

func game(skill: String, sd: int) -> Array:
	var rules := Match.load_rules(); rules.injuries = false; var teams := Teams.load_all(); var sk := Brain.load_skills()
	var w := Match.create(Sim.load_balance(), rules, teams[0], teams[1], sd); w.human_team.assign([0]); w.m.phase = Match.Ph.PLAY; w.m.drawn = true
	return [w, Brain.new(sk[skill], sk[skill], sd)]

## A person parked by their net, a teammate of theirs holding the ball in the corner. How long is somebody right on them?
func company(skill: String, on: bool) -> Array:
	var near := 0.0; var fouls := 0; var n := 0
	for sd in range(1, 13):
		var g := game(skill, sd); var w: Sim = g[0]; var br: Brain = g[1]; var a := w.runners[0].att
		if not on: br.skill[1].clear = 0.0;
		for q: Runner in w.runners: q.pos = Vector2(a * 14.0, q.idx * 1.6 - 7.0)
		w.runners[0].pos = Vector2(a * 24.0, 0.6)
		for k in 240:
			w.set_ctrl(0, 0); w.runners[0].vel = Vector2.ZERO; w.free_ball(null)
			w.bpos = Vector3(a * 23.0, 0.073, 5.0 * cos(k * 0.02)); w.bvel = Vector3.ZERO
			w.step([SimInput.new()], br.think(w))
			if not w.m.live(): break
			if k > 90:
				n += 1; var d := 99.0
				for q: Runner in w.runners:
					if q.team == 1 and not q.out: d = minf(d, q.pos.distance_to(w.runners[0].pos))
				near += float(d < 1.4)
			for e in w.events: fouls += int(e.type == "foul_seen")
	return [near * 100.0 / maxf(n, 1), fouls]

func _init() -> void:
	var part := ""
	for x in OS.get_cmdline_user_args(): part = x.trim_prefix("part=")
	if part in ["", "a"]:
		var m := {}
		for s: String in ["easy", "medium", "hard"]: m[s] = share(s, "mash")
		check("mashing Shoot at the net: harder on every level", m.easy > m.medium and m.medium > m.hard, str(m))
		check("  and nowhere near a sure goal", m.easy < 68.0 and m.medium < 50.0 and m.hard < 30.0)
	if part in ["", "c"]:
		var c := {}
		for s: String in ["easy", "medium", "hard"]: c[s] = share(s, "one")
		check("a clean shot too", c.easy > c.hard and c.medium > c.hard, str(c))
	if part in ["", "b"]:
		for s: String in ["easy", "medium", "hard"]:
			var on := company(s, true); var off := company(s, false)
			check("%s: a defender is on whoever waits by the net" % s, on[0] > {"easy": 5.0, "medium": 15.0, "hard": 60.0}[s] and on[0] > off[0], "%.0f%% of the time, %.0f%% without" % [on[0], off[0]])
			check("  without taking penalties for it", on[1] <= 2, "%d in 12 goes" % on[1])
		# a broom knocked away: the swing that was coming is gone and the next one is late
		var w: Sim = game("hard", 3)[0]; var p: Runner = w.runners[0]; var q: Runner = w.runners[5]
		for r: Runner in w.runners: r.out = r != p and r != q
		w.set_ctrl(0, 0); p.pos = Vector2(5, 0); p.face = 0.0; q.pos = Vector2(6.9, 0.0); q.face = PI; w.bpos = Vector3(6.6, 0.6, 1.4); w.bvel = Vector3.ZERO
		q.swing_kind = "wrist"; q.swing_t = 0.3; q.swing_len = 0.3
		var i := SimInput.new(); i.poke = true; p.step_hands(w, i)
		check("a poke at somebody's broom stops the swing", q.swing_kind == "" and q.rest_t > 0.4, "%.2f s" % q.rest_t)
		q.rest_t = 0.0; w.bpos = Vector3(-10, 0.07, 0); p.poke_cool = 0.0; p.step_hands(w, i); check("  not with the ball somewhere else", q.rest_t == 0.0)
		# shoulder to shoulder
		w = game("hard", 4)[0]; p = w.runners[0]; q = w.runners[5]
		for r: Runner in w.runners: r.out = r != p and r != q
		p.pos = Vector2(5, 0); q.pos = Vector2(5.65, 0); w.set_ctrl(0, 0); var seen := {}; var far := 0.0; i = SimInput.new(); i.move = Vector2(0.6, 0); var idle: Array = []
		for r: Runner in w.runners: idle.append(SimInput.new())
		for k in 90:
			w.bpos = Vector3(6, 0.073, 3.0); w.bvel = Vector3.ZERO; w.step([i], idle); far = maxf(far, q.pos.x - 5.65)
			for e in w.events: seen[e.type] = seen.get(e.type, 0) + 1
		check("leaning on somebody shoves them off a step", seen.get("nudge", 0) >= 1 and seen.get("nudge", 0) <= 2 and far > 0.25 and far < 3.0, "%d shoves, %.1f m" % [seen.get("nudge", 0), far])
		check("  nobody falls, and it's no penalty", not seen.has("fall") and not seen.has("stumble") and not seen.has("foul_seen"), str(seen.keys()))
	print("NET FRONT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
