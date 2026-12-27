extends SceneTree
## Takes a face-off in the real game with the real keys and mouse, or the touch buttons with --phone.
## godot --headless --fixed-fps 60 --path . -s tests/draw_keys.gd -- --no-settings [--phone]      In a window (tests/g.sh) it saves pictures to shots/fo_*.png
var main: Node3D
var k := 0
var t := 0
var dropped := false
var phone := false
var bad := 0


func _initialize() -> void:
	phone = "--phone" in OS.get_cmdline_user_args()
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main.start_game.call_deferred()
	physics_frame.connect(_tick)


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


## Hold back, or press pass: whatever this device has for it.
func back(on: bool) -> void:
	if phone:
		var top: Touch = main.hud.touch
		top.on = true
		return                                      # nothing held is back as well
	var e := InputEventKey.new(); e.keycode = KEY_S; e.physical_keycode = KEY_S; e.pressed = on
	Input.parse_input_event(e)


func pass_button(on: bool) -> void:
	if phone:
		var e := InputEventScreenTouch.new(); e.index = 1; e.pressed = on; e.position = main.hud.touch._spots["shoot" if "--button" in OS.get_cmdline_user_args() else "pass"][0]
		main.hud.touch._input(e)
		return
	var m := InputEventMouseButton.new(); m.button_index = MOUSE_BUTTON_RIGHT; m.pressed = on; m.position = Vector2(900, 300)      # up the ice: the mouse mustn't matter
	Input.parse_input_event(m)


func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/fo_%s_%s.png" % ["phone" if phone else "pc", nm])


func _tick() -> void:
	k += 1
	if k > 3000:
		check("there is a face-off", false); quit(1); return
	if main.mode != "game" or main.sim == null or main.scene:
		return
	var g: Sim = main.sim
	if g.m.phase == Match.Ph.DRAW and not dropped:
		if t == 10: back(true)
		if t == 45:
			g.m.quick = [0.5, 0.5]
			check("no button touched: not too early", g.m.early[0] == 0.0 and g.m.early[1] == 0.0)
			var to: int = main._pass_to[main.me]
			check("the green ring is under a defender", to >= 0 and g.runners[to].job in [3, 4])
			check("the sign says wait", main.draw_state(main.my_ctrl()) == "wait" and main.draw_ring.visible)
			if phone: check("one button, not three", ["shoot", "pass", "flip"].filter(func(b: String) -> bool: return main.hud.touch._shown(b)) == ["shoot"])
			snap("1wait")
		t += 1
	if g.m.phase == Match.Ph.PLAY and not dropped:
		dropped = true
		t = 0
	if not dropped:
		return
	t += 1
	match t:
		3: snap("2now")
		14:
			check("the sign says now", main.draw_state(main.my_ctrl()) == "now")
			pass_button(true)
		20: check("it counts when the button goes down", g.m.drawn and g.last_team == g.human_team[0])
		30:
			check("and then it's gone", main.draw_state(main.my_ctrl()) == "" and not main.draw_ring.visible)
			snap("3sent")
		40: pass_button(false)
		90:
			var ours: bool = g.carrier >= 0 and g.runners[g.carrier].team == g.human_team[0]
			check("a defender of ours has it, and it's you", ours and g.runners[g.carrier].job in [3, 4] and g.ctrl0 == g.carrier, "carrier %d, you %d" % [g.carrier, g.ctrl0])
			snap("4got")
		100:
			print("DRAW KEYS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
			quit(int(bad > 0))
