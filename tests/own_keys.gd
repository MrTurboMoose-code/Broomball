extends SceneTree
## Settings > Controls: your own keys and buttons. R=1280x720 T=100 tests/g.sh own_keys.gd   With a window it saves shots/own_*.png
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func ev(kind: String, code: int, down := true) -> void:
	var e: InputEvent
	match kind:
		"key": e = InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = down
		"mouse": e = InputEventMouseButton.new(); e.button_index = code; e.pressed = down; e.position = Vector2(1270, 5); e.global_position = e.position
		"pad": e = InputEventJoypadButton.new(); e.button_index = code; e.pressed = down
		"axis": e = InputEventJoypadMotion.new(); e.axis = code; e.axis_value = 1.0 if down else 0.0
	Input.parse_input_event(e); await process_frame; await process_frame
func tap(kind: String, code: int) -> void: await ev(kind, code); await ev(kind, code, false)
func bt(n: String) -> Button: return main.menu._col.find_child(n, true, false)
func ask(n: String) -> void: bt(n).grab_focus(); bt(n).pressed.emit(); await process_frame
func reads(kind: String, code: int, look: Callable, has := true) -> bool:
	root.gui_release_focus(); main.menu.set_process_unhandled_input(false)      # only what the game reads, not what the menu makes of it
	var c: Controls = main.controls; c.forget(); c._eaten = {"pass": false, "flip": false, "kick": false}; c._prev.clear(); c.read(0.016, Vector3.ZERO, 1.0, has, true)
	await ev(kind, code); var hit := false
	for k in 3: hit = hit or look.call(c.read(0.016, Vector3.ZERO, 1.0, has, true))
	await ev(kind, code, false); hit = hit or look.call(c.read(0.016, Vector3.ZERO, 1.0, has, true)); main.menu.set_process_unhandled_input(true); return hit
func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for k in 6: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/own_%s.png" % n)
func _go() -> void:
	main.save_settings = false
	for k in 5: await process_frame
	Controls.use({}, false); Controls.use({}, true); var m: Menu = main.menu
	var dive := func(i: SimInput) -> bool: return i.dive
	var pass_ := func(i: SimInput) -> bool: return i.pass_power >= 0.0
	var kick := func(i: SimInput) -> bool: return i.kick
	var shot_ := func(i: SimInput) -> bool: return i.wrist or i.windup or i.release_shot
	var move := func(i: SimInput) -> bool: return i.move.length() > 0.5
	# --- the start
	check("F dives, right click passes, left click shoots, W runs", await reads("key", KEY_F, dive) and await reads("mouse", MOUSE_BUTTON_RIGHT, pass_) and await reads("mouse", MOUSE_BUTTON_LEFT, shot_) and await reads("key", KEY_W, move))
	check("B dives, RT passes", await reads("pad", JOY_BUTTON_B, dive) and await reads("axis", JOY_AXIS_TRIGGER_RIGHT, pass_))
	m.open("settings"); await process_frame; var way: Array = m._col.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == main.text.menu.controls)
	check("Settings has a Controls button", way.size() == 1); way[0].pressed.emit(); await process_frame; check("and it opens the page", m.page == "controls")
	main.menu._pad_shown = false; m._show_keys(); await shot("start")
	# --- keyboard and mouse
	await ask("key_dive"); check("it waits for a press", bt("key_dive").text == main.text.menu.press); await tap("key", KEY_P)
	check("Dive on P", bt("key_dive").text == "P" and await reads("key", KEY_P, dive) and not await reads("key", KEY_F, dive)); await shot("p")
	await ask("key_dive"); await tap("key", KEY_E); check("on a key that's taken: they change places", Controls.keys.dive == KEY_E and Controls.keys.kick == KEY_P and bt("key_kick").text == "P" and await reads("key", KEY_P, kick) and await reads("key", KEY_E, dive))
	await ask("key_flip"); await tap("mouse", MOUSE_BUTTON_MIDDLE); check("Scoop on the middle mouse button", Controls.keys.flip == -MOUSE_BUTTON_MIDDLE and await reads("mouse", MOUSE_BUTTON_MIDDLE, func(i: SimInput) -> bool: return i.flip_power >= 0.0)); await shot("mouse")
	await ask("key_shoot"); await tap("key", KEY_K); check("shooting with a key", await reads("key", KEY_K, shot_) and not await reads("mouse", MOUSE_BUTTON_LEFT, shot_))
	await ask("key_pass"); await tap("mouse", MOUSE_BUTTON_LEFT); check("passing with a left click", Controls.keys["pass"] == -MOUSE_BUTTON_LEFT and m._ask.is_empty() and await reads("mouse", MOUSE_BUTTON_LEFT, pass_))
	var was := Controls.keys.duplicate(); await ask("key_side"); await tap("key", KEY_TAB); await tap("key", KEY_F11); check("Tab and F11 can't be used: still waiting", not m._ask.is_empty() and Controls.keys == was)
	await tap("key", KEY_ESCAPE); check("Esc leaves it as it was, on the same page", m._ask.is_empty() and Controls.keys == was and m.page == "controls" and bt("key_side").text == "Q")
	for w: Array in [["up", KEY_UP], ["left", KEY_LEFT], ["down", KEY_DOWN], ["right", KEY_RIGHT]]: await ask("key_" + w[0]); await tap("key", w[1])
	check("running with the arrows", await reads("key", KEY_UP, move) and not await reads("key", KEY_W, move)); await shot("arrows")
	# --- gamepad
	await ask("pad_dive"); await tap("pad", JOY_BUTTON_DPAD_LEFT); check("Dive on the D-pad", Controls.pads.dive == JOY_BUTTON_DPAD_LEFT and await reads("pad", JOY_BUTTON_DPAD_LEFT, dive) and not await reads("pad", JOY_BUTTON_B, dive))
	await ask("pad_kick"); await tap("axis", JOY_AXIS_TRIGGER_RIGHT); check("Kick on RT, Pass goes to A", Controls.pads["pass"] == JOY_BUTTON_A and await reads("axis", JOY_AXIS_TRIGGER_RIGHT, kick) and await reads("pad", JOY_BUTTON_A, pass_)); await shot("pad")
	Controls.use({}, false); await ask("key_shoot"); await tap("mouse", MOUSE_BUTTON_RIGHT); await ask("key_side"); await tap("key", KEY_R); await ask("key_dive"); await tap("mouse", MOUSE_BUTTON_XBUTTON1); await ask("key_knee"); await tap("key", KEY_H); check("the two mouse buttons swapped still make a picture", m._shown_keys != null); await shot("many")
	await ask("key_flip"); await tap("mouse", MOUSE_BUTTON_MIDDLE); await ask("key_dive"); await tap("key", KEY_E); for w: Array in [["up", KEY_UP], ["left", KEY_LEFT], ["down", KEY_DOWN], ["right", KEY_RIGHT]]: await ask("key_" + w[0]); await tap("key", w[1])
	var pw := Controls.pads.duplicate(); await ask("pad_change"); await tap("axis", JOY_AXIS_LEFT_X); check("a stick doesn't count", not m._ask.is_empty()); await tap("pad", JOY_BUTTON_START); check("Start leaves it as it was", m._ask.is_empty() and Controls.pads == pw)
	# --- kept, the words elsewhere, and back to the start
	var json: Dictionary = JSON.parse_string(JSON.stringify(main.opt)); var k1 := Controls.keys.duplicate(); var p1 := Controls.pads.duplicate(); Controls.use({}, false); Controls.use({}, true); Controls.use(json.own_keys, false); Controls.use(json.own_pad, true)
	check("saved and read back the same", Controls.keys == k1 and Controls.pads == p1)
	Controls.use({"dive": KEY_E}, false); check("a file with one key twice: back to the start", Controls.keys == Controls.KEYS); Controls.use({"dive": "x", "nonsense": 3.0, "kick": KEY_ESCAPE}, false); check("and with nonsense in it", Controls.keys == Controls.KEYS)
	Controls.use(json.own_keys, false); m.close(); main.start_game(); for k in 20: await physics_frame
	main.pad_last = false; main.hud.toggle_pause(); await shot("pause_list"); var all := " ".join(main.hud._how.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)); check("the pause screen shows your own keys", "Up Left Down Right" in all and "Middle click" in all and "Down / E" in all, all.left(200))
	main.hud.toggle_pause(); m.open("controls"); await process_frame; m._reset_keys(); check("Reset puts it all back", Controls.keys == Controls.KEYS and Controls.pads == Controls.PADS and main.opt.own_keys.is_empty() and main.opt.own_pad.is_empty() and bt("key_dive").text == "F")
	main.menu.close(); main.start_game(); main.hud._how_for = ""; main.pad_last = false; main.hud.toggle_pause(); check("and the picture's back", main.hud._how.find_children("*", "ControlsPicture", true, false).size() == 1); main.hud.toggle_pause()
	# --- thousands of different ones: a picture where it fits, a list where it doesn't
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var drawn := [0, 0]; var one := [0, 0]
	var some := [KEY_R, KEY_T, KEY_Z, KEY_ALT, KEY_CAPSLOCK, KEY_P, KEY_1, KEY_ENTER, KEY_B, KEY_H, -MOUSE_BUTTON_MIDDLE, -MOUSE_BUTTON_XBUTTON1, -MOUSE_BUTTON_XBUTTON2]
	for n in 600:
		for pad: bool in [false, true]:
			Controls.use({}, pad); var ids: Array = (Controls.PADS if pad else Controls.KEYS).keys().filter(func(i: String) -> bool: return not i in ["up", "down", "left", "right"]); var times := 1 + n % 4
			for j in times: Controls.bind(ids[rng.randi() % ids.size()], [0, 1, 2, 3, 4, 7, 8, 9, 10, 11, 12, 13, 14, 104, 105][rng.randi() % 15] if pad else some[rng.randi() % some.size()], pad)
			var codes := (Controls.pads if pad else Controls.keys).values(); var twice := codes.any(func(c: int) -> bool: return codes.count(c) > 1)
			if twice: check("one button never does two things", false)
			var pic := ControlsPicture.yours(main.text, pad); drawn[int(pad)] += int(pic != null)
			if times == 1: one[int(pad)] += int(pic != null)
			if pic: pic.free()
	check("mostly a picture", drawn[0] > 300 and drawn[1] > 400, "keyboard %d, gamepad %d of 600; one change: %d and %d of 150" % [drawn[0], drawn[1], one[0], one[1]])
	# --- a gamepad in the menus: the bottom button picks, the right one goes back, and neither does anything in the game after that (playtest, R46)
	Controls.use({}, false); Controls.use({}, true); main.hud.set_pause(false); main.show_menu(); await process_frame
	var on := root.gui_get_focus_owner() as Button; check("something is picked on the first page", on != null and on.is_visible_in_tree())
	var pg: String = m.page; await tap("pad", JOY_BUTTON_A); check("the bottom button opens it", m.page != pg or not m.visible, "%s to %s" % [pg, m.page])
	m.open("settings"); await process_frame; await tap("pad", JOY_BUTTON_B); check("the right one goes back", m.page == "home", m.page)
	m.close(); main.start_game(); for k in 20: await physics_frame
	main.hud.toggle_pause(); await process_frame; (main.hud.pause.get_meta("first") as Button).grab_focus(); await tap("pad", JOY_BUTTON_A); check("Resume on the pause screen", not main.hud.pause.visible)
	main.hud.toggle_pause(); await ev("pad", JOY_BUTTON_B); check("and back closes it too", not main.hud.pause.visible); check("without a dive", not main.controls.read(0.016, Vector3.ZERO, 1.0, false, true).dive); await ev("pad", JOY_BUTTON_B, false)
	print("OWN KEYS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
