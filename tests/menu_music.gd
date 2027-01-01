extends SceneTree
## Music behind the menus (playtest, R48): it plays there, goes on with another song, stops for a game, comes back after, and follows the Music setting.
var main: Node3D
var bad := 0
func _initialize() -> void: main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void: print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func wait(n: int) -> void: for k in n: await process_frame
func _go() -> void:
	var s: Sounds = main.sounds
	await wait(20)
	check("three songs, all long", s.tunes.menu.size() == 3 and (s.tunes.menu as Array).all(func(a: AudioStream) -> bool: return a.get_length() > 60.0))
	check("plays behind the menu", s.playing == "menu" and s._song.playing); var loud := s._song.volume_db
	var one := s._song.stream; s._song.stop(); await wait(5)
	check("the next song after it", s._song.playing and s._song.stream != one)
	main.opt.music = 0; s.set_music(0); await wait(30); check("not with the music off", s.playing == "" and not s._song.playing)
	main.opt.music = 50; s.set_music(50); await wait(10); check("and back on", s.playing == "menu")
	main.start_practice(); await wait(200); check("not in practice", s.playing != "menu" and not s._song.playing)
	main.show_menu(); await wait(10); check("back in the menu", s.playing == "menu" and s._song.playing)
	s.music("stop"); check("quieter than in the arena", s._song.volume_db > loud + 5.0, "%.0f and %.0f dB" % [loud, s._song.volume_db])
	print("MENU MUSIC: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
