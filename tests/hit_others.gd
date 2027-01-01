extends SceneTree
## Hitting goalies and referees: when it's a penalty, what happens to them, and the payback. Pictures with a window: tests/g.sh hit_others.gd -- --no-settings
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)

## A game with player 0 by themselves right in front of a goalie or a referee, everybody else out of the way.
func game(at: Vector2, ball: Vector2, who := -1, more := {}) -> Sim:
	var r: Dictionary = main.rules.duplicate(); r.merge(more, true)
	var w := Match.create(main.defaults, r, main.teams[0], main.teams[2], 7)
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0; w.ctrl0 = 0
	for p: Runner in w.runners:
		if not p.out: p.pos = Vector2(-6.0 + p.idx, -9.0 if p.team == 0 else -7.0); p.vel = Vector2.ZERO
	w.goalies[1].pos = Vector2(25.6 * w.goalies[1].side, 0)
	w.runners[0].pos = at; w.runners[0].vel = Vector2.ZERO
	w.last_team = 1; w.bpos = Vector3(ball.x, 0.073, ball.y); w.bvel = Vector3.ZERO
	if who >= 0:
		w.runners[who].pos = ball; w.runners[who].has_ball = true; w.carrier = who; w.touch(w.runners[who], "broom")
	return w

func go(w: Sim, at: Variant, ticks := 40) -> Array:
	var said := []
	for k in ticks:
		var to: Vector2 = at if at is Vector2 else at.pos
		var i := SimInput.new(); i.move = (to - w.runners[0].pos).normalized(); i.aim = i.move; i.wrist = k == 6
		var ai: Array[SimInput] = []
		for p: Runner in w.runners: ai.append(SimInput.new())
		w.step([i], ai)
		for e: Dictionary in w.events: said.append(e.type)
	return said

func _go() -> void:
	main.save_settings = false
	for k in 5: await process_frame
	var net := Vector2(25.6, 0); var from := Vector2(23.9, 0)
	# --- the goalie, without the ball
	var w := game(from, Vector2(12, 6), 6); var said := go(w, w.goalies[1])
	check("a goalie without the ball goes down", w.goalies[1].flat_t > 0.0 and "hit" in said, str(said))
	check("  and it's on its way to being a penalty", w.m.foul_who == 0 and w.m.foul_kind == "goalie_hit" and w.m.phase == Match.Ph.PLAY)
	var gx := w.goalies[1].pos
	var left_flat := false
	for k in 200: go(w, w.runners[0].pos, 1); left_flat = left_flat or w.goalies[1].flat_t > 0.0 and w.goalies[1].off != Goalie.IN
	check("  they get up again, and only then leave for the extra attacker (D212)", w.goalies[1].flat_t == 0.0 and w.goalies[1].st != Goalie.DIVE and gx.distance_to(net) < 2.0 and not left_flat)
	w.free_ball(null); w.touch(w.runners[1], "broom"); w.step([SimInput.new()], blank(w))
	w.m.foul_who = 0; if w.m.phase == Match.Ph.PLAY: w.m._whistle(w, "goalie_hit", Vector2.ZERO)
	for k in 200: w.step([SimInput.new()], blank(w))
	check("  five minutes", w.m.pens.size() == 1 and w.m.pens[0].t > 295.0 and w.runners[0].out, str(w.m.pens))
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.dead_t = 0.0; w.touch(w.runners[6], "broom"); w.m.in_net(w, w.m.att[1])
	check("  a goal against them doesn't end it", w.m.score[1] == 1 and w.m.pens.size() == 1, "%s %s" % [w.m.score, w.m.pens])
	# --- the goalie with the ball
	w = game(from, net); w.goalies[1]._hold(w); said = go(w, w.goalies[1], 9)
	check("they've only just got it: a late shot isn't a hit", w.goalies[1].flat_t == 0.0 and not "hit" in said, str(said))
	for spot: Vector2 in [Vector2(24.6, 2.0), Vector2(22.0, -3.0), Vector2(20.0, 4.0)]:
		for whose in [-1, 6, 1]:
			w = game(from, spot, whose); said = go(w, w.goalies[1], 24)
			check("ball by the net (%.0f m), %s: no hit on the goalie" % [spot.distance_to(net), "loose" if whose < 0 else "theirs" if whose == 6 else "a teammate's"], w.goalies[1].flat_t == 0.0 and w.m.foul_who < 0, str(said))
	w = game(from, net); w.goalies[1]._hold(w); w.goalies[1].kept = 0.5; said = go(w, w.goalies[1], 30)      # in the crease: five minutes now too (playtest, R51)
	check("a goalie with the ball in the crease: whistle and a penalty", w.goalies[1].flat_t > 0.0 and w.m.phase == Match.Ph.STOP and w.m.why == "goalie_hit" and w.m.foul_who == 0 and w.m.mad_at == 0, "%s %d" % [w.m.why, w.m.foul_who])
	for k in 260: w.step([SimInput.new()], blank(w))
	check("  five minutes", w.m.pens.size() >= 1 and w.m.pens[0].t > 290.0 and w.runners[0].out, str(w.m.pens))
	w = game(Vector2(21.5, 0), Vector2(23.3, 0)); w.goalies[1].pos = Vector2(23.3, 0); w.goalies[1]._hold(w); w.goalies[1].kept = 0.5; said = go(w, w.goalies[1], 30)      # out of it: still none
	check("a goalie with the ball out of the crease: they go down and hang on to it", w.goalies[1].flat_t > 0.0 and w.ball2().distance_to(w.goalies[1].pos) < 1.0)
	check("  whistle, and no penalty", w.m.phase == Match.Ph.STOP and w.m.why == "frozen" and w.m.foul_who < 0 and "whistle" in said, w.m.why)
	check("  their team is angry", w.m.mad_at == 0)
	var brain := Brain.new(main.skills.medium, main.skills.medium, 3); var close := 99.0; var paid := false; var got := 0
	for k in 60 * 40:
		var ai := brain.think(w); var i := SimInput.new(); i.move = Vector2(0.3, 0.2)
		w.step([i], ai)
		if w.m.phase == Match.Ph.STOP and w.m.why == "frozen" and k < 200:
			for q: Runner in w.runners: if q.team == 1 and not q.out: close = minf(close, q.pos.distance_to(w.runners[0].pos))
		if w.m.mad_at < 0 and not paid: paid = true; got = k
		if paid: break
	check("  and gets them back", paid and w.m.mad_t > 0.0 and w.m.foul_who < 0, "after %.1f seconds, %.1f left. Closest at the whistle %.1f m" % [got / 60.0, w.m.mad_t, close])
	# --- a referee
	w = game(Vector2(3, 0), Vector2(12, 6), 6); w.m.place_refs(w); var ref: Ref = w.refs[0]; w.runners[0].pos = ref.pos + Vector2(0, -1.7); said = go(w, ref, 30)
	check("a referee goes down", w.refs.any(func(f: Ref) -> bool: return f.down_t > 0.0), str(said))
	check("  the other one blows it right away", w.m.phase == Match.Ph.STOP and w.m.why == "ref_hit" and w.m.caller(w).down_t <= 0.0, w.m.why)
	for k in 200: w.step([SimInput.new()], blank(w))
	check("  five minutes", w.m.pens.size() == 1 and w.m.pens[0].t > 295.0 and w.runners[0].out)
	check("  thrown out, and somebody else sits for them", w.m.gone(0, 0) and w.runners[0].who != 0 and w.m.forfeit() < 0, "who %d" % w.runners[0].who)
	var b2 := StreamPeerBuffer.new(); Pack.put_game(b2, w); var v2 := game(from, Vector2.ZERO); b2.seek(0); Pack.take_game(b2, v2)
	check("  a friend online knows", v2.m.gone(0, 0) and not v2.m.gone(0, 1) and v2.m.ref_hits == w.m.ref_hits and v2.m.line == w.m.line)
	var back := false; var brain2 := Brain.new(main.skills.medium, main.skills.medium, 3)
	for k in 60 * 150:
		var ai := brain2.think(w); w.step([SimInput.new()], ai)
		for p: Runner in w.runners: back = back or p.team == 0 and p.who == 0 and not (p.job == 5 and p.out)
	check("  they never come back", not back and w.m.gone(0, 0) and w.m.half <= 2)
	for n in 2:
		w.m.score = [4, 2] as Array[int]; w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.dead_t = 0.0; w.m.foul_who = -1; w.m.also.clear(); w.m.ps = -1
		w.m.pens.clear(); w.m._fill(w); w.m.hit_ref(w, w.runners[1 + n])
		check("  hit %d" % (n + 2), w.m.ref_hits[0] == n + 2 and (w.m.next == "over") == (n == 1), w.m.next)
		for k in 200: w.step([SimInput.new()], blank(w))
	check("the third one ends it, and they lose though they were ahead", w.m.phase == Match.Ph.OVER and w.m.won_by == 1 and w.m.result() == ([0, 1] as Array[int]) and w.m.score[0] == 4, "%s %s" % [w.m.won_by, w.m.result()])
	w.m.score = [1, 3] as Array[int]; check("  behind already: the score stands", w.m.result() == ([1, 3] as Array[int]))
	# --- a penalty already on the way to the other team
	w = game(from, Vector2(12, 6)); w.last_team = 0; w.m.foul_who = 7; w.m.foul_kind = "tripping"; go(w, w.goalies[1])
	check("with one coming to the other team, both count", w.m.foul_who == 0 and w.m.also.size() == 1 and w.m.also[0].who == 7)
	# --- when it isn't a hit
	w = game(from, Vector2(12, 6), 6, {"hit_others": false}); go(w, w.goalies[1])
	check("switched off: nobody goes down", w.goalies[1].flat_t <= 0.0 and w.m.foul_who < 0)
	w = game(from, Vector2(12, 6), 6, {"contact": "none"}); go(w, w.goalies[1]); check("no hitting means nobody", w.goalies[1].flat_t <= 0.0 and w.m.foul_who < 0)
	w = game(from, Vector2(22.4, 0.6)); w.last_team = 0; go(w, w.goalies[1], 25)
	check("a shot by the net is never a hit", w.goalies[1].flat_t <= 0.0 and w.m.foul_who < 0 and w.runners[0].hit_on == 0)
	w = game(from, Vector2(24.3, 0.1), 6); go(w, w.goalies[1], 12); check("the one with the ball comes first", w.runners[0].hit_on == 0)
	# --- online: it all fits and comes out the same
	w = game(from, Vector2(12, 6), 6); go(w, w.goalies[1], 25); w.refs[1].floor_them(w, Vector2.RIGHT, 5.0)
	var b := StreamPeerBuffer.new(); Pack.put_game(b, w); var v := game(from, Vector2.ZERO); b.seek(0); Pack.take_game(b, v)
	check("sent and read back the same", v.refs[1].pos.distance_to(w.refs[1].pos) < 0.01 and absf(v.refs[1].down_t - w.refs[1].down_t) < 0.01 and absf(v.goalies[1].flat_t - w.goalies[1].flat_t) < 0.01 and v.m.foul_kind == "goalie_hit" and b.get_position() == b.get_size(), "%d bytes" % b.get_size())
	if DisplayServer.get_name() != "headless": await pictures()
	print("HIT OTHERS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))

func blank(w: Sim) -> Array[SimInput]:
	var out: Array[SimInput] = []
	for p: Runner in w.runners: out.append(SimInput.new())
	return out

func snap(nm: String, at: Vector3, from: Vector3) -> void:
	main.set_process(false); main.cam.fov = 45; main.cam.look_at_from_position(at + from, at + Vector3(0, 0.6, 0)); main.menu.visible = false
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/ho_%s.png" % nm); main.set_process(true)

func pictures() -> void:
	main.opt.replay = false; main.opt.scenes = false
	for what: String in ["goalie", "ref"]:
		main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 12); main.brain = Brain.new(main.skills.medium, main.skills.medium, 1)
		main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
		while not main.sim.m.live() or main.sim.m.let_go < 1.0: await physics_frame
		var g: Sim = main.sim; g.ctrl0 = 1; var p := g.runners[1]; var f := g.refs[0]
		g.free_ball(null); g.bpos = Vector3(-14, 0.073, 3); g.bvel = Vector3.ZERO
		p.pos = Vector2(23.9, 0.3) if what == "goalie" else f.pos + Vector2(0.4, -1.7); p.vel = Vector2.ZERO; p.recover_t = 0.0; p.hit_cool = 0.0
		var to: Callable = func() -> Vector2: return g.goalies[1].pos if what == "goalie" else f.pos
		var n := [0]
		main.scripted = func(_g: Sim) -> SimInput:
			var i := SimInput.new(); n[0] += 1; i.aim = ((to.call() as Vector2) - p.pos).normalized(); i.move = i.aim if g.goalies[1].flat_t <= 0.0 and f.down_t <= 0.0 else Vector2.ZERO; i.sprint = true; i.wrist = n[0] % 8 == 4 and ((to.call() as Vector2) - p.pos).length() < 1.9; return i
		for k in 500:
			await physics_frame
			if g.goalies[1].flat_t > 0.0 or f.down_t > 0.0: break
		check("in the real game: %s down" % what, g.goalies[1].flat_t > 0.0 or f.down_t > 0.0)
		for s: Array in [[4, "a"], [12, "b"], [40, "c"], [70, "d"], [30, "e"]]:
			for k in s[0]: await physics_frame
			var c: Vector2 = to.call()
			await snap("%s_%s" % [what, s[1]], Vector3(c.x, 0, c.y), Vector3(-3.4, 1.9, 2.4 if what == "goalie" else -3.0))
