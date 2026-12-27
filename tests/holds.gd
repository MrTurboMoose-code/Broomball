extends SceneTree
## How people hold the broom: a sheet of every hold (with a window: shots/holds_*.png), and the numbers checked against real brooms and the coach booklet.
## tests/g.sh holds.gd      or without a window: godot --headless --fixed-fps 60 --path . -s tests/holds.gd
const BASE := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(6, 0.1, 0.3)}
const BALL := Vector3(0.80, 0.08, 0.30)
var cases: Array = [
	["ready", {}], ["ball close", {"ball": Vector3(0.60, 0.08, 0.25), "has": true}], ["ball", {"ball": BALL, "has": true}], ["jog with ball", {"ball": Vector3(0.9, 0.08, 0.25), "has": true, "vel": Vector2(4.6, 0)}], ["alone with ball", {"ball": Vector3(0.9, 0.08, 0.4), "has": true, "alone": true, "vel": Vector2(4.6, 0)}],
	["jog", {"vel": Vector2(3.0, 0)}], ["one hand", {"vel": Vector2(6.8, 0)}], ["reach", {"ball": Vector3(1.60, 0.08, 0.35), "has": true, "vel": Vector2(6.5, 0)}], ["resting", {"look": Vector3(20, 0.1, 2)}],
	["wrist back", {"ball": BALL, "swing": "wrist", "t": 0.02, "delay": 0.06}], ["wrist hit", {"ball": BALL, "swing": "wrist", "t": 0.055, "delay": 0.06}], ["wrist through", {"swing": "wrist", "t": 0.2, "delay": 0.06}], ["half back", {"ball": BALL, "w": 0.24}],
	["full back", {"ball": BALL, "w": 0.6}], ["full hit", {"ball": BALL, "swing": "full", "t": 0.098, "delay": 0.10, "pre": 0.6}], ["full through", {"swing": "full", "t": 0.26, "delay": 0.10, "pre": 0.6}], ["golf top", {"ball": BALL, "w": 0.8, "golf": true}],
	["scoop under", {"ball": BALL, "swing": "flip", "t": 0.085, "delay": 0.09}], ["scoop lift", {"swing": "flip", "t": 0.13, "delay": 0.09}], ["scoop through", {"swing": "flip", "t": 0.26, "delay": 0.09}]]
var bad := 0
var figs: Array[Figure] = []


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: bad += 1


func _initialize() -> void: _go.call_deferred()


## Hold a pose for a while, then play the swing up to the moment asked for.
func run(f: Figure, c: Dictionary, at: Vector2, turn: float) -> void:
	var d := BASE.duplicate(); d.pos = at; d.face = turn
	for k: String in ["vel", "look", "has", "alone"]:
		if c.has(k): d[k] = c[k]
	d.vel = (d.vel as Vector2).rotated(turn)
	d.ball = BALL if c.has("swing") else c.get("ball")
	d.golf = c.get("golf", false)
	var step := 1.0 / 60.0
	for n in 90: f.pose(d, step)
	var w: float = c.get("w", c.get("pre", 0.0)); var t := 0.0
	while t < w: t = minf(t + step, w); d.windup = t; f.pose(d, step)
	for n in 12 if c.has("w") else 0: f.pose(d, step)
	if c.has("swing"):
		d.windup = 0.0; d.swing = c.swing; d.delay = c.delay; t = 0.0
		while t < c.t: t = minf(t + step, c.t); d.age = t; d.ball = BALL if t < c.delay else null; f.pose(d, step)


func at(f: Figure, b: String) -> Vector3: return f._now[f._id[b]].origin * f._size


func _go() -> void:
	var teams := Teams.load_all(); var shown := DisplayServer.get_name() != "headless"
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.62, 0.68, 0.76)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.6; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; root.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-50, 30, 0); s.shadow_enabled = true; s.light_energy = 1.4; root.add_child(s)
	var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(90, 0.02, 90)), Shapes.mat(Color(0.85, 0.89, 0.93), 0.3), Vector3(0, -0.01, 0))
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 4.9; root.add_child(cam); cam.make_current()
	var sheets: Array[Image] = [Image.create(1600, 3360, false, Image.FORMAT_RGB8), Image.create(1600, 3360, false, Image.FORMAT_RGB8)]
	for view in 2 if shown else 1:                    # 0: from the side, 1: from in front
		for f in figs: f.queue_free()
		figs.clear()
		for k in cases.size():
			var f := Figure.new(); var who: Dictionary = (teams[0].players[1] as Dictionary).duplicate(true); who.shoots = "R"; who.height = 180; who.weight = 82; who.number = 18; who.body = "m"
			f.wear(teams[0], who, [Color("#1f5fbf"), Color("#f2f3f5")]); root.add_child(f); figs.append(f)
			var spot := Vector2((k % 8) * 2.12 - 7.55, 0.0)
			run(f, cases[k][1], spot + Vector2(0, (k / 8) * 40.0), 0.0 if view == 0 else PI * 0.5)
			if cases[k][1].get("ball") != null or cases[k][1].get("swing", "") != "" and cases[k][1].t < cases[k][1].delay:
				Shapes.add(f, Shapes.ball(0.08), Shapes.mat(Color(1, 0.35, 0.05), 0.4), cases[k][1].get("ball", BALL) / f._size)
			if view == 0: _measure(cases[k][0], f)
		if shown:
			if view == 0:                                    # the hands close up, from the front and a little to the side
				cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 24.0
				var hands := Image.create(1920, 480 * ceili(figs.size() / 4.0), false, Image.FORMAT_RGB8)
				for k in figs.size():
					for j in figs.size(): figs[j].visible = j == k
					var at_it := figs[k].global_position + figs[k].global_basis.orthonormalized() * ((at(figs[k], "hand_l") + at(figs[k], "hand_r")) * 0.5)
					cam.look_at_from_position(at_it + Vector3(2.1, 0.55, -0.9), at_it)
					for n in 2: await process_frame
					await RenderingServer.frame_post_draw
					var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im = im.get_region(Rect2i((im.get_width() - im.get_height()) / 2, 0, im.get_height(), im.get_height())); im.resize(480, 480, Image.INTERPOLATE_LANCZOS)
					hands.blit_rect(im, Rect2i(0, 0, 480, 480), Vector2i((k % 4) * 480, (k / 4) * 480))
				hands.save_png("res://shots/holds_hands.png"); cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			for half in 2:
				for k in figs.size(): figs[k].visible = k / 8 == half
				for part in 2:
					var x := -4.37 + part * 8.48
					cam.look_at_from_position(Vector3(x, 1.25, half * 40.0 + 12.0), Vector3(x, 1.1, half * 40.0)); cam.size = 4.9
					for n in 3: await process_frame
					await RenderingServer.frame_post_draw
					var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
					sheets[view].blit_rect(im, Rect2i(0, 60, 1600, 840), Vector2i(0, (half * 2 + part) * 840))
	for v in 2 if shown else 0: sheets[v].save_png("res://shots/holds_%s.png" % ["side", "front"][v])
	# how long the broom is on people of different heights
	for h: int in [155, 168, 178, 190, 202]:
		var f := Figure.new(); var who: Dictionary = (teams[0].players[1] as Dictionary).duplicate(true); who.height = h
		f.wear(teams[0], who, [Color.BLUE, Color.WHITE]); root.add_child(f); run(f, {}, Vector2.ZERO, 0.0)
		var all := broom(f)
		check("someone %d cm tall has a real broom: %.2f m, %.0f%% of their height" % [h, all, all * 10000.0 / h], all > 1.15 and all < 1.335)
	print("HOLDS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(1 if bad else 0)


func broom(f: Figure) -> float:                       # end to end, as drawn
	var butt := f._shaft.transform.origin - f._shaft.transform.basis.y * 0.5
	var top := f._shaft.transform.origin + f._shaft.transform.basis.y * 0.5
	if butt.distance_to(f._head.transform.origin) < top.distance_to(f._head.transform.origin): butt = top
	return (butt.distance_to(f._head.transform.origin) + 0.12) * f._size


func _measure(nm: String, f: Figure) -> void:
	var l := at(f, "hand_l"); var r := at(f, "hand_r"); var hip := at(f, "thigh_l").y
	var gap := l.distance_to(r)
	print("      %-14s broom %.2f m, hands %2.0f cm apart, top hand %.2f m up, low hand %.2f, hips %.2f, head of the broom %.2f up, low hand %.0f%% down" % [nm, broom(f), gap * 100.0, l.y, r.y, hip, f._head.transform.origin.y * f._size, f.low_down * 100.0])
	for s: String in ["l", "r"]:                          # wrists: how far each bends, and which way the top palm faces
		if f._on[0 if s == "l" else 1] < 0.9: continue
		var h: Dictionary = f._hold[s]; var hb: Transform3D = f._now[f._id["hand_" + s]]
		var turned := hb.basis * f._rest[f._id["hand_" + s]].basis.inverse()
		var fore: Vector3 = (hb.origin - f._now[f._id["lowerarm_" + s]].origin).normalized()
		var bend := rad_to_deg(fore.angle_to(turned * (h.along as Vector3))); var palm: Vector3 = f._spin("spine_03").inverse() * (turned * (h.palm as Vector3))
		check("%s: %s wrist bends %.0f degrees, palm faces (%.1f, %.1f, %.1f)" % [nm, "top" if s == "l" else "low", bend, palm.x, palm.y, palm.z], bend < 62.0 and (palm.x > 0.1 or palm.y > 0.4 if nm.begins_with("scoop") else s == "r" or palm.x < -0.1 or palm.y < -0.4))      # scooping, both from underneath; otherwise the top one from the front (playtest)
	match nm:
		"ready", "ball", "ball close", "jog with ball", "jog": check(nm + ": both hands on it, 25 to 45 cm apart, top hand below the chest", gap > 0.22 and gap < 0.48 and l.y < 1.22 and r.y < l.y + 0.03)
		"half back", "full back", "full hit", "golf top": check(nm + ": hands together", gap < 0.25)
		"one hand", "reach", "alone with ball": check(nm + ": one hand off", gap > 0.38 and f._way != Figure.Hold.BOTH)
