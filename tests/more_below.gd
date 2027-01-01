extends SceneTree
## A page that's longer than the screen shows it: an arrow at the bottom, both in the middle, and only at the top at the end (playtest, R48).
## Pictures: X="--rendering-method mobile" R=1560x720 tests/g.sh more_below.gd --phone
var main: Node3D
var bad := 0
func _initialize() -> void: main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func snap(nm: String) -> void:
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/more_%s.png" % nm)
func check(what: String, ok: bool, more := "") -> void: print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _go() -> void:
	for page: String in ["home", "settings", "quick", "create"]:
		main.menu.open(page)
		for k in 40: await process_frame
		var rolls: Array[Node] = main.menu._mid.find_children("*", "ScrollContainer", true, false)
		for r: ScrollContainer in rolls:
			if not r.is_visible_in_tree(): continue
			var m: MoreBelow = r.get_meta("more") if r.has_meta("more") else null; var left := MoreBelow.hidden(r).y
			check("%s: an arrow only if there's more" % page, m != null and (m.down > 0.9) == (left > MoreBelow.LEAST) and m.up < 0.1, "%d pixels more" % left)
			await snap(page)
			if left < 60.0: continue
			for part: float in [0.5, 1.0]:
				r.scroll_vertical = int(left * part + part * 2.0)
				for k in 30: await process_frame
				check("  %s" % ["half way: both" if part < 1.0 else "at the end: only up"], m.up > 0.9 and (m.down > 0.9) == (part < 1.0)); await snap("%s_%d" % [page, int(part * 2)])
	print("MORE BELOW: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
