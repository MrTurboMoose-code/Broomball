extends SceneTree
## Made players and teams are still there after closing the game. Run by tests/run.sh with LOCALAPPDATA pointed at a throwaway folder.
var bad := 0


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: bad += 1


func _initialize() -> void:
	if not "throwaway" in OS.get_environment("LOCALAPPDATA"):
		print("FAIL  not started with a throwaway folder"); quit(1); return
	_go.call_deferred()


func fresh() -> Node3D:
	var m: Node3D = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	return m


func _go() -> void:
	var one := fresh()
	await process_frame
	var rule := Creator.load_rules()
	var p := Teams.random_player(rule, one.menu.maker._names(), "RD", 0)
	p.name = "Zoë O'Brien"; p.gear.shoes = "flatfoot"; p.gear.sole_c = "#123456"; p.team = "any"
	one.made.players.append(p)
	one.made.teams.append(Teams.random_team(rule, one.menu.maker._names(), "Kept Team"))
	one.save_made()
	one.opt.team = one.built_in; one.save_options()
	one.new_season(); one.season.play_round([3, 1, false] if one.season.foe() != "" else []); one.save_season(); one.new_season("cup"); one.cup.play_round([3, 1, false]); one.save_season("cup"); var pools: String = str(one.cup.table(0)) + str(one.cup.table(1))
	var standings: String = str(one.season.table()); var next_foe: String = one.season.foe()
	var logo: Dictionary = one.made.teams[0].look.logo.duplicate()
	one.queue_free()
	await process_frame
	var two := fresh()
	await process_frame
	check("the player is still there", two.made.players.size() == 1 and two.made.players[0].name == "Zoë O'Brien" and two.made.players[0].gear.shoes == "flatfoot" and two.made.players[0].gear.sole_c == "#123456")
	check("ratings are the same", is_equal_approx(Teams.total(two.made.players[0]), Teams.total(p)))
	check("the team is still there, logo and all", two.made.teams.size() == 1 and two.made.teams[0].name == "Kept Team" and two.made.teams[0].look.logo.hash() == logo.hash())
	check("and still picked", two.opt.team == two.built_in)
	check("the season carries on where it was", two.season != null and str(two.season.table()) == standings and two.season.foe() == next_foe and two.season.d.mine == "Kept Team")
	check("so does the tournament", two.cup != null and two.cup.d.round == 1 and str(two.cup.table(0)) + str(two.cup.table(1)) == pools and "Kept Team" in two.cup.d.teams)
	two.made.teams.clear(); two.save_made()
	two.start_season_game() if two.season.foe() != "" else two.season.play_round()
	check("even with that team deleted", two.season.book.has("Kept Team"))
	two.queue_free()
	await process_frame
	var f := FileAccess.open(two.folder() + "/created.json" if is_instance_valid(two) else OS.get_environment("LOCALAPPDATA").replace("\\", "/") + "/BroomballGame/created.json", FileAccess.WRITE)
	f.store_string("{ this is not json"); f.close()
	f = FileAccess.open(OS.get_environment("LOCALAPPDATA").replace("\\", "/") + "/BroomballGame/season.json", FileAccess.WRITE); f.store_string("{\"mine\": 5}"); f.close()
	var three := fresh()
	await process_frame
	check("a broken file doesn't stop the game", three.made.players.is_empty() and three.opt.team < three.teams.size() and three.menu.visible and three.season == null)
	print("SAVING: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
