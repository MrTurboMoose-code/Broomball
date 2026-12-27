extends SceneTree
## Jerseys up close in the creator, from several sides. X="--rendering-method gl_compatibility" tests/g.sh arms_gl.gd
func _initialize() -> void:
	var main: Node3D = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	await process_frame
	var how := RenderingServer.get_current_rendering_method()
	var o := Image.create_empty(1600, 1000, false, Image.FORMAT_RGB8)
	var n := 0
	for who: int in [0, 1]:
		var p: Dictionary = main.teams[0].players[who].duplicate(true)
		p.shoots = "L" if who else "R"
		main.menu.maker.player = p; main.menu.maker.roster = -1; main.menu.maker.tab = "who"; main.menu.open("player")
		for spin: float in [0.0, 1.5, 3.1, 4.6]:
			main.menu._duel._spin = spin
			await create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGB8)
			var w := int(i.get_height() * 0.62)
			var c := i.get_region(Rect2i(int(i.get_width() * 0.765) - w / 2, int(i.get_height() * 0.12), w, int(i.get_height() * 0.775)))
			c.resize(400, 500)
			o.blit_rect(c, Rect2i(0, 0, 400, 500), Vector2i(n % 4 * 400, n / 4 * 500)); n += 1
	o.save_png("res://shots/arms_%s.png" % how)
	quit()
