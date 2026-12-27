extends SceneTree
## The five ways a ball breaks. In a window (tests/g.sh breaks.gd): shots/breaks.png, a row for each, at three moments.
## Headless: never the same way twice running, the pieces stay in the rink, end up lying on the ice, and a replay can put them back.
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	seed(4)
	if DisplayServer.get_name() != "headless": await _pictures(); quit(); return
	var b := Broken.new(); root.add_child(b); await process_frame
	var seen := {}; var same := 0; var was := ""; var out := 0; var high := 0; var odd := 0
	for n in 60:
		b.split(Vector3(randf_range(-28, 28), randf_range(0.1, 1.5), randf_range(-8, 8)), Vector3(randf_range(-30, 30), 2, randf_range(-30, 30)))
		same += int(b.way == was); was = b.way; seen[b.way] = seen.get(b.way, 0) + 1
		var tape := []
		for k in 240: b._process(1.0 / 60.0); tape.append(b.where())
		for t: Transform3D in b.where(): out += int(Rink.edge(Vector2(t.origin.x, t.origin.z)) > 0.05); high += int(t.origin.y > 0.09 or t.origin.y < 0.03)
		b.put(tape[30], tape[31], 0.0); odd += int(not (b.where()[0] as Transform3D).is_equal_approx(tape[30][0]))
	check("all five ways turn up", seen.size() == 5, str(seen)); check("never the same twice running", same == 0)
	check("the pieces stay in the rink", out == 0, str(out)); check("and end up on the ice", high == 0, str(high)); check("a replay can put them back", odd == 0)
	print("BREAKS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
func _pictures() -> void:
	var main: Node3D = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	for k in 5: await process_frame
	main.menu.close(); main.set_process(false); main.set_physics_process(false); main.hud.visible = false; main.officials.visible = false; main.ball.visible = false
	for a: Actor in main.actors + main.keepers: a.visible = false
	var sheet := Image.create(1440, 1500, false, Image.FORMAT_RGB8)
	for w in 5:
		main.broken.split(Vector3(-10, 0.5, 3), Vector3(14, 0, 0), Broken.WAYS[w]); main.broken.set_process(false); var c := 0
		for k in 101:
			main.broken._process(1.0 / 60.0)
			if k in [4, 24, 100]:
				var mid := Vector3.ZERO
				for t: Transform3D in main.broken.where(): mid += t.origin / main.broken.where().size()
				main.cam.fov = 26 if k == 4 else 40; main.cam.look_at_from_position(mid + Vector3(-0.6, 1.3, 2.0), mid); main._look_round()
				await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(533, 300, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(26, 0, 480, 300), Vector2i(c * 480, w * 300)); c += 1
	sheet.save_png("res://shots/breaks.png")
