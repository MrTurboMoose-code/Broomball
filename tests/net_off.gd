extends SceneTree
## Somebody goes into the net and it comes off its pegs, and the call for a ball over the boards (playtest, R46). Needs a window: R=1280x720 T=60 tests/g.sh net_off.gd -> shots/net_off.png
var main: Node3D
var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
var n := 0
func _initialize() -> void: _go.call_deferred()
func snap() -> void:
	await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360)); n += 1
func _go() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); main.save_settings = false; main.opt.scenes = false; main.opt.auto = false; main.opt.replay = false; seed(5)
	for k in 5: await process_frame
	main.set_quality("high"); var r: Dictionary = main.rules.duplicate(); r.injuries = false; r.fights = false; r.net_off_chance = 99.0; main.begin(r, main.teams[1], main.teams[2], [0], "medium", 11); main.menu.close()
	var g: Sim = main.sim
	while not g.m.live(): await physics_frame
	for k in 50: await physics_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 45.0; cam.look_at_from_position(Vector3(22.5, 2.6, 5.0), Vector3(27.2, 0.6, 0.0)); cam.current = true; main.hud.visible = false
	var q: Runner = g.runners[6]; g.free_ball(null); g.bpos = Vector3(23, 0.08, -4); g.bvel = Vector3.ZERO; q.pos = Vector2(25.9, 2.7); q.knock(g, true, Vector2(4.0, -6.5), 1.4, Runner.Fell.HIT)
	for a in main.actors.size(): main.actors[a].was_pos = g.runners[a].pos
	for k in 6:
		for j in ([2, 8, 8, 14, 30, 30] as Array)[k]: await physics_frame
		await snap()
	print("net_off %s  slid %.2f %.2f turned %.2f  why %s" % [g.m.net_off, g.m.net_x, g.m.net_y, g.m.net_turn, g.m.why])
	while not g.m.live(): await physics_frame
	for k in 60: await physics_frame
	main.hud.visible = true; cam.current = false; main.cam.current = true; main.opt.scenes = true
	g.free_ball(null); g.bpos = Vector3(-15, 0.3, -5); g.touch(g.runners[1], "broom"); g.sent(g.runners[1]); g.bvel = Vector3(-3, 9.5, -14)
	while g.m.phase == Match.Ph.PLAY: await physics_frame
	for k in 3:
		for j in 45: await physics_frame
		await snap()
	print("why ", g.m.why, " scene ", main.scene != null)
	root.get_texture().get_image().get_region(Rect2i(600, 120, 400, 460)).save_png("res://shots/delay_sign.png"); sheet.save_png("res://shots/net_off.png"); quit()
