extends SceneTree
## A face from a photo: the right way up, dots land where they should, rubbish is dropped, and it never goes to a friend. Draws its own photo. godot --headless --path . -s tests/photo.gd -- --no-settings
class Spy extends Net:
	var said := []
	func _tell(kind: int, what: Variant, _to: Net.Guest = null) -> void: said.append([kind, what])
	func _begin(_s: Dictionary) -> void: pass
var main: Node3D
var bad := 0
const COLOURS := {"eye_l": Color(0.9, 0.2, 0.2), "eye_r": Color(0.9, 0.2, 0.2), "nose": Color(0.2, 0.8, 0.2), "mouth_l": Color(0.2, 0.3, 0.9), "mouth_r": Color(0.2, 0.3, 0.9), "chin": Color(0.9, 0.9, 0.2)}
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
## The same jpg with a phone's note in it that says which way is up
func noted(raw: PackedByteArray, way: int, small: bool) -> PackedByteArray:
	var t: Array = [0x49, 0x49, 42, 0, 8, 0, 0, 0, 1, 0, 0x12, 1, 3, 0, 1, 0, 0, 0, way, 0, 0, 0, 0, 0, 0, 0] if small else [0x4D, 0x4D, 0, 42, 0, 0, 0, 8, 0, 1, 1, 0x12, 0, 3, 0, 0, 0, 1, 0, way, 0, 0, 0, 0, 0, 0]
	var out := PackedByteArray([0xFF, 0xD8, 0xFF, 0xE1, 0, t.size() + 8]); out.append_array("Exif".to_ascii_buffer()); out.append_array(PackedByteArray([0, 0])); out.append_array(PackedByteArray(t)); out.append_array(raw.slice(2)); return out
func near(a: Color, b: Color, by := 0.2) -> bool: return absf(a.r - b.r) < by and absf(a.g - b.g) < by and absf(a.b - b.b) < by
func _go() -> void:
	main.save_settings = false
	for k in 5: await process_frame
	# which way is up: the red corner ends up top left
	var up := Image.create(90, 60, false, Image.FORMAT_RGB8); up.fill(Color.WHITE); up.fill_rect(Rect2i(0, 0, 30, 20), Color.RED)
	for way in range(1, 9):
		var im := up.duplicate() as Image                       # lay it down the way a phone would
		match way:
			2: im.flip_x()
			3: im.rotate_180()
			4: im.flip_y()
			5: im.flip_x(); im.rotate_90(COUNTERCLOCKWISE)
			6: im.rotate_90(COUNTERCLOCKWISE)
			7: im.flip_x(); im.rotate_90(CLOCKWISE)
			8: im.rotate_90(CLOCKWISE)
		var got := Picture.unpack(noted(im.save_jpg_to_buffer(0.95), way, way % 2 == 0))
		check("a photo lying the %d way comes out upright" % way, got != null and got.get_size() == Vector2i(90, 60) and near(got.get_pixel(8, 8), Color.RED), str(got.get_size()) if got else "none")
	check("a cut-off file does no harm", Picture.turned(noted(up.save_jpg_to_buffer(), 6, true).slice(0, 41)) in range(1, 9))
	# the dots, on a tilted face that isn't in the middle
	for head: String in ["m", "f", "g"]:
		var dots := {}
		for id: String in PhotoFace.DOTS: dots[id] = Vector2(310, 420) + ((PhotoFace.spot(head, id) - Vector2(0.5, 0.5)) * Vector2(420, 520)).rotated(0.15)
		var photo := Image.create(640, 820, false, Image.FORMAT_RGB8); photo.fill(Color(0.8, 0.6, 0.5))
		for id: String in COLOURS: photo.fill_rect(Rect2i(Vector2i(dots[id]) - Vector2i(11, 11), Vector2i(22, 22)), COLOURS[id])
		var face := PhotoFace.make(photo, dots, head); var flat := Image.new(); flat.load_webp_from_buffer(Marshalls.base64_to_raw(face.pic)); var off := []
		for id: String in COLOURS:
			if not near(flat.get_pixelv(Vector2i(PhotoFace.spot(head, id) * 256.0)), COLOURS[id], 0.25): off.append([id, flat.get_pixelv(Vector2i(PhotoFace.spot(head, id) * 256.0))])
		check("every dot lands on its place (%s)" % head, off.is_empty(), str(off))
		check("  small enough to keep", (face.pic as String).length() < Teams.PIC_MOST and Teams._photo(face) == face, "%d letters" % (face.pic as String).length())
	# a page to drag on
	var dir: String = main.folder() + "/test_pics"; DirAccess.make_dir_recursive_absolute(dir)
	var pic := Image.create(300, 400, false, Image.FORMAT_RGB8); pic.fill(Color(0.8, 0.6, 0.5)); pic.save_jpg(dir + "/face.jpg", 0.9)
	var c: Creator = main.menu.maker; var p := Teams.random_player(c.rule, c._names(), "C", 0); p.team = "any"; p.name = "Photo Person"; p.number = 61; main.made.players.append(p); c.edit_player(p, -1); c.tab = "body"; main.menu.open("player")
	c.use_photo(dir + "/nothing.jpg"); check("a file that can't be used says so", c._ask.text == main.text.creator.photo_bad and not p.has("photo"))
	root.files_dropped.emit(PackedStringArray([dir + "/face.jpg"])); await process_frame; await process_frame
	check("dropping a photo opens the page", main.menu.page == "photo" and p.has("photo"))
	var page: PhotoDots = main.menu._col.find_children("*", "PhotoDots", true, false)[0]; var was: String = p.photo.pic; var before: Vector2 = page.dots.nose
	var at := page._on("nose"); var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = at; page._gui_input(e)
	var mv := InputEventMouseMotion.new(); mv.position = at + Vector2(15, 0); page._gui_input(mv); var jumped: Vector2 = page.dots.nose; mv.position += Vector2(20, 12); page._gui_input(mv); e = e.duplicate(); e.pressed = false; page._gui_input(e)
	check("a dot doesn't jump when it's picked up", jumped.distance_to(before) < 0.01)
	check("a dot can be dragged and the face changes with it", page.dots.nose.x > before.x + 5.0 and page.touched == ["nose"] and p.photo.pic != was)
	var chin: Vector2 = page.dots.chin; at = page._on("eye_r"); e.pressed = true; e.position = at; page._gui_input(e); mv.position = at; page._gui_input(mv); mv.position = at + Vector2(30, 0); page._gui_input(mv); e.pressed = false; page._gui_input(e)
	check("moving an eye takes the dots along that nobody has touched", page.dots.chin.y > chin.y + 10.0 and page.dots.nose.x > before.x + 5.0)
	main.menu.open("player")
	# eyes: blue or brown from the photo
	for blue in [false, true]:
		var im := Image.create(400, 500, false, Image.FORMAT_RGB8); im.fill(Color(0.8, 0.6, 0.5)); var d := PhotoFace.start(Vector2(400, 500))
		for id: String in ["eye_l", "eye_r"]: im.fill_rect(Rect2i(Vector2i(d[id]) - Vector2i(12, 12), Vector2i(24, 24)), Color(0.35, 0.5, 0.65) if blue else Color(0.35, 0.2, 0.12))
		check("%s eyes are seen" % ["brown", "blue"][int(blue)], PhotoFace.make(im, d, "m").eyes == ["brown", "blue"][int(blue)])
	# the camera button (the camera app itself only exists on a phone)
	check("no camera button on a PC", not c.has_camera and not c.camera.ask())
	c.has_camera = true; main.menu.open("player"); var words: Array = main.menu._col.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	check("on a phone there is one", main.text.creator.photo_take in words); p.erase("photo")
	c.camera.waiting = true; for k in 5: c.poll(0.3)
	check("coming back without a photo changes nothing", main.menu.page == "player" and not p.has("photo"))
	pic.save_jpg(PhoneCamera.FILE, 0.9); for k in 3: c.poll(0.3)
	check("a photo from the camera opens the page", main.menu.page == "photo" and p.has("photo"))
	check("... and the camera's file is thrown away", not FileAccess.file_exists(PhoneCamera.FILE)); main.menu.open("player"); c.has_camera = false
	# rubbish in the file
	for junk: Variant in [5, "x", {"pic": 5}, {"pic": "<b>"}, {"pic": "A".repeat(70000)}, {}]: check("rubbish is dropped: %s" % str(junk).left(12), not Teams.clean_player({"photo": junk}).has("photo"))
	var odd := Teams.clean_player({"photo": {"pic": "AAAA", "tone": "nope", "long": 99}}); var f := Figure.new(); f.wear(main.teams[0], odd, [Color.RED, Color.WHITE]); root.add_child(f); await process_frame
	check("a broken one falls back to the usual face", odd.photo.long <= 1.0 and PhotoFace.texture(odd.photo) == null and PhotoFace.wear(odd.photo, "m", 0, false).is_empty()); f.queue_free()
	check("it's kept with the player", Teams.clean_player(JSON.parse_string(JSON.stringify(main._plain(p)))).photo.pic == p.photo.pic)
	# a friend never gets it
	var t := Teams.random_team(c.rule, c._names(), "Photo Team"); t.players[2].photo = p.photo.duplicate(); t.goalie.photo = p.photo.duplicate(); main.made.teams.append(t); main.save_made(); main.opt.team = main.teams.size() - 1
	var spy := Spy.new(); spy.main = main; spy.host = true; spy.guests.append(Net.Guest.new()); spy.start_match()
	var start: Array = spy.said.filter(func(x: Array) -> bool: return x[0] == Net.Msg.START)
	check("starting a game sends no photo", start.size() == 1 and not '"photo"' in str(start[0][1]) and str(start[0][1]).contains("Photo Team"))
	check("... and they're still here", t.players[2].has("photo") and p.has("photo"))
	var hello := spy.hello(); check("saying hello doesn't either", not '"photo"' in str(hello) and str(hello).contains("Photo Person") and str(hello).contains("Photo Team"))
	var back: Dictionary = start[0][1].home; main.put_photos_back(back)
	check("your own people get theirs back on your side", back.goalie.has("photo") and back.players[2].has("photo"))
	back.players[2].number = 99; main.put_photos_back(back); check("... also with another number, because your own player has theirs", back.players[2].has("photo") and not back.players[3].has("photo"))
	var sly: Dictionary = main.side(0, false).duplicate(true); sly.players[0].photo = p.photo.duplicate(); main.put_photos_back(sly); check("a friend can't send you one", not sly.players[0].has("photo"))
	print("PHOTO: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
