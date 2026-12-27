extends SceneTree
## Do teammates get open? How much they stand still, and how often there's somebody to pass to. godot --headless --path . -s tests/open.gd -- [seed] [defence of both] [person]
## person: whoever has the ball on team 0 holds it for four seconds first, the way somebody who's looking for a pass does. Only team 0 counts then.
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]) if a.size() > 0 else 1
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.real_minutes_per_half = 3
	var w := Match.create(Sim.load_balance(), r, teams[sd % 8], teams[(sd + 3) % 8], sd * 77)
	w.human_team = []; w.ctrl0 = -1
	if a.size() > 1:
		for t in 2: w.m.set_defence(t, a[1])
	var br := Brain.new(sk.medium, sk.medium, sd); var n := {}; var ev := {}; var still := {}
	var slow := "person" in a; var had := -1; var held := 0.0
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 600:
		var i := br.think(w)
		held = held + Sim.DT if w.carrier == had else 0.0
		had = w.carrier
		if slow and had >= 0 and w.runners[had].team == 0 and held < 4.0:
			var me := SimInput.new(); var p: Runner = w.runners[had]
			var from := Vector2.ZERO
			for q: Runner in w.runners:
				if q.team == 1 and not q.out and q.pos.distance_to(p.pos) < 3.0: from += (p.pos - q.pos).normalized()
			me.move = (from + Vector2(p.att * 0.4, 0) - p.pos * 0.02).limit_length(0.6); me.aim = Vector2(p.att, 0); me.shield = from != Vector2.ZERO; me.side = p.hand
			i[had] = me; br.plans[had].wind = 0.0
		w.step([], i)
		for e in w.events: ev[e.type] = ev.get(e.type, 0) + 1
		if not w.m.live() or w.carrier < 0: still.clear(); continue
		var c: Runner = w.runners[w.carrier]
		if slow and c.team != 0: still.clear(); continue
		n.t = n.get("t", 0) + 1
		var free := 0; var x := c.pos.x * c.att
		var zone := "own" if x < -9.0 else ("mid" if x < 9.0 else "deep")
		n["t" + zone] = n.get("t" + zone, 0) + 1
		for p: Runner in w.runners:
			if p.team != c.team or p.out or p.idx == c.idx: continue
			n.mates = n.get("mates", 0) + 1
			still[p.idx] = still.get(p.idx, 0) + 1 if p.vel.length() < 0.8 else 0
			if p.vel.length() < 0.8: n.still = n.get("still", 0) + 1; n["still" + zone] = n.get("still" + zone, 0) + 1
			if still[p.idx] > 60: n.long = n.get("long", 0) + 1
			n["mates" + zone] = n.get("mates" + zone, 0) + 1
			var near := 9.0; var lane := 9.0
			for q: Runner in w.runners:
				if q.team == c.team or q.out: continue
				near = minf(near, q.pos.distance_to(p.pos)); lane = minf(lane, Geometry2D.get_closest_point_to_segment(q.pos, c.pos, p.pos).distance_to(q.pos))
			if near > 2.2 and lane > 1.1 and c.pos.distance_to(p.pos) > 3.0: free += 1
		n.free = n.get("free", 0) + free
		if free > 0: n.any = n.get("any", 0) + 1; n["any" + zone] = n.get("any" + zone, 0) + 1
	var pc := func(k: String, of: String) -> float: return n.get(k, 0) * 100.0 / maxf(n.get(of, 1), 1)
	print("OPEN  standing still %.0f%% (own end %.0f, middle %.0f, their end %.0f)   still over a second %.0f%%   somebody open %.0f%% (%.0f, %.0f, %.0f)   open mates %.2f   goals %d shots %d offside %d" % [pc.call("still", "mates"), pc.call("stillown", "matesown"), pc.call("stillmid", "matesmid"), pc.call("stilldeep", "matesdeep"), pc.call("long", "mates"),
		pc.call("any", "t"), pc.call("anyown", "town"), pc.call("anymid", "tmid"), pc.call("anydeep", "tdeep"), n.get("free", 0) / maxf(n.get("t", 1), 1), w.m.score[0] + w.m.score[1], w.m.shots[0] + w.m.shots[1], ev.get("offside", 0)])
	quit()
