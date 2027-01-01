extends SceneTree
## The rules, penalties, changing players and the online packing. godot --headless --path . -s tests/test_rules.gd
var fails := 0
var teams := Teams.load_all()
var bal := Sim.load_balance()


func check(what: String, ok: bool, more := "") -> void:
	if not ok: fails += 1
	print("%s  %s%s" % ["ok  " if ok else "FAIL", what, "" if ok or more == "" else "   (" + more + ")"])


## A game in full flow: home (attacking +x) and away parked in their own ends, ball loose at `ball`.
func flow(ball: Vector2, humans: Array = [0]) -> Sim:
	var w := Match.create(bal, Match.load_rules(), teams[0], teams[1], 5)
	w.human_team.assign(humans)
	w.ctrl1 = 5 if humans.size() > 1 else -1
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.m._zone = signf(ball.x)
	w.touches = 5
	for p: Runner in w.runners:
		p.pos = Vector2(-p.att * (12.0 + p.idx % 5 * 2.0), -8.0 + p.idx % 5 * 4.0); p.lost_t = 0.0
	w.bpos = Vector3(ball.x, 0.073, ball.y); w.bvel = Vector3.ZERO
	return w


func hold(w: Sim, idx: int, at: Vector2) -> void:
	var p := w.runners[idx]
	p.pos = at; p.vel = Vector2.ZERO; p.face = 0.0 if p.att > 0 else PI
	w.bpos = Vector3(at.x + p.att * 0.8, 0.073, at.y); w.bvel = Vector3.ZERO
	p._gain(w, "broom")


func still(n := 1) -> Array:
	var a := []
	for k in n: a.append(SimInput.new())
	return a


func run(w: Sim, ticks: int, hands: Array = [], stop_on := "") -> Dictionary:
	var saw := {}
	var none: Array[SimInput] = []
	for k in 12: none.append(SimInput.new())
	for t in ticks:
		w.step(hands if not hands.is_empty() else still(), none)
		for e in w.events:
			if not saw.has(e.type): saw[e.type] = e.who
		if stop_on != "" and saw.has(stop_on): break
	return saw


func go(x: float, y := 0.0) -> SimInput:
	var i := SimInput.new(); i.move = Vector2(x, y); return i


func _init() -> void:
	# --- offside
	var w := flow(Vector2(-3, 0)); hold(w, 0, Vector2(-1.5, 0)); w.runners[1].pos = Vector2(5, 6)
	var saw := run(w, 120, [go(1)], "offside")
	check("carrying it over centre with a teammate already there is offside", saw.has("offside"))
	run(w, 150); check("... and play restarts with a face-off in the offender's half", w.m.phase == Match.Ph.DRAW and w.m.spot.x < 0.0)
	w = flow(Vector2(-3, 0)); hold(w, 0, Vector2(-1.5, 0)); w.runners[1].pos = Vector2(-0.8, 6)
	saw = run(w, 120, [go(1)], "offside"); check("everyone behind centre: no offside", not saw.has("offside"))
	w = flow(Vector2(-1, 0)); w.runners[1].pos = Vector2(1.2, 6); w.last_team = 0; w.last_by = 0; w.last_touch = "broom"; w.bvel = Vector3(14, 0, 0)
	saw = run(w, 20); check("shooting it in ahead of a teammate is a delayed offside", saw.has("delayed_offside") and w.m.offs[0])
	w.runners[1].pos = Vector2(-1, 6); run(w, 2); check("... wiped out once they get back over centre", not w.m.offs[0])
	# --- icing
	w = flow(Vector2(-10, 9)); w.runners[9].pos.y = -6.0; w.runners[8].pos.y = -3.0; hold(w, 0, Vector2(-10, 9)); w.free_ball(null); w.touch(w.runners[0], "broom"); w.runners[0].lost_t = 2.0; w.bvel = Vector3(30, 0.5, 0)
	saw = run(w, 300, [], "icing"); check("fired from your own half past their goal line is icing", saw.has("icing"))
	w = flow(Vector2(2, 9)); hold(w, 0, Vector2(2, 9)); w.free_ball(null); w.touch(w.runners[0], "broom"); w.bvel = Vector3(26, 0.5, 0)
	saw = run(w, 300, [], "icing"); check("from past centre it isn't", not saw.has("icing"))
	for c: Array in [["killing a penalty: still icing", [3], true], ["on the power play too", [8], true], ["and with one in the box each", [3, 8], true]]:
		w = flow(Vector2(-10, 9))
		for who: int in c[1]: w.m.pens.append({"who": who, "t": 90.0}); w.runners[who].out = true
		for k in range(5, 10): w.runners[k].pos.y = -6.0 + (k - 5) * 0.6
		hold(w, 0, Vector2(-10, 9)); w.free_ball(null); w.touch(w.runners[0], "broom"); w.runners[0].lost_t = 2.0; w.bvel = Vector3(30, 0.5, 0)
		saw = run(w, 300, [], "icing"); check(c[0], saw.has("icing") == c[2])
	# --- ways of defending
	w = flow(Vector2(0, 0)); w.human_team = [0]; var press := SimInput.new(); press.tactic = true; var ways := []
	for k in 3: w.step([press]); ways.append(w.m.defence(0))
	check("the button goes through the ways of defending", ways == ["man", "house", "mixed"], str(ways))
	w.m.set_defence(1, "house"); w.m.set_defence(0, "nonsense"); var other := flow(Vector2(0, 0)); var sent := StreamPeerBuffer.new(); Pack.put_game(sent, w); sent.seek(0); Pack.take_game(sent, other)
	check("the other PC hears about it, and nonsense is ignored", other.m.defence(1) == "house" and other.m.defence(0) == "mixed", other.m.defence(1) + other.m.defence(0))
	# --- goals
	w = flow(Vector2(20, 0)); hold(w, 0, Vector2(20, 0)); w.free_ball(null); w.touch(w.runners[0], "broom"); w.bpos = Vector3(26.2, 0.3, 0.7); w.bvel = Vector3(20, 0, 0)
	saw = run(w, 20); check("a goal counts for the right team and scorer", w.m.score == [1, 0] and saw.get("goal", -1) == 0, str(w.m.score))
	run(w, int(60 * (w.m.r.break_wait + 1.5))); check("... then a face-off at centre", w.m.spot == Vector2.ZERO)
	w = flow(Vector2(20, 0)); w.touch(w.runners[0], "kick"); w.bpos = Vector3(26.2, 0.3, 0.7); w.bvel = Vector3(20, 0, 0)
	saw = run(w, 20); check("a kicked ball is no goal", w.m.score == [0, 0] and saw.has("no_goal_kick"))
	check("  and the face-off is on the kicker's side of the red line", absf(w.m.spot.x + Match.NEUTRAL_X) < 0.01, str(w.m.spot))
	for side: int in [0, 1]:                        # the same for somebody in the crease first, for both teams
		w = flow(Vector2(20, 0)); var cp: Runner = w.runners[side * 5]; var ca := cp.att; w.touch(cp, "broom"); cp.pos = Vector2(26.0 * ca, -0.7); cp.crease_early = true; cp.was_in_crease = true
		w.bpos = Vector3(26.2 * ca, 0.3, 0.7); w.bvel = Vector3(20 * ca, 0, 0); saw = run(w, 20)
		check("in the crease first: no goal, and the same face-off, team %d" % side, saw.has("no_goal_crease") and absf(w.m.spot.x + ca * Match.NEUTRAL_X) < 0.01, "%s %s" % [saw.keys(), w.m.spot])
	# --- far ahead the clock keeps running at whistles (Art. 43 b)
	for o: Array in [[4, 0, 600.0, false], [5, 0, 600.0, true], [1, 6, 600.0, true], [5, 0, 5.0, false], [5, 0, 11.0, true]]:
		w = flow(Vector2(3, 0)); w.m.score.assign([o[0], o[1]]); w.m.pens.append({"who": 1, "t": 100.0, "big": false}); w.m.clock = o[2]; w.m._whistle(w, "frozen", Vector2(21, 6.6)); run(w, 60)
		var ran: float = o[2] - w.m.clock
		check("%d - %d with %d s left: the clock %s at a whistle" % [o[0], o[1], o[2], "runs" if o[3] else "stops"], (ran > 0.5) == o[3] and w.m.clock >= minf(o[2], 10.0) - 0.01 and w.m.pens[0].t == 100.0, "ran %.1f, penalty %.1f" % [ran, w.m.pens[0].t])
	w = flow(Vector2(3, 0)); w.m.score.assign([6, 0]); w.m.clock = 12.0; w.m._whistle(w, "frozen", Vector2(21, 6.6)); saw = run(w, 60 * 40)
	check("  and the half still ends by itself", w.m.half == 2 or w.m.why == "half_time", "%s half %d clock %.1f" % [w.m.why, w.m.half, w.m.clock])
	# --- high broom and hand pass
	w = flow(Vector2(0, 0)); w.m.high_broom(w, w.runners[0]); saw = run(w, 200)
	check("high broom stops play and costs a penalty", w.m.pens.size() == 1 and w.runners[0].out)
	w = flow(Vector2(8, 0)); w.touch(w.runners[0], "hand"); w.touch(w.runners[1], "broom"); saw = run(w, 2)
	check("a hand pass outside your own half is whistled", w.dead_t > 0.0 and w.m.why == "hand_pass", w.m.why)
	check("  and the face-off is on their own side of the red line", absf(w.m.spot.x + w.runners[0].att * Match.NEUTRAL_X) < 0.01, str(w.m.spot))
	# --- penalties
	w = flow(Vector2(0, 0))
	for who: int in [0, 1, 3]:
		w.m.foul(w, w.runners[who], "tripping"); w.touch(w.runners[who], "broom"); run(w, 200); w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0
	var on := w.runners.filter(func(p: Runner) -> bool: return p.team == 0 and not p.out).size()
	check("three penalties: only two sit at once, three stay on the ice", w.m.pens.size() == 3 and on == 3, "%d pens, %d on" % [w.m.pens.size(), on])
	check("you never control someone in the box", not w.runners[w.ctrl0].out)
	for p in w.m.pens: p.t = 0.01
	for k in 6: run(w, 1); w.m.phase = Match.Ph.PLAY; for p in w.m.pens: p.t = minf(p.t, 0.01)
	on = w.runners.filter(func(p: Runner) -> bool: return not p.out).size(); check("everyone's back when they run out", on == 10, str(on))
	# --- halves, overtime, the end
	w = flow(Vector2(0, 0)); w.m.clock = 0.01; saw = run(w, int(60 * (w.m.r.break_wait + 1.5)))
	check("half time: teams change ends", w.m.half == 2 and w.m.att[0] == -1.0 and w.runners[0].att == -1.0)
	var ends := w.m.att.duplicate()
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.clock = 0.01; run(w, int(60 * (w.m.r.break_wait + 1.5)))
	on = w.runners.filter(func(p: Runner) -> bool: return not p.out).size()
	check("tied after two: three on three overtime", w.m.half == 3 and on == 6, "half %d, %d on" % [w.m.half, on])
	check("  and nobody changes ends for it", w.m.att == ends and w.goalies[0].side == -ends[0], str(w.m.att))
	for who in 2: w.m.pull(w, who)
	check("  and nobody gets their goalie off", w.goalies[0].off == Goalie.IN and w.goalies[1].off == Goalie.IN)
	var ow := flow(Vector2(0, 0)); ow.m.half = 3; ow.last_team = 1; ow.m.foul_who = 0; ow.m.foul_kind = "tripping"; ow.m._sixth_on_delay(ow)      # our 0 did it, their ball
	check("  but with a penalty on its way the other team's goalie leaves (playtest)", ow.goalies[1].off == Goalie.LEAVING and ow.goalies[0].off == Goalie.IN)
	ow.m.pull(ow, 0); check("  and not the guilty team's", ow.goalies[0].off == Goalie.IN)
	ow.m.foul_who = -1; ow.goalies[1].off = Goalie.OFF; ow.m._setup_draw(ow, Vector2.ZERO); check("  back in net at the whistle", ow.goalies[1].off == Goalie.IN)
	for more in 2:                                     # and it stays that way (playtest, R35)
		w.m.score.assign([0, 0]); w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.clock = 0.01; run(w, int(60 * (w.m.r.break_wait + 1.5)))
		on = w.runners.filter(func(p: Runner) -> bool: return not p.out).size()
		check("  still three on three in overtime %d" % (more + 2), w.m.half == 4 + more and on == 6, "half %d, %d on" % [w.m.half, on])
	check("  nor for the ones after it", w.m.att == ends, str(w.m.att))
	# --- a computer team's goalie: off only with the ball in the other end (playtest). Team 1 attacks to the left
	for o: Array in [["in their own end", 15.0, 1, false], ["just over the red line", -4.0, 1, false], ["in your end, but it's your ball", -15.0, 0, false], ["in your end", -15.0, 1, true]]:
		w = flow(Vector2(o[1], 0.0)); w.m.half = 2; w.m.score.assign([2, 1]); w.m.clock = 60.0; w.last_team = o[2]; w.tick = 30; w.m._coach(w)
		check("behind by one with a minute left, ball %s: goalie %s" % [o[0], "off" if o[3] else "stays"], (w.goalies[1].off == Goalie.LEAVING) == o[3])
	w.last_team = 0; w.bpos.x = 5.0; w.m._coach(w)
	check("ball lost before the goalie is at the bench: back in net", w.goalies[1].off == Goalie.RETURNING)
	for o: Array in [["their own end", 21.0, Goalie.IN], ["the middle", 0.0, Goalie.OFF], ["your end", -21.0, Goalie.OFF]]:
		w.goalies[1].off = Goalie.OFF; w.m._setup_draw(w, Vector2(o[1], 5.0))
		check("goalie off, face-off in %s: %s" % [o[0], "back in net" if o[2] == Goalie.IN else "stays off"], w.goalies[1].off == o[2] and w.runners[11].out == (o[2] == Goalie.IN))
	w = flow(Vector2(0, 0)); w.m.half = 2; w.m.score.assign([2, 1]); w.m.clock = 0.01; saw = run(w, int(60 * (w.m.r.break_wait + 1.5)))
	check("ahead after two: game over", w.m.phase == Match.Ph.OVER and saw.has("game_over") and w.m.won_by == 0)
	w = flow(Vector2(0, 0)); w.last_team = 1; w.m.foul(w, w.runners[0], "tripping"); w.m.high_broom(w, w.runners[7])
	check("a high broom doesn't wipe out a penalty that's waiting", w.m.foul_who == 0 and w.m.foul_kind == "tripping")
	# --- hits and pokes
	w = flow(Vector2(0, 0)); hold(w, 5, Vector2(0, 0)); w.runners[0].pos = Vector2(-3.6, 0); w.set_ctrl(0, 0)
	var landed := []                                   # clicking from further and further away
	for far: float in [2.3, 2.0, 1.7, 1.4, 1.1]:
		w = flow(Vector2(0, 0)); hold(w, 5, Vector2(0, 0)); w.runners[0].pos = Vector2(-3.6, 0); w.set_ctrl(0, 0)
		for k in 120:
			if w.runners[0].pos.distance_to(w.runners[5].pos) < far: break
			run(w, 1, [go(1)])
		var hit := go(1); hit.wrist = true; saw = run(w, 1, [hit]); saw.merge(run(w, 30, [go(1)]))
		if saw.has("hit") and not w.runners[5].has_ball: landed.append(far)
	print("      hits land when clicking from ", landed, " m")
	check("click on the ball carrier hits them and knocks the ball loose", landed.size() >= 3 and 1.7 in landed)
	w = flow(Vector2(0, 0)); hold(w, 5, Vector2(0.9, 0)); w.runners[0].pos = Vector2(-0.9, 0); w.runners[0].face = 0.0; w.set_ctrl(0, 0)
	var pk := SimInput.new(); pk.poke = true; saw = run(w, 1, [pk]); saw.merge(run(w, 14))
	check("poking knocks it off the carrier's broom", saw.has("poked"))
	# --- hit from behind: only square, hard, and not when they've just turned their back
	for c: Array in [["square and hard in the back is a foul", 0.0, 0.0, 6.5, true], ["from the side a bit isn't", 0.7, 0.7, 6.5, false], ["a bump isn't", 0.0, 0.0, 3.4, false], ["turning your back at the last moment isn't their fault", 0.0, 1.6, 6.5, false]]:
		w = flow(Vector2(0, 0)); hold(w, 5, Vector2(0, 0)); var v := w.runners[5]; var h := w.runners[0]
		v.face = c[1]; v.back_face = c[2]; h.pos = Vector2(-0.8, 0); h.note_backs(w)
		w.m.judge_hit(w, h, v, Vector2(1, 0), c[3])
		check(c[0], (w.m.foul_who == 0) == c[4])
	w = flow(Vector2(0, 0)); hold(w, 5, Vector2(0, 0)); w.runners[5].face = PI; w.runners[5].back_face = PI; w.runners[0].pos = Vector2(-2.5, 0); w.runners[0].note_backs(w)
	w.runners[0].pos = Vector2(-0.8, 0); w.runners[5].face = 0.0; w.runners[5].back_face = 0.0; w.m.judge_hit(w, w.runners[0], w.runners[5], Vector2(1, 0), 6.5)
	check("turning round after you pressed isn't your fault either, however long it took", w.m.foul_who == -1, w.m.foul_kind)
	check("a hit from behind is five minutes, tripping two", w.m.minutes("from_behind") == 5 and w.m.minutes("boarding") == 5 and w.m.minutes("tripping") == 2)
	# --- offside on a pass from behind your own blue line: all the way back (Art. 62 D)
	for o: Array in [[-15.0, Match.SPOT_X], [-4.0, Match.NEUTRAL_X]]:
		w = flow(Vector2(o[0], 0)); w.runners[1].pos = Vector2(9, 0.3); w.touch(w.runners[0], "broom"); w.bpos = Vector3(o[0], 0.073, 0); w.bvel = Vector3(18, 0, 0); saw = run(w, 200, [], "offside")
		check("offside on a pass from %.0f m: face-off at %.0f" % [o[0], -o[1]], saw.has("offside") and absf(w.m.spot.x + o[1]) < 0.01, "%s %s" % [saw.keys(), w.m.spot])
	# --- kicked in off one of theirs (Art. 52 B 4)
	for o: Array in [["kick", "body", false], ["hand", "goalie", false], ["broom", "body", true], ["kick", "broom", true]]:
		w = flow(Vector2(20, 0)); w.touch(w.runners[0], o[0])
		if o[1] == "goalie": w.goalie_touch(w.goalies[1])
		else: w.touch(w.runners[6], o[1])
		w.bpos = Vector3(26.2, 0.3, 0.7); w.bvel = Vector3(20, 0, 0); saw = run(w, 20)
		check("%s, then in off their %s: %s" % [o[0], o[1], "goal" if o[2] else "no goal"], saw.has("goal") == o[2] and saw.has("no_goal_kick") != o[2], str(saw.keys()))
	# --- away from the ball: only when it does something to them (playtest, R48)
	for c: Array in [["a hit away from the ball is interference", 5.0, true], ["making them stumble too", 3.4, true], ["a light bump isn't", 3.0, false], ["hardly touching them isn't", 0.5, false]]:
		w = flow(Vector2(12, 0)); var v2 := w.runners[5]; var h2 := w.runners[0]
		v2.pos = Vector2(0, 0); v2.face = PI; v2.back_face = PI; v2.since_ball = 9.0; h2.pos = Vector2(-0.7, 0)
		w.m.judge_hit(w, h2, v2, Vector2(1, 0), c[1])
		check(c[0], (w.m.foul_who == 0 and w.m.foul_kind == "interference") == c[2])
	# --- tips and one-timers
	w = flow(Vector2(12, 0)); w.runners[7].pos = Vector2(16, -9); w.runners[2].pos = Vector2(23, 0.2); w.runners[2].face = PI; w.set_ctrl(0, 2); w.runners[2].lost_t = 0.0
	w.touch(w.runners[3], "broom"); w.shot_away(w.runners[3]); w.bpos = Vector3(16, 0.2, 0.2); w.bvel = Vector3(20, 0.5, 0)
	saw = {}
	for k in 25:
		var tp := SimInput.new(); tp.poke = k == 13; saw.merge(run(w, 1, [tp]))
	check("poking at a teammate's shot in front of the net tips it", saw.get("tip", -1) == 2)
	w = flow(Vector2(15, 0)); w.runners[2].pos = Vector2(21, 0); w.runners[2].face = PI; w.set_ctrl(0, 2)
	w.touch(w.runners[3], "broom"); w.bpos = Vector3(16, 0.073, 0); w.bvel = Vector3(10, 0, 0); saw = {}
	for k in 60:
		var ot := SimInput.new(); ot.wrist = w.runners[2].has_ball and w.runners[2].swing_kind == "" and not saw.has("strike"); ot.has_point = true; ot.point = Vector3(27, 0.5, 0.6); saw.merge(run(w, 1, [ot]))
	check("hitting a pass first time is a one-timer", saw.get("one_timer", -1) == 2)
	# --- out of play: who put it out decides (playtest; Art. 61, 69)
	for why: String in ["out", "roof"]:
		for o: Array in [["your own flip in their end: on your side of the red line", 0, 22.0, 0, -7.35], ["the other team's, in their own end: stays there", 1, 22.0, 0, 21.0], ["the other team's in your end: on their side of the red line", 1, -22.0, 0, 7.35], ["your own in your end: stays there", 0, -22.0, 0, -21.0], ["just past the red line: the same", 0, 6.0, 0, -7.35], ["on your own side of it: the nearest dot", 0, -6.0, 0, -7.35], ["off the post: as if off the goalie", 0, 24.0, 1, 21.0]]:
			w = flow(Vector2(o[2], 5.0)); w.last_team = o[1]; w.off_frame = o[3]; w.stop(why, 1.2)
			check("%s, %s" % [why, o[0]], w.m.why == why and w.m.spot.distance_to(Vector2(o[4], w.m.spot.y)) < 0.01 and w.m.spot.y > 0.0, str(w.m.spot))
	# --- a person's shot past their blue line goes at their net, whichever way they point (playtest, R46)
	for o: Array in [["stick straight back", Vector2(-1, 0), null], ["stick back and to a side", Vector2(-0.7, 0.7), null], ["stick to a side", Vector2(0, -1), null], ["mouse at their own end", Vector2.ZERO, Vector3(-20, 0.1, 6)], ["mouse in the corner", Vector2.ZERO, Vector3(27, 0.1, -11)], ["mouse just behind them", Vector2.ZERO, Vector3(12, 0.1, 3)]]:
		for att: float in [1.0, -1.0]:
			w = flow(Vector2(14, 3)); var sp := w.runners[0]
			if att < 0.0:
				for p: Runner in w.runners: p.att = -p.att
			hold(w, 0, Vector2(14 * att, 3)); w.set_ctrl(0, 0)
			var pr := SimInput.new(); pr.wrist = true; pr.aim = (o[1] as Vector2) * Vector2(att, 1); pr.move = pr.aim
			if o[2] != null: pr.has_point = true; pr.point = (o[2] as Vector3) * Vector3(att, 1, 1)
			var way := sp.aim_target(w, pr, "wrist"); check("shot in their end, %s, %s" % [o[0], "attacking right" if att > 0 else "left"], absf(way.x - 27.0 * att) < 0.01 and absf(way.z) < 0.9, str(way))
			w.set_ctrl(0, 1); check("  the computer may still send it round", pr.has_point == false or sp.aim_target(w, pr, "wrist") == pr.point)
	w = flow(Vector2(4, 3)); hold(w, 0, Vector2(4, 3)); w.set_ctrl(0, 0); var away := SimInput.new(); away.wrist = true; away.has_point = true; away.point = Vector3(20, 0.1, 11)
	check("before the blue line it goes where you point", w.runners[0].aim_target(w, away, "wrist") == away.point); w = flow(Vector2(14, 3)); hold(w, 0, Vector2(14, 3)); w.set_ctrl(0, 0); check("and so does a pass", w.runners[0].aim_target(w, away, "pass") == away.point)
	# --- changing players
	w = flow(Vector2(0, 0)); w.runners[2].pos = Vector2(-1.5, 0); w.set_ctrl(0, 4)
	var sw := SimInput.new(); sw.swap = true; run(w, 1, [sw]); check("change player picks the one nearest the ball", w.ctrl0 == 2, str(w.ctrl0))
	hold(w, 3, Vector2(-5, 3)); run(w, 2); check("a teammate getting the ball becomes yours", w.ctrl0 == 3, str(w.ctrl0))
	w = flow(Vector2(0, 0), [0, 0]); w.ctrl0 = 0; w.ctrl1 = 1; hold(w, 0, Vector2(-5, 3)); run(w, 2, still(2))
	check("two friends on one team never share a player", w.ctrl0 != w.ctrl1)
	# --- the same presses give the same game, and packing for online keeps everything
	var skills := Brain.load_skills(); var prints := []
	for go2 in 2:
		var g := Match.create(bal, Match.load_rules(), teams[2], teams[4], 99); g.human_team = []; g.ctrl0 = -1
		var br := Brain.new(skills.hard, skills.easy, 3)
		for t in 2400: g.step([], br.think(g))
		while not g.m.live(): g.step([], br.think(g))      # not with the ball over the glass: out there it is never packed exactly
		prints.append(g.fingerprint()); w = g
	check("same game played twice is identical", prints[0] == prints[1])
	var b := StreamPeerBuffer.new(); Pack.put_game(b, w); var size := b.get_size(); b.seek(0)
	var c := Match.create(bal, Match.load_rules(), teams[2], teams[4], 1); Pack.take_game(b, c)
	var off := 0.0
	for k in 10: off = maxf(off, w.runners[k].pos.distance_to(c.runners[k].pos))
	check("packed game unpacks the same (%d bytes)" % size, b.get_position() == size and off < 0.002 and w.bpos.distance_to(c.bpos) < 0.003 and c.m.score == w.m.score and c.carrier == w.carrier and c.tick == w.tick and size - 5 * w.m.pens.size() < 1100)
	while w.m.pens.size() < 4: w.m.pens.append({"who": w.m.pens.size(), "t": 60.0})
	b = StreamPeerBuffer.new(); Pack.put_game(b, w); check("and still fits in one go with four in the box", b.get_size() < 1150, "%d bytes" % b.get_size())      # net.gd adds about 35; Tailscale takes 1230
	for word: String in ["wrist", "half", "full", "golf", "pass", "flip", "kick", "broom", "hand", "body", "goalie", w.m.next, w.m.why, w.m.foul_kind]:
		if not word in Pack.WORDS: check("online knows the word '%s'" % word, false)
	print("RULES: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails); quit(1 if fails > 0 else 0)
