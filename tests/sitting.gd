extends SceneTree
## Sitting down in the penalty box, close up from the front and the side (playtest, R35).   tests/g.sh sitting.gd [who=6] -> shots/sitting.png
## Without a window: are the hands on the legs once they sit, and never out in the air on the way?   godot --headless --fixed-fps 60 --path . -s tests/sitting.gd -- --no-settings
var main: Node3D
var bad := 0
var pics: Array[Image] = []
var show := DisplayServer.get_name() != "headless"
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
## How far a hand is from that leg's thigh, from hip to knee.
func off(f: Figure, s: String) -> float:
	var h: Vector3 = f._now[f._id["hand_" + s]] * Vector3(0, 0, 0); var a: Vector3 = f._now[f._id["thigh_" + s]].origin; var b: Vector3 = f._now[f._id["calf_" + s]].origin
	return h.distance_to(Geometry3D.get_closest_point_to_segment(h, a, b))
func snap(b: Dictionary, side: bool) -> void:
	var at := Vector3(b.pos.x, 0.80, b.pos.y); main.cam.fov = 40.0; main.cam.position = at + (Vector3(1.9, 0.35, 0.75) if side else Vector3(0.25, 0.75, 1.9)); main.cam.look_at(at)
	await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360, Image.INTERPOLATE_LANCZOS); pics.append(im)
func _go() -> void:
	var who := 6; for a in OS.get_cmdline_user_args(): if a.begins_with("who="): who = int(a.substr(4))
	for k in 5: await process_frame
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new(); seed(3)
	var r: Dictionary = main.rules.duplicate(); r.penalty_shots = false; r.injuries = false
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8); var g: Sim = main.sim
	while not g.m.live() or main.scene: await physics_frame
	main.set_process(false); main.set_physics_process(false); main.hud.visible = false; main.arena.visible = false; g.m.phase = Match.Ph.STOP
	if show: main.cam.environment = Environment.new(); main.cam.environment.background_mode = Environment.BG_COLOR; main.cam.environment.background_color = Color(0.55, 0.6, 0.65); main.cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; main.cam.environment.ambient_light_color = Color.WHITE; main.cam.environment.ambient_light_energy = 0.7
	main.benches.go_in(g, who, Vector2(main.benches._side(who / 5) * Rink.BOX_DOOR, -10.9)); var b: Dictionary = {}
	for s: Dictionary in main.benches._box[who / 5]: if s.idx == who: b = s
	var marks := [0.15, 0.45, 0.75, 1.0]; var most := 0.0
	for k in 900:
		main.benches.tend_box(g, Vector3(0, 0.07, 0), 1.0 / 60.0, true); await process_frame
		if b.doing == "sit" and b.t > 1.2: break
		if b.down > 0.6: most = maxf(most, maxf(off(b.fig, "l"), off(b.fig, "r")))
		if show and not marks.is_empty() and b.down >= marks[0]:
			marks.pop_front(); await snap(b, false); await snap(b, true)
	print("      hands off the legs: %.0f and %.0f cm, on the way down at most %.0f" % [off(b.fig, "l") * 100, off(b.fig, "r") * 100, most * 100])
	check("sitting, the hands are on the legs", maxf(off(b.fig, "l"), off(b.fig, "r")) < 0.185, "the middle of the leg to the wrist")
	if show:
		await snap(b, false); await snap(b, true); var sheet := Image.create(1280, 360 * ceili(pics.size() / 2.0), false, Image.FORMAT_RGB8)
		for n in pics.size(): sheet.blit_rect(pics[n], Rect2i(0, 0, 640, 360), Vector2i(n % 2 * 640, n / 2 * 360))
		sheet.save_png("res://shots/sitting.png")
	print("SITTING: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
