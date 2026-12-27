extends SceneTree
## Long names: on the back of a jersey, in the creator, on the plate, the banner and the sheet. Pictures: tests/g.sh long_names.gd
var main: Node3D
const WHO := ["Bo Li", "Jonathan Gallagher-Fitzroy", "Alexandria Papadopoulos", "Jean-Christophe Van der Westhuizen", "Christopher St. Germain", "Maximiliana Featherstonehaugh-Smythe"]
var bad := 0


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for k in 40: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/names_%s.png" % nm)


func _go() -> void:
	for k in 5: await process_frame
	check("the last name goes on the back", WHO.map(Teams.last_name) == ["Li", "Gallagher-Fitzroy", "Papadopoulos", "Van der Westhuizen", "St. Germain", "Featherstonehaugh-Smythe"], str(WHO.map(Teams.last_name)))
	check("a long name is kept whole", WHO.all(func(x: String) -> bool: return Teams.clean_player({"name": x}).name == x))
	var t: Dictionary = Wardrobe.full(main.side(0, true))
	for k in WHO.size(): t.players[k].name = WHO[k]
	t.players[5].name = WHO[3]
	var view := Duel.new(); var layer := CanvasLayer.new(); layer.layer = 50; root.add_child(layer); layer.add_child(view); view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var looks: Array = main.shirts(t, main.teams[1])
	for k in [0, 1, 3, 5]:
		t.players[3].name = WHO[k]; view.show_kit(t, looks[0], false); await snap("back%d" % k)
	layer.queue_free()
	main.menu.open("my_players"); main.menu.maker.player = Teams.clean_player({"name": WHO[3]}); main.menu.maker.tab = "who"; main.menu.open("player"); await snap("creator")
	t.players[3].name = WHO[3]; t.players[0].name = WHO[5]
	main.opt.scenes = false; Teams.finish(t)
	main.begin(main._my_rules(), t, main.teams[1], [0], "medium", 5)
	await snap("play")
	for at in 5: main.tally.of(0, at).g = 5 - at
	main.sim.m.score[0] = 3; main.hud.game_over(main.sim, 0); await snap("sheet")
	print("LONG NAMES: %s" % ("ALL PASSED" if bad == 0 else "%d FAILED" % bad)); quit(mini(bad, 1))
