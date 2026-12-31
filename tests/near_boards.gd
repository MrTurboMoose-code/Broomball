extends SceneTree
## Can you see the ball in your own end when it's right by the boards on the camera's side? (playtest, R46)
## R=1280x720 T=60 tests/g.sh near_boards.gd [place=arena] [camera=normal] [quality=high]  -> shots/near_<place>.png, one end on the left, the other on the right. Says how much of the ball shows.
const SPOTS := [Vector2(29.6, 3.0), Vector2(28.6, 8.6), Vector2(23.0, 12.2), Vector2(29.4, -5.0)]
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d
func pic() -> Image:
	await process_frame; await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); return im
func _go() -> void:
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; main.opt.auto = false; seed(5)
	for k in 5: await process_frame
	main.opt.place = arg("place", "arena"); main.opt.ice = "cold"; main.opt.camera = arg("camera", "normal"); main.set_quality(arg("quality", "high")); main.start_game(); main.menu.close()
	for k in 40: await physics_frame
	main.hud.visible = false; main.set_physics_process(false); main.set_process(false); main.arena.set_physics_process(false)
	var s := Vector2i(800, 450); var sheet := Image.create(s.x * 2, s.y * SPOTS.size(), false, Image.FORMAT_RGB8); var w: Sim = main.sim; w.m.phase = Match.Ph.PLAY; w.dead_t = 0.0; main._play_t = 9.0; var least := 1.0
	for e in 2:
		var way := -1.0 if e == 0 else 1.0; var mine: int = main.my_ctrl(); var team: int = w.runners[mine].team
		w.m.att[team] = -way; w.m.att[1 - team] = way; main.flip = -way
		for p: Runner in w.runners: p.att = w.m.att[p.team]; p.pos = Vector2(way * 5.0, p.idx * 2.0 - 9.0)
		for n in SPOTS.size():
			var at := Vector2(SPOTS[n].x * way, SPOTS[n].y); w.bpos = Vector3(at.x, 0.073, at.y); w.bvel = Vector3.ZERO; main._ball_was = w.bpos; w.runners[mine].pos = at - Vector2(way * 1.0, signf(at.y) * 1.6)
			for a: Actor in main.actors: a.was_pos = w.runners[main.actors.find(a)].pos
			main._camera(1.0, true)
			for k in 20: main._process(0.03); main.arena.see_through(w.bpos, main.cam.position, 0.03)
			main._camera(1.0, true)
			var one: Image = await pic(); main.ball.visible = false; main.ball_shadow.visible = false; var two: Image = await pic(); main.ball.visible = true
			var big: float = one.get_size().x / root.get_visible_rect().size.x; var c := Vector2i(main.cam.unproject_position(main.ball.position) * big); var r := maxi(int(big * main.cam.unproject_position(main.ball.position + main.cam.basis.x * 0.088).distance_to(main.cam.unproject_position(main.ball.position))), 2); var all := 0; var seen := 0
			for x in range(-r, r + 1):
				for y in range(-r, r + 1):
					if x * x + y * y <= r * r:
						all += 1; var u := one.get_pixelv((c + Vector2i(x, y)).clamp(Vector2i.ZERO, one.get_size() - Vector2i.ONE)); var v := two.get_pixelv((c + Vector2i(x, y)).clamp(Vector2i.ZERO, one.get_size() - Vector2i.ONE)); seen += int(absf(u.r - v.r) + absf(u.g - v.g) + absf(u.b - v.b) > 0.12)
			print("camera %s, ball on screen %.2f %.2f, boards see-through %.2f, glass %.2f" % [main.cam.position, float(c.x) / one.get_size().x, float(c.y) / one.get_size().y, main.arena._seen, main.arena._seen_pane])
			var share := seen / float(all); least = minf(least, share); print("%s  %.0f%% of the ball shows" % [at, share * 100.0])
			if "one" in OS.get_cmdline_user_args(): one.save_png("res://shots/near_%d%d.png" % [e, n])
			one.resize(s.x, s.y, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(one, Rect2i(Vector2i.ZERO, s), Vector2i(e * s.x, n * s.y))
	sheet.save_png("res://shots/near_%s%s.png" % [arg("place", "arena"), arg("tag", "")]); print("NEAR BOARDS: ", "ALL PASSED" if least > 0.3 else "FAILED, %.0f%%" % (least * 100.0)); quit(int(least <= 0.3))
