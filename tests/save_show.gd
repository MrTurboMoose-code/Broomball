extends SceneTree
## A save, the next whistle, and the replay of it. With a window: a sheet of pictures (tests/g.sh save_show.gd set=0), shots/save_<set>.png. Without: checks.
## godot --headless --fixed-fps 60 --path . -s tests/save_show.gd -- --no-settings [set=0|1|2]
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


## A shot from close in at whoever's in net. True if it was saved.
func shoot(side: int, n: int) -> bool:
	var g: Sim = main.sim; var s: float = g.m.att[side]; var p: Runner = g.runners[2 + side * 5]
	g.free_ball(null); g.m.offs[side] = false; g.m.foul_who = -1; g.shot_live = false; main._foul = {}
	for q: Runner in g.runners:
		q.crease_early = false
		if absf(q.pos.x - s * 22.0) < 7.0: q.pos = Vector2(s * -4.0, q.idx - 5.0)
	p.pos = Vector2(s * 15.5, 0.0); p.vel = Vector2.ZERO
	g.bpos = Vector3(s * 16.5, 0.3, 0.5); g.touch(p, "broom"); g.last_touch = "wrist"
	p.lost_t = 1.0; g.shot_away(p)
	g.bvel = (Vector3(s * 26.0, 0.5, 0.80 if n % 2 == 0 else -0.80) - g.bpos).normalized() * 19.0
	for t in 70:
		await physics_frame
		if g.events.any(func(e: Dictionary) -> bool: return e.type == "big_save"): return true
		if g.m.phase != Match.Ph.PLAY: return false
	return false


func ready_to_play() -> void:
	while not main.sim.m.live() or main._replay >= 0.0: await physics_frame


func _go() -> void:
	var which := 0
	for a in OS.get_cmdline_user_args(): if a.begins_with("set="): which = int(a.substr(4))
	main.save_settings = false; main.opt.replay = true; seed(7)
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	main.begin(main.rules.duplicate(), main.teams[5], main.teams[6], [0], "medium", 11)
	var g: Sim = main.sim
	await ready_to_play()
	for k in 60: await physics_frame
	await ready_to_play()
	var got := false; var tries := 0
	while not got and tries < 12:
		tries += 1; await ready_to_play(); got = await shoot(which % 2, tries)
	check("a shot from close in gets saved", got, "after %d tries" % tries)
	for k in 64: await physics_frame
	check("nothing stops play for it", main._replay < 0.0)
	check("it's on its own tape", main._save.size() > 0 and main._save.tape.size() > 60)
	var s: float = main._save.get("side", 1.0)
	if g.m.phase == Match.Ph.PLAY: g.m.foul_who = -1; main._foul = {}; g.m._whistle(g, "out", Vector2(0, 5))
	var t := 0
	while main._replay < 0.0 and t < 200: t += 1; await physics_frame
	check("the whistle brings the replay", main._replay >= 0.0 and main._replay_cam == 8, "%d ticks later, camera %d" % [t, main._replay_cam])
	if main._replay < 0.0: print("SAVE SHOW: FAILED"); quit(1); return
	main._save_way = which; main._angles = [main.goals.save_replay.angles[which]]; main._angle = -1; main._next_angle()
	var at: Vector3 = main._tape[main._mark].b
	check("the save is where the replay thinks it is", at.x * s > 24.0 and absf(at.z) < 2.5 and main.keepers[main._save_keeper].fig.position.x * s > 20.0, "ball at %.1f, %.1f" % [at.x, at.z])
	var frames := 0; var saw := 0
	while main._replay >= 0.0 and frames < 900:
		frames += 1; await process_frame
		if main._replay < 0.0: break
		if main.cam.is_position_in_frustum(main.keepers[main._save_keeper].fig.position + Vector3(0, 0.6, 0)): saw += 1
		if frames % 22 == 8 and pics.size() < 9: await snap()
	check("it's short", frames > 120 and (frames < 290 or not pics.is_empty()), "%.1f seconds" % (frames / 60.0))
	check("the goalie is in the picture", saw > frames * 0.95, "%d of %d" % [saw, frames])
	t = 0
	while not g.m.phase in [Match.Ph.DRAW, Match.Ph.PLAY] and t < 300: t += 1; await physics_frame
	check("and play goes on, with nothing left over", t < 300 and main._save.is_empty())
	# switched off: no replay
	main.opt.save_replay = false; got = false; tries = 0
	while not got and tries < 12:
		tries += 1; await ready_to_play(); got = await shoot(0, tries)
	for k in 64: await physics_frame
	if g.m.phase == Match.Ph.PLAY: main._foul = {}; g.m.foul_who = -1; g.m._whistle(g, "out", Vector2(0, 5))
	t = 0; var any := false
	while g.m.phase == Match.Ph.STOP and t < 300: t += 1; any = any or main._replay >= 0.0; await physics_frame
	check("switched off in the settings, there's none", got and not any)
	if not pics.is_empty():
		var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
		for n in pics.size(): sheet.blit_rect(pics[n], Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360))
		sheet.save_png("res://shots/save_%d.png" % which)
	print("SAVE SHOW: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
