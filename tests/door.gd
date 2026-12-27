extends SceneTree
## In and out of the penalty box: through the door, sit down, sit still, get up in time, out through the door. Headless: checks. In a window: a strip of pictures.
## godot --headless --fixed-fps 60 --path . -s tests/door.gd -- --no-settings [--scenes]      R=480x300 tests/g.sh door.gd [--scenes] [who=1]  -> shots/door.png, or door_scene.png
var main: Node3D
var bad := 0
var pics: Array[Image] = []
var show := DisplayServer.get_name() != "headless"
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func snap() -> void:
	await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); pics.append(im)
## Whoever it is: the copy in the box, or the one on the ice.
func them(who: int) -> Figure:
	for b: Dictionary in main.benches._box[main.sim.runners[who].team]:
		if b.idx == who and b.hold.visible: return b.fig
	return main.actors[who].fig if main.actors[who].visible else null
func h0(f: Figure) -> Vector3:
	return f.global_transform * f._now[f._id["head"]].origin
func _go() -> void:
	for k in 5: await process_frame
	var args := OS.get_cmdline_user_args(); var scenes := "--scenes" in args; var who := 6
	for a in args: if a.begins_with("who="): who = int(a.substr(4))
	main.save_settings = false; main.opt.scenes = scenes; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	var r: Dictionary = main.rules.duplicate(); r.injuries = false; r.penalty_shots = false; seed(3)
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8)
	var g: Sim = main.sim; var team := who / 5; var side := -1.0 if team == 0 else 1.0; var gate: BoxGate = main.arena.gates[team]
	while not g.m.live() or main.scene: await physics_frame
	for k in 60: await physics_frame
	g.touch(g.runners[who], "broom"); g.events.clear(); g.m.foul(g, g.runners[who], "tripping", g.runners[(who + 5) % 10]); var ev := g.events.duplicate(); g.events.clear(); main.after_step(ev)
	var one: Figure = null; var change := 0.0; var was := Vector3.ZERO; var fast := 0.0; var fast_at := ""; var through := 0; var through_at := ""; var turns := 0; var step := 0.0; var sat := 0; var said := {}; var open_live := 0; var twice := 0; var n := 0; var cut := false; var over := -1; var hidden := 0; var eye := 0
	for k in 2600:
		await process_frame
		if main.scene and not scenes: main.end_scene()
		var slot: Dictionary = main.benches._box[team][1]
		if slot.idx == who and slot.doing == "sit" and slot.t > 2.0 and g.m.pens.size() > 0 and float(g.m.pens[0].t) > 6.0 * g.m.clock_rate: g.m.pens[0].t = 6.0 * g.m.clock_rate      # the rest is only sitting there
		if g.m.live():                                        # nobody scores or stops it meanwhile
			g.bpos = Vector3(side * 5.0, 0.073, -6.0); g.bvel = Vector3.ZERO
			for p: Runner in g.runners: if p.idx != who and not p.out: p.pos = Vector2(-20.0 + p.idx * 4.0, 9.0); p.has_ball = false; p.st = Sim.St.RUN
		var f := them(who); var on_ice: bool = main.actors[who].visible; var now := ("scene " if main.scene else "") + str(slot.doing if slot.idx == who else "ice")
		if slot.idx == who and slot.hold.visible and on_ice and main.scene == null: twice += 1
		if not said.has(now) and f and (main.scene or slot.idx == who or said.size() > 3): said[now] = k; print("      ", k, " ", now, "  ", f.global_position.snappedf(0.01), " door %.1f" % gate.open)
		if over < 0 and said.has("ice") and said.has("wait"): over = k
		if f == null or not (slot.idx == who or on_ice and absf(f.global_position.z) > 11.0 and f.global_position.z < 0.0):
			was = Vector3.ZERO; hidden += int(over > 0 and f == null); continue
		if f != one: change = maxf(change, h0(f).distance_to(was) if was != Vector3.ZERO else 0.0); was = Vector3.ZERO; one = f
		var h: Vector3 = f.global_transform * f._now[f._id["head"]].origin
		if was != Vector3.ZERO:
			var go := (h - was).length()
			if go < 1.0 and go > fast: fast = go; fast_at = "%s frame %d" % [now, k]
			if go >= 1.0 and not now.ends_with("in"): cut = true; print("      jumped at ", k, " ", now, " ", was, h)
			if slot.doing == "sit":
				sat += 1
				if (h.y - was.y) * step < 0.0 and absf(h.y - was.y) > 0.0005: turns += 1
				if h.y != was.y: step = h.y - was.y
		was = h
		for b: String in ["head", "spine_03", "pelvis", "upperarm_l", "upperarm_r", "hand_l", "hand_r", "calf_l", "calf_r", "foot_l", "foot_r"]:
			var at: Vector3 = f.global_transform * f._now[f._id[b]].origin
			if at.z < -12.48 and at.z > -12.64 and (side * at.x < Rink.BOX_GATE.x + 0.02 or side * at.x > Rink.BOX_GATE.y - 0.02 or gate.open < 0.75): through += 1; through_at = "%s x %.2f door %.1f %s" % [b, at.x, gate.open, now]
		n += 1
		if show and (slot.doing != "sit" or slot.idx != who or eye % 9 == 0) and k % (7 if not scenes else 10) == 0 and pics.size() < 48:
			if not scenes: main.set_process(false); main.cam.position = Vector3(side * 0.9, 2.5, -8.9); main.cam.fov = 50.0; main.cam.look_at(Vector3(side * 3.6, 0.8, -12.8)); 
			await snap(); main.set_process(true)
		eye += 1
		if over > 0 and k > over + 90: break
	check("goes in, sits, gets up, waits and comes out", said.has("along") or said.has("scene along"), str(said.keys())); check("  and is out on the ice again", over > 0 and not g.runners[who].out)
	check("never in two places at once", twice == 0, str(twice)); check("no jumping about", not cut and fast < 0.09, "%.1f cm in a frame, %s" % [fast * 100, fast_at])
	check("the one coming out stands where the one inside stood", change < 0.25, "%.0f cm" % (change * 100))
	check("only through the open door", through == 0, "%d  %s" % [through, through_at]); check("sits still", sat > 60 and turns < sat / 20, "%d changes of direction in %d frames" % [turns, sat])
	var shutting := 0.0
	while shutting < 1.0: await process_frame; shutting += root.get_process_delta_time()      # a second, however fast the pictures go
	check("the door shuts behind them", gate.open == 0.0)
	if show and pics.size() > 0:
		var w := pics[0].get_width(); var hh := pics[0].get_height(); var sheet := Image.create(w * 6, hh * ceili(pics.size() / 6.0), false, Image.FORMAT_RGB8)
		for i in pics.size(): sheet.blit_rect(pics[i], Rect2i(0, 0, w, hh), Vector2i(i % 6 * w, i / 6 * hh))
		sheet.save_png("res://shots/door%s.png" % ("_scene" if scenes else ""))
	print("DOOR: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
