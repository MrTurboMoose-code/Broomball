extends SceneTree
## Too early on a face-off: the broom pulls at nothing (R44). tests/g.sh draw_pull.gd saves shots/pull.png, eight moments of it from beside the dot.
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	main.save_settings = false; main.opt.scenes = false
	for k in 5: await process_frame
	var press := {"on": false}
	main.scripted = func(_g: Sim) -> SimInput:
		var i := SimInput.new()
		if press.on: i.pass_power = 0.0
		return i
	main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 5)
	for k in 30: await physics_frame
	var g: Sim = main.sim; g.m.drop_t = 3.0; main.hud.visible = false
	var c := Camera3D.new(); c.fov = 38; main.add_child(c); c.look_at_from_position(Vector3(0.2, 1.7, 4.2), Vector3(0, 0.75, 0)); var sheet: Image = null
	for k in 48:
		press.on = k == 2 or k == 9 or k == 15                       # mashing: it still does the whole thing
		await physics_frame; c.make_current(); await process_frame
		if k % 6 == 3:
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im = im.get_region(Rect2i(im.get_width() / 2 - 400, im.get_height() / 2 - 400, 800, 800)); im.resize(480, 480)
			if sheet == null: sheet = Image.create(1920, 960, false, Image.FORMAT_RGB8)
			var n := k / 6; sheet.blit_rect(im, Rect2i(0, 0, 480, 480), Vector2i(n % 4 * 480, n / 4 * 480))
	sheet.save_png("res://shots/pull.png"); print("PULL: saved, early %.2f, drawn %s" % [g.m.early[0], g.m.drawn]); quit()
