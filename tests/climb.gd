extends SceneTree
## Climbing the boards by the benches. With a window: a strip of close-ups (tests/g.sh climb.gd pics). Without: checks that hands, feet and seat go over the top, not through it.
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func spot(f: Figure, b: String) -> Vector3:
	return f.global_transform * f._now[f._id[b]].origin
func _go() -> void:
	main.save_settings = false
	main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 5)
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	for k in 40: await physics_frame
	main.set_process(false); main.set_physics_process(false); main.hud.visible = false
	var show := "show" in OS.get_cmdline_user_args()
	var pics := DisplayServer.get_name() != "headless"
	for on: bool in [true, false]:
		for hand: float in [1.0, -1.0]:
			var a: Actor = main.actors[3 if hand > 0.0 else 1]
			for b: Actor in main.actors: b.visible = b == a
			var f := a.fig
			var name_it := "%s, %s-handed" % ["coming on" if on else "going off", "right" if f._m > 0.0 else "left"]
			var way := -1.0 if on else 1.0
			var h := 4 if f._m > 0.0 else 5; var what := ""
			var base := {"st": 0, "vel": Vector2.ZERO, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.0, "push": 0.0, "has": false, "side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(3, 0.6, 0), "cheer": 0.0}
			var through := 0; var seat := 9.0; var rail := 0.0; var fast := 0.0; var was := []; var far := 0.0
			var start := Actor.climb(-4.0, 0.0, way, f._m)
			for k in 60: f.pose(base.merged({"pos": start.pos, "face": start.face}), 1.0 / 60.0)
			for n in 49:
				var k := n / 48.0
				var o := Actor.climb(-4.0, k, way, f._m)
				f.pose(base.merged(o), 1.0 / 60.0)
				var now := []
				for b: String in ["foot_l", "foot_r", "calf_l", "calf_r", "hand_l", "hand_r", "pelvis"]:
					var p := spot(f, b); now.append(p)
					if absf(p.z - 12.5) < 0.06 and p.y < Rink.BOARD_H + (0.02 if b.begins_with("hand") else 0.04): through += 1; print("      through at %.2f: %s %.2f" % [k, b, p.y])
					if b == "pelvis" and absf(p.z - 12.5) < 0.15: seat = minf(seat, p.y)
				if show and on and n % 4 == 0: print("      k %.2f  hand %s  shoulder %s" % [k, now[h], spot(f, "upperarm_l" if h == 4 else "upperarm_r")])
				if k > 0.22 and k < 0.53: far = maxf(far, Vector2(now[h].y - Rink.BOARD_H - 0.08, now[h].z - 12.5).length())
				if not was.is_empty(): for j in now.size():
						var step := (now[j] as Vector3).distance_to(was[j])
						if step > fast: fast = step; what = "%d at %.2f" % [j, k]
				was = now
				if pics and n % 6 == 0:
					main.cam.position = Vector3(-6.0, 2.0, 9.0) if hand > 0.0 else Vector3(-2.0, 2.0, 9.0)
					main.cam.look_at(Vector3(-4.0, 1.15, 12.4)); main.cam.fov = 46.0
					await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
					root.get_texture().get_image().get_region(Rect2i(450, 60, 700, 818)).save_png("res://shots/c_%d%d_%d.png" % [int(on), int(hand > 0.0), n / 6])
			check(name_it + ": nothing goes through the boards", through == 0, "%d" % through)
			check("  hand stays on the rail", far < 0.14, "%.2f m off" % far)
			check("  seat just clears the top", seat > 1.16 and seat < 1.45, "%.2f m" % seat)
			check("  no jumps", fast < 0.24, "%.2f m in a frame, part %s" % [fast, what])
	print("CLIMB: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
