extends SceneTree
## A fight with the real keys and mouse, or the touch buttons with --phone. In a window (tests/g.sh) it saves shots/fight_phone.png
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func finger(id: String, on: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = 1; e.pressed = on; e.position = main.hud.touch._spots[id][0]; main.hud.touch._input(e)
func key(k: Key, on: bool) -> void:
	var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = on; Input.parse_input_event(e)
func mouse(b: MouseButton, on: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = on; e.position = Vector2(900, 300); Input.parse_input_event(e)
func _go() -> void:
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; seed(3)
	for k in 5: await process_frame
	var phone := "--phone" in OS.get_cmdline_user_args(); main.start_game(); main.menu.close(); if phone: main.hud.touch.on = true
	while not main.sim.m.live() or main.sim.m.let_go < 1.0: await physics_frame
	var g: Sim = main.sim; g.free_ball(null); g.bpos = Vector3(-20, 0.07, 4); g.bvel = Vector3.ZERO; g.ctrl0 = 1; g.runners[1].pos = Vector2(3, 2); g.runners[6].pos = Vector2(4, 2); g.runners[1].st = Sim.St.RUN; g.runners[6].st = Sim.St.RUN; g.m._anger(g, g.runners[1], 1.0)
	main.brain = null; await physics_frame; await physics_frame
	check("it's on", g.m.fight.on, "%s" % [[g.m.phase, g.m.mad_at, g.m.mad_fight, g.ctrl, g.runners[1].pos, g.runners[6].pos, g.runners[1].st, g.runners[1].has_ball, g.runners[6].has_ball, g.m.r.fights, paused, main.scene, g.tick]])
	while not g.m.fight.ready(g.m.r): await physics_frame
	var me: Fight.Boxer = g.m.fight.sides[0]
	var all: Array = [["punch", Fight.Do.PUNCH, func(on: bool) -> void: finger("shoot", on)], ["duck", Fight.Do.DUCK, func(on: bool) -> void: finger("pass", on)], ["dodge", Fight.Do.DODGE, func(on: bool) -> void: finger("flip", on)]] if phone else [
		["left click", Fight.Do.PUNCH, func(on: bool) -> void: mouse(MOUSE_BUTTON_LEFT, on)], ["right click", Fight.Do.PUNCH, func(on: bool) -> void: mouse(MOUSE_BUTTON_RIGHT, on)], ["space", Fight.Do.PUNCH, func(on: bool) -> void: key(KEY_SPACE, on)],
		["S", Fight.Do.DUCK, func(on: bool) -> void: key(KEY_S, on)], ["F", Fight.Do.DUCK, func(on: bool) -> void: key(KEY_F, on)], ["A", Fight.Do.DODGE, func(on: bool) -> void: key(KEY_A, on)], ["D", Fight.Do.DODGE, func(on: bool) -> void: key(KEY_D, on)]]
	for a: Array in all:
		(a[2] as Callable).call(true); await physics_frame; await physics_frame; await physics_frame
		check(a[0], me.do == a[1], str(me.do)); (a[2] as Callable).call(false)
		for k in 50: await physics_frame
	check("both bars show", main.hud._ring_side._at.size() == 2)
	if phone: check("only those three show", main.hud.touch._spots.keys().filter(func(id: String) -> bool: return main.hud.touch._shown(id)).size() == 4)
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/fight_phone.png")
	print("FIGHT KEYS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
