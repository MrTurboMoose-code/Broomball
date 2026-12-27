extends SceneTree
## Where the computer players stand. godot --headless --path . -s tests/spots.gd -- [seed]
const BLUE := 8.8
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]) if a.size() > 0 else 1
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.real_minutes_per_half = 3
	var w := Match.create(Sim.load_balance(), r, teams[sd % 8], teams[(sd + 3) % 8], sd * 77)
	w.human_team = []; w.ctrl0 = -1
	var br := Brain.new(sk.medium, sk.medium, sd); var since := 0.0; var was := -1; var n := {}; var ev := {}
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 600:
		w.step([], br.think(w))
		for e in w.events: ev[e.type] = ev.get(e.type, 0) + 1
		var side: int = w.last_team; if not w.m.live() or side < 0 or w.bpos.x * w.m.att[side] < BLUE or side != was: since = 0.0
		was = side; since += 1.0 / 60.0
		if not w.m.live() or w.carrier < 0 or since < 2.0: continue
		var c: Runner = w.runners[w.carrier]
		var bx := c.pos.x * c.att
		if bx > BLUE + 1.0:                              # settled in their end
			n["att"] = n.get("att", 0) + 1
			var net := 0; var deep := 0; var high := 0
			for p: Runner in w.runners:
				if p.team != c.team or p.out: continue
				if p.idx % 5 < 3 and p.pos.x * p.att > BLUE - 0.5: deep += 1
				if p.idx != c.idx and p.pos.distance_to(Vector2(Rink.GOAL_X * p.att, 0)) < 4.2 and p.pos.x * p.att < Rink.GOAL_X: net += 1
				if p.idx % 5 >= 3 and p.pos.x * p.att > 5.0 and p.pos.x * p.att < 16.0: high += 1
			if net > 0 or c.pos.distance_to(Vector2(Rink.GOAL_X * c.att, 0)) < 4.2: n["net"] = n.get("net", 0) + 1
			if deep >= 3: n["fwd"] = n.get("fwd", 0) + 1
			n["pts"] = n.get("pts", 0) + high / 2.0
		if bx > -2.0 and bx < 0.0: n["x"] = 0
	var t: float = n.get("att", 1)
	print("SPOTS  ball kept in their end over 2 s, %.0f s in all: someone at the net %.0f%%, all three forwards past the blue line %.0f%%, defence at the points %.0f%%   goals %d shots %d tips %d one-timers %d squeaks %d a minute offside %d" % [t / 60.0, n.get("net", 0) * 100 / t, n.get("fwd", 0) * 100 / t, n.get("pts", 0) * 100 / t,
		w.m.score[0] + w.m.score[1], w.m.shots[0] + w.m.shots[1], ev.get("tip", 0), ev.get("one_timer", 0), ev.get("squeak", 0) * 3600 / w.tick, ev.get("offside", 0)])
	quit()
