extends SceneTree
## Knocked out (playtest, R46): the body falls by itself. From many different stances: does it land, lie still, keep its joints the right way and stay out of the ice, and is it quick enough?
## tests/h.sh limp.gd        In a window, tests/g.sh limp.gd  -> shots/limp.png: how eight of each end up
const STILL := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(1.0, 1.55, 0)}
var bad := 0
func _initialize() -> void: _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("ok    " if ok else "FAIL  ", what, "  ", more); bad += int(not ok)
func _go() -> void:
	await process_frame
	var pics := DisplayServer.get_name() != "headless"; var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8); var c := Camera3D.new(); root.add_child(c); c.make_current(); c.fov = 30
	if pics:
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.45; root.add_child(e)
		var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-70, 20, 0); s.shadow_enabled = true; root.add_child(s); var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(60, 0.02, 60)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
	var drift := 0.0; var drift_at := ""; var deep := 0.0; var deep_at := ""; var high := 0.0; var high_at := ""; var bent := 0.0; var bent_at := ""; var slow := 0.0; var ends := {}; var late := 0.0; var late_at := ""
	var row := 0; var turned := {}
	for nm: String in ["ko_lifted", "ko_spun", "ko_timber", "ko_folds"]:
		for n in 8:
			seed(n * 31 + row); var f := Figure.new(); f.person = {"name": "A B", "number": 5 + n, "shoots": "L" if n % 2 else "R", "height": 164 + n * 4, "weight": 60 + n * 7, "body": "f" if n % 3 == 0 else "m"}; f.called = "A B"; f.number = 5 + n; f.team_short = "THR"; f.shirt = Color("c3282d"); root.add_child(f)
			var low := randf(); var sway := Vector2(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2)); var up := randf_range(1.0, 1.5); var id := "%s %d" % [nm, n]; var part := 0; var was := PackedVector3Array(); var calm := -1.0
			for k in range(-30, 240):
				var d := STILL.duplicate(); d.pos = Vector2.ZERO; d.fall = PI; d.spin = 1.0 if n % 4 < 2 else -1.0; d.box = 0.2 + 0.6 * low; d.sway = sway; d.hands = [Vector3(0.3, up, -0.13), Vector3(0.2, up - 0.05, 0.14)]
				if k >= 0: d.merge({"st": 2, "tumble": nm, "out": true}, true)
				var t0 := Time.get_ticks_usec(); f.pose(d, 1.0 / 60.0); if k > 2: slow += (Time.get_ticks_usec() - t0) / 1000.0
				if k < 0: continue
				var here := PackedVector3Array(["head", "pelvis", "foot_l", "foot_r", "hand_l", "hand_r", "calf_l", "calf_r"].map(func(b: String) -> Vector3: return f.global_transform * (f._now[f._id[b]] as Transform3D).origin))
				for b: String in f.lowest():
					if -f.lowest()[b] > deep: deep = -f.lowest()[b]; deep_at = "%s %s frame %d" % [id, b, k]
				if k > 1 and not was.is_empty():
					var most := 0.0
					for j in 8: most = maxf(most, here[j].distance_to(was[j]) * 60.0); part = j if here[j].distance_to(was[j]) * 60.0 == most else part
					if most > 0.12: calm = k / 60.0
					if k > 172 and most > drift: drift = most; drift_at = "%s frame %d part %d" % [id, k, part]
				was = here
				if k >= 180:                                        # how they end up: nothing further round than a person's joints go (playtest: "look like broken necks, legs, spines")
					var hips := f._spin("pelvis"); var chest := f._spin("spine_03"); var skull := f._spin("head")
					var now := {"back": hips.get_rotation_quaternion().angle_to(chest.get_rotation_quaternion()), "neck": chest.get_rotation_quaternion().angle_to(skull.get_rotation_quaternion())}
					for s: String in ["l", "r"]:
						var th: Vector3 = hips.inverse() * (f._now[f._id["calf_" + s]].origin - f._now[f._id["thigh_" + s]].origin).normalized(); var sh: Vector3 = hips.inverse() * (f._now[f._id["foot_" + s]].origin - f._now[f._id["calf_" + s]].origin).normalized(); var arm: Vector3 = chest.inverse() * (f._now[f._id["lowerarm_" + s]].origin - f._now[f._id["upperarm_" + s]].origin).normalized()
						var out := -1.0 if s == "l" else 1.0
						now["thigh back"] = maxf(now.get("thigh back", 0.0), asin(clampf(-th.x, -1, 1))); now["thigh out"] = maxf(now.get("thigh out", 0.0), asin(clampf(th.z * out, -1, 1))); now["thigh across"] = maxf(now.get("thigh across", 0.0), asin(clampf(-th.z * out, -1, 1))); now["shin sideways"] = maxf(now.get("shin sideways", 0.0), absf(asin(clampf(sh.z, -1, 1)))); now["elbow behind"] = maxf(now.get("elbow behind", 0.0), asin(clampf(-arm.x, -1, 1)))
					for j: String in now:
						if now[j] > turned.get(j, [0.0])[0]: turned[j] = [now[j], id]
				if k > 20 and f.limp:
					for s in 2:
						var a := f.limp.at; var line := (a[Limp.FT_L + s] - a[Limp.HIP_L + s]).normalized(); var off := a[Limp.KN_L + s] - a[Limp.HIP_L + s]; off -= line * off.dot(line)
						if -off.dot(f.limp.front(true)) > bent: bent = -off.dot(f.limp.front(true)); bent_at = "%s frame %d" % [id, k]
			if calm > late: late = calm; late_at = id
			if maxf(was[0].y, was[1].y) > high: high = maxf(was[0].y, was[1].y); high_at = id
			ends[id] = was
			if pics:
				var mid := (was[0] + was[1]) * 0.5; c.look_at_from_position(mid + Vector3(0.6, 2.6, 3.0), Vector3(mid.x, 0.1, mid.z)); await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var h := im.get_height(); im = im.get_region(Rect2i(im.get_width() / 2 - h * 4 / 9, 0, h * 8 / 9, h)); im.resize(240, 270, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, 240, 270), Vector2i(n * 240, row * 270))
			f.queue_free()
		row += 1
	if pics: sheet.save_png("res://shots/limp.png")
	check("they lie still in the end", drift < 0.12, "fastest %.2f m/s after 2.9 s, %s; the last one was still after %.1f s (%s)" % [drift, drift_at, late, late_at])
	check("nothing under the ice", deep < 0.06, "%.1f cm, %s" % [deep * 100, deep_at])
	check("flat on it, not propped up", high < 0.36, "%.0f cm, %s" % [high * 100, high_at])
	check("knees bend the right way", bent < 0.07, "%.1f cm, %s" % [bent * 100, bent_at])
	const MOST := {"back": 50, "neck": 55, "thigh back": 28, "thigh out": 42, "thigh across": 25, "shin sideways": 32, "elbow behind": 35}
	for j: String in MOST: check("%s: no further than a person's goes" % j, rad_to_deg(turned.get(j, [0.0, ""])[0]) <= MOST[j], "%.0f of %d degrees, %s" % [rad_to_deg(turned.get(j, [0.0, ""])[0]), MOST[j], turned.get(j, [0.0, ""])[1]])
	print("one picture takes %.2f ms" % (slow / (32 * 237)))
	print("LIMP: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
