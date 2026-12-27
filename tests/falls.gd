extends SceneTree
## Every kind of fall and dive, one figure at a time: does anything go under the ice, through the body, or look the same as another?
## godot --headless --path . -s tests/falls.gd      With a window (tests/g.sh falls.gd): shots/falls_*.png
const STILL := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO}
const WAYS := {"front": 0.0, "right": PI * 0.5, "back": PI, "left": -PI * 0.5, "diagonal": 2.3}
var bad := 0


func _initialize() -> void: _go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("ok    " if ok else "FAIL  ", what, "  ", more); bad += int(not ok)


func fig(k: int) -> Figure:
	var f := Figure.new(); f.person = {"name": "A B", "number": 5 + k, "shoots": "L" if k % 2 else "R", "height": 178, "weight": 82, "body": "f" if k % 3 == 0 else "m"}
	f.called = "A B"; f.number = 5 + k; f.team_short = ["THR", "WHI", "RCR", "PEL", "BUF", "NOR"][k % 6]; f.shirt = [Color("d9a400"), Color("7fc4ff"), Color("c3282d"), Color("1a9c8b"), Color("7a4a26"), Color("6b3fc4")][k % 6]
	root.add_child(f); return f


func _go() -> void:
	await process_frame
	var pics := DisplayServer.get_name() != "headless"
	if pics:
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.6, 0.66, 0.74)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.55; root.add_child(e)
		var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-60, 40, 0); s.shadow_enabled = true; root.add_child(s)
		var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(60, 0.02, 60)), Shapes.mat(Color(0.85, 0.89, 0.93), 0.3), Vector3(0, -0.01, 0))
	var high := 0.0; var high_at := ""; var shape := {}
	var deep := {}; var thru := 0.0; var thru_at := ""; var looks := {}
	for way: String in WAYS.keys() + ["dive"]:
		var figs: Array[Figure] = []
		for kind in 6: figs.append(fig(kind))
		for n in 180:
			for kind in 6:
				var d := STILL.duplicate(); var f := figs[kind]
				d.pos = Vector2(kind % 3 * 2.6 - 2.6, kind / 3 * 3.0 - 1.5); d.fall = WAYS.get(way, 0.0); d.kind = kind; d.dive = way == "dive"
				if n < 20: d.vel = Vector2(5, 0)
				elif n < 149: d.st = 3 if way == "dive" and n < 60 else 2; d.vel = Vector2(maxf(4.0 - n * 0.05, 0), 0)
				d.rise = n >= 92 and n < 149
				if d.rise: d.up = (n - 92) / 57.0
				if way == "dive" and n > 30 and n < 95: d.ball = Vector3(1.95, 0.073, 0.1); d.has = true
				f.pose(d, 1.0 / 60.0)
				if n > 21:
					var low := f.lowest()
					for k: String in low:
						if -low[k] > deep.get(k, [0.0])[0]: deep[k] = [-low[k], "%s %d frame %d" % [way, kind, n]]
					var t := f._shaft.transform
					var hit := Figure.through(f.solids(), t.origin - t.basis.y * 0.5, t.origin + t.basis.y * 0.5, -0.02)
					if hit[0] > thru: thru = hit[0]; thru_at = "%s %d frame %d, %s" % [way, kind, n, hit[3]]
				if n == 80 and way in ["dive", "front"]:              # by now all of them rests on the ice, feet too
					for b: String in ["foot_l", "foot_r", "calf_l", "calf_r", "pelvis"]:
						var y: float = f._now[f._id[b]].origin.y
						if y > high: high = y; high_at = "%s %d %s" % [way, kind, b]
				if way == "dive" and n in [26, 32, 40]: shape[kind] = shape.get(kind, []) + f._now.map(func(x: Transform3D) -> Vector3: return x.origin)
				if n == 75: looks[way + str(kind)] = f._now.map(func(x: Transform3D) -> Vector3: return x.origin)
			if pics and n in [27, 75]:
				var c := root.get_camera_3d()
				if c == null: c = Camera3D.new(); root.add_child(c); c.make_current()
				c.fov = 42; c.look_at_from_position(Vector3(1.0, 6.2, 8.2), Vector3(0.2, 0, 0.1))
				await process_frame; await process_frame; await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://shots/falls_%s_%d.png" % [way, n])
		for f: Figure in figs: f.queue_free()
	for k: String in deep: check("%s stays on top of the ice" % k, deep[k][0] < 0.03, "deepest %.1f cm, %s" % [deep[k][0] * 100, deep[k][1]])
	check("the handle never goes through them", thru < 0.035, "deepest %.1f cm, %s" % [thru * 100, thru_at])
	check("lying down is on the ice, not over it", high < 0.33, "highest %.0f cm, %s" % [high * 100, high_at])
	var alike := 9.0
	for a in 6:
		for b in range(a + 1, 6):
			var gap := 0.0
			for j in shape[a].size(): gap = maxf(gap, (shape[a][j] as Vector3).distance_to(shape[b][j]))
			alike = minf(alike, gap)
	check("six dives, no two alike", alike > 0.15, "closest two are %.0f cm apart somewhere" % (alike * 100))
	var same := 9.0; var pair := ""
	var ks := looks.keys()
	for a in ks.size():
		for b in range(a + 1, ks.size()):
			if "dive" in ks[a] or "dive" in ks[b] or "diagonal" in ks[a] or "diagonal" in ks[b]: continue
			var gap := 0.0
			for j in looks[ks[a]].size(): gap = maxf(gap, (looks[ks[a]][j] as Vector3).distance_to(looks[ks[b]][j]))
			if gap < same: same = gap; pair = "%s and %s" % [ks[a], ks[b]]
	check("24 falls, no two alike", same > 0.15, "closest pair %s, %.0f cm apart somewhere" % [pair, same * 100])
	print("FALLS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(1 if bad else 0)
