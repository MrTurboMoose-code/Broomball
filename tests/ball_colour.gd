extends SceneTree
## The ball's colour from the settings: on the ice, broken, on the small map, and an unknown one falls back to orange.
## godot --headless --path . -s tests/ball_colour.gd      X="--fixed-fps 60" tests/g.sh ball_colour.gd saves shots/ball_blue.png
var main: Node3D
var bad := 0
func check(what: String, ok: bool) -> void: print("ok    " if ok else "FAIL  ", what); bad += int(not ok)
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	for k in 5: await process_frame
	main.save_settings = false; main.opt.replay = false; main.opt.scenes = false
	var m: StandardMaterial3D = main.ball_mesh.material_override
	check("orange to begin with", main.opt.ball == "orange" and m.albedo_color.r > 0.8)
	main.opt.ball = "blue"; main.paint_ball()
	check("blue on the ice and on the map", m.albedo_color.b > 0.7 and m.albedo_color.r < 0.1 and main.ball_dot.b > 0.9)
	var bits: Color = (main.broken._all.BallHalf_a.get_child(0) as MeshInstance3D).material_override.get_shader_parameter("paint")
	check("and when it breaks", bits.b > 0.7 and main.broken._paint[0][0].albedo_color.b > 0.7)
	main.menu.open("settings")
	for k in 20: await process_frame
	var low := 0.0
	for c: Control in main.menu._col.find_children("*", "Button", true, false): low = maxf(low, c.get_global_rect().end.y)
	check("the settings all fit on the screen", low < root.get_visible_rect().size.y)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw; var a := root.get_texture().get_image(); a.convert(Image.FORMAT_RGB8); a.resize(960, 540)
		main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 8); main.menu.close(); var t := 0
		while (not main.sim.m.live() or main.sim.m.let_go < 0.1) and t < 3000: t += 1; await physics_frame
		main.sim.free_ball(null); main.sim.bpos = Vector3(3, 0.073, 2); main.sim.bvel = Vector3.ZERO; main.sim.dead_t = 9.0; await physics_frame; await physics_frame; await process_frame; main.set_process(false); main.cam.fov = 40; main.cam.look_at_from_position(Vector3(0.5, 1.8, 4.6), Vector3(3, 0.2, 2)); await process_frame
		await RenderingServer.frame_post_draw; var b := root.get_texture().get_image(); b.convert(Image.FORMAT_RGB8); b.resize(960, 540)
		var s := Image.create(1920, 540, false, Image.FORMAT_RGB8); s.blit_rect(a, Rect2i(0, 0, 960, 540), Vector2i.ZERO); s.blit_rect(b, Rect2i(0, 0, 960, 540), Vector2i(960, 0)); s.save_png("res://shots/ball_blue.png")
	print("BALL COLOUR: ", "ALL PASSED" if bad == 0 else "FAILED"); quit(int(bad > 0))
