extends SceneTree
## Is there ice where it shouldn't be? The ice is painted pink and looked at from every replay camera, at both ends. Pictures: shots/ice_out.png
## tests/g.sh ice_out.gd [real]     real = the way it looks in the game, big, one picture each
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var real := "real" in OS.get_cmdline_user_args()
	main.save_settings = false
	main.begin(main.rules.duplicate(), main.teams[5], main.teams[6], [0], "medium", 11)
	for k in 20: await process_frame
	main.set_process(false); main.set_physics_process(false); main.hud.visible = false
	if not real:
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(1, 0, 1)
		for mi: MeshInstance3D in main.arena.find_children("ice", "MeshInstance3D", true, false): mi.material_override = m
	var pics: Array[Image] = []
	for s: float in [1.0, -1.0]:
		for d: float in [1.0, -1.0]:
			for e: Array in [["behind", Vector3(29.6, 1.75, 1.5), Vector3(26.4, 0.75, 0)], ["over", Vector3(28.6, 3.4, 1.4), Vector3(27, 0.5, 9)], ["stands", Vector3(11, 6.4, 11.4), Vector3(28.5, 0.7, -5)], ["chase", Vector3(18, 4.4, 3), Vector3(28.5, 0.5, -6)], ["above", Vector3(24.6, 5, 0.5), Vector3(28.0, 0, 5)], ["side", Vector3(21, 2, 8.5), Vector3(29, 0.5, -4)]]:
				for k in (2 if real else 1):
					main.cam.position = Vector3(e[1].x * s, e[1].y, e[1].z * d) + Vector3(0, 0.01 * k, 0); main.cam.fov = 60.0; main.cam.look_at(Vector3(e[2].x * s, e[2].y, e[2].z * d))
					for w in 3: await process_frame
					await RenderingServer.frame_post_draw
					var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
					if real: im.save_png("res://shots/ice_real_%s_%d_%d_%d.png" % [e[0], int(s), int(d), k])
					im.resize(640, 360, Image.INTERPOLATE_LANCZOS); pics.append(im)
	if not real:
		var sheet := Image.create(1920, 2880, false, Image.FORMAT_RGB8)
		for n in pics.size(): sheet.blit_rect(pics[n], Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360))
		sheet.save_png("res://shots/ice_out.png")
	quit()
