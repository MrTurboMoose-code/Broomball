extends SceneTree
## Film strips of people running: every row is a speed or a hold, left to right through one stride. tests/g.sh running.gd [view=side|front|game]  -> shots/running_<view>.png
## Without a window it measures how far they lean, and where the hands and the broom are.
const BASE := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(9, 0.1, 1.0)}
const ROWS: Array = [["jog 3", {"vel": 3.0, "look": Vector3(3, 0.1, 0.5)}], ["run 5, both hands", {"vel": 5.0, "look": Vector3(3, 0.1, 0.5)}], ["run 7, both hands", {"vel": 7.0, "look": Vector3(3, 0.1, 0.5)}], ["run 7, ball far", {"vel": 7.0, "look": Vector3(12, 0.1, 3)}],
	["with the ball 4", {"vel": 4.0, "ball": Vector3(0.95, 0.08, 0.28), "has": true}], ["with the ball 6.5", {"vel": 6.5, "ball": Vector3(1.05, 0.08, 0.28), "has": true}]]
const COLS := 8
const DT := 1.0 / 60.0


func _initialize() -> void: _go.call_deferred()


func made(tall: float) -> Figure:
	var teams := Teams.load_all(); var f := Figure.new(); var who: Dictionary = (teams[0].players[1] as Dictionary).duplicate(true)
	who.shoots = "R"; who.height = tall; who.weight = 82; who.number = 18; who.body = "m"
	f.wear(teams[0], who, [Color("#1f5fbf"), Color("#f2f3f5")]); root.add_child(f)
	return f


## Runs on the spot until they've settled, then to that part of a stride.
func run(f: Figure, how: Dictionary, part: float) -> void:
	var d := BASE.duplicate(); d.merge(how, true); var v: float = how.vel; d.vel = Vector2(v, 0); d.pos = Vector2.ZERO
	for n in 200: f.pose(d, DT)
	for n in 200:
		if absf(wrapf(f._phase - part, -0.5, 0.5)) < 0.02: break
		f.pose(d, DT * 0.5)


func _go() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless":
		var bad := 0
		for r: Array in ROWS:
			var f := made(180.0); var lean := 0.0; var n := 0; var hand := [Vector3.ZERO, Vector3.ZERO]; var tip := Vector3.ZERO; var head := 0.0
			run(f, r[1], 0.0)
			var d := BASE.duplicate(); d.merge(r[1], true); d.vel = Vector2(r[1].vel, 0); d.pos = Vector2.ZERO
			for k in 120:
				f.pose(d, DT); n += 1
				var hips: Vector3 = f._now[f._id["pelvis"]].origin; var neck: Vector3 = f._now[f._id["neck_01"]].origin
				lean += rad_to_deg(atan2(neck.x - hips.x, neck.y - hips.y)); head += f._now[f._id["head"]].origin.y; tip += f._head_at
				for s in 2: hand[s] += f._now[f._id["hand_l" if s == 0 else "hand_r"]].origin
			var limit := 24.0 if r[1].get("has", false) else 20.0
			var ok := lean / n < limit; bad += int(not ok)
			print("%s  %-20s leans %2.0f degrees   head %.2f m   hands l %s r %s   broom head %s" % ["ok  " if ok else "FAIL", r[0], lean / n, head / n, (hand[0] / n).snappedf(0.01), (hand[1] / n).snappedf(0.01), (tip / n).snappedf(0.01)])
			f.free()
		print("RUNNING: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0)); return
	var view := "side"
	for a in OS.get_cmdline_user_args(): if a.begins_with("view="): view = a.substr(5)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.62, 0.68, 0.76)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.6; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; root.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-50, 30, 0); s.light_energy = 1.4; root.add_child(s)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2.25; cam.keep_aspect = Camera3D.KEEP_HEIGHT; root.add_child(cam); cam.make_current()
	var eye: Vector3 = {"side": Vector3(0, 0.4, 6), "front": Vector3(6, 0.8, 1.5), "game": Vector3(-5, 4.5, 2.0)}[view]
	cam.look_at_from_position(Vector3(0.25, 0.95, 0) + eye, Vector3(0.25, 0.95, 0))
	var c := 300; var sheet := Image.create(COLS * c, ROWS.size() * c, false, Image.FORMAT_RGB8); var f := made(180.0)
	for r in ROWS.size():
		for k in COLS:
			run(f, ROWS[r][1], float(k) / COLS)
			await process_frame; await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var q := im.get_height(); im = im.get_region(Rect2i((im.get_width() - q) / 2, 0, q, q)); im.resize(c, c, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, c, c), Vector2i(k * c, r * c))
	sheet.save_png("res://shots/running_%s.png" % view); quit()
