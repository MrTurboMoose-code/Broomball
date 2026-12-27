extends SceneTree
## Film strips from above of a real game: somebody steps up at the red line, and somebody joins the attack. tests/g.sh holding_film.gd what=step|join [seed=5] [skill=hard]. Saves shots/hold_<what>.png
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d
func _go() -> void:
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; seed(int(arg("seed", "5"))); var what := arg("what", "step")
	for k in 5: await process_frame
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], arg("skill", "hard"), int(arg("seed", "5"))); main.brain.everyone = true
	main.scripted = func(g: Sim) -> SimInput: return main.brain.out[g.ctrl0].copy() if main.brain.out.size() > g.ctrl0 and g.ctrl0 >= 0 else SimInput.new()
	main.menu.close(); var t := -1
	for k in 60 * 40:                                         # wait for one
		await physics_frame
		for side in 2:
			if (main.brain._step if what == "step" else main.brain._join).size() == 2 and (main.brain._step[side].who if what == "step" else main.brain._join[side]) >= 0 and main.sim.m.live(): t = side
		if t >= 0: break
	if t < 0: print("nobody did in 40 seconds, try another seed"); quit(1); return
	var who: int = main.brain._step[t].who if what == "step" else main.brain._join[t]; var a: float = main.sim.m.att[t]
	print("%s: number %d of team %d, attacking %s" % [what, who, t, "right" if a > 0 else "left"])
	var s := Vector2i(800, 450); var sheet := Image.create(s.x * 2, s.y * 3, false, Image.FORMAT_RGB8)
	main.set_process_priority(-10); main.hud.visible = false
	for k in 6:
		var eye := Camera3D.new(); root.add_child(eye); eye.fov = 50.0; eye.position = Vector3(a * 9.0, 24.0, 15.0); eye.look_at(Vector3(a * 9.0, 0, 0.5)); eye.make_current()
		for i in 2: await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(s.x, s.y, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(Vector2i.ZERO, s), Vector2i(k % 2 * s.x, k / 2 * s.y))
		print("  %.1f s: he's %.1f m past the line, the ball %.1f" % [k * 0.4, main.sim.runners[who].pos.x * a, main.sim.bpos.x * a]); eye.queue_free()
		for i in (24 if what == "step" else 40): await physics_frame
	DirAccess.make_dir_absolute("res://shots"); sheet.save_png("res://shots/hold_%s.png" % what); quit()
