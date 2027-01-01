extends SceneTree
## The hidden test menu: does it open the way it should and nowhere else, does every test in it work, and is everything back to normal afterwards? tests/h.sh lab.gd, or with pictures: tests/g.sh lab.gd
var main: Node3D
var bad := 0
var pics := DisplayServer.get_name() != "headless"
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func ticks(n: int) -> void:
	for k in n: await physics_frame
func snap(what: String) -> void:
	if not pics: return
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/lab_%s%s.png" % ["phone_" if main.phone else "", what])
func tap(times: int) -> void:
	for k in times:
		for down: bool in [true, false]:                # a real click, where the word is
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
			e.position = main.hud._pause_title.get_global_rect().get_center(); e.global_position = e.position; root.push_input(e, true)
func dial(id: String, to: int) -> void:
	for d: Dictionary in main.lab.set_up.dials:
		if d.id == id:
			while int(main.lab.dials[id]) != to: main.lab._turn(d)
func _test_has_me(x: Dictionary) -> bool: return x.has("me")
func _go() -> void:
	var just: PackedStringArray = []
	var only := -1                                        # way=0 or way=1: half of it, so two can run side by side
	for a in OS.get_cmdline_user_args():
		if a.begins_with("way="): only = int(a.get_slice("=", 1))
		if a.begins_with("just="): just = a.get_slice("=", 1).split(",")      # just=draw,falls: in a window it takes as long as it takes
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false
	for k in 5: await process_frame
	var lab: Lab = main.lab; var bt: Button = main.hud._lab_bt
	if main.phone: main.hud.touch.on = true
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 5); await ticks(5)
	main.hud.toggle_pause(); await process_frame; await process_frame; tap(9); check("not in a normal game", not bt.visible and not main.opt.lab); main.hud.toggle_pause()
	main.start_practice(); await ticks(5)
	main.hud.toggle_pause(); await process_frame; await process_frame; check("hidden in practice", not bt.visible); tap(4); check("  four times isn't enough", not bt.visible); tap(1); check("  five is", bt.visible)
	bt.pressed.emit(); check("  and it opens", lab.visible); await snap("menu")
	var page: Rect2 = lab.get_global_rect().grow(-6); var off := ""
	await process_frame
	for c: Control in lab.find_children("*", "Button", true, false):
		if not page.encloses(c.get_global_rect()): off += c.text + ", "
	check("  everything on it fits", off == "", off)
	var step := [Vector2.ZERO, 0, ""]                    # where to, tick, what to press and when
	main.scripted = func(g: Sim) -> SimInput:
		var i := SimInput.new(); step[1] += 1
		if step[2] == "": return i
		var to: Vector2 = step[0] if step[0] != Vector2.ZERO else g.runners[5].pos
		if step[2] == "goalie": to = g.goalies[1].pos
		if step[2] == "ref": to = g.refs[0].pos
		i.move = (to - g.runners[0].pos).normalized(); i.aim = i.move; i.sprint = true
		var near := g.runners[0].pos.distance_to(to)
		if step[2] == "dive": i.dive = near < 2.4
		elif step[2] == "punch": i.wrist = step[1] % 11 == 0
		else: i.wrist = near < 1.9 and step[1] % 8 == 0
		return i
	for way in 2:
		if only >= 0 and way != only: continue
		dial("way", way)
		for x: Dictionary in lab.set_up.tests:
			var id: String = x.id; var said := {}
			if not just.is_empty() and not id in just: continue
			step[1] = 0; step[2] = {"carrier": "dive", "runner": "dive", "fight": "punch", "goalie": "goalie", "ref": "ref", "draw": "", "falls": ""}.get(id, "hit")
			dial("ends", 1); lab.start(id)
			var begun: Sim = main.sim; var again := false; var falls := {}; var most := 0; var seen := true
			var right: bool = main.flip == (1.0 if way == 0 else -1.0)
			await snap("%s_%d" % [id, way])
			for k in 60 * (28 if id == "falls" else 18 if id == "fight" else 11):      # falls: chance decides which, and three kinds have to come by
				await physics_frame
				for e: Dictionary in main.sim.events: said[e.type] = true
				if main.sim.refs.any(func(f: Ref) -> bool: return f.down_t > 0.0): said["ref_down"] = true
				if lab.showing != "": falls[lab.showing] = true
				if main.sim != begun: again = true; break
				most = maxi(most, int(main.sim.m.fight.ko >= 0))
				if k == 40: await snap("%s_%d_b" % [id, way])
				if k == 2 and _test_has_me(x): seen = main.cam.is_position_in_frustum(main.actors[0].fig.global_position + Vector3(0, 1, 0))
				if k == 230 and id == "falls": check("  the name of the fall is on the screen", lab.showing != "" and main.hud._lab_line.text.to_lower() == lab.showing, main.hud._lab_line.text); await snap("falls_%d_c" % way)
			var good: bool = {"fight": most == 1 and again, "goalie": said.has("hit") and again, "ref": said.has("ref_down"), "falls": falls.size() >= 3, "draw": said.has("drop") or main.sim.m.draws > 1}.get(id, said.has("dive") if step[2] == "dive" else said.has("hit") and (said.has("fall") or said.has("stumble")))
			check("%s, attacking %s" % [id, ["right", "left"][way]], good and right and seen and lab.on == id, "%s %s" % [said.keys().slice(0, 9), falls.keys()])
	dial("speed", 2); check("slow motion", is_equal_approx(Engine.time_scale, 0.25))
	main.hud.toggle_pause(); check("pausing a test opens the menu", lab.visible); main.hud.toggle_pause(); check("  and closes it again", not lab.visible and not paused)
	var t := Time.get_ticks_msec(); lab.start("stand"); print("      starting one takes %d ms" % (Time.get_ticks_msec() - t))
	main.show_menu(); check("leaving puts everything back", lab.on == "" and Engine.time_scale == 1.0)
	print("LAB: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
