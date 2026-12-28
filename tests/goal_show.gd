extends SceneTree
## Everything around a goal: the net and lamp first, then the scorer, then a replay from three angles.
## With a window: a sheet of pictures (tests/g.sh goal_show.gd set=0), shots/goal_<set>.png. Without: checks. "conceded" = the other team scores.
## godot --headless --fixed-fps 60 --path . -s tests/goal_show.gd -- --no-settings [set=0|1|2] [conceded]
var main: Node3D
var bad := 0
var pics: Array[Image] = []
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func snap() -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360, Image.INTERPOLATE_LANCZOS); pics.append(im)
func _go() -> void:
	var which := 0; var conceded := "conceded" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args(): if a.begins_with("set="): which = int(a.substr(4))
	main.save_settings = false; main.opt.replay = true; seed(7)
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	main.begin(main.rules.duplicate(), main.teams[5], main.teams[6], [0], "medium", 11)
	var g: Sim = main.sim; var side := 1 if conceded else 0
	while not g.m.live(): await physics_frame
	for k in 200: await physics_frame                     # so the tape has something on it
	while not g.m.live(): await physics_frame
	var s: float = g.m.att[side]; var p: Runner = g.runners[2 + side * 5]
	p.pos = Vector2(s * 19.5, 2.0); p.vel = Vector2(s * 3.0, 0); g.m.offs[side] = false; g.free_ball(null)
	for q: Runner in g.runners: q.crease_early = false
	for q: Goalie in g.goalies: if q.side == s: q.pos.y = -1.3                # out of the way
	g.touch(p, "broom"); g.shot_by = p.idx; g.last_touch = "wrist"; g.m.foul_who = -1
	g.m._zone = s
	g.bpos = Vector3(s * 22.5, 0.3, 1.6); g.bvel = Vector3(s * 21.0, 2.6, -4.2)
	var t := 0
	while g.m.phase != Match.Ph.STOP and t < 60: t += 1; await physics_frame
	check("it went in", g.m.why == "goal" and g.m.score[side] == 1, g.m.why)
	check("the horn goes, on a player nothing else uses", main.sounds._horn.playing or main.sounds.count.get("horn", 0) == 1)
	var lamp: GoalLamp = main.arena._lamps[int(s > 0.0)]
	check("the lamp behind that net goes, the other doesn't", lamp.state() > 0.0 and main.arena._lamps[int(s < 0.0)].state() == 0.0)
	var most := 0.0; var poke := -9.0; var net: Netting = main.arena._nets[int(s > 0.0)]
	for k in 200:
		most = maxf(most, (net._push * net.swing()).length()); poke = maxf(poke, absf(g.bpos.x) - 27.0 - Rink.net_depth(g.bpos.y))
		if k in [6, 40, 110]: await snap()
		await physics_frame
	check("the netting bulges", most > 0.1 and most < 0.5, "%.2f m" % most); check("and has settled", absf(net.swing()) < 0.01); check("the ball stays inside it", poke < 0.0, "%.2f m" % poke)
	main._skip_party = false
	while main._replay < 0.0 and t < 900: t += 1; await physics_frame
	check("then there's a replay", main._replay >= 0.0)
	main._replay_cam = which; main._angles = main.goals.replays[which]; main._angle = -1; main._next_angle()
	check("the ball goes in when the replay thinks it does", absf(main._tape[main._mark].b.x) > 26.9 and absf(main._tape[main._mark - 4].b.x) < 27.1, "x %.1f" % main._tape[main._mark].b.x)
	var seen := {}; var frames := 0; var lit := false; var bulge := 0.0; var last := -1; var shown := {}; var blind := 0; var odd := 0
	while main._replay >= 0.0 and frames < 1500:
		frames += 1
		await process_frame
		if main._replay < 0.0: break
		var n: int = main._angle; seen[n] = true; var gone: float = main._replay - main._mark
		lit = lit or lamp._light.visible; bulge = maxf(bulge, (net._push * net.swing()).length())
		if gone > -10.0 and not main.cam.is_position_in_frustum(main.ball.position): blind += 1      # before that the test put it somewhere else
		if not main.cam.position.is_finite(): odd += 1
		for mark: float in [-40.0, 2.0, 7.0]:
			if gone >= mark and not shown.has([n, mark]): shown[[n, mark]] = true; await snap()
	check("from three angles", seen.size() == 3, "%d frames, %.1f seconds" % [frames, frames / 60.0])
	check("with the lamp and the netting in it", lit and bulge > 0.1); check("the ball stays in the picture", blind < frames * 0.1 and odd == 0, "%d frames without it" % blind)
	check("the nets are calm again afterwards", not main.arena.held and net.swing() == 0.0 and lamp.state() == 0.0)
	if not pics.is_empty():
		var sheet := Image.create(1920, 360 * ceili(pics.size() / 3.0), false, Image.FORMAT_RGB8)
		for k in pics.size(): sheet.blit_rect(pics[k], Rect2i(0, 0, 640, 360), Vector2i(k % 3 * 640, k / 3 * 360))
		sheet.save_png("res://shots/goal_%d%s.png" % [which, "_conceded" if conceded else ""])
	print("GOAL SHOW: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
