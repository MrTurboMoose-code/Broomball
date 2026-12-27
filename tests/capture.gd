extends SceneTree
## Plays the real game scene with a script and saves pictures to shots/. Needs a window:
## godot --path . --windowed --resolution 1280x720 -s tests/capture.gd -- --no-settings play|pad|keys
var main: Node3D
var k := 0
var mode := "play"
var fails := 0
var saw := {}


func _initialize() -> void:
	mode = OS.get_cmdline_user_args()[-1]
	DirAccess.make_dir_absolute("res://shots")
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	if mode == "game": main.opt.contact = "big"; main.start_game.call_deferred()
	else: main.start_practice.call_deferred()
	physics_frame.connect(_tick)
	if mode == "keys":
		k = 520
	if mode == "play":
		main.scripted = _bot


func snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % nm)


func _bot(g: Sim) -> SimInput:
	var i := SimInput.new()
	if not g.has_ball and g.rpos.x < 14.0 and k < 120:
		i.move = (g.ball2() - g.rpos).limit_length(1.0)
	elif k < 250:
		i.move = Vector2(1, 0.12 * sin(k * 0.05)); i.sprint = k > 160
	elif k < 300:
		i.move = Vector2(0.5, 0.2); i.aim = Vector2(1, 0.9); i.windup = true
	elif k == 300: i.aim = Vector2(1, 0.9); i.release_shot = true
	elif k == 420: g.rpos = Vector2(-6, 0); g.rvel = Vector2.ZERO; g.feed(true)
	elif k > 520 and k < 600: i.move = Vector2(1, 0.4); i.sprint = true; i.dive = k == 575
	return i


func _tick() -> void:
	if mode == "game":
		_game_test()
		return
	if main.mode != "practice": return
	k += 1
	if mode == "play":
		match k:
			30: snap("1_start")
			210: snap("2_sprint")
			296: snap("3_windup")
			304: snap("4_shot")
			314: snap("5_flight")
			470: snap("6_high_ball")
			585: snap("7_dive")
			600: main.hud.panel.visible = true
			606: snap("8_sliders")
			612: main.hud.panel.visible = false; main.hud.toggle_pause(); snap("9_pause")
			620: quit()
	else:
		_input_test()


func pad_btn(b: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b as JoyButton; e.pressed = down
	Input.parse_input_event(e)


func pad_axis(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a as JoyAxis; e.axis_value = v
	Input.parse_input_event(e)


func key(c: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = c as Key; e.keycode = c as Key; e.pressed = down
	Input.parse_input_event(e)


func mouse(b: int, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b as MouseButton; e.pressed = down
	Input.parse_input_event(e)


func check(what: String, ok: bool) -> void:
	if not ok: fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


func give() -> void:
	var g: Sim = main.sim
	g.rpos = Vector2(10, 0); g.rvel = Vector2.ZERO; g.face = 0.0; g.st = 0; g.goalies[0].hold = 0.0; g.dead_t = 0; g.lost_t = 0
	g.bpos = Vector3(10.8, 0.073, 0.3); g.bvel = Vector3.ZERO; g.free_ball(null)
	saw.clear()


func _input_test() -> void:
	var g: Sim = main.sim
	for e in g.events: saw[e.type] = true
	match k:
		5: pad_axis(JOY_AXIS_LEFT_Y, -1.0); pad_btn(JOY_BUTTON_LEFT_SHOULDER, true)
		60: check("pad: stick up + LB sprints up the rink", g.rvel.x > 3.0 and g.stamina < 0.95); pad_axis(JOY_AXIS_LEFT_Y, 0.0); pad_btn(JOY_BUTTON_LEFT_SHOULDER, false)
		100: give()
		115: pad_axis(JOY_AXIS_RIGHT_Y, -1.0)
		125: pad_axis(JOY_AXIS_RIGHT_Y, 0.0); check("pad: right stick forward = wrist shot", saw.has("strike") and g.last_shot_kmh < 70.0)
		150: give()
		160: pad_axis(JOY_AXIS_RIGHT_Y, 1.0)
		200: check("pad: right stick back winds up", g.windup_t > 0.5); pad_axis(JOY_AXIS_RIGHT_Y, -1.0)
		212: pad_axis(JOY_AXIS_RIGHT_Y, 0.0); check("pad: back then forward = full drive", saw.has("strike") and g.last_shot_kmh > 90.0)
		230: give()
		240: pad_axis(JOY_AXIS_RIGHT_Y, 1.0)
		260: pad_axis(JOY_AXIS_RIGHT_Y, 0.0)
		290: check("pad: letting go of a wind-up cancels it", not saw.has("strike") and g.windup_t == 0.0)
		300: give()
		310: pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		325: pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		335: check("pad: RT passes", saw.has("strike"))
		350: give()
		360: pad_btn(JOY_BUTTON_RIGHT_SHOULDER, true)
		380: pad_btn(JOY_BUTTON_RIGHT_SHOULDER, false)
		392: check("pad: RB flips it up", g.bpos.y > 0.7)
		400: give()
		410: pad_btn(JOY_BUTTON_A, true)
		420: pad_btn(JOY_BUTTON_A, false); check("pad: A kicks", saw.has("kick"))
		430: give()
		440: pad_btn(JOY_BUTTON_B, true)
		445: pad_btn(JOY_BUTTON_B, false); check("pad: B dives", g.st == Sim.St.DIVE)
		460:
			if mode == "pad": _finish()
		530: give(); key(KEY_W, true); key(KEY_SHIFT, true)
		590: check("keys: W + Shift sprints", g.rvel.x > 3.0 and g.stamina < 0.95); key(KEY_W, false); key(KEY_SHIFT, false)
		600: give()
		612: mouse(MOUSE_BUTTON_LEFT, true)
		615: mouse(MOUSE_BUTTON_LEFT, false)
		626: check("mouse: click = wrist shot", saw.has("strike") and g.last_shot_kmh < 70.0)
		640: give()
		650: mouse(MOUSE_BUTTON_LEFT, true)
		690: mouse(MOUSE_BUTTON_LEFT, false)
		705: check("mouse: hold and let go = full drive", saw.has("strike") and g.last_shot_kmh > 90.0)
		720: give()
		730: mouse(MOUSE_BUTTON_RIGHT, true)
		745: mouse(MOUSE_BUTTON_RIGHT, false)
		755: check("mouse: right click passes", saw.has("strike"))
		770: give()
		780: key(KEY_SPACE, true)
		795: key(KEY_SPACE, false)
		808: check("keys: Space flips", g.bpos.y > 0.7)
		812: give()
		815: key(KEY_R, true)
		818: key(KEY_R, false); check("keys: R brings a new ball", g.ball2().distance_to(g.rpos) > 3.0 and g.bvel.length() > 4.0)
		825: give(); g.golf_style = false; key(KEY_C, true)
		850: key(KEY_C, false); check("keys: holding C goes down on the knees", g.st == Sim.St.KNEES)
		876: check("keys: letting go of C sweeps it", g.last_touch == "broom" and g.bvel.length() > 12.0)
		900: give(); g.bpos.x = 12.2; key(KEY_F, true)
		903: key(KEY_F, false)
		935: check("keys: F dives and gets the ball", g.dive_hold); mouse(MOUSE_BUTTON_LEFT, true)
		938: mouse(MOUSE_BUTTON_LEFT, false)
		950: check("mouse: click sweeps it away from the ice", not g.dive_hold and g.bvel.length() > 5.0)
		990: key(KEY_G, true)
		993: key(KEY_G, false); check("keys: G picks the golf swing", g.golf_style)
		1000: give(); mouse(MOUSE_BUTTON_LEFT, true)
		1055: mouse(MOUSE_BUTTON_LEFT, false)
		1075: check("mouse: hold and let go = golf swing", saw.has("strike") and g.last_shot_kmh > 85.0)
		1080: saw.who = main.opt.shooter; key(KEY_H, true)
		1083: key(KEY_H, false); check("keys: H changes the shooter", main.opt.shooter != saw.who and g.shooter == main.people[main.opt.shooter])
		1090: key(KEY_TAB, true)
		1093: key(KEY_TAB, false); check("Tab opens the sliders", main.hud.panel.visible)
		1100: key(KEY_ESCAPE, true)
		1103:
			key(KEY_ESCAPE, false); check("Esc pauses", paused)
			_finish()


## The same keys in a full game, where some mean something else without the ball. The computer players are switched off.
func _game_test() -> void:
	if main.mode != "game": return
	k += 1
	var g: Sim = main.sim
	var p: Runner = g.runners[g.ctrl0]
	for e in g.events: saw[e.type] = e.who
	match k:
		5:
			main.brain = Idle.new({}, {})
			key(KEY_W, true)
		12: key(KEY_W, false); check("game: players can't move off before the face-off", p.vel.length() < 0.5)
		14: check("game: the camera is right in on the face-off", main.cam.position.distance_to(Vector3(0, 0.5, 0)) < 8.5)
		20: main._goal_who = -1; g.m.phase = Match.Ph.PLAY; g.m.drawn = true; g.m.since_drop = 5.0; _spread(g); g.set_ctrl(0, 4); g.bpos = Vector3(-4, 0.073, 0); g.runners[2].pos = Vector2(-5.5, 1); g.runners[0].pos = Vector2(-15, 0)
		25: mouse(MOUSE_BUTTON_RIGHT, true)
		30: mouse(MOUSE_BUTTON_RIGHT, false)
		36: check("game: right click without the ball changes player", g.ctrl0 == 2)
		40: g.runners[0].pos = Vector2(-6, 0); g.runners[0].face = 0.0; g.bpos = Vector3(-5.2, 0.073, 0); g.runners[0]._gain(g, "broom"); saw.clear()
		44: check("game: a teammate getting the ball becomes yours", g.ctrl0 == 0)
		45: mouse(MOUSE_BUTTON_RIGHT, true)
		52: mouse(MOUSE_BUTTON_RIGHT, false)
		64: check("game: right click with the ball passes", saw.get("strike", -1) == 0)
		80: _spread(g); g.free_ball(null); g.set_ctrl(0, 0); g.runners[0].pos = Vector2(-6, 0); g.runners[0].face = 0.0; g.runners[0].lost_t = 0.0; g.runners[5].pos = Vector2(-4.1, 0); g.runners[5].face = PI; g.bpos = Vector3(-4.9, 0.073, 0.1); g.bvel = Vector3.ZERO; g.runners[5]._gain(g, "broom"); saw.clear()
		82: key(KEY_SPACE, true)
		86: key(KEY_SPACE, false)
		96: check("game: Space without the ball pokes it away", saw.get("poked", -1) == 0)
		110: _spread(g); g.free_ball(null); g.set_ctrl(0, 0); g.runners[0].pos = Vector2(-6, 0); g.runners[0].vel = Vector2(5, 0); g.runners[0].lost_t = 0.0; g.runners[5].pos = Vector2(-4, 0); g.runners[5].lost_t = 0.0; g.bpos = Vector3(-4, 0.073, 0.9); g.bvel = Vector3.ZERO; g.runners[5]._gain(g, "broom"); saw.clear(); key(KEY_W, true)
		111: mouse(MOUSE_BUTTON_LEFT, true)
		114: mouse(MOUSE_BUTTON_LEFT, false)
		140: key(KEY_W, false); check("game: left click at the ball carrier hits them", saw.get("hit", -1) == 0)
		150: key(KEY_ESCAPE, true)
		153: key(KEY_ESCAPE, false); check("game: Esc pauses", paused); main.hud.toggle_pause()
		158: check("game: the camera has backed off and follows play", main._back.length() > 13.0 and Vector2(main._look.x, main._look.z).distance_to(g.runners[g.ctrl0].pos) < 11.0)
		160: main.show_menu(); check("game: back to the menu", main.menu.visible and main.mode == "demo"); _finish()


func _spread(g: Sim) -> void:
	for p: Runner in g.runners: p.pos = Vector2(-p.att * (14.0 + p.idx % 5 * 2.0), -8.0 + p.idx % 5 * 4.0); p.vel = Vector2.ZERO


class Idle extends Brain:
	func think(w: Sim) -> Array[SimInput]:
		var a: Array[SimInput] = []
		for p in w.runners: a.append(SimInput.new())
		return a


func _finish() -> void:
	print("INPUT ", mode, ": ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
