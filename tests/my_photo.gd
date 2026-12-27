extends SceneTree
## Puts a photo from myassets on a player and takes pictures, to see how much it looks like them. Needs a window; the pictures stay in shots (not in git).
## tests/g.sh my_photo.gd file=res://myassets/x.jpg eye_l=0.33,0.45 eye_r=... (dots from 0 to 1 across and down the photo)
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func snap(nm: String) -> void:
	for k in 25: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/me_%s.png" % nm)
func _go() -> void:
	main.save_settings = false
	for k in 5: await process_frame
	var file := ""; var dots := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("file="): file = a.get_slice("=", 1)
		elif "," in a: dots[a.get_slice("=", 0)] = Vector2(a.get_slice("=", 1).get_slice(",", 0).to_float(), a.get_slice("=", 1).get_slice(",", 1).to_float())
	var c: Creator = main.menu.maker
	var p := Teams.random_player(c.rule, c._names(), "C", 0); p.team = "any"; p.body = "m"; p.shoots = "R"; p.gear.face = "visor"; p.name = "Test Player"; main.made.players.append(p)
	c.edit_player(p, -1); c.tab = "body"; main.menu.open("player")
	var t0 := Time.get_ticks_msec(); c.use_photo(ProjectSettings.globalize_path(file)); print("opened and fitted in ", Time.get_ticks_msec() - t0, " ms, ", c._photo.get_size())
	await snap("start")
	for id: String in dots: c._dots[id] = dots[id] * Vector2(c._photo.get_size()); c._moved.append(id)
	t0 = Time.get_ticks_msec(); c._fit_photo(); print("fitted in ", Time.get_ticks_msec() - t0, " ms, ", (p.photo.pic as String).length(), " letters, ", p.photo.tone, p.photo.hair, " long ", p.photo.long, " skin ", p.skin, " eyes ", p.photo.eyes)
	main.menu.open("photo"); await snap("page")
	var im := Image.new(); im.load_webp_from_buffer(Marshalls.base64_to_raw(p.photo.pic)); im.save_png("res://shots/me_flat.png")
	main.menu._duel._spin = 0.7; await snap("turned")
	main.menu.close(); main.hud.visible = false
	var hold := Control.new(); hold.size = root.get_visible_rect().size; root.add_child(hold); var bg := ColorRect.new(); bg.color = Color(0.2, 0.22, 0.26); bg.size = hold.size; hold.add_child(bg)
	var t: Dictionary = main.teams[0]; var all: Array[Duel] = []; var n := 0
	#          body, goalie, shoots, guard, turn, mood
	for w: Array in [["m", false, "R", "none", 0.0, ""], ["m", false, "R", "visor", 0.3, ""], ["m", false, "L", "none", 0.5, ""], ["m", false, "R", "none", 0.0, "blink"], ["m", false, "R", "none", 0.0, "plain"], ["f", false, "R", "none", 0.0, ""], ["m", true, "R", "none", 0.2, ""], ["m", false, "R", "none", 1.3, ""], ["m", false, "R", "none", 0.0, "smile"]].filter(func(w: Array) -> bool: return w[3] != "visor"):
		var q := p.duplicate(true); q.body = w[0]; q.shoots = w[2]; q.gear.face = w[3]; q.photo = PhotoFace.make(c._photo, c._dots, "g" if w[1] else w[0])
		if w[5] == "plain": q.erase("photo")
		var box := Control.new(); var cell := hold.size / Vector2(4, 2); box.size = cell; box.position = Vector2(n % 4, n / 4) * cell; hold.add_child(box)
		var d := Duel.new(); box.add_child(d); d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); d.show_one(t, q, [Color(0.1, 0.25, 0.6), Color.WHITE], "face", w[1]); d._spin = w[4]; all.append(d); n += 1
	for k in 50:
		await process_frame
		for i in [2, 3, 7]:
			for mi: MeshInstance3D in all[i].find_children("*", "MeshInstance3D", true, false):
				var s := mi.find_blend_shape_by_name(["blink", "smile"][int(i == 7)])
				if s >= 0: mi.set_blend_shape_value(s, 1.0)
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/me_kinds.png")
	quit()
