extends SceneTree
## The net's shadow while the camera glides along: does it shimmer? tests/g.sh net_shadow.gd     Saves shots/net_shadow.png
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	for k in 8: await process_frame
	main.menu.close(); main.hud.visible = false; main.set_process(false); main.set_physics_process(false); main.set_quality("high"); main.officials.visible = false
	for a: Actor in main.actors + main.keepers: a.visible = false
	var s := Image.create(1800, 600, false, Image.FORMAT_RGB8); var on: Array[float] = []
	for k in 24:
		main.cam.fov = 34; main.cam.look_at_from_position(Vector3(20.0 + k * 0.05, 5.0, 3.0 + k * 0.03), Vector3(27.5, 0.0, 0.0))
		await process_frame; await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		var p: Vector2 = main.cam.unproject_position(Vector3(27.35, 0.0, 1.35)) * Vector2(im.get_size()) / root.get_visible_rect().size
		var z := im.get_region(Rect2i(int(p.x) - 20, int(p.y) - 12, 40, 24)); var sum := 0.0
		for y in 24: for x in 40: sum += z.get_pixel(x, y).v
		on.append(sum / 960.0)
		if k % 12 == 0 or k == 23: var h := im.get_height(); var c := im.get_region(Rect2i((im.get_width() - h) / 2, 0, h, h)); c.resize(600, 600, Image.INTERPOLATE_LANCZOS); s.blit_rect(c, Rect2i(0, 0, 600, 600), Vector2i(mini(k / 12, 2) * 600 if k < 23 else 1200, 0))
	var step := 0.0
	for k in range(1, 24): step = maxf(step, absf(on[k] - on[k - 1]))
	print("brightness beside the net ", on.min(), " to ", on.max(), ", at most ", step, " from one picture to the next"); s.save_png("res://shots/net_shadow.png"); quit()
