extends SceneTree
## Jerseys on a slim, an average, a big and a very big player: from behind, half round, from the side and in front. Standing on top, bent over the ball below.
## tests/g.sh jersey.gd [name=x]      Saves shots/jersey_<name>.png
const STILL := {"vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(5, 1.0, 0)}
const SIZES := [[182, 66], [180, 84], [180, 104], [183, 122]]
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var main: Node3D = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	for k in 5: await process_frame
	main.menu.close(); main.set_process(false); main.set_physics_process(false); main.hud.visible = false; main.officials.visible = false; main.ball.visible = false
	for a: Actor in main.actors + main.keepers: a.visible = false
	var nm := "now"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("name="): nm = a.substr(5)
	var figs: Array[Figure] = []
	for k in 4:
		var t: Dictionary = main.teams[[2, 5, 0, 1][k]]; var p: Dictionary = (t.players[k + 1] as Dictionary).duplicate(true)
		p.height = SIZES[k][0]; p.weight = SIZES[k][1]; p.body = "m"; p.shoots = "R"
		var f := Figure.new(); f.wear(t, p, [Color(t.shirt as String), Color(t.trim as String)]); main.add_child(f); figs.append(f)
	var s := 400; var sheet := Image.create_empty(s * 8, s * 4, false, Image.FORMAT_RGB8)
	for row in 4:
		for k in 4: figs[k].visible = k == row
		for bent in 2:
			var d := STILL.duplicate(); d.pos = Vector2(-6, 2); d.face = 0.0
			if bent: d.ball = Vector3(1.0, 0.073, 0.5); d.has = true; d.look = d.ball; d.vel = Vector2(1.0, 0)
			for n in 50: figs[row].pose(d, 1.0 / 60.0)
			for v in 4:
				var way := Vector3(-1, 0, 0).rotated(Vector3.UP, [0.0, 0.8, 1.57, 2.9][v])
				var at := Vector3(-6, 1.0, 2); main.cam.fov = 30; main.cam.look_at_from_position(at + way * 2.7 + Vector3(0, 0.35, 0), at)
				await process_frame; await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var h := im.get_height()
				im = im.get_region(Rect2i((im.get_width() - h) / 2, 0, h, h)); im.resize(s, s, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, s, s), Vector2i((bent * 4 + v) * s, row * s))
	sheet.save_png("res://shots/jersey_%s.png" % nm); quit()
