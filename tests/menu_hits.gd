extends SceneTree
## The hitting row always fits the division, whatever you press and wherever you came from (playtest, R42: Men's, and stuck on Disabled).
## tests/h.sh menu_hits.gd [seed=1] [presses=600]
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func rows() -> Dictionary:
	var out := {}
	for r: Node in main.menu._col.find_children("*", "HBoxContainer", true, false):
		if r.get_child_count() == 5 and r.get_child(0) is Label: out[r.get_child(0).text] = r
	return out
func _go() -> void:
	var sd := 1; var presses := 600
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): sd = int(a.substr(5))
		if a.begins_with("presses="): presses = int(a.substr(8))
	for k in 5: await process_frame
	main.save_settings = false; var rng := RandomNumberGenerator.new(); rng.seed = sd; var w: Dictionary = main.text.menu; var log: Array[String] = []
	var p: Dictionary = Teams.of_kind(main.teams[0], "women").players[3].duplicate(); p.name = "Jodi Cole"; p.team = "any"; p.number = 36; main.made.players.append(p); main.made.teams.append(Teams.random_team(main.menu.maker.rule, main.menu.maker._names(), "Own mixed", "mixed")); main.list_teams()
	main.menu.open("quick")
	for n in presses:
		if rng.randf() < 0.06:
			var pg: String = ["quick", "quick", "host", "season", "cup", "couch", "settings", "home"][rng.randi() % 8]; main.menu._go_home() if pg == "home" else main.menu.open(pg); log.append("open " + pg)
		elif main.menu.page == "quick" and rng.randf() < 0.03: main.start_game(); await process_frame; main.show_menu(); main.menu.open("quick"); log.append("play a game")
		else:
			var r := rows(); if r.is_empty(): main.menu.open("quick"); continue
			var want: Array = r.keys().filter(func(k: String) -> bool: return k in [w.league, w.your_team, w.foe, w.contact, w.one_team, w.two_team]); if want.is_empty(): main.menu.open("quick"); continue
			var what: String = want[rng.randi() % want.size()]; var side: int = [1, 4][rng.randi() % 2]; (r[what].get_child(side) as Button).pressed.emit(); log.append("%s %s" % [what, "<" if side == 1 else ">"])
		var r := rows()
		if main.menu.page in ["quick", "host"] and r.has(w.contact):
			var shows: String = (r[w.contact].get_child(3) as Button).text; var div: String = (r[w.league].get_child(3) as Button).text; var mixed: bool = main.opt.league == "mixed"
			var right: String = w.contact_mixed if mixed else w["contact_" + main.opt.contact]
			if shows != right or div != w.leagues[main.opt.league]:
				bad += 1
				if bad < 4: print("FAIL  page %s: %s, %s - %s, hitting says %s, should be %s   after: %s" % [main.menu.page, div, main.teams[main.opt.team].name, main.teams[main.opt.foe].name, shows, right, ", ".join(log.slice(-8))])
	print("MENU HITS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
