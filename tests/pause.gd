extends SceneTree
## The pause screen fits, with every button on it, whatever is being used to play. tests/g.sh pause.gd (or --headless)
var main: Node3D
var fails := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func fits(what: String) -> void:
	for k in 4: await process_frame
	var page: Rect2 = main.hud.pause.get_global_rect().grow(-8); var n := 0
	for c: Control in main.hud.pause.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and c.is_visible_in_tree():
			n += 1
			if not page.encloses(c.get_global_rect()): fails += 1; print("FAIL  %s: off the screen: %s" % [what, c.text])
	for pic: Node in main.hud.pause.find_children("*", "ControlsPicture", true, false):
		n += pic.boxes.size()
		for k in pic.boxes.size():                                # its words are on the page, and none over another
			var r: Rect2 = pic.boxes[k]
			if not page.encloses(Rect2(pic.global_position + r.position, r.size)) or not Rect2(Vector2.ZERO, pic.size).encloses(r): fails += 1; print("FAIL  %s: a word is off the picture: %s" % [what, r])
			for j in k:
				if r.grow(-1).intersects(pic.boxes[j]): fails += 1; print("FAIL  %s: words over each other: %s %s" % [what, r, pic.boxes[j]])
	if n < 20: fails += 1; print("FAIL  %s: only %d things on the page" % [what, n])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/pause_%s.png" % what)
func hold(what: Array, down: bool) -> void:
	var e: InputEvent
	if what[1] == 0:
		e = InputEventMouseButton.new(); e.button_index = what[0]; e.position = Vector2(500, 300)
	else:
		e = InputEventKey.new(); e.physical_keycode = what[1]; e.keycode = what[1]
	e.pressed = down
	Input.parse_input_event(e)
## Start or Esc to pause; once it's paused something harmless.
func press(pad: bool) -> void:
	for down: bool in [true, false]:
		var e: InputEvent
		if pad: e = InputEventJoypadButton.new(); e.button_index = JOY_BUTTON_LEFT_STICK if main.hud.pause.visible else JOY_BUTTON_START
		else: e = InputEventKey.new(); e.physical_keycode = KEY_K if main.hud.pause.visible else KEY_ESCAPE
		e.pressed = down
		Input.parse_input_event(e)
		for k in 2: await process_frame
func _go() -> void:
	main.save_settings = false
	for k in 5: await process_frame
	for mode: String in ["game", "practice"]:
		if mode == "game": main.begin(main.rules.duplicate(), main.teams[4], main.teams[6], [0], "medium", 5)
		else: main.start_practice()
		for k in 20: await physics_frame
		for pad: bool in [false, true]:
			main.controls.using_pad = pad; main.pad_last = pad
			main.hud.toggle_pause(); await fits("%s_%s" % [mode, "pad" if pad else "keys"]); main.hud.toggle_pause()
	for pad: bool in [true, false]:                                    # playing with one, pausing with the other: the picture is for the one they paused with
		main.pad_last = not pad; main.hud.show_controls(not pad)
		for k in 2:                                                     # and then something on the other one while it's paused
			var it := pad == (k == 0); await press(it)
			for j in 4: await process_frame
			var ok: bool = main.hud.pause.visible and main.hud._how_for == ("controls_pad" if it else "controls_keys"); fails += int(not ok)
			print("%s  %s with the %s: its picture" % ["ok  " if ok else "FAIL", "pausing" if k == 0 else "then a press", "gamepad" if it else "keyboard"])
		main.hud.toggle_pause()
	main.start_game()
	for k in 20: await physics_frame
	for easy: bool in [false, true]:                                    # a phone's
		main.opt.easy = easy; main.hud.touch.on = true; main.controls.using_pad = false; main.pad_last = false; main.hud.show_controls(false)
		main.hud.toggle_pause(); await fits("phone_%s" % ("simple" if easy else "all")); main.hud.toggle_pause()
	main.opt.easy = false; main.hud.touch.on = false
	# a shot, pass or flip that was being held when the game stopped doesn't go by itself afterwards
	main.controls.using_pad = false
	for held: Array in [[MOUSE_BUTTON_LEFT, 0], [MOUSE_BUTTON_RIGHT, 0], [0, KEY_SPACE]]:
		for stop: bool in [true, false]:
			hold(held, true)
			for k in 30: await physics_frame
			if stop: main.hud.toggle_pause()
			for k in 5: await process_frame
			var c: Controls = main.controls
			hold(held, false)
			for k in 3: await process_frame
			if stop: main.hud.toggle_pause()
			else: c._prev = {}                                       # (the game has read it by now)
			var went := c._lmb > 0.0 or float(c._hold.get("pass", 0.0)) > 0.0 or float(c._hold.get("flip", 0.0)) > 0.0
			if stop and went: fails += 1; print("FAIL  still held after the pause: ", held)
			for k in 10: await physics_frame
	print("PAUSE: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails); quit(int(fails > 0))
