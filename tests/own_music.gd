extends SceneTree
## Songs from the music folder are found and sorted. godot --headless --path . -s tests/own_music.gd -- <folder>
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var s := Sounds.new(); root.add_child(s); await process_frame
	var at := OS.get_cmdline_user_args()[-1]
	s.own_music(at + "/nothing here"); var same: bool = s.tunes.stop.size() == 7
	s.own_music(at)
	var ok: bool = same and s.tunes.stop.size() == 1 and s.tunes.stop[0] is AudioStreamMP3 and s.tunes.goal.size() == 1 and s.tunes.goal[0] is AudioStreamOggVorbis and s.tunes["break"].size() == 2 and s.tunes.stop[0].get_length() > 5.0
	print("OWN MUSIC: ", "ALL PASSED" if ok else "FAILED %s" % s.tunes); quit(int(not ok))
