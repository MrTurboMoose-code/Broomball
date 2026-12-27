extends SceneTree
## Is a defender there for a pass when we have it in deep, and does anybody go at the ball when we lose it in there (playtest, R35)? One whole game.
## Team 0 has a "person" (played by the computer too), so the teammates treat them like one and play the way yours do.
## godot --headless --path . -s tests/support.gd -- [seed=1] [foe=medium] [mins=2] [way.fore.side=2] [ai.fore=1] [them.fore=0]      Many, added up: tests/support.sh medium 1 20
var looks := {}
## The bottom of the picture on the ice with you and the ball there: the sums from _camera and _deep_view in view/main.gd (without the smoothing).
func low_edge(x: float, y: float) -> float:
	var e: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/looks.json")).get("deep_view", {}) if looks.is_empty() else looks
	looks = e if not e.is_empty() else {"none": true}; var deep := 0.0
	if e.has("back"):
		var off := Vector2(Rink.GOAL_X - x, y).length()
		deep = smoothstep(e["from"][0], e["from"][1], x) * (1.0 - (1.0 - smoothstep(e.slot[0], e.slot[1], off)) * (1.0 - smoothstep(e.wide[0], e.wide[1], absf(y))))
	var zoom := 0.92 - 0.14 * clampf((x - 14.0) / 8.0, 0.0, 1.0) * (lerpf(1.0, e.zoom, deep) if e.has("zoom") else 1.0)
	var at := clampf(x + 3.0, -20.5, 23.0) - (float(e.back) * deep if e.has("back") else 0.0); var eye := Vector2(at - 15.2 * zoom, 10.6 * zoom)
	return eye.x + eye.y / tan(atan2(eye.y - 0.4, at - eye.x) + deg_to_rad(24.0))
func _init() -> void:
	var o := {"seed": "1", "foe": "medium", "mins": "0"}
	for a in OS.get_cmdline_user_args(): if a.get_slice("=", 0) in o: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var sd := int(o.seed); var teams := Teams.load_all(); var sk := Brain.load_skills()
	var rules := Match.load_rules(); if float(o.mins) > 0.0: rules.real_minutes_per_half = float(o.mins)
	var w := Match.create(Sim.load_balance(), rules, teams[sd % 8], teams[(sd + 3) % 8], sd * 77); w.human_team.assign([0]); w.m._setup_draw(w, Vector2.ZERO)
	w.m.ease = [1.0, float(sk[o.foe].goalie)]; w.m.close = [{}, sk[o.foe].goalie_close]
	var br := Brain.new(sk.hard if o.foe == "hard" else sk.mates, sk[o.foe], sd); br.everyone = true
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0).split(".")
		if k[0] == "way": br.ways[k[1]][k[2]] = float(a.get_slice("=", 1))
		elif k[0] == "ai": br.skill[0][k[1]] = float(a.get_slice("=", 1))
		elif k[0] == "them": br.skill[1][k[1]] = float(a.get_slice("=", 1))
	var n := {"t": 0, "d_x": 0.0, "far_x": 0.0, "seen": 0, "open": 0, "no_one": 0, "lost": 0, "near": 0.0, "near2": 0.0, "toward": 0.0, "went": 0, "won": 0, "out": 0, "for": 0, "against": 0, "s_for": 0, "s_against": 0, "alone": 0, "rush": 0, "pen": 0, "offside": 0, "hits": 0, "ga_after": 0}
	var had := -1; var held := 0; var lost: Array = []; var last_x := 0.0; var coming := false; var score := 0
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 25:
		var out := br.think(w); w.step([out[w.ctrl0]] if w.ctrl0 >= 0 else [SimInput.new()], out)
		for e in w.events:
			if e.type == "offside": n.offside += 1
			elif e.type in ["foul_seen", "delayed_penalty"]: n.pen += 1
			elif e.type == "hit": n.hits += 1
		if w.m.score[1] > score: score = w.m.score[1]; n.ga_after += int(lost.any(func(l: Dictionary) -> bool: return w.tick - l.t < 720))
		if not w.m.live(): lost.clear(); had = -1; held = 0; coming = false; continue
		var a := w.m.att[0]; var bx := w.bpos.x * a
		if w.carrier >= 0:
			var c: Runner = w.runners[w.carrier]
			if c.team != had:
				if had == 0 and held > 20 and bx > 4.0: n.lost += 1; lost.append({"t": w.tick, "best": 99.0, "went": false, "end": false, "x": bx})
				had = c.team; held = 0; coming = false
			held += 1
			if c.team == 0 and bx > 14.0 and w.tick % 6 == 0:
				var xs := []; var seen := false; var open := false; var low := low_edge(bx, w.bpos.z)
				for q: Runner in w.runners:
					if q.team == 0 and not q.out and q != c and br._as[q.idx] in [3, 4]:
						xs.append(q.pos.x * a); var here: bool = q.pos.x * a > low
						seen = seen or here; open = open or here and br._pass_room(w, c, w.ball2(), q.pos) > 0.2 and q.pos.distance_to(c.pos) < 20.0
				if xs.size() == 2: n.t += 1; n.d_x += maxf(xs[0], xs[1]); n.far_x += minf(xs[0], xs[1]); n.seen += int(seen); n.open += int(open)
			if c.team == 1:
				var cx := w.bpos.x * c.att
				if cx > 0.0 and cx < 8.0: coming = true
				if coming and cx >= 8.8 and last_x * c.att < 8.8:
					n.rush += 1; coming = false; n.alone += int(not w.runners.any(func(q: Runner) -> bool: return q.team == 0 and not q.out and q.pos.x * c.att > cx))
		for l: Dictionary in lost.duplicate():
			var since: int = w.tick - l.t
			if not l.end and w.carrier >= 0 and w.runners[w.carrier].team == 0 and bx > 0.0: n.won += 1; l.end = true
			elif not l.end and bx <= 0.0: n.out += 1; l.end = true
			if w.carrier >= 0 and w.runners[w.carrier].team == 1 and since <= 150 and not l.end:
				var c: Runner = w.runners[w.carrier]; var ds := []
				for q: Runner in w.runners:
					if q.team == 0 and not q.out and not w.person(q.idx):
						ds.append(q.pos.distance_to(c.pos)); l.went = l.went or ds[-1] < 2.4 and (q.poke_t > 0.0 or q.hit_t > 0.0)
				ds.sort(); l.best = minf(l.best, ds[0])
				if since == 60:
					l.two = ds[mini(1, ds.size() - 1)]; var to := 0.0; var m := 0
					for q: Runner in w.runners:
						if q.team == 0 and not q.out and not q.back() and not w.person(q.idx): to += q.vel.dot((c.pos - q.pos).normalized()); m += 1
					l.to = to / maxf(m, 1)
			if since == 240 or l.end and since > 150 and not l.get("sum", false) or since > 720:
				if not l.get("sum", false):
					l.sum = true; n.near += minf(l.best, 15.0); n.went += int(l.went); n.near2 += float(l.get("two", 0.0)); n.toward += float(l.get("to", 0.0)); n.no_one += int(l.has("two"))
				if since > 720: lost.erase(l)
		last_x = w.bpos.x
	n["for"] = w.m.score[0]; n.against = w.m.score[1]; n.s_for = w.m.shots[0]; n.s_against = w.m.shots[1]
	print("SUP ", JSON.stringify(n)); quit()
