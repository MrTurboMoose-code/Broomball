extends SceneTree
## Diving at somebody who has the ball, from every side: how often do they lose it, and how often does the diver end up with it? Next to it: a poke, and diving for a loose ball.
## And own-end face-offs: where does a won one go? godot --headless --path . -s tests/tackle.gd -- part=dive|draw
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
var bal := Sim.load_balance(); var rules := Match.load_rules(); var teams := Teams.load_all()
func game(n: int) -> Sim:
	var w := Match.create(bal, rules, teams[n % 8], teams[(n + 3) % 8], n * 7919 + 1)
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0
	for p: Runner in w.runners:
		if not p.out: p.pos = Vector2(-20.0 + p.idx * 1.2, -10.0); p.vel = Vector2.ZERO
	return w
## how: dive, poke or loose. Gives back [they lost it, the diver has it, a penalty], in percent.
func tries(how: String, many := 240) -> Array:
	var lost := 0; var got := 0; var foul := 0
	for n in many:
		var w := game(n); w.ctrl0 = 0; var me := w.runners[0]; var c := w.runners[5]
		var from := TAU * n / many; var far := 1.7 + 1.3 * (n * 7 % 11) / 10.0
		c.pos = Vector2(22, 1); c.face = PI; c.vel = Vector2(-4.5, 0)
		me.pos = c.pos + Vector2.from_angle(from) * far; me.vel = c.vel; me.face = (c.pos + Vector2(-0.7, 0) - me.pos).angle(); me.stamina = 1.0
		w.bpos = Vector3(c.pos.x - 0.7, 0.073, c.pos.y); w.bvel = Vector3(-4.5, 0, 0)
		if how == "loose": c.pos = Vector2(-20, 8); c.vel = Vector2.ZERO
		else: w.carrier = 5; c.has_ball = true; w.last_by = 5; w.last_team = 1
		var idle: Array[SimInput] = []
		for p in w.runners: idle.append(SimInput.new())
		if how != "loose": idle[5].move = Vector2(-0.85, 0)
		var was := false; var mine := false
		for k in 75:
			var i := SimInput.new(); i.move = (w.ball2() - me.pos).normalized(); i.aim = i.move; i.dive = k == 2 and how in ["dive", "loose"]; i.poke = k == 2 and how == "poke"
			w.step([i], idle)
			was = was or w.carrier != 5; mine = mine or me.dive_hold or me.has_ball
		lost += int(was); got += int(mine); foul += int(w.m.foul_who == 0 or w.m.pens.size() > 0)
	return [lost * 100 / many, got * 100 / many, foul * 100 / many]
func _init() -> void:
	var part := "dive"; bal = bal.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="): part = a.get_slice("=", 1)
		elif bal.has(a.get_slice("=", 0)): bal[a.get_slice("=", 0)] = float(a.get_slice("=", 1))      # try another number out of balance.json
	if part == "draw": draws()
	else: dives()
	print("TACKLE: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
func dives() -> void:
	var none := tries("none", 40); check("left alone they keep it", none[0] <= 5, "%d%% lose it" % none[0])
	var d := tries("dive", 400); var p := tries("poke", 80); var l := tries("loose", 80)
	print("      dive at the carrier: lost it %d%%, diver has it %d%%, penalty %d%%    poke: %d%%, %d%%    dive for a loose one: %d%% have it" % [d[0], d[1], d[2], p[0], p[1], l[1]])
	check("a dive isn't a sure thing", d[0] >= 35 and d[0] <= 65, "%d%% lose it" % d[0])
	check("  the diver comes up with it about one time in four (playtest, R31)", d[1] >= 19 and d[1] <= 31, "%d%%" % d[1])
	check("  and it's a penalty about one time in ten (playtest, R31)", d[2] >= 6 and d[2] <= 13, "%d%%" % d[2])
	check("a loose ball is still yours", l[1] >= 60, "%d%%" % l[1])
func draws() -> void:
	for held: Vector2 in [Vector2.ZERO, Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 0)]:
		var danger := 0; var sent := 0; var kept := 0; var back := 0; var many := 24
		for n in many:
			var w := game(n); w.human_team = [0]; var a := w.m.att[0]; var br := Brain.new(Brain.load_skills().mates, Brain.load_skills().medium, n)
			w.m._setup_draw(w, Vector2(-20.0 * a, 7.0 if n % 2 else -7.0)); var won := false; var at := Vector2.ZERO; var way := Vector2.ZERO; var t := 0
			for k in 60 * 6:
				var i := SimInput.new(); i.move = held * a; i.aim = i.move
				if w.m.phase == Match.Ph.PLAY and not w.m.drawn and w.m.since_drop > 0.1: i.wrist = true
				w.step([i], br.think(w))
				for e: Dictionary in w.events:
					if e.type == "draw_won" and w.m.won_by == 0: won = true; at = w.ball2(); way = w.ballv2()
				if won: t += 1
				if t > 120: break
			if not won: continue
			sent += 1; kept += int(w.runners[w.carrier].team == 0 if w.carrier >= 0 else w.last_team == 0)
			var net := Vector2(-Rink.GOAL_X * a, 0); back += int(way.x * a < -3.0)
			danger += int(Geometry2D.get_closest_point_to_segment(net, at, at + way.normalized() * 12.0).distance_to(net) < 4.0)
		print("      own-end face-off, holding %s: won %d, ours 2 s later %d, straight back %d, toward our net %d" % [{Vector2.ZERO: "nothing", Vector2(-1, 0): "back", Vector2(0, 1): "right", Vector2(0, -1): "left", Vector2(1, 0): "ahead"}[held], sent, kept, back, danger])
		check("  not at our own net", danger <= sent * 0.1, "%d of %d" % [danger, sent])
