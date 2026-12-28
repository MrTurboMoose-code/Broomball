extends SceneTree
## Main Menu on the pause screen asks once more in a game, not in practice (playtest, R44). tests/h.sh leave.gd, or tests/g.sh leave.gd for shots/leave.png
var main: Node3D
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	main.save_settings = false
	for k in 5: await process_frame
	main.begin(main.rules.duplicate(), main.teams[4], main.teams[6], [0], "medium", 5)
	for k in 20: await physics_frame
	var b: Button = main.hud._leave_bt; var t: Dictionary = main.text
	main.hud.toggle_pause(); await process_frame
	b.grab_focus(); b.pressed.emit(); for k in 3: await process_frame
	check("the first press asks", main.mode == "game" and main.hud.pause.visible and b.text == t.leave_sure, b.text)
	check("the words fit on it", b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x < b.size.x - 16.0, "%.0f of %.0f" % [b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x, b.size.x])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/leave.png")
	(main.hud.pause.get_meta("first") as Button).grab_focus(); await process_frame
	check("going to another button takes it back", b.text == t.leave)
	b.grab_focus(); b.pressed.emit(); main.hud.toggle_pause(); main.hud.toggle_pause()
	check("so does going on with the game", b.text == t.leave)
	b.grab_focus(); b.pressed.emit(); b.pressed.emit(); for k in 3: await process_frame
	check("the second press leaves", main.mode == "demo" and main.menu.visible, main.mode)
	main.start_practice(); for k in 5: await physics_frame
	main.hud.toggle_pause(); b.pressed.emit(); for k in 3: await process_frame
	check("practice just leaves", main.mode == "demo", main.mode)
	print("LEAVE: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
