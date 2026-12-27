class_name Sounds
extends Node
## Plays the generated sounds. Swap any by dropping a .wav with the same name in assets/sounds, or in the "sounds" folder beside your settings (no rebuild).
## name_2, name_3 and so on are other takes of the same sound: a different one each time. The list of names and what they are: SOUNDS.md

const NAMES: Array[String] = ["tap", "strike", "kick", "bounce", "board", "glass", "post", "net", "whistle", "buzzer",
	"step", "squeak", "fall", "whiff", "save", "hand", "body", "hit", "tip", "cheer", "crack",
	"ooh", "groan", "clap", "horn", "rap", "pat", "slide", "chant5", "chant4", "chant3", "chant2", "chant1"]

var _streams := {}                      # name -> every take of it
var _took := {}                         # which take was last
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
var count := {}                         # for the tests
var heard: Array = []                   # [name, power] since the tape last took them: a kept highlight has its sounds too
var _hum: AudioStreamPlayer
var _crowd: AudioStreamPlayer
var _crowd_level := 0.5
var house := 1.0                       # how many people came: fewer make less noise
var _crowd_now := 0.0

## Arena music for stoppages, goals and breaks. Files are assets/music/<kind>_<n>.ogg
const MUSIC := {"stop": 7, "break": 2, "goal": 1}
var tunes := {"stop": [], "break": [], "goal": []}
var playing := ""                       # which kind is on now
var _song: AudioStreamPlayer
var _horn: AudioStreamPlayer            # its own, or the next sixteen little sounds would cut it off
var _song_level := 0.5
var _song_fade: Tween
var _song_last := {}


func _ready() -> void:
	for nm in NAMES:
		var takes: Array[AudioStream] = [load("res://assets/sounds/%s.wav" % nm)]
		for k in range(2, 10):
			var more := "res://assets/sounds/%s_%d.wav" % [nm, k]
			if ResourceLoader.exists(more):
				takes.append(load(more))
		_streams[nm] = takes
	for k in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	var hum := AudioStreamPlayer.new()
	_hum = hum
	var w: AudioStreamWAV = load("res://assets/sounds/arena.wav")
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(w.get_length() * w.mix_rate)
	hum.stream = w
	hum.volume_db = -34.0
	add_child(hum)
	hum.play()
	_song = AudioStreamPlayer.new()
	for nm: String in ["Music", "Stands"]:                # Stands: the crowd and the horn
		if AudioServer.get_bus_index(nm) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, nm)
	_song.bus = "Music"
	add_child(_song)
	_horn = AudioStreamPlayer.new()
	_horn.bus = "Stands"
	add_child(_horn)
	for kind: String in MUSIC:
		for k in int(MUSIC[kind]):
			tunes[kind].append(load("res://assets/music/%s_%d.ogg" % [kind, k + 1]))
	_crowd = AudioStreamPlayer.new()
	var c: AudioStreamWAV = load("res://assets/sounds/crowd.wav")
	c.loop_mode = AudioStreamWAV.LOOP_FORWARD
	c.loop_end = int(c.get_length() * c.mix_rate)
	_crowd.stream = c
	_crowd.volume_db = -80.0
	_crowd.bus = "Stands"
	add_child(_crowd)
	_crowd.play()


## 0 to 100 each. The crowd has its own setting so it can be turned right off.
func set_volume(all: int, crowd: int) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(all / 100.0, 0.0001)))
	AudioServer.set_bus_mute(0, all <= 0)
	_crowd_level = crowd / 100.0


## Your own recordings, by the names in SOUNDS.md: tap.wav, tap_2.wav... Yours take the place of all the built-in takes of that sound.
func own_sounds(folder: String) -> void:
	var mine := {}
	for nm in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		var s := _open(folder + "/" + nm)
		var id := nm.get_basename().to_lower()
		if id.length() > 2 and id[-2] == "_" and id[-1].is_valid_int():
			id = id.left(-2)
		if s and _streams.has(id):
			if not mine.has(id):
				mine[id] = [] as Array[AudioStream]
			mine[id].append(s)
		elif s is AudioStreamWAV and id in ["crowd", "arena"]:          # these two go round and round
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
			var p := _crowd if id == "crowd" else _hum
			p.stream = s
			p.play()
	_streams.merge(mine, true)


static func _open(at: String) -> AudioStream:
	match at.get_extension().to_lower():
		"mp3": return AudioStreamMP3.load_from_file(at)
		"ogg": return AudioStreamOggVorbis.load_from_file(at)
		"wav": return AudioStreamWAV.load_from_file(at)
	return null


## Your own songs: any .mp3, .ogg or .wav in this folder. Names starting with goal or break are for those, the rest are for stoppages.
func own_music(folder: String) -> void:
	var mine := {"stop": [], "break": [], "goal": []}
	for nm in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		var s := _open(folder + "/" + nm)
		if s:
			mine["goal" if nm.to_lower().begins_with("goal") else ("break" if nm.to_lower().begins_with("break") else "stop")].append(s)
	for kind: String in mine:
		if not (mine[kind] as Array).is_empty():
			tunes[kind] = mine[kind]


func set_music(level: int) -> void:
	_song_level = level / 100.0
	if playing != "":
		_song.volume_db = _song_db()
	if level <= 0:
		hush(0.1)


## The music, the crowd and the horn go down while the announcer talks.
func duck(on: bool, dt: float) -> void:
	for nm: String in ["Music", "Stands"]:
		var at := AudioServer.get_bus_index(nm)
		var to := float(Announcer.book.timing["duck" if nm == "Music" else "duck_stands"]) if on else 0.0
		AudioServer.set_bus_volume_db(at, move_toward(AudioServer.get_bus_volume_db(at), to, dt * (90.0 if on else 25.0)))


func _song_db() -> float:
	return linear_to_db(maxf(_song_level * 0.8, 0.0001))


## Something different from last time, straight in on the beat.
func music(kind: String, wait := 0.0) -> void:
	if _song_level <= 0.0 or (tunes[kind] as Array).is_empty():
		return
	var n := randi() % (tunes[kind] as Array).size()
	if n == int(_song_last.get(kind, -1)):
		n = (n + 1) % (tunes[kind] as Array).size()
	_song_last[kind] = n
	playing = kind
	count["music_" + kind] = count.get("music_" + kind, 0) + 1
	if _song_fade:
		_song_fade.kill()
	_song.stop()
	_song.stream = tunes[kind][n]
	_song.volume_db = _song_db()
	_song_fade = create_tween()
	_song_fade.tween_interval(maxf(wait, 0.01))
	_song_fade.tween_callback(_song.play)


func hush(seconds := 0.7) -> void:
	if playing == "":
		return
	playing = ""
	if _song_fade:
		_song_fade.kill()
	_song_fade = create_tween()
	_song_fade.tween_property(_song, "volume_db", -50.0, seconds)
	_song_fade.tween_callback(_song.stop)


## `heat`: 0 calm, 1 on the edge of their seats.
func crowd(heat: float, on: bool, dt: float) -> void:
	var to := _crowd_level * lerpf(0.05, 0.16, heat) * house if on else 0.0
	_crowd_now = lerpf(_crowd_now, to, 1.0 - exp(-dt * 1.5))
	_crowd.volume_db = linear_to_db(maxf(_crowd_now, 0.0001))


func cheer(size: float) -> void:
	if _crowd_level > 0.0:
		play("cheer", clampf(size * _crowd_level * house, 0.0, 1.0), 1500)


## What the people in the stands do: ooh, groan or clap. Follows the crowd setting.
func stands(what: String, size: float) -> void:
	if _crowd_level > 0.0:
		play(what, clampf(size * _crowd_level * house, 0.0, 1.0), 1800)


## Everybody counts down the last five seconds.
func chant(n: int) -> void:
	if _crowd_level > 0.0:
		play("chant%d" % n, clampf(1.1 * _crowd_level * house, 0.0, 1.0))


## The goal horn.
func horn(loud: float) -> void:
	count["horn"] = count.get("horn", 0) + 1
	heard.append(["horn", loud])
	_horn.stream = (_streams.horn as Array).pick_random()
	_horn.volume_db = linear_to_db(maxf(loud, 0.0001))
	_horn.play()


func play(nm: String, power := 1.0, gap := 40) -> void:
	var now := Time.get_ticks_msec() if Filming.filming() == "" else Engine.get_process_frames() * 1000 / 60      # a film isn't made at the speed it's shown
	if now - int(_last.get(nm, -1000)) < gap:
		return
	_last[nm] = now
	count[nm] = count.get(nm, 0) + 1
	if heard.size() < 24:
		heard.append([nm, power])
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	var takes: Array = _streams[nm]
	var n := randi() % takes.size()
	if takes.size() > 1 and n == int(_took.get(nm, -1)):
		n = (n + 1) % takes.size()
	_took[nm] = n
	p.stream = takes[n]
	p.volume_db = lerpf(-24.0, -3.0, sqrt(clampf(power, 0.0, 1.0)))
	p.pitch_scale = randf_range(0.94, 1.06)
	p.bus = &"Stands" if nm in ["cheer", "ooh", "groan", "clap"] or nm.begins_with("chant") else &"Master"
	p.play()
