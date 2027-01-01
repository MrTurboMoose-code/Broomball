extends SceneTree
## The start of the game (playtest, R48): it runs to the end by itself and the menu opens, and any press skips it. Pictures: R=1280x720 tests/g.sh intro.gd --intro
var main: Node3D
func _initialize() -> void: main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var bad := 0; var look := DisplayServer.get_name() != "headless"; var at := [0.4, 1.2, 1.9, 2.4, 2.75, 3.0, 3.2, 3.4, 3.6, 3.75, 3.9, 4.3, 5.2, 6.2]; var k := 0; var t := 0.0; var sizes := []; var notes := ""
	if not look: await process_frame
	while main.scene and t < 12.0:
		await process_frame
		if main.scene == null: break
		t = main.scene.all_t
		if main.scene._hit >= 0.0 and main.scene._hit < 0.03: notes += "hit at %.2f s from x %.1f " % [t, main.scene._struck.x]
		if main.scene._slam >= 0.0 and main.scene._slam < 0.03: notes += "title at %.2f s " % t
		if look and k < at.size() and t >= at[k]:
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/intro_%02d.png" % k); k += 1
	var ok: bool = main.menu.visible and main.menu.page == "home" and main.hud.visible and t > 3.0 and t < 9.0; bad += int(not ok)
	print("%s  by itself: over after %.1f s, then the menu. %s" % ["ok  " if ok else "FAIL", t, notes])
	main.open_intro()
	for n in 40: await process_frame
	var e := InputEventKey.new(); e.physical_keycode = KEY_SPACE; e.pressed = true; Input.parse_input_event(e)
	for n in 4: await process_frame
	ok = main.scene == null and main.menu.visible and is_equal_approx(main.ball.scale.x, 1.0); bad += int(not ok); print("%s  a press skips it" % ["ok  " if ok else "FAIL"])
	main.start_practice(); for n in 20: await physics_frame
	ok = main.actors[0].visible and main.cam.near > 0.03; bad += int(not ok); print("%s  and practice is as it was" % ["ok  " if ok else "FAIL"])
	print("INTRO: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
