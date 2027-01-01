extends SceneTree
## Delay of game by the book, and nets that come off (playtest, R46). tests/h.sh delay.gd
const H := 1.0 / 60.0
var bad := 0
func nobody() -> Array:
	var out := []; for k in 12: out.append(SimInput.new())
	return out
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func fresh(sd := 3) -> Sim:
	var teams := Teams.load_all(); var rules := Match.load_rules(); rules.injuries = false; rules.fights = false
	var g := Match.create(Sim.load_balance(), rules, teams[0], teams[1], sd); g.ctrl0 = -1; g.human_team = []
	while g.m.phase != Match.Ph.PLAY: g.step([], nobody())
	for k in 30: g.step([], nobody())
	g.m.iced = -1; g.m.ice = -1; clear(g); return g
func clear(g: Sim) -> void:
	g.free_ball(null); g.bvel = Vector3.ZERO
	for p: Runner in g.runners: if not p.out: p.pos = Vector2(-6.0 + p.idx, 5.0 if p.idx % 2 else 7.0); p.vel = Vector2.ZERO; p.st = Sim.St.RUN; p.lost_t = 9.0; p.has_ball = false
## Swung at there, going like that. How does play stop?
func swat(g: Sim, from: Vector3, v: Vector3, who := 1) -> String:
	clear(g); g.bpos = from; g.touch(g.runners[who], "broom"); g.sent(g.runners[who]); g.bvel = v; g.m.ice = -1
	for k in 240:
		g.step([], nobody())
		if g.m.phase != Match.Ph.PLAY: return g.m.why
	return "nothing"
func _init() -> void:
	var out := Vector3(-3, 9.5, -14)      # over the glass at the side of the penalty boxes
	check("out from your own end: a penalty", swat(fresh(), Vector3(-15, 0.3, -5), out) == "delay_out")
	var g := fresh(); swat(g, Vector3(-15, 0.3, -5), out); check("  for whoever hit it, and the face-off stays in that end", g.m.foul_who == 1 and g.m.spot.x < -20.0, "%d %s" % [g.m.foul_who, g.m.spot])
	for k in 400: g.step([], nobody()); if g.m.phase == Match.Ph.PLAY: break
	check("  two minutes in the box", g.m.pens.size() == 1 and g.m.pens[0].t > 110.0 and g.m.pens[0].t <= 120.0 and g.runners[1].out, str(g.m.pens))
	check("out from the middle: no penalty", swat(fresh(), Vector3(-3, 0.3, -5), out) == "out")
	check("hit in the end but out past the blue line: no penalty", swat(fresh(), Vector3(-10, 0.3, -5), Vector3(8, 9.5, -14)) == "out")
	check("their end: no penalty", swat(fresh(), Vector3(15, 0.3, -5), Vector3(3, 9.5, -14)) == "out")
	check("into the bench: no penalty", swat(fresh(), Vector3(-11, 0.3, 5), Vector3(0, 9.5, 14)) == "out")
	g = fresh(); clear(g); g.bpos = Vector3(-15, 0.3, -5); g.touch(g.runners[1], "broom"); g.sent(g.runners[1]); g.touch(g.runners[6], "body"); g.bvel = out
	for k in 240: g.step([], nobody()); if g.m.phase != Match.Ph.PLAY: break
	check("off somebody else first: no penalty", g.m.why == "out", g.m.why)
	g = fresh(); g.m.r.penalties = false; check("penalties off: no penalty", swat(g, Vector3(-15, 0.3, -5), out) == "out")
	# icing, icing
	g = fresh(); check("icing once", ice(g) == "icing" and g.m.iced == 0)
	go_on(g); check("icing twice in a row: a penalty", ice(g) == "delay_ice", g.m.why)
	go_on(g); check("  the count starts again", g.m.iced == -1)
	g = fresh(); ice(g); go_on(g); clear(g); var p: Runner = g.runners[1]; p.pos = Vector2(-4, 0); p.lost_t = 0.0; g.bpos = Vector3(-3.4, 0.08, 0); g.touch(p, "broom"); p.has_ball = true; g.carrier = 1
	for k in 5: g.step([], nobody())
	check("brought it out in between: only an icing", g.m.iced == -1 and ice(g) == "icing", g.m.why)
	# the goalie
	for near: bool in [false, true]:
		g = fresh(); clear(g); var k0: Goalie = g.goalies[0]; g.bpos = Vector3(k0.pos.x + 0.5, 0.08, 0); k0._hold(g); var t := 0.0
		var foe: Runner = g.runners[6]
		if near: foe.pos = k0.pos + Vector2(-k0.side * 5.6, 0)
		while g.m.phase == Match.Ph.PLAY and t < 6.0: k0.hold = 1.0; g.m.wait_hold = 0.0; g.step([], nobody()); t += H
		if not near: check("goalie sits on it alone for 3 seconds: a penalty, a teammate goes", g.m.why == "delay_hold" and absf(t - 3.0) < 0.1 and g.runners[g.m.foul_who].team == k0.team and g.m.foul_who < 10, "%s after %.1f s" % [g.m.why, t])
		else: check("  not with somebody near", g.m.why != "delay_hold", g.m.why)
	# nets
	for own: bool in [true, false]:
		g = fresh(); clear(g); g.m.r.net_off_chance = 9.0; g.bpos = Vector3(24, 0.08, 6); var q: Runner = g.runners[6 if own else 1]; q.pos = Vector2(26.2, 1.9); q.vel = Vector2(4, -6)
		g.goalies[1].pos = Vector2(26, 0); var n := 0; var most := 0.0
		while g.m.phase == Match.Ph.PLAY and n < 200:
			g.step([], nobody()); n += 1
			if g.m.net_off == 0.0: q.vel = Vector2(4, -6)
		for k in 40: g.step([], nobody()); most = maxf(most, Vector2(g.m.net_x, g.m.net_y).length())
		check("%s knocks it off: whistle" % ("their own player" if own else "an attacker"), g.m.why == "net_off" and g.m.net_off == 1.0, "%s, after %d steps, slid %.2f m, turned %.2f" % [g.m.why, n, most, g.m.net_turn])
		check("  the face-off is %s" % ("in that end" if own else "on the attackers' side of the red line"), (g.m.spot.x > 20.0 if own else absf(g.m.spot.x + Match.NEUTRAL_X) < 0.01), str(g.m.spot)); go_on(g); check("  and it's back on its pegs", g.m.net_off == 0.0 and g.m.net_x == 0.0)
	var goals := 0; var false_ones := 0
	for k in 40:                                          # their own fault, and the ball goes in right after
		g = fresh(k + 1); clear(g); g.goalies[1].pos = Vector2(24, -8); g.goalies[1].off = Goalie.OFF; g.m.r.net_off_chance = 9.0
		g.bpos = Vector3(22, 0.2, 0.3); g.bvel = Vector3(16, 0.6, 0); g.last_team = 0; g.last_by = 1; g.last_touch = "broom"; g.m.kept = 0
		g.m.into_net(g, g.runners[6], 1.0, Vector2(0.0, 1.1), Vector2(2, -4).rotated(k * 0.03)); 
		for j in 90: g.step([], nobody())
		goals += int(g.m.score[0] == 1)
	for k in 60:                                          # a ball lying round it as it slides: never a goal
		g = fresh(k + 1); clear(g); g.goalies[1].pos = Vector2(24, -8); g.goalies[1].off = Goalie.OFF; g.m.r.net_off_chance = 9.0
		var a := k * TAU / 60.0; g.bpos = Vector3(27.5 + 0.7 * maxf(cos(a), -0.2) if absf(sin(a)) > 0.75 else 28.15, 0.08, 1.22 * signf(sin(a)) if absf(sin(a)) > 0.75 else sin(a)); g.last_team = 0; g.last_by = 1; g.last_touch = "broom"
		g.m.into_net(g, g.runners[6], 1.0, Vector2(0.0, 1.1 if k % 2 else -1.1), Vector2.from_angle(a + PI) * -7.0)
		for j in 90: g.step([], nobody())
		false_ones += int(g.m.score[0] > 0)
	check("it counts if it goes in right after", goals == 40, "%d of 40" % goals); check("and a net sliding over a ball is no goal", false_ones == 0, "%d of 60" % false_ones)
	print("DELAY: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
func ice(g: Sim) -> String:
	clear(g); g.goalies[1].pos = Vector2(26.6, 0); return swat_ice(g)
func swat_ice(g: Sim) -> String:
	g.bpos = Vector3(-15, 0.1, -9.5); g.m.drawn = true; g.m.since_drop = 5.0; g.touch(g.runners[1], "broom"); g.sent(g.runners[1]); g.bvel = Vector3(26, 1.0, 0)
	for k in 400:
		for p: Runner in g.runners: if not p.out: p.pos.x = minf(p.pos.x, 8.0); p.vel = Vector2.ZERO; p.lost_t = 9.0
		g.step([], nobody())
		if g.m.phase != Match.Ph.PLAY: return g.m.why
	return "nothing"
func go_on(g: Sim) -> void:
	for k in 1200:
		if g.m.phase == Match.Ph.PLAY and g.m.since_drop > 0.3: break
		g.step([], nobody())
