extends SceneTree
## A goalie's broom, coming out for a loose ball, how long they hold it, icing, and what size does (playtest, R37).
## godot --headless --path . -s tests/goalie_moves.gd -- [part=loose|shots|out|size]
var bad := 0
var bal := Sim.load_balance()
var teams := Teams.load_all()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)

func game(sd := 1, level := "") -> Sim:
	var w := Match.create(bal, Match.load_rules(), teams[0], teams[1], sd); w.human_team = []; w.ctrl0 = -1
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0; w.touches = 5
	for p: Runner in w.runners: if not p.out: p.pos = Vector2(-10.0 - p.idx, -9.0 if p.team == 0 else 9.0) * w.goalies[1].side; p.vel = Vector2.ZERO; p.lost_t = 0.0
	if level != "": var sk := Brain.load_skills(); w.m.close = [sk[level].goalie_close, sk[level].goalie_close]
	for k in 20 + sd % 9: w.rnd()                            # neighbouring seeds start out alike
	w.last_team = 0; w.m._zone = w.goalies[1].side
	for k in 40: w.seen.append(w.bpos); w.seen_v.append(Vector3.ZERO)
	return w

func still(w: Sim) -> Array[SimInput]:
	var out: Array[SimInput] = []
	for p: Runner in w.runners: out.append(SimInput.new())
	return out

## A loose ball at `at` from the goal line (out, across), and whoever is put where.
func loose(w: Sim, at: Vector2, v := Vector2.ZERO) -> void:
	var s := w.goalies[1].side
	w.free_ball(null); w.bpos = Vector3((27.0 - at.x) * s, 0.073, at.y); w.bvel = Vector3(-v.x * s, 0, v.y)
	for k in w.seen.size(): w.seen[k] = w.bpos; w.seen_v[k] = w.bvel

func run(w: Sim, ticks: int, until := "") -> Dictionary:
	var said := {}
	for k in ticks:
		w.step([], still(w))
		for e: Dictionary in w.events: said[e.type] = said.get(e.type, k + 1)
		if until != "" and said.has(until): break
	return said

func _init() -> void:
	var part := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("part="): part = a.substr(5)
	if part in ["", "loose"]: broom()
	if part in ["", "shots"]: shots()
	if part in ["", "out"]: out()
	if part in ["", "size"]: size()
	print("GOALIE MOVES: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))

func broom() -> void:
	for lv: String in ["easy", "medium", "hard"]:
		var did := 0; var away := 0; var got := 0; var poked := 0
		for sd in 60:
			var w := game(sd * 31 + 1, lv); var g := w.goalies[1]; loose(w, Vector2(2.45, 0.35 if sd % 2 else -0.4)); w.runners[0].pos = Vector2(24.1 * g.side - 2.0 * g.side, 0.9)
			var said := run(w, 45, "sweep"); did += int(said.has("sweep")); got += int(said.has("smother"))
			if said.has("sweep"): run(w, 25); away += int(absf(w.bpos.z) > 1.5)
			w = game(sd * 17 + 2, lv); g = w.goalies[1]; var c := w.runners[0]; var y := 1.0 if sd % 2 else -1.0      # carried across the front of the crease
			c.pos = Vector2((24.0 + sd % 3 * 0.15) * g.side, 2.4 * y); c.face = -y * PI / 2; loose(w, Vector2(3.0, 1.7 * y)); c._gain(w, "broom"); c.side = 0.6      # half of them carry it on the goalie's side, the others away from them
			for k in 70:
				var i := still(w); i[0].move = Vector2(0, -0.6 * y); w.step([], i)
				if w.events.any(func(e: Dictionary) -> bool: return e.type == "goalie_poke"): poked += 1; break
		print("      %s: swept %d, fell on it %d, poked it loose %d of 60" % [lv, did, got, poked])
		check("%s: they use the broom on a loose ball" % lv, did >= {"easy": 5, "medium": 15, "hard": 28}[lv])
		check("  and poke it off somebody's broom now and then", poked >= {"easy": 1, "medium": 5, "hard": 10}[lv] and poked < 45)
		check("  and it goes off to the side", away >= did * 0.8, "%d of %d" % [away, did])
func shots() -> void:
	var swats := 0; var swings := 0; var saved := 0; var n := 0
	for sd in 400:
		var w := game(sd * 13 + 5, "medium"); var g := w.goalies[1]; var p := w.runners[0]; var z := lerpf(-0.9, 0.9, fposmod(sd * 0.618, 1.0))
		loose(w, Vector2(9.0 + sd % 4, lerpf(-3.0, 3.0, fposmod(sd * 0.37, 1.0)))); p.pos = w.ball2() - Vector2(0.8 * g.side, 0); run(w, 20); loose(w, Vector2(9.0 + sd % 4, w.bpos.z))
		w.touch(p, "broom"); p.lost_t = 1.0; w.shot_away(p); w.bvel = w.velocity_to(w.bpos, Vector3(27.0 * g.side, 0.12, z), 19.0); n += 1
		var said := run(w, 60, "goal"); swings += int(said.has("goalie_swing")); swats += int(said.has("swat")); saved += int(not said.has("goal"))
	check("they swing at low shots", swings > n * 0.35, "%d of %d, met %d, stopped %d" % [swings, n, swats, saved])
	check("  and often enough get it", swats > swings * 0.3)

func out() -> void:
	for at: Vector2 in [Vector2(5.5, 0.5), Vector2(4.5, -4.0), Vector2(6.0, 3.0)]:
		var w := game(3); var g := w.goalies[1]; loose(w, at); w.runners[0].pos = Vector2(2.0, 0) * g.side
		var said := run(w, 240, "goalie_plays"); var far := g.pos.distance_to(Vector2(27 * g.side, 0))
		check("nobody about: out for a ball %.0f m away" % at.length(), said.has("goalie_plays"), "after %.1f s, %.1f m out" % [said.get("goalie_plays", 999) / 60.0, far])
		run(w, 110); check("  it's on its way, and they're home again", w.ball2().distance_to(Vector2(27 * g.side, 0)) > 6.0 and g.pos.distance_to(Vector2(27 * g.side, 0)) < 2.0, "ball %.0f m, goalie %.1f m" % [w.ball2().distance_to(Vector2(27 * g.side, 0)), g.pos.distance_to(Vector2(27 * g.side, 0))])
	var most := 0.0
	for sd in 12:
		var w := game(sd); var g := w.goalies[1]; loose(w, Vector2(5.5, sd % 5 - 2.0)); w.runners[0].pos = Vector2(27.0 - 5.5 - 9.0, sd % 3 * 3.0) * Vector2(g.side, 1)
		for k in 90: w.step([], still(w)); most = maxf(most, g.pos.distance_to(Vector2(27 * g.side, 0)))
	check("an opponent 9 m from it: they stay home", most < 2.4, "%.1f m" % most)
	for near: float in [0.0, 3.0]:
		for open in [true, false]:
			var worst := 0.0; var ends := {}
			for sd in 10:
				var w := game(sd + 40); var g := w.goalies[1]; loose(w, Vector2(1.7, 0.0)); run(w, 2); g._hold(w)
				for q: Runner in w.runners:                      # theirs: standing next to every one of ours, or one right in front
					if q.team == 1 and not q.out: q.pos = Vector2((8.0 + q.idx % 5 * 1.5) * g.side, -10.0 + q.idx % 5 * 5.0)
				for q: Runner in w.runners:
					if q.team == 0 and not q.out: q.pos = (w.runners[q.idx + 5].pos + Vector2(1.0 * g.side, 0.5)) if not open else Vector2(-8.0 * g.side, q.idx * 2.0)
				if near > 0.0: w.runners[0].pos = g.pos - Vector2(near * g.side, 0)
				var t := 0
				while g.hold > 0.0 and w.m.phase == Match.Ph.PLAY and t < 400: w.step([], still(w)); t += 1
				worst = maxf(worst, t / 60.0); var how: String = w.m.why if w.m.phase != Match.Ph.PLAY else "played it"; ends[how] = ends.get(how, 0) + 1
			check("holding it, %s, %s" % ["one right in front" if near > 0.0 else "nobody near", "somebody to give it to" if open else "nobody open"], worst < 2.0 and (near > 0.0 or ends.keys() == ["played it"]), "%.1f s at most, %s" % [worst, ends])
	for how: String in ["stays home", "comes out", "already out"]:
		var w := game(5); var g := w.goalies[1]; w.last_by = 0; w.bpos = Vector3(-8 * g.side, 0.073, 9.5); w.touch(w.runners[0], "broom"); w.bvel = Vector3(21.0 * g.side, 0.4, 0.3)
		var said := {}; var wave := 0
		for k in 260:
			if how == "comes out" and w.bpos.x * g.side > 5.0 or how == "already out": g.pos = Vector2(24.4 * g.side, 0.6); g.vel = Vector2.ZERO
			w.step([], still(w))
			for e: Dictionary in w.events: said[e.type] = k
			if w.dead_t > 0.0: break
		check("long one down the ice, goalie %s" % how, said.has("icing") == (how == "stays home") and said.has("icing_off") == (how != "stays home"), str(said.keys()))

func size() -> void:
	var stats := {}
	for who: Array in [["heavy", 183, 112], ["usual", 180, 84], ["skinny", 180, 66]]:
		var got := 0; var wild := 0; var shots := 0; var gl := Goalie.new(); gl.build({"height": who[1], "weight": who[2]})
		for sd in 500:
			var w := game(sd * 7 + 1); var g := w.goalies[1]; g.build({"height": who[1], "weight": who[2], "shoots": "R" if sd % 2 else "L"}); var p := w.runners[0]
			loose(w, Vector2(3.5 + sd % 6, lerpf(-4.0, 4.0, fposmod(sd * 0.37, 1.0)))); p.pos = w.ball2() - Vector2(0.8 * g.side, 0); w.touch(p, "broom")
			for k in 12: g.step(w)
			p.lost_t = 1.0; w.shot_away(p); w.bvel = w.velocity_to(w.bpos, Vector3(27.0 * g.side, 0.15 if sd % 2 else 1.1, lerpf(-1.0, 1.0, fposmod(sd * 0.618, 1.0))), 24.0); shots += 1
			for k in 50:
				w.step([], still(w)); 
				if g.st in [Goalie.DIVE, Goalie.STACK] and g.st_t < 0.02: wild += 1
				if w.dead_t > 0.0 or w.bvel.x * g.side < 0.0: break
			got += int(w.m.score[0] > 0)
		stats[who[0]] = [100.0 * got / shots, 100.0 * wild / shots]
		print("      %-7s fat %.3f light %.2f   lets in %.0f%%   dives and slides on %.0f%%" % [who[0], gl.fat, gl.light, stats[who[0]][0], stats[who[0]][1]])
	check("a heavy goalie is harder to beat than one in between", stats.heavy[0] < stats.usual[0]); check("a skinny one too", stats.skinny[0] < stats.usual[0] + 1.0); check("  and throws themselves about more", stats.skinny[1] > stats.heavy[1] * 1.3)
