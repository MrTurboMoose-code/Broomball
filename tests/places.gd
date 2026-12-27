extends SceneTree
## The rinks, from the game's own camera and from a few places round the ice: tests/g.sh places.gd place=old ice=snowy [q=low] [--phone]. Saves shots/place_<place>_<ice>.png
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
	main.opt.place = arg("place", "old"); main.opt.ice = arg("ice", "cold"); main.set_quality(arg("q", "high")); main.start_game(); main.menu.close()
	print("this game: ", main._event, "  fans: ", main.arena.taken().size())
	var s := Vector2i(960, 540); var sheet := Image.create(s.x * 2, s.y * 3, false, Image.FORMAT_RGB8)
	for k in 420: await physics_frame
	var eyes := [null, [Vector3(2, 3.6, 11.0), Vector3(-3, 1.0, -4)], [Vector3(-25, 5.5, -9), Vector3(6, 0.5, 5)], [Vector3(10, 1.7, 0), Vector3(-30, 2.2, 2)], [Vector3(-14, 2.0, -7), Vector3(-22, 1.6, -14)], [main._under_roof(Vector3(6, 8.6, 18.5)), Vector3(2, 0, 0)]]
	for k in eyes.size():
		if k == 1: main.set_process(false); main.set_physics_process(false); main.hud.visible = false
		if eyes[k]: main.cam.fov = 58.0; main.cam.position = eyes[k][0]; main.cam.look_at(eyes[k][1])
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(s.x, s.y, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(Vector2i.ZERO, s), Vector2i(k % 2 * s.x, k / 2 * s.y))
	sheet.save_png("res://shots/place_%s_%s.png" % [main.opt.place, main.opt.ice]); quit()
