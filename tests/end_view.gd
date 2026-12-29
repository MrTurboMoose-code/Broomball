extends SceneTree
## What the game's own camera sees with the ball deep in each end of a rink, and whether anything stands between it and the ice.
## R=1280x720 T=110 tests/g.sh end_view.gd place=stclaude [camera=far]. Saves shots/end_<place>_<camera>.png: left the end at -x, right the one at +x
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d
func _go() -> void:
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; seed(5)
	for k in 5: await process_frame
	main.opt.place = arg("place", "stclaude"); main.opt.ice = "cold"; main.opt.camera = arg("camera", "normal"); main.start_game(); main.menu.close()
	for k in 60: await physics_frame
	main.hud.visible = false; main.set_physics_process(false); main.set_process(false)
	var s := Vector2i(800, 450); var spots := [Vector2(20, 0), Vector2(26, 7), Vector2(29, -3)]; var sheet := Image.create(s.x * 2, s.y * (spots.size() + 2), false, Image.FORMAT_RGB8)
	var w: Sim = main.sim; w.m.phase = Match.Ph.PLAY; w.dead_t = 0.0; main._play_t = 9.0
	for e in 2:
		var way := -1.0 if e == 0 else 1.0
		for n in spots.size() + 2:
			var mine: int = main.my_ctrl(); var team: int = w.runners[mine].team
			w.m.att[team] = -way; w.m.att[1 - team] = way; main.flip = -way            # your own end
			for p: Runner in w.runners: p.att = w.m.att[p.team]
			var at := Vector2(spots[mini(n, 2)].x * way, spots[mini(n, 2)].y)
			main._goal_who = -1
			if n > 2:                                                            # a goal in this end, by somebody near the net: in front of it, then behind it
				main.flip = way; main._goal_who = mine; main._goal_x = 27.0 * way; at = Vector2(way * (27.5 if n == 4 else 25.0), 5.0)
				main.actors[mine].fig.position = Vector3(at.x, 0, at.y); w.dead_t = w.m.r.goal_wait - main.goals.net_first - (0.1 if n == 3 else 3.0)
			w.runners[mine].pos = at; w.bpos = Vector3(at.x - way * 0.8, 0.07, at.y)
			main._camera(0.016, true); w.dead_t = 0.0
			for i in 6: await process_frame
			await RenderingServer.frame_post_draw
			var c: Vector3 = main.cam.position; print("end %+d  ball %s  camera %s fov %.0f" % [int(way), at, c.snapped(Vector3.ONE * 0.1), main.cam.fov])
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(s.x, s.y, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(Vector2i.ZERO, s), Vector2i(e * s.x, n * s.y))
	if main.arena.look.has("ends"):                                         # low down never inside a wall behind the net, high up as before
		for x: float in [-38.0, 38.0]: print("low at %.0f: %.1f   high: %.1f" % [x, main._under_roof(Vector3(x, 2.0, 0)).x, main._under_roof(Vector3(x, 9.8, 0)).x])
	sheet.save_png("res://shots/end_%s_%s.png" % [main.opt.place, main.opt.camera]); quit()
