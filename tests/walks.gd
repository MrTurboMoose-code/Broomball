extends SceneTree
## Six people walking off duty, and running, at the same moments: is everybody a bit different, does nothing go through anything?
## tests/g.sh walks.gd     -> shots/walks.png (top two rows walking, bottom two running), shots/walks_box.png (four different walks to the penalty box)
var main: Node3D
const STILL := {"st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(12, 1.4, 0)}


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()


func _snap(wide := 1920, high := 360) -> Image:
	await process_frame; await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	var h := int(im.get_width() * high / float(wide))
	im = im.get_region(Rect2i(0, (im.get_height() - h) / 2, im.get_width(), h)); im.resize(wide, high, Image.INTERPOLATE_LANCZOS)
	return im


func _go() -> void:
	for k in 5: await process_frame
	main.menu.close(); main.set_process(false); main.set_physics_process(false); main.hud.visible = false
	for a: Actor in main.actors + main.keepers: a.visible = false
	main.officials.visible = false; main.ball.visible = false
	var figs: Array[Figure] = []
	for k in 6:
		var t: Dictionary = main.teams[2]; var f := Figure.new(); f.wear(t, t.players[k], [Color(t.shirt as String), Color(t.trim as String)]); main.add_child(f); figs.append(f)
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	for run in 2:
		var v := 5.5 if run else 1.5; var x := -9.0
		for n in 150:
			x += v / 60.0
			for k in 6:
				var d := STILL.duplicate(); d.pos = Vector2(x + k * 1.75, 1.0); d.face = 0.0; d.vel = Vector2(v, 0); d.slack = run == 0; figs[k].pose(d, 1.0 / 60.0)
			await process_frame
			if n in [118, 140]:
				main.cam.fov = 26; main.cam.look_at_from_position(Vector3(x + 4.4, 1.5, 13.5), Vector3(x + 4.4, 1.0, 1.0)); main._look_round()
				sheet.blit_rect(await _snap(), Rect2i(0, 0, 1920, 360), Vector2i(0, (run * 2 + int(n == 140)) * 360))
	sheet.save_png("res://shots/walks.png")
	for f in figs: f.queue_free()
	main.hud.visible = true; main.opt.scenes = true; main.start_game(); main.drop_scene()
	for k in 20: await physics_frame
	var box := Image.create(1920, 1080, false, Image.FORMAT_RGB8); var c := 0
	for who: int in [1, 6, 3, 8]:
		main.open_scene("call", {"kind": "tripping", "who": who, "hurt": -1, "shot": false}); var s: Cutscene = main.scene
		while main.scene and (s.shots[s.shot][0] != "to_box" or s.t < 1.5):
			await process_frame; main._look_round(); s.step(1.0 / 60.0); main.hud.update(main, 1.0 / 60.0)
		box.blit_rect(await _snap(960, 540), Rect2i(0, 0, 960, 540), Vector2i(c % 2 * 960, c / 2 * 540)); c += 1
		main.drop_scene()
	box.save_png("res://shots/walks_box.png"); quit()
