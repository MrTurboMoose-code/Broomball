extends SceneTree
## A team logo from a picture. Makes its own pictures to test with; dir=<folder> also tries every file in there.
## With a window: pictures of the page, the jerseys and a game (tests/g.sh own_logo.gd dir=...). Without: checks.
var main: Node3D
var bad := 0
var pics := DisplayServer.get_name() != "headless"
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func snap(nm: String) -> void:
	if not pics: return
	for k in 45: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/l_%s.png" % nm)
## A red ring with a white middle on a white page
func ring(side: Vector2i) -> Image:
	var im := Image.create(side.x, side.y, false, Image.FORMAT_RGB8); im.fill(Color.WHITE)
	for y in side.y: for x in side.x:
		var d := Vector2(x - side.x * 0.5, y - side.y * 0.5).length() / (mini(side.x, side.y) * 0.5)
		if d < 0.9 and d > 0.5: im.set_pixel(x, y, Color(0.8, 0.1, 0.1))
	return im
func _go() -> void:
	main.save_settings = false
	for k in 10: await process_frame
	var dir: String = main.folder() + "/test_pics"; DirAccess.make_dir_recursive_absolute(dir)
	var im := ring(Vector2i(500, 300)); im.save_png(dir + "/a.png"); im.save_jpg(dir + "/b.jpg", 0.9); im.save_webp(dir + "/c.webp")
	for f: String in ["a.png", "b.jpg", "c.webp"]:
		var p := Picture.from_file(dir + "/" + f)
		var whole := Picture.texture({"pic": p, "cut": 0}); var around := Picture.texture({"pic": p, "cut": 1}); var out := Picture.texture({"pic": p, "cut": 2})
		check("%s can be used" % f, p != "" and whole != null and whole.get_width() == 256, "%d letters" % p.length())
		if whole == null: continue
		var i1 := around.get_image(); var i2 := out.get_image(); var mid := i1.get_size() / 2
		check("  the background comes off round it", i1.get_pixel(1, 1).a < 0.1 and i1.get_pixelv(mid).a > 0.9 and i1.get_width() < 170, str(i1.get_size()))
		check("  and out of the holes too", i2.get_pixelv(mid).a < 0.1)
	check("words aren't a picture", Picture.from_bytes("hello there, this is not a picture at all".to_utf8_buffer()) == "")
	check("a file that isn't there isn't either", Picture.from_file(dir + "/nothing.png") == "")
	# what comes from another PC
	var big := Image.create(3000, 40, false, Image.FORMAT_RGB8).save_webp_to_buffer(true, 0.5)
	check("a picture that's too big is refused before it's unpacked", not Picture.safe(big) and Picture.texture({"pic": Marshalls.raw_to_base64(big), "cut": 0}) == null)
	var clean := func(pic: Variant) -> Dictionary: return Teams.clean_team({"look": {"logo": {"pic": pic, "cut": 77}}}).look.logo
	check("rubbish instead of a picture is dropped", not clean.call("<script>").has("pic") and not clean.call(5).has("pic") and not clean.call("A".repeat(70000)).has("pic") and clean.call("AAAA").cut == 2)
	var t := Teams.clean_team({"look": {"logo": {"pic": "AAAA"}}}); var l := Logo.new(); root.add_child(l); l.size = Vector2(90, 90); l.show_logo(t.look.logo, "ABC"); await process_frame; await process_frame
	check("and a broken one falls back to the drawn logo", not Logo.has_pic(t.look.logo)); l.queue_free()
	# the page
	var menu: Menu = main.menu
	main.made.teams.append(Teams.random_team(menu.maker.rule, menu.maker._names(), "Picture Test")); var x: Dictionary = main.made.teams[0]
	menu.maker.edit_team(x); menu.maker.team_tab = "logo"; menu.open("team"); await snap("before")
	menu.maker.use_picture(dir + "/nothing.png"); check("a bad file says so", menu.maker._pic_note.text == main.text.creator.pic_bad)
	root.files_dropped.emit(PackedStringArray([dir + "/a.png"])); await process_frame
	check("dropping a file on the window works", x.look.logo.get("pic", "") != "" and x.look.logo.badge == 7 and x.look.logo.cut == 1)
	var files := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="): for f in DirAccess.get_files_at(a.substr(4)): files.append(a.substr(4) + "/" + f)
	for f: String in files:
		var was: String = x.look.logo.pic; var t0 := Time.get_ticks_msec()
		x.look.logo.erase("pic"); menu.open("team"); menu.maker.use_picture(f); var took := Time.get_ticks_msec() - t0
		print("      %s: %s, %d letters, %d ms" % [f.get_file(), "used" if x.look.logo.has("pic") else "refused", str(x.look.logo.get("pic", "")).length(), took])
		if x.look.logo.has("pic"): await snap("page_" + f.get_file().get_basename())
		else: x.look.logo.pic = was
	if not files.is_empty(): menu.maker.use_picture(files[0].get_base_dir() + "/round.jpg")
	x.look.logo.badge = 1; menu.open("team"); await snap("shield")
	var over := menu._col.get_children().filter(func(b: Control) -> bool: return b.visible and b.get_global_rect().end.y > menu.get_viewport().get_visible_rect().size.y + 1.0)
	check("the page still fits", over.is_empty())
	x.look.logo.badge = 7
	menu.maker.team_tab = "jersey"; menu.open("team"); await snap("jersey")
	# saved, read back, sent
	main.save_made()
	var back: Dictionary = main.clean_made(JSON.parse_string(JSON.stringify({"players": [], "teams": main.made.teams.map(Wardrobe.full)})), 99, 99)
	check("it's still there after saving", back.teams[0].look.logo.pic == x.look.logo.pic and back.teams[0].look.logo.cut == x.look.logo.cut)
	var sent: Dictionary = Teams.clean_team(bytes_to_var(var_to_bytes(Wardrobe.full(x))))
	check("and after the trip to a friend", sent.look.logo.pic == x.look.logo.pic and sent.look.logo.cut == x.look.logo.cut and Logo.has_pic(sent.look.logo))
	main.opt.team = main.built_in; main.start_game(); check("and in a game", Logo.has_pic(Wardrobe.team(main.sim.m.teams[0]).logo))
	for k in 100: await process_frame
	await snap("game")
	main.hud._banner.show_it("GOAL!", "SOMEBODY", main.sim.m.teams[0], Color(x.shirt as String), Callable(), 9.0); await snap("banner")
	for f: String in ["a.png", "b.jpg", "c.webp"]: DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
	print("OWN LOGO: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
