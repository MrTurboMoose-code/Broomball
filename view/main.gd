extends Node3D
## Shows the game and feeds it the controls. The game itself is in sim/, online play in net/.

var sim: Sim
var brain: Brain                        # the computer players (null in practice and when we're the guest online)
var net: Net                            # online game, or null
var controls := Controls.new()
var hud: Hud
var menu: Menu
var sounds: Sounds
var announcer: Announcer
var cam: Camera3D
var env: Environment
var arena: Arena
var sun: DirectionalLight3D
var actors: Array[Actor] = []
var keepers: Array[Actor] = []
var ball: Node3D
var ball_mesh: MeshInstance3D
var ball_dot := Color.WHITE                  # on the small map
var ball_shadow: MeshInstance3D
var land_ring: MeshInstance3D
var draw_ring: MeshInstance3D                 # round the face-off dot: orange = wait, green = now, red = you went too early
var _draw_dots: Array[MeshInstance3D] = []     # and from there to who gets it
var aim_mark: MeshInstance3D
var aim_marks: Array[MeshInstance3D] = []      # the others' on this PC
var scripted2: Callable
var broken: Broken
var puffs: CPUParticles3D
var spray: CPUParticles3D
var officials: Officials
var benches: Benches
var sun2: DirectionalLight3D

var balance: Dictionary = {}
var defaults: Dictionary = {}
var rules: Dictionary = {}
var teams: Array = []
var skills: Dictionary = {}
var text: Dictionary = {}
var people: Dictionary = {}
var ids: Array[String] = []
var scripted: Callable                  # tests put a function here to play instead of a person
var save_settings := true
var film: Filming                      # makes a video file of a kept highlight
var scene: Cutscene                     # before the first face-off or after the last buzzer, or null
var _scene_wait := 0.0                  # seconds until the one after the game starts
var _keep_night := false
var _night := "game"                    # game, semi or final: how many people come
var _event := ""                        # what game this is, for the writing on it
var _for_cup := false
var _sheet := []                        # what the game-over sheet needs, kept until the scene is over
var mode := ""                          # demo (behind the menu), practice, game
var me := 0                             # which person I am: 0, or 1 and up as a guest online
var others: Array[Controls] = []        # the other people on this PC: up to three (playtest, 0.44)
var second: Controls:                   # the first of them, if there is one
	get: return others[0] if others else null
var scripted_all: Callable              # tests: plays for everybody here, asked with who and the game
var pad_last := false                   # the last thing touched was a gamepad
var fake_pads: Array[int] = []          # for the tests
var phone := false                      # an Android phone: on-screen controls, bigger rows, lighter graphics
var flip := 1.0                         # which way the camera looks
## Everything the menus remember. Saved in settings.json.
var opt := {"golf_swing": false, "shooter": "steady", "goalie": "", "team": 0, "foe": 1, "clubs": 8, "skill": "medium", "minutes": 5, "league": "men", "contact": "big", "defence": "mixed", "place": "mix", "ice": "mix", "ball": "orange", "quality": "high", "code": "", "side": "against", "camera": "normal", "replay": true, "save_replay": true, "best": true, "scenes": true, "volume": 80, "crowd": 50, "bright": 100, "stay": -1, "auto": true, "fair": false, "again": false, "evened": false, "easy": false, "saver": false, "music": 50, "announcer": "all", "injuries": true, "hit_others": true, "fights": true, "hand_a": "keys", "hand_b": "pad1", "hand_c": "off", "hand_d": "off", "side_a": 0, "side_b": 1, "side_c": 0, "side_d": 1, "name": "", "lab": false, "silly": false, "silly_mode": "classic", "own_keys": {}, "own_pad": {}}

const LEVELS: Array[String] = ["easy", "medium", "hard"]

var runner: Figure:                     # practice player, for the tests
	get: return actors[0].fig
var _swing: String:
	get: return actors[0].swing
	set(v): actors[0].swing = v
var _age: float:
	get: return actors[0].age

var HOME: Dictionary = Figure.looks().home_view      # and further back too with the ball deep in your own end
var DEEP: Dictionary = Figure.looks().deep_view      # the camera further back while your team has it in their end
var _deep := 0.0                          # how much of that right now
## How the hall is lit. Numbers are in data/looks.json.
var LIGHT: Dictionary = Figure.looks().light
var _ball_was := Vector3.ZERO
var _ball_off := Vector3.ZERO
var _ball_v := Vector3.ZERO              # how fast it went just before this tick
var _shake := 0.0
var _look := Vector3.ZERO
var _back := Vector3(-15.2, 10.6, 0)
var _fov := 48.0
var _up := 0.4
var _goal_who := -1
var _pass_to := [-1, -1, -1, -1]        # who'd get a pass right now, from each of the people here
var _play_t := 9.0                      # how long since the ball dropped
var _goal_at := 0
var _goal_x := Rink.GOAL_X
var _goal_n := 0                        # which tick of the tape it was, and the tape around it, kept while they celebrate
var _goal_tape: Array = []
var _skip_party := false
var _hurt := false
var _party_cut := false                  # the camera has gone round to the front of the scorer
var _net_cut := false                    # and before that, to the net
static var goals: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/goals.json"))
var _tape: Array[Dictionary] = []
var _replay := -1.0                     # which tick of the tape is showing, or -1
var _replay_end := 0.0
var _replay_cam := 0                    # 0 to 2: which set of angles for a goal, 3 a foul, 4 the ball breaking, 5 somebody hurt, 8 a save (6 and 7 are scenes, for the friend online)
var _angles: Array = []                 # the angles of a goal's replay, and which one is on
var _angle := 0
var _replay_side := 1.0
var _replay_fresh := true
var _ticks := 0.0                        # steps of the game so far, and which moment the last picture showed
var _drawn_at := 0.0
var between := -1.0                     # tests: how far the picture is between two steps of the game, instead of asking the engine
var _called := false                    # this whistle has had its scene
var _foul_at := 0
var _off_seen := {}                    # the same for an offside that may still be waved off
var _hand_n := -999                     # when somebody last had a hand on the ball
var _foul_on := -1                      # who it was done to
var _mark := 80                         # which tick of the tape it happened on
var _foul := {}                         # the last foul: who, when on the tape, and the tape of it once there's enough
var _save := {}                         # the best save since the last whistle: when on the tape, how good, which net, and the tape of it
var best: Highlights                    # the best plays of this game, and the ones you kept
var _reel: Array[Dictionary] = []       # what's being shown of them, and which one is on
var _friends_best := false              # online: what the host has stopped for is the best plays
var _reel_kind := ""                    # half, game, one (from the list after a game) or kept (from the menu)
var _reel_n := 0
var _reel_t := 0.0
var _reel_done := 0                     # the half that has had its best plays
var _save_keeper := 0
var _save_way := 0                      # which of the camera angles
var _ago := 0                            # online: how many ticks back the thing we're being told about happened
var _taped := 0                         # ticks recorded since the program started
var built_in := 8                       # how many of `teams` came with the game; your own come after
var hats: Hats                          # on the ice after a hat trick
var _hats_wait := 0.0                    # the game waits this much longer for them
var tally: Tally                        # who did what this game
var season: Season                      # yours, saved in season.json, or null
var cup: Season                         # the same for a weekend tournament, saved in tournament.json
var playing := ""                       # "season" or "cup" if this game counts for one
var made := {"players": [], "teams": []}  # yours, saved in created.json
var guests := {"players": [], "teams": []} # your friends', while they're connected
var _save_in := -1.0
var _last_ctrl := {}


func _ready() -> void:
	phone = OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args()
	if phone:
		RenderingServer.frame_post_draw.connect(_speed.picture_done)
		var set_up: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/phone.json"))
		opt.quality = phone_start(set_up, PhoneSpeed.memory())
		opt.easy = set_up.simple
		_timed = -600
		Engine.max_fps = int(set_up.most_fps)          # keeps it cool, and the battery going
	best = Highlights.new(self)
	defaults = Sim.load_balance()
	balance = defaults.duplicate()
	if "--no-settings" in OS.get_cmdline_user_args():
		save_settings = false
	if save_settings:
		_load_tuning()
	rules = Match.load_rules()
	for a in OS.get_cmdline_user_args():           # any test in another rink: --place=lake --ice=snowy
		if a.begins_with("--place=") and rules.places.has(a.substr(8)):
			rules.place = a.substr(8)
		elif a.begins_with("--ice=") and rules.rinks.has(a.substr(6)):
			rules.rink = a.substr(6)
	teams = Teams.load_all()
	built_in = teams.size()
	skills = Brain.load_skills()
	text = JSON.parse_string(FileAccess.get_file_as_string("res://data/text.json"))
	Controls.names = text.button_names
	Controls.menu_buttons()
	people = JSON.parse_string(FileAccess.get_file_as_string("res://data/shooters.json"))
	for id: String in people:
		if not id.begins_with("_"):
			ids.append(id)
	_load_made()
	_load_options()
	season = Season.from(_read("season.json"), teams.slice(0, built_in))
	cup = Season.from(_read("tournament.json"), teams.slice(0, built_in))
	if cup and not cup.weekend():
		cup = null
	_build_world()
	hud = Hud.new()
	hud.text = text
	hud.tune = balance
	hud.main = self
	hud.defaults = defaults
	add_child(hud)
	hud.style_pressed.connect(next_style)
	hud.shooter_pressed.connect(next_shooter)
	hud.goalie_pressed.connect(next_goalie)
	hud.tuned.connect(func() -> void: _save_in = 0.5)
	lab = Lab.new()                               # hidden: see the top of lab.gd
	lab.main = self
	hud.pause.add_child(lab)
	hud.leave_pressed.connect(show_menu)
	hud.pause_pressed.connect(pause_game)
	hud.again_pressed.connect(_again)
	controls.touch = hud.touch
	menu = Menu.new()
	menu.main = self
	add_child(menu)
	sounds = Sounds.new()
	add_child(sounds)
	announcer = Announcer.new()
	announcer.main = self
	announcer.how = opt.announcer
	add_child(announcer)
	controls.using_pad = not Input.get_connected_joypads().is_empty()
	if controls.using_pad:
		controls.pad = Input.get_connected_joypads()[0]
	pad_last = controls.using_pad
	Input.joy_connection_changed.connect(_pads_changed)
	set_quality(opt.quality)
	sounds.set_volume(opt.volume, opt.crowd)
	sounds.set_music(opt.music)
	if save_settings:
		sounds.own_music(folder() + "/music")
		sounds.own_sounds(folder() + "/sounds")
		announcer.own_names(folder() + "/announcer")
	film = Filming.new()
	film.main = self
	add_child(film)
	show_menu()
	if opt.scenes and save_settings and DisplayServer.get_name() != "headless" and Filming.filming() == "" or "--intro" in OS.get_cmdline_user_args():
		open_intro()
	if Filming.filming() != "":                    # a second copy, off the screen, that only films one highlight
		save_settings = false
		opt.auto = false
		sounds.set_volume(100, 70)                 # whatever the settings are: whoever gets the video has their own volume
		set_quality("high")
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)
		set_process_input(false)
		set_process_unhandled_input(false)
		watch_kept(Filming.filming(), Filming.angle())
		if mode != "kept":
			get_tree().quit(1)


# ---------------------------------------------------------------- starting things
func show_menu() -> void:
	lab.stop()
	announcer.stop()
	if net:
		net.close()
		net = null
	hud.close_all()
	playing = ""
	me = 0
	others = []
	controls.only = ""
	_start_demo()
	menu.open("home")


func _start_demo() -> void:             # the computer plays itself behind the menu
	mode = "demo"
	if Rink.small() or arena.small or arena.dome > 0.0:      # back from a silly one
		_go_to("arena", "cold")
	var a := randi() % teams.size()
	var b := (a + 1 + randi() % 7) % teams.size()
	var r := rules.duplicate()
	r.contact = contact_now()
	sim = Match.create(balance, r, Teams.of_kind(teams[a], opt.league), Teams.of_kind(teams[b], opt.league), randi() % 100000)
	sim.human_team = []
	sim.ctrl = []
	brain = Brain.new(skills.medium, skills.medium, randi())
	_people_on()


func start_practice() -> void:
	lab.stop()
	announcer.stop()
	mode = "practice"
	others = []
	controls.only = ""
	controls.side_on = false
	_go_to("arena", "cold")
	sim = Sim.new(balance, 7)
	brain = null
	_apply_choices(false)
	_people_on()
	menu.close()


func start_game() -> void:
	var r := _my_rules()
	r.contact = contact_now()
	r.league = opt.league
	begin(r, side(opt.team, true), side(opt.foe, false), [0], opt.skill, randi() % 1000000)
	if scenes_on():
		open_scene("start")


## One of the modes behind the secret button (data/silly.json).
func start_silly(id: String) -> void:
	var r := _my_rules()
	r.contact = contact_now()
	r.league = opt.league
	Silly.rules_for(r, id)
	begin(r, side(opt.team, true), side(opt.foe, false), [0], opt.skill, randi() % 1000000)
	if scenes_on():
		open_scene("start")


## Two to four people on this PC, split over the teams any way they like.
func start_couch() -> void:
	fix_hands()
	var r := _my_rules()
	r.stay = -1
	r.contact = contact_now()
	r.league = opt.league
	var more: Array[Controls] = []
	var on: Array[int] = []
	for k in HANDS.size():
		if opt[HANDS[k]] == "off":
			continue
		var c := controls if k == 0 else Controls.new()
		_give_hand(c, opt[HANDS[k]])
		if k > 0:
			more.append(c)
		on.append(clampi(opt[SIDES[k]], 0, 1))
	begin(r, side(opt.team, true), side(opt.foe, false), on, opt.skill, randi() % 1000000, more)
	if scenes_on():
		open_scene("start")


func pads() -> Array[int]:
	return fake_pads if not fake_pads.is_empty() else Input.get_connected_joypads()


const HANDS := ["hand_a", "hand_b", "hand_c", "hand_d"]      # what each of the four plays with: keys, pad1 and up, or off
const SIDES := ["side_a", "side_b", "side_c", "side_d"]      # and for which team

## What people here can play with: the keyboard, or one of the gamepads that are plugged in.
func hands_here() -> Array[String]:
	var all: Array[String] = ["keys"]
	for k in mini(pads().size(), 8):
		all.append("pad%d" % (k + 1))
	return all


## Is there room for this one? Always for the first; the others need something left to play with, and nobody comes before the one above.
func can_join(k: int) -> bool:
	return k < 1 or hands_here().size() > k and opt[HANDS[k - 1]] != "off"


## Never the same thing twice, and never one that isn't there. The first two always play. last: who chose last, and so keeps their choice.
func fix_hands(last := 0) -> void:
	var here := hands_here()
	var used: Array[String] = []
	var order: Array[int] = [last]
	for k in HANDS.size():
		if k != last:
			order.append(k)
	for k in order:
		if opt[HANDS[k]] in here and opt[HANDS[k]] not in used:
			used.append(opt[HANDS[k]])
		else:
			opt[HANDS[k]] = "off"
	for k in 2:
		if opt[HANDS[k]] != "off":
			continue
		for w: String in here.slice(1) + ["keys"]:                 # a gamepad before the keyboard
			if w not in used:
				opt[HANDS[k]] = w
				used.append(w)
				break
		for from: int in ([3, 2] if last != 3 else [2, 3]):        # nothing left: from whoever doesn't have to play
			if opt[HANDS[k]] == "off" and opt[HANDS[from]] != "off":
				opt[HANDS[k]] = opt[HANDS[from]]
				opt[HANDS[from]] = "off"
	if opt.hand_c == "off" and opt.hand_d != "off":                # no gap: Player 4 becomes Player 3
		opt.hand_c = opt.hand_d
		opt.side_c = opt.side_d
		opt.hand_d = "off"


## Somebody picks what they play with. Whoever had it gets what they had.
func pick_hand(k: int, what: String) -> void:
	for o: String in HANDS:
		if o != HANDS[k] and what != "off" and opt[o] == what:
			opt[o] = opt[HANDS[k]]
	opt[HANDS[k]] = what
	_own_hands = true
	fix_hands(k)


var _pads_were := 0                      # how many gamepads the page for local games saw last time
var _own_hands := false                  # somebody picked for themselves since the game was started

## A gamepad each as soon as there are two or more. Once somebody has picked for themselves, a new one only goes to a free place.
func share_pads() -> void:
	var n := pads().size()
	if n > _pads_were and n >= 2:
		if not _own_hands:
			for k in HANDS.size():
				opt[HANDS[k]] = "pad%d" % (k + 1) if k < n else "off"
		else:
			for g in range(_pads_were, n):
				var w := "pad%d" % (g + 1)
				var now := HANDS.map(func(o: String) -> String: return opt[o])
				if w not in now and "off" in now:
					opt[HANDS[now.find("off")]] = w
	_pads_were = n
	fix_hands()


## Who on the page has this one? device: a gamepad's number, or -1 for the keyboard. -1 = nobody.
func whose(device: int) -> int:
	var at := pads().find(device)
	if device >= 0 and at < 0:
		return -1
	var what := "keys" if device < 0 else "pad%d" % (at + 1)
	for k in HANDS.size():
		if opt[HANDS[k]] == what:
			return k
	return -1


func _give_hand(c: Controls, what: String) -> void:
	c.only = "keys" if what == "keys" else "pad"
	c.using_pad = what != "keys"
	if c.using_pad:
		c.pad = pads()[int(what.trim_prefix("pad")) - 1]


## Everybody playing on this PC, in order.
func everyone() -> Array[Controls]:
	var all: Array[Controls] = [controls]
	all.append_array(others)
	return all


## A gamepad was plugged in or pulled out.
func _pads_changed(which: int, here: bool) -> void:
	if menu.visible:
		menu.pads_changed()
		return
	if mode != "game":
		return
	var all := everyone().filter(func(c: Controls) -> bool: return c.using_pad)
	if here:                                             # it came back under another number, unless that one is somebody's
		if all.any(func(c: Controls) -> bool: return c.pad == which):
			return
		for c: Controls in all:
			if c.pad not in pads():
				c.pad = which
				return
	elif not hud.over() and all.any(func(c: Controls) -> bool: return c.pad == which):
		if not hud.pause.visible:
			pause_game()
		if hud.pause.visible:
			hud.say_paused(text.pad_gone)


## People here against each other: the camera is beside the rink, the same for everybody.
func beside() -> bool:
	return not others.is_empty() and 0 in sim.human_team and 1 in sim.human_team


func _look_way() -> float:
	return 1.0 if beside() else sim.att(_my_team())


## The one dropping the ball stands across from the camera. Online that's the host's.
func _look_from() -> void:
	flip = _look_way()
	if sim.m and (net == null or net.host) and float(sim.m.cam) != flip:
		sim.m.cam = int(flip)
		sim.m.place_refs(sim)


## A club that only has a women's team isn't there to pick for men's and mixed games.
func plays(k: int) -> bool:
	return Teams.fits(teams[k], opt.league)


## After a change: both picked teams really play in this kind of game, and with `two` they aren't the same one.
func fit_teams(two: bool) -> void:
	while not plays(opt.team):
		opt.team = (int(opt.team) + 1) % teams.size()
	while not plays(opt.foe) or two and opt.foe == opt.team:
		opt.foe = (int(opt.foe) + 1) % teams.size()


## Nobody hits anybody in mixed broomball (playtest, R35). The division you picked decides, not who is on the teams: one woman on a team somebody
## made switched hitting off in a men's game, and nothing on the screen said why (playtest, R42).
func contact_now() -> String:
	return "none" if opt.league == "mixed" else str(opt.contact)


func ctrl_of(h: int) -> int:
	return sim.ctrl_of(h)


## What the others see online: what you typed, or what the phone or PC is called.
func my_name() -> String:
	var mine: String = (opt.name as String).strip_edges()
	return Nearby.tidy(mine) if mine != "" else Nearby.device_name()


## Whoever on this PC is playing this one, or nobody.
func _hand_of(who: int) -> Controls:
	if who < 0 or mode == "demo":
		return null
	if who == my_ctrl():
		return controls
	for k in others.size():
		if who == ctrl_of(k + 1):
			return others[k]
	return null


func _my_rules() -> Dictionary:
	var r := rules.duplicate()
	r.real_minutes_per_half = opt.minutes
	r.contact = opt.contact
	r.injuries = opt.injuries
	r.hit_others = opt.hit_others
	r.fights = opt.fights
	where_to(r)
	r.stay = clampi(opt.stay, -1, 4)
	return r


## Which rink, and what the ice is like, if it's a different one every time. A home team always plays in the same rink.
func where_to(r: Dictionary, home_team := "") -> void:
	var where: String = opt.place
	if where == "mix":
		where = str(rules.place)                       # tests always get the same
		if save_settings:
			where = _by_chance(r.mix_place, randi()) if home_team == "" else str(rules.home_rink.get(home_team, _by_chance(rules.mix_home, hash(home_team + "rink"))))
	var kind: String = opt.ice
	if kind == "mix":
		kind = _by_chance(r.mix_ice[where], randi()) if save_settings else str(rules.rink)
	r.place = where
	r.rink = kind


static func _by_chance(among: Dictionary, roll: int) -> String:
	var at := absi(roll % 10007) / 10007.0
	for k: String in among:
		at -= float(among[k])
		if at < 0.0:
			return k
	return among.keys()[0]


## What to call this game: what it is, where, and the ice if there's something the matter with it.
func _with_place(what: String) -> String:
	var r := sim.m.r
	var words: Dictionary = text.scenes
	return ((words.at_ice if words.ice.has(r.rink) else words.at) as String).format({"event": what, "place": words.where[r.place], "ice": words.ice.get(r.rink, "")})


## The other building, if that's where this game is.
func _go_to(where: String, kind: String, silly := {}) -> void:
	Rink.fit(silly.get("rink", Rink.FULL))
	var high := float(silly.get("rules", {}).get("dome", 0.0))
	if arena == null or arena.place != where or arena.small != Rink.small() or arena.dome != high:
		if arena:
			remove_child(arena)
			arena.queue_free()
		arena = Arena.new()
		arena.place = where
		arena.dome = high
		arena.light = phone
		add_child(arena)
		move_child(arena, 0)
		_light_it()
		if sim:                                # (while it starts up, that comes later)
			set_quality(opt.quality)
	arena.today(kind)
	_fill_stands()


## How many people came, and who can throw a hat.
func _fill_stands() -> void:
	var looks := Figure.looks()
	var most := float(looks.crowd_share[level()])
	if arena.place != "arena":
		most = maxf(most, 0.6)                         # there aren't many to begin with
	arena.fill(minf(most, float(looks.crowd_night[_night]) if arena.place != "lake" else 1.0))
	hats.seats = arena.taken()


## A new season with the team you've picked: the eight made-up clubs, or with a local one eight local clubs. Your own team joins the made-up ones.
## which = "season" or "cup". A tournament has eight teams, so there one of them stays home.
func new_season(which := "season") -> void:
	var list := teams.slice(0, built_in).filter(func(t: Dictionary) -> bool: return Teams.fits(t, opt.league))
	var mine: Dictionary = teams[opt.team]
	var own := {}
	if opt.team >= built_in:
		list = list.filter(func(t: Dictionary) -> bool: return t.name != mine.name and (which == "cup" or not t.get("local", false))) + [mine]
		own = Wardrobe.full(mine)
	elif which == "season":
		var near: bool = mine.get("local", false)
		list = list.filter(func(t: Dictionary) -> bool: return near == t.get("local", false))
	while (which == "cup" or own.is_empty()) and list.size() > 8:
		var k := randi() % list.size()
		if list[k].name != mine.name:
			list.remove_at(k)
	set(which, Season.start(list, mine.name, randi() % 1000000, own, which == "cup", opt.league))
	save_season(which)


func save_season(which := "season") -> void:
	if save_settings:
		_write("season.json" if which == "season" else "tournament.json", (get(which) as Season).d)


func start_season_game(which := "season") -> void:
	var s: Season = get(which)
	var foe := s.foe()
	if foe != "":
		var r := _my_rules()
		var to_go := int(s.d.round) - s.normal_rounds()
		_night = "game" if to_go < 0 else ("semi" if to_go == 0 else "final")
		_keep_night = true
		where_to(r, s.home_of(s.d.mine))
		if to_go == 1 and opt.place == "mix":
			r.place = "arena"                      # the final is always in the big one
			if opt.ice == "mix": r.rink = "cold"
		r.ot_can_tie = false                       # somebody has to win these
		if s.league() == "mixed":
			r.contact = "none"
		begin(r, _with_own(s.book[s.d.mine], true), _with_own(s.book[foe], false), [0], opt.skill, randi() % 1000000)
		playing = which
		var words: Dictionary = text[which]
		_for_cup = to_go == 1
		_event = _with_place((words.final if to_go == 1 else words.semi if to_go == 0 else words.days[int(s.d.round)] if s.weekend() else (words.game as String).format({"n": int(s.d.round) + 1, "all": s.normal_rounds()})).to_upper())
		if scenes_on():
			open_scene("start")


# ---------------------------------------------------------------- before and after the game
## Tests start games all the time, so they only get these if they ask.
func scenes_on() -> bool:
	return opt.scenes and not Rink.small() and ("--scenes" in OS.get_cmdline_user_args() or save_settings and DisplayServer.get_name() != "headless")


func open_scene(kind: String, call := {}) -> void:
	drop_scene()
	hats.clear()
	_pick_up()
	scene = Cutscene.new()
	add_child(scene)
	hud.scene(true)
	scene.open(self, kind, _event, _for_cup, call)
	announcer.scene(kind)


## The first thing you see: a shot straight at you, and then the title (playtest, R48).
func open_intro() -> void:
	menu.visible = false
	hud.visible = false
	scene = Intro.new()
	add_child(scene)
	hud.scene(true)
	scene.open(self, "intro", "", false)


func drop_scene() -> void:
	_scene_wait = 0.0
	if scene:
		scene.close()
		scene = null
		hud.scene(false)


## It has run its course, or somebody has seen enough.
func end_scene() -> void:
	if scene.kind == "call" and sim.m.phase == Match.Ph.STOP:      # straight on to the next line-up: no last bit of them getting up off the ice (playtest, R46)
		if scene.over:
			return
		scene.over = true
		drop_presses()
		if net == null or net.host:
			sim.dead_t = minf(sim.dead_t, Sim.DT * 0.5)
		if net:
			net.replay_over()
		return
	_leave_scene()


func _leave_scene() -> void:
	var kind := scene.kind
	drop_scene()
	if kind == "intro":
		hud.visible = true
		menu.open("home")
		return
	drop_presses()
	if kind != "end":
		_remember()
		officials.snap(sim, flip)
		_camera(1.0, true)
		if net:
			net.replay_over()
	else:
		_show_sheet()


## A penalty or somebody hurt: once the replay is over and before the next face-off. Only once for each whistle.
func _call_scene() -> void:
	var g := sim.m
	if g == null or g.phase != Match.Ph.STOP:
		_called = false
		return
	if _called or _replay >= 0.0 or scene or not scenes_on() or mode != "game" or g.why == "goal" or g.foul_who < 0 and g.hurt_who < 0 or sim.dead_t > 0.7 or sim.dead_t <= 0.0:
		return
	_called = true
	var call := {"kind": g.foul_kind if g.foul_who >= 0 else "", "who": g.foul_who, "hurt": g.hurt_who, "shot": g.next == "shot", "mood": g.mood}
	if net:
		net.replay_on([6 if call.shot else 7, maxi(Officials.SIGNS.find(call.kind), 0) + 100 * g.mood, call.who, call.hurt])
	open_scene("call", call)


func skip_scene() -> void:
	if scene.all_t < 0.35:                         # the press that started the game doesn't count
		return
	if scene.kind != "end" and net and not net.host:
		net.ask_skip()                             # the host stops it for both
	else:
		end_scene()


func _show_sheet() -> void:
	if not _sheet.is_empty() and best_on() and _reel_kind == "" and play_reel("game", best.pick(true)):      # the best plays first
		return
	if not _sheet.is_empty():
		hud.game_over(sim, _my_team(), _sheet[0])
	_sheet = []


## A team as it will play: with your own players who play for it. `mine` = also the ones who play for whichever team you pick.
## friends: the players the friends made who are on it.
func side(k: int, mine: bool, friends := []) -> Dictionary:
	return _with_own(Teams.of_kind(teams[k], opt.league), mine, friends)


func _with_own(t: Dictionary, mine: bool, friends := []) -> Dictionary:
	var own := []
	for p: Dictionary in made.players:
		if p.get("team", "any") == t.name or mine and p.get("team", "any") == "any":
			own.append(p)
	for p: Dictionary in friends:
		own.append(p)
	return Teams.with(t, own)


## Used by a quick game and by both sides of an online game.
func begin(r: Dictionary, home: Dictionary, away: Dictionary, humans: Array, skill: String, seed_value: int, more: Array[Controls] = []) -> void:
	lab.stop()
	mode = "game"
	sounds.new_hum()
	others = more
	if others.is_empty():
		controls.only = ""
	drop_presses()
	if not _keep_night:
		_night = "game"
	_keep_night = false
	_go_to(r.place, r.rink, r.get("silly", {}))
	sim = Match.create(balance if net == null else defaults, r, home, away, seed_value)
	sim.human_team.assign(humans)
	sim.ctrl = []
	# people get average help on face-offs from nobody: only computer centres use these
	sim.m.draw_skill = [skills[skill].draw, skills[skill].draw]
	sim.m._setup_draw(sim, Vector2.ZERO)
	# your computer teammates have their own level on easy and medium, so those only make the other side easier
	var mates: Dictionary = skills.hard if skill == "hard" else skills.mates
	for k in 2:                              # and so is the goalie you play against
		sim.m.ease[k] = 1.0 if k in humans else float(skills[skill].goalie)
		sim.m.close[k] = {} if k in humans else skills[skill].goalie_close
		sim.m.set_defence(k, opt.defence if k == human_side(humans) else sim.m.teams[k].get("defence", "mixed"))
	brain = Silly.brain(mates if 0 in humans else skills[skill], mates if 1 in humans else skills[skill], seed_value)
	tally = Tally.new()
	announcer.start()
	playing = ""
	_event = _with_place(text.scenes.online if net else (text.silly.names[r.silly.id] as String).to_upper() if r.has("silly") else text.scenes.quick[r.get("league", "")])
	_for_cup = false
	_sheet = []
	_people_on()
	hud.new_game(sim, tally)
	menu.close()


## The team that plays the way this PC's settings say.
func human_side(humans: Array) -> int:
	return -1 if humans.is_empty() else int(humans[0])


func _again() -> void:
	if net:
		net.ask_rematch()
	elif hud.for_season != "":
		show_menu()
		menu.open(hud.for_season)
	elif others:
		start_couch()
	elif sim.m and sim.m.r.has("silly"):
		start_silly(sim.m.r.silly.id)
	else:
		start_game()


## Old film, corn brooms, a beach ball: whatever this game has that others don't, and back to normal for the next one.
func _silly_look() -> void:
	Figure.brooms = Silly.look(sim, "broom", "")
	var old := float(Silly.look(sim, "film", 0.0))
	if old > 0.0 and film_look == null:
		film_look = CanvasLayer.new()
		film_look.layer = 0                                # over the game, under the score
		var all := ColorRect.new()
		all.set_anchors_preset(Control.PRESET_FULL_RECT)
		all.mouse_filter = Control.MOUSE_FILTER_IGNORE
		all.material = Figure.shader_mat("film", {"much": old})
		film_look.add_child(all)
		add_child(film_look)
	elif old <= 0.0 and film_look:
		film_look.queue_free()
		film_look = null
	_ball_big = float(Silly.look(sim, "ball", 1.0))
	if _ball_mesh_was == null:
		_ball_mesh_was = ball_mesh.mesh
		_ball_mat_was = ball_mesh.material_override
	if _ball_big > 1.0:
		var round := SphereMesh.new()
		round.radius = 0.073
		round.height = 0.146
		ball_mesh.mesh = round
		ball_mesh.material_override = Figure.shader_mat("beach", {})
	else:
		ball_mesh.mesh = _ball_mesh_was
		ball_mesh.material_override = _ball_mat_was
	ball_mesh.scale = Vector3.ONE * (_ball_big if _ball_big > 1.0 else 1.2)


var film_look: CanvasLayer
var _ball_big := 1.0
var _ball_mesh_was: Mesh
var _ball_mat_was: Material


func _people_on() -> void:
	drop_scene()
	_silly_look()
	_goal_who = -1
	_foul = {}
	_save = {}
	best.clear()
	_reel.clear()
	_reel_kind = ""
	_reel_done = 0
	broken.visible = false
	ball.visible = true
	ball_shadow.visible = true
	_tape.clear()
	if _replay >= 0.0:
		_replay = -1.0
		hud.replay(false)
	arena.held = false
	arena.calm_goals()
	for a: Actor in actors + keepers:
		a.queue_free()
	actors.clear()
	keepers.clear()
	for n: Node in [officials, benches]:
		if n:
			n.queue_free()
	officials = null
	benches = null
	if sim.m == null:
		actors.append(Actor.new(Color(0.1, 0.35, 0.75), Color(0.93, 0.94, 0.96), 0))
		keepers.append(Actor.new(Color(0.75, 0.15, 0.15), Color(0.9, 0.8, 0.2), 0, true))
	else:
		var looks := shirts(sim.m.teams[0], sim.m.teams[1])
		for p: Runner in sim.runners:
			actors.append(Actor.new(looks[p.team][0], looks[p.team][1], int(sim.m.teams[p.team].players[p.who].number)))
			actors[-1].fig.wear(sim.m.teams[p.team], sim.m.teams[p.team].players[p.who], looks[p.team])
		for g: Goalie in sim.goalies:
			keepers.append(Actor.new(looks[g.team][0], looks[g.team][1], int(sim.m.teams[g.team].goalie.number), true))
			keepers[-1].fig.wear(sim.m.teams[g.team], sim.m.teams[g.team].goalie, looks[g.team])
		officials = Officials.new()
		add_child(officials)
		benches = Benches.new()
		add_child(benches)
		benches.gates = arena.gates
		benches.fill(sim, looks)
	for a: Actor in actors + keepers:
		add_child(a)
	hats.clear()
	_new_numbers()
	_last_ctrl = {}
	_remember()
	_look_from()
	if officials:
		officials.snap(sim, flip)
		_extras_quality()
	_look = Vector3(sim.bpos.x, 0, sim.bpos.z)
	_camera(1.0, true)


## Shirt and trim for both teams. If they look too alike, the visitors wear white, or their second colour if the home team is in white.
static func shirts(home: Dictionary, away: Dictionary) -> Array:
	var h := Color(home.shirt as String)
	var a := Color(away.shirt as String)
	var close := absf(h.r - a.r) + absf(h.g - a.g) + absf(h.b - a.b) < 0.75
	if close and h.get_luminance() > 0.62:
		var t := Color(away.trim as String)
		return [[h, Color(home.trim as String)], [t if absf(h.r - t.r) + absf(h.g - t.g) + absf(h.b - t.b) > 0.75 else Color(0.07, 0.08, 0.10), a]]
	return [[h, Color(home.trim as String)], [Color(0.95, 0.95, 0.97), a] if close else [a, Color(away.trim as String)]]


## Lines have changed: new numbers on the shirts.
func _new_numbers(later := false) -> void:
	if sim.m:
		for p: Runner in sim.runners:
			var f := actors[p.idx].fig
			f.wear(sim.m.teams[p.team], sim.m.teams[p.team].players[p.who], [f.shirt, f.trim])
		if benches:
			benches.refresh(sim, later)


## Both teams' colours as worn today.
func _shirts_on() -> Array:
	return shirts(sim.m.teams[0], sim.m.teams[1]) if sim.m else []


func my_ctrl() -> int:
	return sim.ctrl_of(me)


func _my_team() -> int:
	return sim.human_team[me] if me < sim.human_team.size() else 0


# ---------------------------------------------------------------- the world
func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.055, 0.065)
	var sky := Sky.new()                      # the view from centre ice, for soft light and reflections on people and gear
	sky.sky_material = PanoramaSkyMaterial.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = int(LIGHT.tone) as Environment.ToneMapper
	env.tonemap_white = LIGHT.white
	env.adjustment_enabled = true
	env.adjustment_contrast = LIGHT.contrast
	env.adjustment_saturation = LIGHT.saturation
	env.ssao_radius = 0.45
	env.ssao_intensity = 2.2
	env.ssao_light_affect = 0.25
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 1.6
	env.ssr_depth_tolerance = 0.3
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.5
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = _lamp_light()                       # rows of lamps: two soft shadows, one each way
	sun2 = _lamp_light()
	ball_shadow = Shapes.blob(self, 0.34, 0.8)
	land_ring = Shapes.add(self, Shapes.disc(0.26, 0.34), Shapes.mat(Color(1.0, 0.5, 0.05, 0.85), 1.0, true))
	draw_ring = Shapes.add(self, Shapes.disc(0.80, 0.98), Shapes.mat(Color.WHITE, 1.0, true))
	draw_ring.visible = false
	for k in 6:
		var dot := Shapes.add(self, Shapes.disc(0.0, 0.10), Shapes.mat(Color(0.2, 0.75, 0.35, 0.8), 1.0, true))
		dot.visible = false
		_draw_dots.append(dot)
	aim_mark = Shapes.add(self, Shapes.ball(0.06), Shapes.mat(Color(0.1, 0.8, 0.3, 0.8), 1.0, true))
	for k in range(1, RING.size()):
		var mark := Shapes.add(self, Shapes.ball(0.06), Shapes.mat(Color(RING[k], 0.8), 1.0, true))
		mark.visible = false
		aim_marks.append(mark)
	ball = Node3D.new()
	add_child(ball)
	var gear := (load("res://assets/models/gear.glb") as PackedScene).instantiate()
	ball_mesh = gear.find_child("Ball", true, false)
	ball_mesh.get_parent().remove_child(ball_mesh)
	ball_mesh.owner = null
	ball.add_child(ball_mesh)
	gear.free()
	var bm := Shapes.mat(Color.WHITE, 0.42)
	bm.emission_enabled = true
	bm.clearcoat_enabled = true
	bm.clearcoat = 0.4
	ball_mesh.material_override = bm
	ball_mesh.scale = Vector3.ONE * 1.2      # drawn a touch bigger than real so it's easy to follow
	broken = Broken.new()
	add_child(broken)
	paint_ball()
	add_child(loose)
	loose.sound = func(hard: float) -> void: sounds.play("tap", hard)
	hats = Hats.new()
	add_child(hats)
	puffs = _snow(26, 0.55, 65.0, 2.8, 0.07)
	spray = _snow(18, 0.45, 40.0, 1.8, 0.05)
	cam = Camera3D.new()
	cam.fov = 48.0
	cam.attributes = _lens
	add_child(cam)
	cam.make_current()
	_go_to("arena", "cold")


## The light of the place you're in: lamps indoors, the sun on the lake.
func _light_it() -> void:
	LIGHT = (Figure.looks().light as Dictionary).merged(arena.look, true)
	(env.sky.sky_material as PanoramaSkyMaterial).panorama = load(arena.home() + "around.hdr")
	env.ambient_light_energy = LIGHT.ambient
	var tint := Color(LIGHT.get("key_tint", "#fffbf3") as String)
	sun.light_energy = LIGHT.key
	sun.light_color = tint
	sun2.light_energy = LIGHT.fill
	sun2.light_color = tint
	sun2.visible = LIGHT.fill > 0.0
	sun.rotation_degrees = Vector3(-66, 38, 0)
	sun2.rotation_degrees = Vector3(-62, -140, 0)
	if LIGHT.has("sun"):
		sun.basis = Basis.looking_at(-Vector3(LIGHT.sun[0], LIGHT.sun[1], LIGHT.sun[2]))
	cam.far = LIGHT.get("far", 120.0)


## The ball in the colour you picked, whole and in pieces. Only what you see: online everybody has their own.
func paint_ball() -> void:
	var c: Dictionary = Figure.looks().balls[opt.ball]
	var m: StandardMaterial3D = _ball_mat_was if _ball_mat_was else ball_mesh.material_override
	m.albedo_color = Color(c.out[0], c.out[1], c.out[2])
	m.emission = Color(c.glow[0], c.glow[1], c.glow[2])
	ball_dot = Color(c.dot[0], c.dot[1], c.dot[2])
	broken.paint(Color(c.bit[0], c.bit[1], c.bit[2]), Color(c["in"][0], c["in"][1], c["in"][2]))


## One row of lamps, as far as shadows go.
func _lamp_light() -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	l.directional_shadow_max_distance = 48.0
	l.shadow_blur = 2.4
	add_child(l)
	return l


## A burst of loose ice.
func _snow(amount: int, life: float, spread: float, fast: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = fast * 0.3
	p.initial_velocity_max = fast
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.85))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := Shapes.mat(Color(0.96, 0.98, 1.0, 0.95), 1.0, true)
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var dot := GradientTexture2D.new()
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 32
	dot.height = 32
	dot.gradient = fade
	m.albedo_texture = dot
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## high: everything. medium: no reflections. low: plain and quick, for weak PCs (and a phone version one day).
## First time on this PC: start on High and step down if it can't keep up. Picking one yourself in Settings turns this off.
var _slow := 0.0
var _slow_times := 0
var _timed := 0

func _find_quality(dt: float) -> void:
	if not opt.auto or opt.quality == "low" and not can_even() or DisplayServer.get_name() == "headless" or not get_window().has_focus() or get_tree().paused:
		_slow = 0.0
		_timed = -60 if not phone else -300              # a phone is still getting everything ready for a few seconds
		return
	if too_slow(dt, enough(DisplayServer.screen_get_refresh_rate())):
		step_down()


## Fewer pictures a second than this is too slow. Never more than what the screen or our own limit allows: menus draw 30 on a phone.
func enough(screen: float) -> float:
	var least := 48.0 if opt.quality != "low" else float(hud.touch.set_up.even_below)
	return minf(minf(least, screen * 0.8 if screen > 0.0 else least), Engine.max_fps * 0.8 if Engine.max_fps > 0 else least)


## Too slow: one level down. A phone that's on Low already draws an even 30 from now on (Battery Saver in Settings). Only once, so whoever turns that off keeps it off (D323).
func step_down() -> void:
	if opt.quality != "low":
		set_quality("medium" if level() == "high" else "low")
	elif can_even():
		opt.saver = true
		opt.evened = true
	save_options()


func can_even() -> bool:
	return phone and not opt.saver and not opt.evened


## What a phone starts on. Not much memory: Low, or Android closes the game as soon as you look at something else.
static func phone_start(set_up: Dictionary, memory: int) -> String:
	return "low" if memory > 0 and memory < float(set_up.low_memory) * 1e9 else str(set_up.quality)


## True when it has run slower than this for two stretches of three seconds in a row. One long hitch (loading, or the PC doing something else) isn't enough.
func too_slow(dt: float, least: float) -> bool:
	_timed += 1
	if _timed <= 0:                                  # the first second is always rough
		return false
	_slow += minf(dt, 0.2)
	if _slow <= 3.0:
		return false
	_slow_times = _slow_times + 1 if _timed / _slow < least else 0
	_timed = 0
	_slow = 0.0
	if _slow_times < 2:
		return false
	_slow_times = 0
	_timed = -60
	return true


## Ultra is for PCs with the full renderer. Nobody gets it without picking it (playtest, R51).
func can_ultra() -> bool:
	return not phone and RenderingServer.get_current_rendering_method() == "forward_plus"


## Ultra is High with more on top, so everything that goes by the level asks this.
func level() -> String:
	return "high" if opt.quality == "ultra" else opt.quality


var finish: CanvasLayer                  # the last touch over the whole picture, on Ultra

func _ultra(on: bool) -> void:
	var u: Dictionary = Figure.looks().ultra
	env.ssil_enabled = on
	env.ssil_intensity = u.bounce
	env.ssil_radius = u.bounce_far
	env.ssr_max_steps = int(u.mirror_steps) if on else 64
	env.glow_intensity = float(u.glow) if on else 0.55
	env.glow_bloom = float(u.bloom) if on else 0.02
	env.glow_hdr_threshold = float(u.glow_from) if on else 1.5
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if on else Viewport.SCREEN_SPACE_AA_DISABLED
	if can_ultra():
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50, 300)      # at half size: hard to see, and it costs half
		RenderingServer.directional_shadow_atlas_set_size(int(u.shadow_map) if on else int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")), true)
	if on and finish == null:
		finish = CanvasLayer.new()
		finish.layer = -1                                  # under the old film, the score and the menus
		var all := ColorRect.new()
		all.set_anchors_preset(Control.PRESET_FULL_RECT)
		all.mouse_filter = Control.MOUSE_FILTER_IGNORE
		all.material = Figure.shader_mat("finish", u.finish)
		finish.add_child(all)
		add_child(finish)
	elif not on and finish:
		finish.queue_free()
		finish = null


var _lens := CameraAttributesPractical.new()

## Everything well behind this far off goes out of focus, like a real camera. 0 = all of it sharp. Only for replays and cutscenes: in a game you need to see everybody.
func focus(off: float, share := 1.0) -> void:
	var f: Dictionary = Figure.looks().focus
	var much := 0.0
	if off > 0.0 and level() == "high" and can_ultra():
		much = float(f.much) * share * (1.0 - smoothstep(float(f.near), float(f.far), off))
	_lens.dof_blur_far_enabled = much > 0.002
	if _lens.dof_blur_far_enabled:
		_lens.dof_blur_amount = much
		_lens.dof_blur_far_distance = maxf(off + float(f.clear), off * float(f.clear_times))
		_lens.dof_blur_far_transition = f.over


func set_quality(q: String) -> void:
	opt.quality = q
	var best_of := q == "ultra" and can_ultra()
	q = level()
	_ultra(best_of)
	var how := RenderingServer.get_current_rendering_method()
	var full := how == "forward_plus"
	var gl := how == "gl_compatibility"                    # the OpenGL fallback: its shadows blow out the ice, and it's darker
	env.ssr_enabled = q == "high" and full
	env.ssao_enabled = q == "high" and full
	env.glow_enabled = q != "low"
	sun.shadow_enabled = q != "low" and full or q == "high" and not gl
	sun2.shadow_enabled = q == "high" and full
	_fill_stands()
	arena.plain(gl, q, sun.shadow_enabled)
	for l: DirectionalLight3D in [sun, sun2]:
		l.shadow_blur = LIGHT.mood[q].blur
	env.tonemap_exposure = LIGHT.exposure * (float(LIGHT.get("gl", 1.2)) if gl else 1.0) * opt.bright / 100.0
	_extras_quality()
	get_viewport().msaa_3d = {"high": Viewport.MSAA_4X, "medium": Viewport.MSAA_2X, "low": Viewport.MSAA_DISABLED}[q]
	get_viewport().scaling_3d_scale = 1.0 if q != "low" else 0.75
	if phone:                                              # phone screens have far more dots than you can see
		get_viewport().mesh_lod_threshold = float(hud.touch.set_up.coarse[q])
		get_viewport().scaling_3d_scale = clampf(float(hud.touch.set_up.render_height[q]) / maxf(get_window().size.y, 1.0), 0.3, 1.0)


func _extras_quality() -> void:
	if benches:
		benches.few = opt.quality == "low"


func _input(e: InputEvent) -> void:
	controls.note_event(e)
	if scene and not hud.pause.visible and e.is_pressed() and not e.is_echo() and (e is InputEventKey and e.physical_keycode != KEY_F11 or e is InputEventMouseButton or e is InputEventJoypadButton or e is InputEventScreenTouch):
		get_viewport().set_input_as_handled()
		skip_scene()
	elif replay_on() and not scene and not menu.visible and not hud.pause.visible and (e is InputEventKey and e.physical_keycode != KEY_F11 or e is InputEventJoypadButton):
		get_viewport().set_input_as_handled()      # the button in the corner is the way out (or Esc, Start): nothing else you press stops it
		if e.is_pressed() and not e.is_echo() and (e is InputEventKey and e.physical_keycode == KEY_ESCAPE or e is InputEventJoypadButton and e.button_index == JOY_BUTTON_START):
			skip_replay()
	if e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > 0.5:
		pad_last = true
	elif e is InputEventKey or e is InputEventMouseButton:
		pad_last = false


func _unhandled_input(e: InputEvent) -> void:
	if menu.visible:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE: pause_game()
			KEY_F11: hud.toggle_fullscreen()
			KEY_G: if mode == "practice" and not Controls.busy(KEY_G, false): next_style()
			KEY_H: if mode == "practice" and not Controls.busy(KEY_H, false): next_shooter()
			KEY_TAB: if net == null: hud.panel.visible = not hud.panel.visible
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START:
		pause_game()


var lab: Lab
var _back_until := 0                     # pressing back again before then closes the game

## The phone's back button, and leaving the game for something else.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if menu.visible and menu.page == "home":
			if Time.get_ticks_msec() < _back_until:
				get_tree().quit()
			_back_until = Time.get_ticks_msec() + 2500
			menu.back_again(2.5)
		elif menu.visible or hud.pause.visible:
			var e := InputEventAction.new()
			e.action = "ui_cancel"
			e.pressed = true
			Input.parse_input_event(e)
		elif scene:
			skip_scene()
		elif replay_on():
			skip_replay()
		elif not hud.over():
			pause_game()
	elif what == NOTIFICATION_APPLICATION_PAUSED and phone:
		save_options()
		if mode in ["game", "practice"] and not menu.visible and not hud.pause.visible and not hud.over():
			pause_game()


func pause_game() -> void:
	if net and net.playing:
		if not hud.over():
			net.ask_pause(not hud.pause.visible)
	else:
		hud.toggle_pause()


func drop_presses() -> void:
	for c in everyone():
		c.forget()


func _mouse_point(way: float) -> Vector3:
	var at := get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	var gx := Rink.GOAL_X * way
	# over the net: aim at that spot in the goal mouth
	if d.x * way > 0.01:
		var p := o + d * ((gx - o.x) / d.x)
		if absf(p.z) < 1.8 and p.y > -0.1 and p.y < 2.1:
			return Vector3(gx, clampf(p.y, 0.1, 1.35), clampf(p.z, -0.95, 0.95))
	if d.y < -0.01:
		var g := o + d * (-o.y / d.y)
		return Vector3(g.x, 0.1, g.z)
	return Vector3(gx, 0.5, 0)


# ---------------------------------------------------------------- every tick
func my_input(dt: float) -> SimInput:
	if scripted.is_valid():
		return scripted.call(sim)
	return _presses(controls, my_ctrl(), _my_team(), dt)


## Everyone who's playing on this PC, in order.
func _hands(dt: float) -> Array:
	if scripted_all.is_valid():
		return range(1 + others.size()).map(func(h: int) -> SimInput: return scripted_all.call(h, sim))
	var all := [my_input(dt)]
	for k in others.size():
		all.append(scripted2.call(sim) if k == 0 and scripted2.is_valid() else _presses(others[k], ctrl_of(k + 1), sim.human_team[k + 1], dt))
	return all


## In a fight right now?
func fights(at: int) -> bool:
	return mode == "game" and sim != null and sim.m != null and at >= 0 and sim.m.fight.side_of(at) >= 0


func _presses(c: Controls, at: int, team: int, dt: float) -> SimInput:
	if menu.visible or hud.pause.visible:
		return SimInput.new()
	c.mouse_blocked = hud.panel.visible and hud.panel.get_global_rect().has_point(get_viewport().get_mouse_position())
	var has := true
	if at >= 0 and mode == "game":
		var p := sim.runners[at]
		has = p.has_ball or p.dive_hold or sim.carrier < 0 and p.in_reach(sim, 0.3) and sim.bpos.y < 1.5
	elif mode == "practice":
		has = sim.runners[0].has_ball or sim.runners[0].in_reach(sim, 0.2)
	if at != c.had:
		c.had = at
		c.side_pref = 1.0
		c.without = 9.0
	c.side_on = beside()
	var mine: Runner = sim.runners[at] if at >= 0 else null
	c.ball_at = (sim.ball2() - mine.pos).dot(mine.right()) if mine and mine.has_ball else 0.0
	if mine and mine.has_ball:
		if c.without > 0.4:                              # just got it: it stays on the side it came in on, until you move it over (playtest, R48)
			c.side_pref = signf(c.ball_at) * mine.hand if absf(c.ball_at) > sim.n("gain_side") else 1.0
		c.without = 0.0
	else:
		c.without += dt
	if c.by_touch():
		c.touch.look("none" if not has else ("have" if mode != "game" or at >= 0 and sim.runners[at].has_ball else "near"))
	var help: bool = opt.easy
	if help and at >= 0:
		if c.easy == null:
			c.easy = Easy.new()
		c.side_pref = c.easy.side(sim, at, dt, c.side_pref)
	var i := c.read(dt, _mouse_point(sim.att(team) if sim.m else flip), flip, has, mode == "game", sim.runners[at].hand if at >= 0 else 1.0)
	if help and at >= 0:
		c.easy.hands_full = c.shoot_down()
		c.easy.help(i, sim, at, dt, mode == "game")
	if mode == "game" and sim.m.taking_draw(sim, at):
		c.draw_pick(i, dt, not c.at_draw)
		c.draw_press(i)
		c.at_draw = true
	else:
		c.at_draw = false
	if fights(at):
		c.fight_press(i)
	return i


func _physics_process(dt: float) -> void:
	if sim == null:
		return
	if scene and not scene.over:                   # the game waits
		if net:
			net.idle(dt)
		return
	if _replay >= 0.0 or net and net.watching:
		_hands(dt)                                 # so a button let go of now doesn't count later
		if net:
			net.idle(dt)
		return
	_remember()
	if net:
		net.tick(dt)
		if sim == null:
			return
	else:
		var all := _hands(dt)
		var i: SimInput = all[0]
		if mode == "practice" and not scripted.is_valid():
			if controls.new_ball():
				sim.feed(false)
				_remember()
			if controls.high_ball():
				sim.feed(true)
				_remember()
		if brain:
			var hands: Array = all if mode == "game" else []
			if lab.on != "" and controls.new_ball():
				lab.start(lab.on)
			sim.step(hands, lab.think() if lab.on != "" else brain.think(sim))
			if lab.on != "":
				lab.step()
		else:
			sim.step(i)
		_aim(i)
		for k in others.size():
			_aim(all[k + 1], k + 1)
		if mode == "game":
			for x: SimInput in all:
				skip_ahead(x)
		after_step(sim.events)
	if mode == "demo" and sim.m.phase == Match.Ph.OVER:
		_start_demo()
	if _save_in > 0.0:
		_save_in -= dt
		if _save_in <= 0.0:
			_save_tuning()


## Had enough of the celebration or the break: move along. Online either of you can.
func skip_ahead(i: SimInput) -> void:
	if not (i.wrist or i.windup or i.pass_power >= 0.0):
		return
	if _goal_who >= 0 and sim.dead_t > 0.0 and sim.dead_t < sim.m.r.goal_wait - Actor.fun.skip_after:
		_skip_party = true
		if not opt.replay:
			sim.dead_t = minf(sim.dead_t, 0.3)
	if sim.m.phase == Match.Ph.BREAK and sim.dead_t > (float(Highlights.num.half_from) if _reel_coming() else 0.3) and sim.dead_t < sim.m.r.break_wait - 1.0:
		sim.dead_t = float(Highlights.num.half_from) if _reel_coming() else 0.3      # on with the best plays, or the next half


func _aim(i: SimInput, h := -1) -> void:
	var at := my_ctrl() if h < 0 else ctrl_of(h)
	var k := maxi(h, 0)
	var mark := aim_marks[k - 1] if k > 0 else aim_mark
	mark.visible = false
	_pass_to[k] = -1
	if mode == "demo" or at < 0:
		return
	var p := sim.runners[at]
	if mode == "game" and sim.m.taking_draw(sim, at):      # a face-off: who gets it if you win
		_pass_to[k] = sim.m.draw_to(sim, p.team, i.aim)
		return
	if mode == "game" and p.has_ball and sim.m.live():
		var t := p.aim_target(sim, i, "pass")
		var there := Vector2(i.point.x, i.point.z) if i.has_point else Vector2.INF
		var way := Vector2(t.x, t.z) - sim.ball2()
		_pass_to[k] = Runner.KEEPER - p.team if p.back_to_goalie(sim, way, there) else p.mate_for(sim, way, there)
	if p.windup_t > 0.0 or (i.has_point and p.has_ball):
		mark.visible = true
		mark.position = p.aim_target(sim, i, "half")


## Sound and picture for a tick that has just happened.
func after_step(events: Array) -> void:
	var dt := Sim.DT
	_ticks += 1.0
	for p: Runner in sim.runners:
		actors[p.idx].tick(sim, p, dt)
	for k in sim.goalies.size():
		keepers[k].saves(events, sim.goalies[k], sim.bpos)
	var boss: bool = net == null or net.host             # online the host does the counting and says when there is a replay
	if mode == "game" and tally and boss:
		tally.watch(sim, events)
	for e: Dictionary in events:
		_react(e.type, e.power, e.who)
	announcer.watch(dt)
	_count_down()
	_record()
	if hats.t >= 0.0:
		var feet: Array[Vector2] = []
		for p: Runner in sim.runners:
			feet.append(p.pos)
		for g: Goalie in sim.goalies:
			feet.append(g.pos)
		hats.step(dt, feet)
		if _hats_wait > 0.0 and boss and _goal_who >= 0 and not _skip_party and sim.m.phase == Match.Ph.STOP and sim.dead_t > 0.0 and sim.dead_t < Actor.fun.replay_at + 0.05:
			_hats_wait -= dt
			sim.dead_t += dt
	if _goal_who >= 0 and boss and mode == "game" and opt.replay and _tape.size() > 120 and sim.dead_t > 0.0 and (sim.dead_t < Actor.fun.replay_at or _skip_party):
		_goal_to_tape()
		_start_replay(0.0, randi() % 3)
	elif _goal_who < 0 and not _foul.is_empty() and sim.m.phase in [Match.Ph.STOP, Match.Ph.BREAK] and (sim.m.foul_who >= 0 or sim.m.hurt_who >= 0 or int(_foul.who) < 0 or _foul.has("call") or sim.m.why == "no_goal_crease") and sim.m.why != "goal" and boss and opt.replay and mode == "game" and sim.dead_t < 0.75:
		var hurt: bool = _foul.get("hurt", false)
		var call: String = _foul.get("call", "")
		if _foul_to_tape():
			_save = {}
			_start_replay(0.0, {"offside": 10, "hand_pass": 11}[call] if call != "" else (5 if hurt else (3 if _foul_at >= 0 else 4)))
	elif _goal_who < 0 and not _save.is_empty() and not (best_on() and sim.m.why == "half_time") and sim.m.phase in [Match.Ph.STOP, Match.Ph.BREAK] and sim.m.why != "goal" and boss and opt.replay and opt.save_replay and mode == "game" and sim.dead_t < 0.75:
		if _save_to_tape():
			_save_way = randi() % (goals.save_replay.angles as Array).size()      # which angle: the friend online gets the same one
			_start_replay(0.0, 8)
	elif boss and _half_reel():
		return
	if boss:
		_call_scene()


func _goal_to_tape() -> void:
	best.hurry()
	_goal_who = -1
	_mark = _goal_tape.size() - GOAL_TAIL if not _goal_tape.is_empty() else mini(_tape.size(), 280) - (_taped - _goal_n)      # when it went in
	_tape.assign(_goal_tape if not _goal_tape.is_empty() else _tape.slice(maxi(_tape.size() - 280, 0)))
	_goal_tape = []


func _foul_to_tape() -> bool:
	best.hurry()
	var t: Array = _foul.tape
	if t.is_empty():
		t = _tape.slice(maxi(_tape.size() - (_taped - int(_foul.n)) - FOUL_LEAD, 0))
	var good := t.size() > 10
	if good:
		_foul_at = _foul.who
		_foul_on = _foul.on
		_mark = _foul.at
		_tape.assign(t)
	_foul = {}
	return good


## False if it was too long ago, or too short ago to have a tape of it.
func _save_to_tape() -> bool:
	best.hurry()
	var s := _save
	_save = {}
	if (s.tape as Array).size() < 30 or _taped - int(s.n) > float(goals.save_replay.oldest) * 60.0:
		return false
	_mark = s.at
	_goal_x = Rink.GOAL_X * float(s.side)
	_save_keeper = 0
	for k in sim.goalies.size():
		if signf(sim.goalies[k].side) == signf(s.side):
			_save_keeper = k
	_tape.assign(s.tape)
	return true


## Online, the friend's side: the host is showing a replay, so show the same one from our own tape. d: camera, side, who, who to.
func friend_replay(d: Array) -> void:
	_friends_best = int(d[0]) == 9
	if int(d[0]) == 9:                                                 # one of the best plays of the half
		_friend_reel(int(d[2]), int(d[3]), 1.0 if float(d[1]) > 0.0 else -1.0)
		return
	var view := clampi(int(d[0]), 0, 11)
	if view == 6 or view == 7:                                         # not a replay: the scene after it
		var who := clampi(int(d[2]), -1, actors.size() - 1)
		var hurt := clampi(int(d[3]), -1, actors.size() - 1)
		if (who >= 0 or hurt >= 0) and opt.scenes:
			open_scene("call", {"kind": Officials.SIGNS[clampi(int(d[1]) % 100, 0, Officials.SIGNS.size() - 1)] if who >= 0 else "", "who": who, "hurt": hurt, "shot": view == 6, "mood": clampi(int(d[1]) / 100, 0, 3)})
		return
	if view < 3:
		_goal_to_tape()
	elif view == 8:
		if _save.is_empty() or not _save_to_tape():
			return
		_save_way = int(d[2])
	elif _foul.is_empty() or not _foul_to_tape():
		return
	if _tape.size() < 11:
		return
	if view in [3, 5, 10, 11]:
		_foul_at = clampi(int(d[2]), 0, actors.size() - 1)
		_foul_on = clampi(int(d[3]), -1, actors.size() - 1)
	_start_replay(0.0, view)
	_replay_side = 1.0 if float(d[1]) > 0.0 else -1.0


func _remember() -> void:
	for p: Runner in sim.runners:
		actors[p.idx].remember(p)
	for k in sim.goalies.size():
		keepers[k].remember_goalie(sim.goalies[k])
	_ball_was = sim.bpos
	_ball_v = sim.bvel


## Online: the truth has come in and moved things. Keep the picture where it was and let it glide over.
func keep_picture(old_pos: Array, old_face: Array, old_ball: Vector3) -> void:
	for p: Runner in sim.runners:
		var d: Vector2 = old_pos[p.idx] - p.pos
		var ac := actors[p.idx]
		ac.off = ac.off + d if (ac.off + d).length() < 2.5 else Vector2.ZERO
		ac.off_face = wrapf(ac.off_face + old_face[p.idx] - p.face, -PI, PI)
		ac.was_pos -= d
	var b := old_ball - sim.bpos
	_ball_off = _ball_off + b if (_ball_off + b).length() < 2.5 else Vector3.ZERO
	_ball_was -= b


func _far(who: int) -> float:           # quieter when it's away from the action on screen
	if who < 0 or mode == "practice":
		return 1.0
	var at := sim.runners[who].pos
	return clampf(1.25 - at.distance_to(Vector2(_look.x, _look.z)) / 28.0, 0.25, 1.0)


func _react(type: String, power: float, who: int) -> void:
	announcer.hear(type, power, who)
	var hand := _hand_of(who)
	var mine := hand != null
	var loud := _far(who) * (0.35 if mode == "demo" else 1.0)
	var at := sim.bpos
	if who >= 0:
		at = Vector3(sim.runners[who].pos.x, 0.05, sim.runners[who].pos.y)
	match type:
		"tap", "tip", "whiff", "board", "glass", "net", "hand", "body", "bounce", "squeak":
			if type == "hand":
				_hand_n = _taped - _ago
			if type != "squeak" or mine:             # only your own shoes
				sounds.play(type, power * loud * (0.4 if type == "squeak" else 1.0), 350 if type == "squeak" else 40)
			if type == "net":
				arena.net_hit(sim.bpos, _ball_v)
			if type == "board" and power > 0.5:
				_shake = maxf(_shake, power * 0.1)
		"strike", "kick":
			sounds.play(type, power * loud)
			_puff(sim.bpos, power)
			_shake = maxf(_shake, maxf(power - 0.5, 0.0) * 0.3)
			if mine:
				hand.rumble(power * 0.5, maxf(power - 0.4, 0.0), 0.1)
		"beam":                                          # up in the steel
			sounds.play("post", power * 0.7 * loud)
		"post":
			sounds.play("post", power * loud)
			if mode == "game":
				sounds.stands("ooh", 0.7)
			_shake = maxf(_shake, 0.15)
		"save":
			sounds.play("save", power * loud)
			if mode == "game" and power > 0.62:             # a good one
				sounds.stands("ooh" if randf() < 0.6 else "clap", power * 0.6)
		"smother":
			sounds.play("save", 0.4 * loud)
		"goalie_swing":
			sounds.play("whiff", power * loud)
		"swat":                                          # stopped with the broom
			sounds.play("strike", power * 0.7 * loud)
		"body_board":
			sounds.play("board", power * loud, 200)
			if mine:
				_shake = maxf(_shake, power * 0.2)
				hand.rumble(0.3, power, 0.12)
		"net_loose":
			sounds.play("post", loud)
			sounds.play("board", loud * 0.7)
			_shake = maxf(_shake, 0.25)
		"over_boards":
			sounds.play("board", loud)
			sounds.play("fall", loud)
			_shake = maxf(_shake, 0.5 if mine else 0.3)
			if mode == "game":
				sounds.stands("ooh", 1.0)
		"boards_hit":                                    # into the boards: a bang, and the glass shakes
			sounds.play("board", minf(power * 1.3, 1.0) * loud)
			sounds.play("glass", power * loud)
			arena.rattle(sim.runners[who].pos, power)
			_shake = maxf(_shake, power * (0.45 if mine else 0.28))
			if mode == "game" and power > 0.7:
				sounds.cheer(0.3)
			if mine:
				hand.rumble(0.8, power, 0.25)
		"hit":
			sounds.play("hit", power * loud, 30)
			if mode == "game" and power >= float(Highlights.num.hit_from) and who >= 0:
				best.note("hit", who, power)
			_shake = maxf(_shake, power * (0.4 if mine else 0.2))
			_puff(at, power * 1.4)
			if mine:
				hand.rumble(0.6, power, 0.18)
		"nudge":
			sounds.play("hit", 0.3 * loud)
			if mine:
				hand.rumble(0.25, 0.3, 0.1)
		"slip":
			sounds.play("squeak", loud)
		"fall", "stumble":
			sounds.play("fall", power * loud)
			_puff(at, 1.0)
			if mine:
				hand.rumble(0.5, 0.6, 0.2)
		"push":
			sounds.play("board", 0.45 * loud)
			actors[who].push_t = 0.25
			_puff(at, 0.6)
			if mine:
				hand.rumble(0.2, 0.5, 0.1)
		"knees":
			sounds.play("fall", 0.45 * loud)
			_puff(at, 0.7)
		"dive":                                  # the thump comes when they land
			sounds.play("step", 0.8 * loud)
		"goalie_dive":
			sounds.play("fall", 0.5 * loud)
			_puff(at, 0.8)
		"goalie_jump":
			sounds.play("step", 0.9 * loud)
		"goalie_lands":
			sounds.play("step", loud)
		"goalie_throw":
			for k in sim.goalies.size():
				if sim.goalies[k].pos.distance_to(sim.ball2()) < 1.5:
					keepers[k].push_t = 0.0
		"whistle":
			sounds.play("whistle", 0.3 * (0.3 if mode == "demo" else 1.0))
			if mode == "game":
				sounds.music("stop", 0.45)
		"buzzer":
			sounds.play("buzzer", 0.8 if mode != "demo" else 0.2)
			if mode == "game":
				sounds.music("break", 1.2)
		"goal":
			sounds.horn(goals.horn.demo if mode == "demo" else goals.horn.loud)
			_shake = 0.35
			arena.goal_light(sim.bpos.x)
			_cheer(sim.m.won_by if sim.m else -1, who)
			if mode == "game":
				best.note("goal", who, 0.0)
				hud.goal(sim, who, _shirts_on())
				var by := sim.runners[who].team if who >= 0 else (0 if sim.m.att[0] == signf(sim.bpos.x) else 1)
				sounds.cheer(0.9 if by == 0 else 0.3)          # the home side fills the stands
				if by == 1:
					sounds.stands("groan", 0.8)
				sounds.play("rap", 0.35)                        # brooms on the boards from the bench
				arena.celebrate(4.0)
				sounds.music("goal" if sim.m.won_by < 0 and (beside() or by == _my_team()) else "stop", 2.3)      # after the horn
				_hats_wait = 0.0
				var n: int = tally.of(by, sim.runners[who].who).g if who >= 0 and tally else 0
				if n > 0 and n % 3 == 0:
					hats.throw(sim.runners[who].pos, hash([sim.m.score, who]), {"high": 1.0, "medium": 0.8, "low": 0.5}[level()])
					_hats_wait = float(Hats.num.hold)
					sounds.cheer(1.0)
					arena.celebrate(9.0)
				_goal_who = who
				_goal_at = Time.get_ticks_msec()
				_goal_x = sim.bpos.x
				_goal_n = _taped - _ago
				_goal_tape = []
				_save = {}
				_skip_party = false
				_party_cut = false
				_net_cut = false
				for c in everyone():
					c.rumble(0.8, 0.8, 0.4)
		"big_save":                                      # (also for the best plays) the best one since the last whistle gets a replay
			if mode == "game" and who >= 0:
				best.note("save", who, power)
			if mode == "game" and (_save.is_empty() or power > float(_save.good) - (_taped - int(_save.n)) / 60.0 * float(goals.save_replay.fades)):
				_save = {"n": _taped - _ago, "good": power, "side": sim.m.att[sim.runners[who].team], "tape": [], "at": 0}
		"lineup":
			_pick_up()
			_goal_who = -1
			hats.clear()
			_save = {}
			if _hurt and mode == "game":                     # a hand for whoever is being helped off
				sounds.stands("clap", 0.7)
			_hurt = false
			_off_seen = {}
			best.hurry()
			_tape.clear()
			_new_numbers(true)
			for a: Actor in actors + keepers:
				a.calm()
			hud.lineup()
			broken.visible = false
			broken.held = false
			ball.visible = true
			ball_shadow.visible = true
			_foul = {}
			_look_from()
			if officials:
				officials.snap(sim, flip)
			_look = Vector3(sim.bpos.x, 0, sim.bpos.z)
			_camera(1.0, true)
		"game_over":
			if mode == "game":
				_cheer(sim.m.won_by)
				var which := playing
				playing = ""
				if which != "":
					(get(which) as Season).play_round([sim.m.result()[0], sim.m.result()[1], sim.m.half > 2 and sim.m.forfeit() < 0], tally, sim.m.teams)
					save_season(which)
				_sheet = [which]
				if scenes_on():
					_scene_wait = float(Cutscene.num.wait)
				else:
					_show_sheet()
		"sub":
			var on := actors[who]
			var out_goes := on.fig
			if benches and sim.runners[who].job < 5:
				benches.climb_out(sim.runners[who].team, out_goes.person, [out_goes.shirt, out_goes.trim], sim.m.teams[sim.runners[who].team], on.last.get("pos", sim.runners[who].pos))
			_new_numbers(true)
		"change", "goalie_off":
			if mode == "game" and (type == "goalie_off" or beside() or sim.runners[who].team == _my_team()):
				hud.tag((text[type] as String).format({"team": sim.m.teams[sim.runners[who].team].short}))
		"penalty_shot":
			if mode == "game":
				hud.tag(text.penalty_shot, 3.0)
		"call":
			sounds.play("tap", 0.8 * loud)
		"fight":
			hud.lineup()
			sounds.cheer(0.9)
			sounds.stands("ooh", 0.9)
			_drop_brooms()
		"punch":
			sounds.play("body", power, 30)
			sounds.play("hit", power * 0.7, 30)
			if fights(who):
				_puff(Vector3(sim.runners[who].pos.x, 0, sim.runners[who].pos.y), power * 0.3)
			_shake = maxf(_shake, power * 0.14)
			if who == my_ctrl():
				hand.rumble(0.5, power, 0.12)
			if power > 0.9:
				sounds.stands("ooh", 0.7)
		"knockout":                                      # the crowd holds its breath until they land
			sounds.play("hit", 1.0)
			sounds.play("body", 1.0)
			sounds.stands("ooh", 1.0)
			_shake = maxf(_shake, 0.40)
			if hand:
				hand.rumble(0.8, 1.0, 0.35)
			if bool(Figure.falls.ko[clampi(sim.m.fight.ko, 0, (Figure.falls.ko as Array).size() - 1)].lid):
				_lose_lid(who)
		"punch_miss":
			sounds.play("whiff", 0.8)
		"fight_over":
			sounds.play("whistle", 0.8)
			sounds.cheer(1.0)
			if who >= 0:
				benches.cheer(sim.runners[who].team, 2.5)
		"foul_seen":                                     # keep this moment, however and whenever the whistle comes
			if mode == "game":
				_foul = {"who": who, "on": sim.m.foul_on, "n": _taped - _ago, "tape": [], "at": clampi(_tape.size() - _ago, 0, FOUL_LEAD)}
		"hurt_seen":                                     # the hit that did it. If it's a penalty too, that comes right after and shows the same thing
			if who >= 0:
				if power > 0.8:
					sounds.stands("ooh", 1.0)
				_lose_gear(who, power > 0.8)
			if mode == "game" and _foul.is_empty():
				_foul = {"who": who, "on": sim.m.hurt_by, "n": _taped - _ago, "tape": [], "at": clampi(_tape.size() - _ago, 0, FOUL_LEAD), "hurt": true}
		"offside_seen":                                  # where they were as the ball went over the line, in case it's called
			if mode == "game":
				_off_seen = {"who": who, "on": -1, "n": _taped - _ago, "tape": [], "at": clampi(_tape.size() - _ago, 0, FOUL_LEAD), "call": "offside"}
		"hand_seen":                                     # the hand on the ball, and the teammate who got it
			var since := _taped - _hand_n
			if mode == "game" and _foul.is_empty() and since < 220 and _tape.size() > since + 10:
				_foul = {"who": who, "on": sim.last_by if sim.last_by != who else -1, "n": _hand_n, "tape": [], "at": clampi(_tape.size() - since, 0, FOUL_LEAD), "until": _taped + 30, "call": "hand_pass"}
		"no_goal_kick", "no_goal_crease", "own_goal", "out", "roof", "high_broom", "offside", "icing", "frozen", "hand_pass", "tripping", "interference", \
		"from_behind", "boarding", "roughing", "goalie_hit", "ref_hit", "half_time", "overtime", "penalty_over", "delayed_penalty", "too_early", "ball_broke", "shot_over", "hurt", "fighting", "delay_out", "delay_ice", "delay_hold", "net_off":
			_hurt = _hurt or type == "hurt"
			if type == "offside" and _foul.is_empty():
				_foul = _off_seen
				_off_seen = {}
			if type == "no_goal_crease" and who >= 0 and mode == "game" and _foul.is_empty():      # show who was in there
				_foul = {"who": who, "on": -1, "n": _taped - _ago, "tape": [], "at": clampi(_tape.size() - _ago, 0, FOUL_LEAD)}
			if mode != "demo" and (type != "too_early" or mine):
				hud.whistle(sim, type, who, _shirts_on())
			if type == "ball_broke":
				sounds.play("crack", 0.35 if mode == "demo" else 1.0)
				broken.split(sim.bpos, sim.bvel)
				if mode == "game" and _foul.is_empty():
					_foul = {"who": -1, "on": -1, "n": _taped - _ago, "tape": [], "at": clampi(_tape.size() - _ago, 0, FOUL_LEAD)}
				_puff(sim.bpos, 0.8)
				ball.visible = false
				ball_shadow.visible = false
			_ref_signal(type)


## Two brooms lying on the ice, until the next face-off.
var _dropped: Array[Node3D] = []

func _drop_brooms() -> void:
	_pick_up()
	for k: int in [sim.m.fight.a, sim.m.fight.b]:
		var n := actors[k].fig.dropped_broom()
		if n:
			add_child(n)
			_dropped.append(n)
			var away := Vector2.from_angle(sim.m.fight.way) * (-1.0 if k == sim.m.fight.a else 1.0)      # behind them, across
			var at := sim.m.fight.mid + away * 0.85 - Vector2.from_angle(sim.m.fight.look) * 1.0      # beyond them, where nobody falls on it
			var along: Vector3 = n.get_meta("along")
			var flat := Vector3(-away.orthogonal().x, 0, -away.orthogonal().y).rotated(Vector3.UP, 0.35)
			var lies := Transform3D(Basis(Quaternion(along, flat)), Vector3(at.x, 0.05, at.y))
			create_tween().tween_property(n, "transform", lies, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			actors[k].empty = true


func _pick_up() -> void:
	for n in _dropped:
		n.queue_free()
	_dropped.clear()
	loose.clear()
	for a in actors:
		a.empty = false


## Helmets and brooms that came off.
var loose := Loose.new()

## The last punch of a fight takes the helmet off.
func _lose_lid(who: int) -> void:
	if who < 0 or loose.has_lid(actors[who].fig):
		return
	var away := sim.m.fight.way + (0.0 if sim.m.fight.won == 0 else PI)
	var v := Vector2.from_angle(away) * 1.7 + Vector2.from_angle(sim.m.fight.look) * 0.55
	loose.throw(actors[who].fig, true, Vector3(v.x, 3.1, v.y), Vector3(v.y, 1.5, -v.x) * 4.5)


## Hurt: the broom drops out of their hands. After a huge hit it flies, and the helmet too.
func _lose_gear(who: int, huge: bool) -> void:
	var p: Runner = sim.runners[who]
	var way := Vector2.from_angle(p.fall_a)
	if sim.m.hurt_by >= 0:
		way = (p.pos - sim.runners[sim.m.hurt_by].pos).normalized()
	var turn := way.orthogonal() * (1.0 if randf() < 0.5 else -1.0)
	var go := way * (4.2 if huge else 1.0) + turn * (2.4 if huge else 0.9)
	loose.throw(actors[who].fig, false, Vector3(go.x, 3.4 if huge else 0.9, go.y), Vector3(go.y * 0.8, 7.0 if huge else 1.5, -go.x * 0.8))
	actors[who].empty = true
	if huge:
		var v := way * 3.4 - turn * 1.3
		loose.throw(actors[who].fig, true, Vector3(v.x, 3.6, v.y), Vector3(v.y, 1.2, -v.x) * 3.2)


func _puff(at: Vector3, power: float) -> void:
	puffs.position = Vector3(at.x, 0.05, at.z)
	puffs.scale_amount_max = 0.6 + power
	puffs.restart()


var _speed := PhoneSpeed.new()

## A phone draws fewer pictures a second where nothing moves fast, or everywhere to save the battery.
func _pace() -> void:
	var set_up: Dictionary = hud.touch.set_up
	var want := int(set_up.save_fps) if opt.saver or menu.visible or hud.pause.visible or hud.over() else int(set_up.most_fps)
	if Engine.max_fps != want:
		Engine.max_fps = want
		_timed = -60
		_slow = 0.0
	if want > int(set_up.save_fps):                  # only while something moves fast: in menus and with Battery Saver the phone may doze
		_speed.start(float(set_up.picture_ms))
	else:
		_speed.stop()
	_speed.picture_begins()


func _process(dt: float) -> void:
	if phone:
		_pace()
	if sim == null:
		return
	hud.update(self, dt)
	_find_quality(dt)
	_frame = lerpf(_frame, dt, 0.05)
	sounds.behind_menu(menu.visible and mode == "demo" or scene != null and scene.kind == "intro" and (scene as Intro).slammed())
	if not sounds.playing in ["", "menu"] and (mode != "game" or sim.m == null or (sim.m.phase == Match.Ph.PLAY and sim.dead_t <= 0.0)):      # the ball has dropped
		sounds.hush()
	sounds.duck(announcer.talking(), dt)
	sounds.house = {"game": 0.6, "semi": 0.8, "final": 1.0}[_night] if arena.place != "lake" else 0.45
	sounds.crowd(1.0 if mode == "kept" else clampf((absf(sim.bpos.x) - 12.0) / 12.0, 0.0, 1.0), mode in ["game", "kept"], dt)
	hats.visible = hats.t >= 0.0 and _replay < 0.0
	if get_tree().paused:
		return
	_doors()
	if scene:
		_draw_signs()
		_look_round()
		_neighbours()
		if scene.over:                             # the last picture stays up until everybody is on their spots
			scene.over_t += dt
			if sim.m.phase != Match.Ph.STOP or scene.over_t > 1.0:
				_leave_scene()
			return
		if scene.step(dt) and not (scene.kind != "end" and net and not net.host):      # the guest waits for the host
			end_scene()
		return
	if _scene_wait > 0.0:
		_scene_wait -= dt
		if _scene_wait <= 0.0:
			open_scene("end")
			return
	if _replay >= 0.0:
		_draw_signs()
		_look_round()
		_show_replay(dt)
		return
	var a := Engine.get_physics_interpolation_fraction() if between < 0.0 else between
	_drawn_at = _ticks - 1.0 + a
	_ball_off *= exp(-dt * 12.0)
	var bp := (sim.bpos if _ball_was.distance_to(sim.bpos) > 2.0 else _ball_was.lerp(sim.bpos, a))
	for who in actors:                                  # a won face-off: it's seen to go when the broom takes it, and has caught up a moment later
		if who.draw_t >= 0.0 and who.draw_t < Figure.DRAW_OVER + 0.02 and sim.m:
			_ball_off = Vector3(sim.m.spot.x, 0.1, sim.m.spot.y) - bp
	bp += _ball_off
	Actor.eyes = Vector3(sim.m.fight.mid.x, 1.2, sim.m.fight.mid.y) if sim.m and (sim.m.fight.on or _fight_cam > 0.0) else null      # the ball is lying somewhere, nobody cares (playtest, R42)
	var watched: Vector3 = Actor.eyes if Actor.eyes != null else bp
	_neighbours()
	_look_round()
	for p: Runner in sim.runners:
		var ac := actors[p.idx]
		ac.show_runner(sim, p, bp, a, dt)
		if benches and ac.visible and benches.early(p.idx):
			ac.visible = false
		if p.skid > 0.45 and ac.visible and p.vel.length() > 3.0 and Engine.get_process_frames() % 7 == p.idx % 7:      # ice off the shoes
			spray.position = Vector3(p.pos.x, 0.03, p.pos.y) + Vector3(p.vel.x, 0, p.vel.y).normalized() * 0.35
			spray.restart()
			sounds.play("slide", clampf(p.skid * p.vel.length() / 7.0, 0.1, 0.7) * _far(p.idx) * (0.7 if _hand_of(p.idx) else 0.25), 380)
		if ac.fig.landed and ac.visible:
			var g := ac.fig.ground()
			if sim.m and sim.m.fight.ko >= 0 and sim.m.fight.side_of(p.idx) >= 0:      # and there it is
				_shake = maxf(_shake, 0.30)
				sounds.play("body", 0.9)
				sounds.cheer(1.0)
				benches.cheer(sim.runners[sim.m.fight.a if sim.m.fight.won == 0 else sim.m.fight.b].team, 3.0)
			sounds.play("fall", 0.7 * (1.0 if _hand_of(p.idx) else 0.5))
			_puff(Vector3(g[0].x, 0, g[0].y), 1.0)
		if ac.fig.stepped and ac.visible:
			if p.vel.length() > 4.0 and randf() < 0.5:
				spray.position = Vector3(p.pos.x, 0.03, p.pos.y)
				spray.restart()
			sounds.play("step", clampf(p.vel.length() / 7.0, 0.15, 0.6) * _far(p.idx) * (1.0 if _hand_of(p.idx) else 0.25), 90)
		ac.ring.visible = false
	for k in keepers.size():
		keepers[k].show_goalie(sim.goalies[k], bp, a, dt)
	if officials:
		officials.update(sim, watched, flip, dt)
		bp = officials.held_ball(sim, bp, dt)
		benches.update(sim, watched if Actor.eyes != null else bp, dt, on_screen)
		_big_board()
	loose.step(dt * (actors[sim.m.fight.a]._pace if sim.m and sim.m.fight.on else 1.0))
	if mode == "game":
		_rings()
		_draw_signs()
	_show_ball(bp)
	land_ring.visible = bp.y > 0.9 and sim.dead_t <= 0.0 and not (sim.m and sim.m.frozen())
	if land_ring.visible:
		var l := sim.landing()
		land_ring.position = Vector3(l.x, 0.014, l.y)
	_camera(dt, false)
	hud.over_heads()


## Who's standing next to whom, so brooms go past people and not through them.
func _neighbours() -> void:
	var all: Array[Actor] = []
	all.append_array(actors)
	all.append_array(keepers)
	if officials:
		all.append_array(officials.people)
	for x: Actor in all:
		x.fig.beside.clear()
	for i in all.size():
		if not all[i].visible: continue
		for k in range(i + 1, all.size()):
			if all[k].visible and all[i].fig.position.distance_squared_to(all[k].fig.position) < 3.2:
				all[i].fig.beside.append(all[k].fig)
				all[k].fig.beside.append(all[i].fig)


## Who can be seen from here.
var _view_in := Transform3D.IDENTITY
var _view_wide := Vector2.ONE
var _frame := 1.0 / 60.0                  # how long a picture takes lately

func _look_round() -> void:
	_view_in = cam.global_transform.affine_inverse()
	var t := tan(deg_to_rad(cam.fov) * 0.5)
	var s := get_viewport().get_visible_rect().size
	_view_wide = Vector2(t * s.x / maxf(s.y, 1.0), t)
	var busy: Array[Actor] = []                         # yours and whoever has the ball always move smoothly
	var quick := not phone and _replay < 0.0 and scene == null and _frame < 1.0 / float(Figure.looks().busy)      # so many pictures a second that nobody sees a pose last two of them (playtest, R51: 120)
	if benches:
		benches.turns = 8 if quick else 4
	if quick or phone and mode == "game":
		for k: int in [my_ctrl(), sim.carrier] + others.map(func(c: Controls) -> int: return ctrl_of(others.find(c) + 1)):
			if k >= 0 and k < actors.size():
				busy.append(actors[k])
	for r: Runner in sim.runners:                       # nor does anybody hit or hitting look right with half the pictures (playtest, R42)
		if r.hit_t > 0.0 or r.recover_t > 0.0 or r.st in [Sim.St.STUMBLE, Sim.St.THROWN, Sim.St.PINNED, Sim.St.DOWN]:
			busy.append(actors[r.idx])
	var turn := Engine.get_process_frames()
	for a: Actor in actors + keepers + (officials.people if officials else [] as Array[Actor]):
		a.seen = on_screen(a.fig.position)
		turn += 1
		if quick and a.seen and not a in busy and a.draw_t < 0.0:
			a.seen = turn % 2 == 0
		if (opt.quality == "low" or phone and _replay < 0.0 and scene == null) and not a in busy and a.seen and a.fig.position.distance_squared_to(cam.position) > 200.0:      # slow PCs and phones: every other frame for people far away
			a.seen = (Engine.get_process_frames() + a.fig.number) % 2 == 0


## Somebody standing there, with a good margin round them.
func on_screen(at: Vector3) -> bool:
	var p := _view_in * (at + Vector3(0, 1, 0))
	return p.z < 1.5 and absf(p.x) < -p.z * _view_wide.x + 2.5 and absf(p.y) < -p.z * _view_wide.y + 2.5


## The ball and its shadow.
func _show_ball(bp: Vector3) -> void:
	bp += arena.net_give(bp)
	var move := bp + Vector3(0, 0.0146, 0) - ball.position
	ball.position = bp + Vector3(0, 0.0146, 0)          # drawn 20% bigger, so lift it to sit on the ice
	var flat := Vector3(move.x, 0, move.z)
	if flat.length() > 0.0005 and flat.length() < 1.0:
		ball_mesh.rotate(Vector3.UP.cross(flat.normalized()).normalized(), flat.length() / (0.073 * _ball_big))
	ball_shadow.position = Vector3(bp.x, 0.012, bp.z)
	ball_shadow.scale = Vector3.ONE * (1.0 + bp.y * 0.6) * _ball_big
	arena.see_through(bp, cam.position, get_process_delta_time())
	arena.nets_stand(sim.m)


const RING: Array[Color] = [Color(1.0, 0.95, 0.25, 0.95), Color(0.25, 0.75, 1.0, 0.9), Color(1.0, 0.35, 0.85, 0.95), Color(0.58, 0.32, 1.0, 0.95)]


## The colour of somebody's ring. On one PC everybody has their own; online the others are all the same.
func ring_of(h: int) -> Color:
	return RING[mini(h, RING.size() - 1)] if others else RING[0 if h == me else 1]



## A ring under each person's player. Yours is bright, your friends' are blue.
## A face-off that's yours to take: "wait", "now", or "early" while you're locked out for going too soon. "" = none.
func draw_state(at: int) -> String:
	if mode != "game" or scene or _replay >= 0.0 or not sim.m.taking_draw(sim, at):
		return ""
	if sim.m.early[sim.runners[at].team] > 0.0:
		return "early"
	return "wait" if sim.m.phase == Match.Ph.DRAW else "now"


const DRAW_COLOURS := {"wait": Color(1.0, 0.5, 0.05, 0.85), "now": Color(0.15, 0.95, 0.35, 0.95), "early": Color(0.95, 0.12, 0.08, 0.95)}

func _draw_signs() -> void:
	var at := my_ctrl()
	var how := draw_state(at)
	var to: int = _pass_to[0]
	for k in others.size():
		if how == "":
			at = ctrl_of(k + 1)
			how = draw_state(at)
			to = _pass_to[k + 1]
	draw_ring.visible = how != ""
	for dot in _draw_dots:
		dot.visible = how != "" and to >= 0
	if how == "":
		draw_ring.scale = Vector3.ONE
		return
	draw_ring.position = Vector3(sim.m.spot.x, 0.016, sim.m.spot.y)
	draw_ring.scale = draw_ring.scale.lerp(Vector3.ONE * (1.4 if how == "now" else 1.0), 0.3)
	(draw_ring.material_override as StandardMaterial3D).albedo_color = DRAW_COLOURS[how]
	if to >= 0:
		var gap := sim.runners[to].pos - sim.m.spot
		for k in _draw_dots.size():
			var p := sim.m.spot + gap.normalized() * lerpf(1.7, maxf(gap.length() - 0.9, 1.8), k / float(_draw_dots.size() - 1))
			_draw_dots[k].position = Vector3(p.x, 0.015, p.y)


func _rings() -> void:
	for keeper: Actor in keepers:
		keeper.ring.visible = false
	for to: int in _pass_to:
		if to == -1 or to >= actors.size():
			continue
		var pr := actors[to].ring if to >= 0 else keepers[Runner.KEEPER - to].ring
		if to < 0:
			var at := sim.goalies[Runner.KEEPER - to].pos
			pr.position = Vector3(at.x, 0.016, at.y)
		pr.visible = true
		pr.scale = Vector3.ONE * 0.8
		(pr.material_override as StandardMaterial3D).albedo_color = Color(0.2, 0.75, 0.35, 0.75)
	for h in sim.human_team.size():
		var at := sim.ctrl_of(h)
		if at < 0 or at >= actors.size():
			continue
		var r := actors[at].ring
		r.visible = true
		var c := ring_of(h)
		if sim.runners[at].crease_early and sim.m.live():      # red: in the crease before the ball, so a goal wouldn't count
			c = Color(0.95, 0.12, 0.08, 0.95)
		(r.material_override as StandardMaterial3D).albedo_color = c
		if (h == me or others) and at != _last_ctrl.get(h, -1):
			_last_ctrl[h] = at
			r.scale = Vector3.ONE * 2.2                    # flash when your player changes
		r.scale = r.scale.lerp(Vector3.ONE, 0.15)


## Behind and above, always looking up the rink, like the usual hockey-game view. It moves in for face-offs, near the net and
## for goals, and backs off when play is stretched out.
var _fight_cam := 0.0

func _camera(dt: float, snap: bool) -> void:
	focus(0.0)
	var b := sim.bpos
	var at := my_ctrl()
	for k in others.size():                                                # only somebody else here is on the ice
		if (at < 0 or sim.runners[at].out) and ctrl_of(k + 1) >= 0:
			at = ctrl_of(k + 1)
	var want: Vector3
	var back := Vector3(-12.6, 8.4, 0)
	var fov := 48.0
	_play_t = 0.0 if sim.m and sim.m.phase == Match.Ph.DRAW else _play_t + dt
	var quick := 4.0                          # how fast it follows, and how fast it zooms
	var zoom_quick := 2.2
	var up := 0.4
	var fit := false                          # two people on this PC: wide enough for both and the ball
	_fight_cam = 1.0 if sim.m and (sim.m.fight.on or _fight_cam > 0.0 and sim.m.phase == Match.Ph.STOP and sim.m.why == "fighting") else 0.0      # until everybody lines up again
	if _fight_cam > 0.0 and mode != "demo":                        # beside the two of them, from whichever side there's room on
		var ft := sim.m.fight
		var from := Vector2.from_angle(ft.look)
		want = Vector3(ft.mid.x, 0, ft.mid.y)
		back = Vector3(from.x * flip * 3.9, 1.65, from.y * 3.9)      # x is turned round again below, like everybody else's
		fov = 43.0
		up = 1.2
		quick = 7.0
		zoom_quick = 5.0
		if ft.won >= 0:                                            # the last punch: right in on it, then down to the ice with them
			var falls_to := Vector2.from_angle(ft.way) * (1.0 if ft.won == 0 else -1.0)
			var fell := smoothstep(0.35, 1.5, ft.ko_t) if ft.on else 1.0
			want += Vector3(falls_to.x, 0, falls_to.y) * (0.25 + 1.05 * fell)
			from = from.rotated(clampf(from.angle_to(falls_to), -1.0, 1.0) * -0.22 * fell)
			back = Vector3(from.x * flip * 3.9, lerpf(1.25, 1.05, fell), from.y * 3.9)
			fov = lerpf(31.0, 46.0, fell)
			up = lerpf(1.35, 0.72, fell)
			quick = 9.0
			zoom_quick = 9.0
	elif mode == "demo" or at < 0 or sim.runners[at].out:
		want = Vector3(clampf(b.x, Rink.cut() - 19.0, 19.0 - Rink.cut()) - 2.0, 0, b.z * 0.55)       # low, from beside the boards, like a TV crew
		back = Vector3(-7.5, 3.3, 9.5 - want.z)
		up = 1.0
		quick = 1.6
		flip = 1.0
	else:
		var p := sim.runners[at].pos + actors[at].off
		var x := b.x * flip                       # worked out as if attacking up the screen
		var px := p.x * flip
		if mode == "practice":
			var ax := minf(lerpf(px, x, 0.35) + 4.0, px + 4.8)       # never leave your own player off the screen
			want = Vector3(clampf(maxf(ax, px - 6.0), -23.0, 24.5), 0, clampf(lerpf(p.y, b.z, 0.35) * 0.7, p.y - 5.0, p.y + 5.0))
		elif not beside() and (sim.m.phase == Match.Ph.DRAW or sim.m.phase == Match.Ph.PLAY and _play_t < 0.35):   # face-off: right down in it
			want = Vector3(sim.m.spot.x * flip + 0.6, 0, sim.m.spot.y)
			back = Vector3(-5.2, 4.0, 1.9 * flip)                      # over the shoulder, so your own player doesn't hide the ball
			fov = 44.0
			up = 0.7
			if others:                                                 # room for the one on the wing
				back = Vector3(-9.0, 6.4, 0.0)
				fov = 52.0
				fit = true
			quick = 5.0
			zoom_quick = 3.0
		elif _goal_who >= 0 and sim.dead_t > 0.0:                      # a goal: go to whoever scored
			var g := actors[_goal_who].fig.position
			var since := (sim.m.r.goal_wait - sim.dead_t) as float
			want = Vector3(g.x * flip, 0, g.z)
			if since < goals.net_first:                                # first the net, with the lamp going behind it
				var way := signf(_goal_x) * flip
				want = Vector3(way * (Rink.GOAL_X + 0.4), 0.5, 0)
				back = Vector3(-way * 9.0, 2.6, 2.6 if _goal_x > 0.0 else -2.6)
				fov = 42.0
				snap = snap or not _net_cut and way < 0.0          # at the other end: straight there
				_net_cut = true
				quick = 6.0
				zoom_quick = 5.0
			else:                                                      # then from the end of the rink, with the others running in behind
				var turn := (0.85 - since * 0.12) * (-1.0 if g.z > 0.0 else 1.0)
				var rain := smoothstep(1.6, 3.4, hats.t)               # hats coming down: higher and wider
				back = Vector3(cos(turn) * 5.6 * signf(g.x) * flip, 2.3 + 1.6 * rain, sin(turn) * 5.6)
				fov = lerpf(fov, 64.0, rain)
				snap = snap or not _party_cut
				_party_cut = true
				quick = 7.0
			up = 1.0
			zoom_quick = 3.0
		elif beside():                                                 # two people against each other: from beside the rink, wide enough for both
			var them := _people_at()
			var deep := b.z * 0.5
			var close := b.z                                           # nobody right under the camera
			for v in them:
				deep += v.y * 0.5 / them.size()
				close = maxf(close, v.y)
			them.append(Vector2(x, b.z))
			var draw: bool = sim.m.phase == Match.Ph.DRAW
			var deep_at := clampf(maxf(deep * 0.6, close - 4.5), -4.0, 7.0) - 0.5
			var mid := x                                               # as far from the left edge as from the right, the way it looks from there
			for k in 5:
				var l := 9.0
				var r := -9.0
				for v: Vector2 in them:
					var off := (v.x - mid) / ((deep_at + 12.6 - v.y) * 0.84 + 4.4)
					l = minf(l, off)
					r = maxf(r, off)
				mid += (l + r) * 6.0
			want = Vector3(clampf(mid, Rink.cut() - 22.5, 22.5 - Rink.cut()), 0, deep_at)
			back = Vector3(0, 8.3, 12.6)
			quick = 6.0
			up = 0.0
			fov = (36.0 if draw else 43.0) * float({"close": 0.9, "normal": 1.0, "far": 1.12}[opt.camera])
			fit = true
		else:
			var spread := Vector2(px - x, p.y - b.z).length()
			var them := _people_at()
			if others and them.size() > 1:                             # more people on one team: whoever is furthest back stays in the picture, and so does the ball
				var least := x
				var mid := 0.0
				var gap := 0.0
				for v in them:
					spread = maxf(spread, Vector2(v.x * flip - x, v.y - b.z).length())
					least = minf(least, v.x * flip)
					mid += v.y / them.size()
					for w in them:
						gap = maxf(gap, v.distance_to(w))
				spread = maxf(spread, gap * 0.8) + 2.0
				p = Vector2(least * flip, mid)
				px = least
				fit = true
			var zoom := clampf(0.92 + (spread - 6.0) * 0.022, 0.92, 1.4 if others else 1.2)
			var close := clampf((x + Rink.cut() - 14.0) / 8.0, 0.0, 1.0)            # near their net: closer, so you can see where to shoot
			var deep := _deep_view(x, b.z, dt)
			zoom -= 0.14 * close * clampf(1.6 - spread / 9.0, 0.0, 1.0) * lerpf(1.0, float(DEEP.zoom), deep)
			back = Vector3(-15.2, 10.6, 0) * zoom * {"close": 0.85, "normal": 1.0, "far": 1.2}[opt.camera]
			var lead := clampf(sim.bvel.x * flip * 0.12, -1.5, 2.0)    # look where the ball's going
			var ax := clampf(lerpf(px, x, 0.6) + 3.0 + lead, px - 9.0, px + 6.5)
			var home := clampf(inverse_lerp(float(HOME["from"][0]), float(HOME["from"][1]), -x + Rink.cut()), 0.0, 1.0)
			want = Vector3(clampf(ax, Rink.cut() - 20.5 - float(HOME.back) * home, 23.0 - Rink.cut()) - float(DEEP.back) * deep, 0, clampf(lerpf(p.y, b.z, 0.2 if others else 0.6) * 0.75, p.y - 7.5, p.y + 7.5))
			if arena.look.has("behind"):                               # something stands behind the ends here: no further back than this, look down more instead
				back.x = maxf(back.x, lerpf(back.x, -float(arena.look.behind[0 if flip > 0.0 else 1]) - want.x, home))
			if _play_t < 2.0:
				zoom_quick = 2.6
		want.x *= flip
	back.x *= flip
	if fit:
		want = _with_ball(want, back, up)
		fov = _wide_enough(_under_roof(want + back), want + Vector3(0, up, 0), fov)
	if snap:
		_look = want
		_back = back
		_fov = fov
		_up = up
	else:
		_look = _look.lerp(want, 1.0 - exp(-dt * quick))
		var z := 1.0 - exp(-dt * zoom_quick)
		_back = _back.lerp(back, z)
		_fov = lerpf(_fov, fov, 1.0 - exp(-dt * 7.0) if fit and fov > _fov else z)
		_up = lerpf(_up, up, z)
		if fit:                                                        # and from where it is this moment, not just where it's going
			_look = _with_ball(_look, _back, _up)
			var now := _wide_enough(_under_roof(_look + _back), _look + Vector3(0, _up, 0), _fov)
			_fov = maxf(_fov, lerpf(_fov, now, 1.0 - exp(-dt * 12.0)))
	_shake = move_toward(_shake, 0.0, dt * 0.9)
	var jig := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.4
	cam.fov = _fov
	cam.position = _under_roof(_look + _back) + jig
	cam.look_at(_look + Vector3(0, _up, 0) + jig * 0.5, Vector3.UP)


## How far the view goes back while your team has the ball in their end: 0 = the usual, 1 = all the way. Takes a moment, so it doesn't follow every bounce.
func _deep_view(x: float, z: float, dt: float) -> float:
	var ours: bool = sim.m != null and (sim.carrier >= 0 and sim.runners[sim.carrier].team == _my_team() or sim.carrier < 0 and sim.last_team == _my_team())
	var off := Vector2(Rink.GOAL_X - x, z).length()
	var slot := (1.0 - smoothstep(float(DEEP.slot[0]), float(DEEP.slot[1]), off)) * (1.0 - smoothstep(float(DEEP.wide[0]), float(DEEP.wide[1]), absf(z)))
	var want := smoothstep(float(DEEP["from"][0]), float(DEEP["from"][1]), x + Rink.cut()) * (1.0 - slot) if ours else 0.0
	_deep = move_toward(_deep, want, dt * 1.2)
	return smoothstep(0.0, 1.0, _deep)


const TOO_FAR := 14.0                    # three or four people here: this far from the ball the picture stops waiting for you, and an arrow shows where you are

## Where everybody playing here is, for the camera.
func _people_at() -> Array[Vector2]:
	var all: Array[Vector2] = []
	var ball_at := sim.ball2()
	for h in sim.human_team.size():
		var k := ctrl_of(h)
		if k >= 0 and not sim.runners[k].out:
			var at := sim.runners[k].pos + actors[k].off
			all.append(at if others.size() < 2 else ball_at + (at - ball_at).limit_length(TOO_FAR))
	return all


## Zoom out until the people here and the ball are in the picture, with a little room round them.
func _wide_enough(eye: Vector3, to: Vector3, least: float, people := true) -> float:
	var see := Transform3D(Basis.looking_at(to - eye), eye).affine_inverse()
	var s := get_viewport().get_visible_rect().size
	var need := tan(deg_to_rad(least) * 0.5)
	var them: Array[Vector3] = [Vector3(sim.bpos.x, 0, sim.bpos.z)]
	if people:
		for at in _people_at():
			them.append_array([Vector3(at.x, 0, at.y), Vector3(at.x, 1.8, at.y)])
	for v in them:
		var q := see * v
		if q.z < -1.0:
			need = maxf(need, maxf(maxf(q.y * 1.12, -q.y * 1.25), absf(q.x) * 1.1 * s.y / maxf(s.x, 1.0)) / -q.z)
	return minf(rad_to_deg(atan(need)) * 2.0, WIDEST)


const WIDEST := 68.0

## People too far apart to fit in with the ball, however wide it gets: the ball comes first, so it looks further toward that (R48).
func _with_ball(look: Vector3, back: Vector3, up: float) -> Vector3:
	var b := Vector3(sim.bpos.x, look.y, sim.bpos.z)
	for n in 60:
		if _wide_enough(_under_roof(look + back), look + Vector3(0, up, 0), 20.0, false) < WIDEST - 2.0:
			break
		look = look.move_toward(b, 0.4)
	return look


## Keep the camera inside the building, below the lamps. What it loses in height it gets back in distance.
func _under_roof(at: Vector3) -> Vector3:
	if arena.place == "lake":
		return at
	if arena.look.has("roof"):                         # the real ones: how high there's room for it, by how far from the middle
		at.z = clampf(at.z, arena.look.sides[0], arena.look.sides[1])
		at.x = clampf(at.x, -40.6, 40.6)
		var high := clampf((at.y - 5.5) / 2.5, 0.0, 1.0)      # low down it stays in front of the walls behind the nets, higher up it looks over them
		at.x = clampf(at.x, lerpf(arena.look.ends[0], -40.6, high), lerpf(arena.look.ends[1], 40.6, high))
		var under: Array = arena.look.roof
		for k in range(1, under.size()):
			if absf(at.z) <= under[k][0] or k == under.size() - 1:
				var room := lerpf(under[k - 1][1], under[k][1], clampf(inverse_lerp(under[k - 1][0], under[k][0], absf(at.z)), 0.0, 1.0))
				if at.y > room:
					at.x = clampf(at.x + signf(_back.x) * (at.y - room) * 0.7, -40.6, 40.6)
					at.y = room
				break
		return at
	var top := 14.6 - 0.25 * absf(at.z) - 1.75
	if at.y > top:
		at.x += signf(_back.x) * (at.y - top) * 0.7
		at.y = top
	at.x = clampf(at.x, -40.6, 40.6)
	if arena.place == "old":
		at.z = clampf(at.z, -20.0, 20.0)
	if absf(at.z) > 14.0 and (arena.place != "old" or at.z < 0.0):                      # and under the heaters over the stands
		at.y = minf(at.y, lerpf(8.3, 6.7, clampf((absf(at.z) - 14.0) / 1.6, 0.0, 1.0)))
	return at


## Everyone on the scoring side puts their broom up.
var _counted := 0                      # the last second of this half the crowd has shouted

func _count_down() -> void:
	var g := sim.m
	if g == null or mode != "game" or g.phase != Match.Ph.PLAY or sim.dead_t > 0.0 or g.ps >= 0 or g.quiet:
		return
	var left := ceili(g.clock)
	if left > 5 or left < 1:
		_counted = 0
	elif left != _counted:
		_counted = left
		sounds.chant(left)


func _cheer(team: int, who := -1) -> void:
	if sim.m == null or team < 0:
		return
	for p: Runner in sim.runners:
		if p.team == team:
			var ways: Array = Actor.fun.scorer if p.idx == who else Actor.fun.team
			actors[p.idx].start_party(ways[absi(hash([sim.m.score, sim.m.teams[0].name, p.idx])) % ways.size()])      # the same on both PCs online
		else:
			actors[p.idx].calm()
			actors[p.idx].glum = true
	keepers[team].cheer = 1.0
	keepers[1 - team].slump = 1.0
	benches.cheer(team, 3.5)


func _ref_signal(type: String) -> void:
	if officials == null:
		return
	var x := sim.bpos.x
	match type:
		"no_goal_kick", "no_goal_crease": officials.call_it("wash", x, 2.6)
		"icing": officials.call_it("icing", x)
		"tripping", "interference", "from_behind", "boarding", "roughing", "goalie_hit", "ref_hit", "high_broom", "hand_pass", "hurt", "delay_out", "delay_ice", "delay_hold": officials.call_it(type, x, 3.4)
		"delayed_penalty", "penalty_over", "too_early", "half_time", "overtime": pass
		"own_goal": officials.call_it("goal", x, 3.0)
		_: officials.call_it("whistle", x)


## The scoreboards on the end walls.
func _big_board() -> void:
	var g := sim.m
	var c := ceili(g.clock)
	var lines: Array[String] = ["", ""]
	for n in g.pens.size():
		var p := g.pens[n]
		var k: int = sim.runners[p.who].team
		if g._serving(n):
			lines[k] += "%d  %d:%02d   " % [int(g.teams[k].players[g.man(sim, p)].number), int(p.t) / 60, int(p.t) % 60]
	if arena.board: arena.board.show_game({"names": [g.teams[0].short, g.teams[1].short], "colours": [Color(g.teams[0].shirt as String), Color(g.teams[1].shirt as String)], "score": g.score.duplicate(),
		"clock": "%d:%02d" % [c / 60, c % 60], "half": text.halves[mini(g.half, 3) - 1], "shots": (text.board_shots as String).format({"a": g.shots[0], "b": g.shots[1]}), "lines": lines})


# ---------------------------------------------------------------- replays after a goal or a penalty
const FOUL_LEAD := 80                   # ticks shown before the foul itself
const TAPE := 330                       # ticks kept: five and a half seconds
const GOAL_TAIL := 72                   # ticks kept after a goal

func _record() -> void:
	var heard := sounds.heard
	sounds.heard = []
	if mode != "game" or sim.m.phase == Match.Ph.DRAW:
		return
	var f := {"b": sim.bpos, "a": [], "g": [], "k": broken.where(), "n": arena.goals_now(), "o": loose.where(), "s": heard}
	for p: Runner in sim.runners:                          # exactly as they are at this step, not as they were last drawn: that's never at even moments, and in slow motion it shows
		f.a.append(actors[p.idx].picture(sim, p, sim.bpos, 1.0) if not p.out else {})
	for k in keepers.size():
		var g := sim.goalies[k]
		f.g.append(keepers[k].picture_goalie(g, sim.bpos, 1.0) if g.off != Goalie.OFF and g.off != Goalie.WANTED else {})       # not one who's on the bench for an extra player
	f.r = officials.at_step((_ticks - _drawn_at) * Sim.DT)
	_tape.append(f)
	_taped += 1
	for seen: Dictionary in [_foul, _off_seen]:                        # keep the foul, however long the ref waits for the whistle
		if not seen.is_empty() and _taped == int(seen.get("until", int(seen.n) + 75)):
			seen.tape = _tape.slice(maxi(_tape.size() - (_taped - int(seen.n)) - FOUL_LEAD, 0))
	if not _save.is_empty() and (_save.tape as Array).is_empty() and _taped >= int(_save.n) + int(float(goals.save_replay.tail) * 60.0):      # the save itself, before it's too long ago
		var since := _taped - int(_save.n)
		var lead := int(float(goals.save_replay.lead) * 60.0)
		_save.tape = _tape.slice(maxi(_tape.size() - since - lead, 0))
		_save.at = maxi((_save.tape as Array).size() - since, 0)
	if _goal_who >= 0 and _taped == _goal_n + GOAL_TAIL:
		_goal_tape = _tape.slice(maxi(_tape.size() - 280, 0))
	best.step()
	if _tape.size() > TAPE:
		_tape.pop_front()


var _replay_heard := -1                 # the last moment of the tape whose sounds were played

func _start_replay(from: float, view: int) -> void:
	_replay = from
	_replay_fresh = true
	_replay_end = _tape.size() - 1.0
	_replay_cam = view
	_replay_side = 1.0 if randf() > 0.5 else -1.0
	_angles = goals.replays[view % (goals.replays as Array).size()] if view < 3 else []
	if view == 8:
		_angles = [goals.save_replay.angles[posmod(_save_way, (goals.save_replay.angles as Array).size())]]
	_angle = -1
	_next_angle()
	if view == 10:
		var f: Dictionary = _tape[clampi(_mark, 0, _tape.size() - 1)]
		var at: Vector2 = f.a[_foul_at].get("pos", Vector2.ZERO)
		_seen_from = Vector3(at.x, 0, (f.b as Vector3).z)
		_seen_side = -signf(at.y + _seen_from.z) if absf(at.y + _seen_from.z) > 2.0 else _replay_side      # from the side with more room
		_replay_end = minf(_replay_end, _mark + 40.0)
		hud.seen(sim, "offside", _foul_at, _shirts_on(), maxi(roundi(absf(at.x) * 3.28), 1))
	elif view == 11:
		hud.seen(sim, "hand_pass", _foul_at, _shirts_on(), _foul_on)
	loose.hold()
	broken.held = true
	arena.held = true
	hud.replay(true)
	if _reel.is_empty():
		announcer.replay(view)
	if net and _reel.is_empty():
		net.replay_on([view, _replay_side, _save_way if view == 8 else _foul_at, _foul_on])


## The same goal again from somewhere else. False if that was the last one.
func _next_angle() -> bool:
	if _angle + 1 >= _angles.size():
		return false
	_angle += 1
	var v: Dictionary = _angles[_angle]
	_replay = clampf(_mark + float(v.from) * 60.0, 0.0, _tape.size() - 2.0)
	_replay_end = clampf(_mark + float(v.to) * 60.0, _replay + 1.0, _tape.size() - 1.0)
	_replay_fresh = true
	var at := int(_replay)
	for n in actors.size():                                            # somebody on the ice went down longer ago than that
		if _tape[at].a[n].get("st", 0) in [Sim.St.DIVE, Sim.St.DOWN]:
			for k in range(maxi(at - 110, 0), maxi(at - 24, 0), 4):
				_replay_pose(actors[n], _tape[k].a[n], _tape[k].a[n], 0.0, 0.067)
	for k in range(maxi(int(_replay) - 24, 0), int(_replay), 3):      # run them up to it, so nobody starts in the middle of a fall
		_pose_all(_tape[k], _tape[k], 0.0, 0.05)
	return true


func _stop_replay() -> void:
	_replay = -1.0
	if net and not own_reel():
		net.replay_over()
	if sim.m and sim.m.why == "goal" and sim.dead_t > 0.0:            # skipped ahead: straight on to the face-off
		sim.dead_t = minf(sim.dead_t, 0.4)
	if not _tape.is_empty():
		_show_broken(_tape.back().k, _tape.back().k, 0.0)
	loose.let_go()
	broken.held = false
	arena.held = false
	arena.calm_goals()
	_tape.clear()
	hud.replay(false)
	if _reel_kind != "":
		_reel_over()
		return
	_camera(1.0, true)


func _show_replay(dt: float) -> void:
	var pace := 0.45 if _replay > _mark - 30.0 and _replay < _mark + 28.0 else 0.9
	if not _angles.is_empty():
		var v: Dictionary = _angles[_angle]
		pace = v.slow_pace if v.has("slow") and _replay > _mark + float(v.slow) * 60.0 else v.pace
	if _reel_kind != "":
		_reel_t += dt
		if _replay_cam == 5:
			pace = pace * 0.5 + 0.5 * float(Highlights.num.hit_pace)
	if _replay_cam == 4:                                                  # the ball breaking: nearly stopped as it's hit
		pace = 0.12 if _replay > _mark - 6.0 and _replay < _mark + 12.0 else (0.3 if _replay > _mark - 18.0 and _replay < _mark + 45.0 else 0.9)
	elif _replay_cam == 10:                                               # and nearly stopped as the ball goes over the line
		pace = 0.06 if _replay > _mark - 3.0 and _replay < _mark + 2.0 else (0.35 if _replay > _mark - 20.0 and _replay < _mark + 14.0 else 0.9)
	elif _replay_cam == 11:
		pace = 0.35 if _replay > _mark - 14.0 and _replay < _mark + 12.0 or _replay > _replay_end - 45.0 else 0.8
	_replay += dt * 60.0 * pace
	if _replay >= _replay_end and _next_angle():
		pass
	elif _replay >= _replay_end and (own_reel() or net == null or net.host) and _next_play():
		pass
	elif _replay >= _replay_end and net and not net.host and not own_reel():
		_replay = _replay_end - 0.01                                      # wait for the host to say it's over
	elif _replay >= _replay_end:
		_stop_replay()
		return
	var k := int(_replay)
	var a := _replay - k
	var f: Dictionary = _tape[k]
	if mode == "kept":                                                    # with the sounds it had
		for past in range(_replay_heard + 1 if _replay_heard < k and k - _replay_heard < 12 else k, k + 1) if _replay_heard != k else []:
			for s: Array in _tape[past].get("s", []):
				sounds.play(s[0], s[1])
		_replay_heard = k
	var nx: Dictionary = _tape[mini(k + 1, _tape.size() - 1)]
	var bp: Vector3 = (f.b as Vector3).lerp(nx.b, a)
	_neighbours()
	_pose_all(f, nx, a, dt * pace)
	arena.goals_as(f.n, a * Sim.DT)
	_show_ball(bp)
	_show_broken(f.k, nx.k, a)
	loose.put(f.get("o", []), nx.get("o", []), a)
	land_ring.visible = false
	aim_mark.visible = false
	for mark in aim_marks:
		mark.visible = false
	var s := signf(_goal_x)
	var eye := Vector3.ZERO
	var to := Vector3(bp.x, clampf(bp.y, 0.3, 1.5), bp.z)
	var far := Rink.cut()
	var at_net := Vector3(s * (27.3 - far), 0.7, 0)
	match _angles[_angle].cam if not _angles.is_empty() else "":
		"keeper", "low", "behind":                                        # stay with the goalie, not with the ball
			var g := keepers[_save_keeper].fig.position
			g = Vector3(g.x, 0.75, g.z)
			to = g + ((to - g) * 0.22).limit_length(0.7)                  # with a glance toward the ball
			match _angles[_angle].cam:
				"keeper": eye = Vector3(s * (21.6 - far), 1.35, _replay_side * 2.2)
				"low": eye = Vector3(s * (24.4 - far), 0.40, _replay_side * 3.4)
				"behind": eye = Vector3(s * (29.6 - far), 1.75, _replay_side * 1.5)
		"side": eye = Vector3(s * (21.0 - far), 2.0, _replay_side * (Rink.HALF_WID - 4.0))
		"over": eye = Vector3(s * (28.6 - far), 3.4, _replay_side * 1.4)
		"chase": eye = Vector3(bp.x - s * 6.5, 4.4, bp.z + _replay_side * 3.0)
		"stands":
			eye = Vector3(s * (11.0 - far), 6.4, _replay_side * (Rink.HALF_WID - 1.1))
			to = to.lerp(at_net, 0.25)
		"above":
			eye = Vector3(s * (24.6 - far), 5.0, _replay_side * 0.5)
			to = Vector3(s * (26.0 - far), 0.0, 0).lerp(to, 0.3)
		"inside":                                                         # through the back of the net
			eye = Vector3(s * (29.1 - far), 1.25, _replay_side * 0.75)
			to = Vector3(bp.x, clampf(bp.y, 0.5, 1.2), bp.z).lerp(Vector3(s * (26.5 - far), 0.8, 0), clampf((absf(bp.x) + far - 22.0) / 4.0, 0.0, 1.0) * 0.7)
		"post":
			eye = Vector3(s * (25.6 - far), 0.42, _replay_side * 3.3)
			to = at_net.lerp(to, 0.5)
	if _replay_cam == 3 or _replay_cam == 5:                                                  # a foul: stay with whoever did it, seen from the middle of the ice
		var p := actors[_foul_at].fig.position
		actors[_foul_at].ring.visible = _replay_cam == 3                              # a red ring under whoever gets the penalty
		(actors[_foul_at].ring.material_override as StandardMaterial3D).albedo_color = Color(0.95, 0.12, 0.08, 0.9)
		actors[_foul_at].ring.scale = Vector3.ONE
		if _foul_on >= 0:                                                 # both of them in the picture
			var q := actors[_foul_on].fig.position
			p = p.lerp(q, 0.5) if p.distance_to(q) < 5.0 else p
		to = Vector3(p.x, 0.8, p.z)
		eye = Vector3(p.x + _replay_side * 3.2, 2.2, p.z - (signf(p.z) if absf(p.z) > 0.5 else 1.0) * 4.6)
	if _replay_cam == 10:                                                 # offside: along the red line, so you see how far over they were
		var p := actors[_foul_at].fig.position
		_ring_red(_foul_at)
		var mid := (_seen_from.z + p.z) * 0.5
		var away := _seen_side
		eye = Vector3(_seen_from.x * 0.25, 3.4, clampf(mid + away * clampf(absf(_seen_from.z - p.z) * 0.5 + absf(_seen_from.x) * 0.5 + 6.0, 6.5, 13.0), -12.5, 12.5))
		to = Vector3(_seen_from.x * 0.5, 0.5, mid)
	if _replay_cam == 11:                                                 # a hand pass: whose hand it was, then who got it
		var from := actors[_foul_at].fig.position
		var got := actors[_foul_on if _foul_on >= 0 else _foul_at].fig.position
		_ring_red(_foul_at)
		var over := smoothstep(_mark + 10.0, _mark + 40.0, _replay)
		var mid := Vector3(bp.x, 1.0, bp.z).lerp(Vector3(from.x, 1.1, from.z), 0.8 * (1.0 - over)).lerp(Vector3(got.x, 0.9, got.z), 0.35 * over)
		to = mid
		eye = Vector3(mid.x + _replay_side * 2.6, 2.1, mid.z - (signf(mid.z) if absf(mid.z) > 0.5 else 1.0) * 4.0)
	if _replay_cam == 4:                                                  # close beside the ball, then on the pieces
		if broken.visible:
			bp = (broken.where()[0].origin + broken.where()[1].origin) * 0.5
		to = Vector3(bp.x, clampf(bp.y, 0.1, 1.5), bp.z)
		eye = Vector3(bp.x + _replay_side * 1.6, bp.y + 1.0, bp.z - (signf(bp.z) if absf(bp.z) > 0.5 else 1.0) * 2.6)
	if _replay_fresh:
		_look = to
		cam.position = eye
	_replay_fresh = false
	_look = _look.lerp(to, 1.0 - exp(-dt * 9.0))
	cam.position = cam.position.lerp(eye, 1.0 - exp(-dt * 4.0))
	cam.fov = 40.0 if _replay_cam == 10 else clampf(70.0 - cam.position.distance_to(_look) * 2.0, 28.0, 60.0 if _replay_cam != 8 else float(goals.save_replay.wide))
	cam.look_at(_look, Vector3.UP)
	focus(0.0 if _replay_cam == 10 else cam.position.distance_to(_look))      # an offside is about who stands where


var _seen_side := 1.0
var _seen_from := Vector3.ZERO           # an offside: how far over they were (x), and where the ball went over (z)

## A red ring under whoever it's about.
func _ring_red(who: int) -> void:
	var ring := actors[who].ring
	ring.visible = true
	(ring.material_override as StandardMaterial3D).albedo_color = Color(0.95, 0.12, 0.08, 0.9)
	ring.scale = Vector3.ONE


## The two halves where they were at that moment, or the whole ball if it hadn't broken yet.
func _show_broken(one: Array, two: Array, a: float) -> void:
	broken.visible = not one.is_empty()
	ball.visible = one.is_empty()
	ball_shadow.visible = ball.visible
	if broken.visible:
		broken.put(one, two if not two.is_empty() else one, a)


func _pose_all(f: Dictionary, nx: Dictionary, a: float, dt: float) -> void:
	for n in actors.size():
		_replay_pose(actors[n], f.a[n], nx.a[n], a, dt)
	for n in keepers.size():
		_replay_pose(keepers[n], f.g[n], nx.g[n], a, dt)
	for n in 2:
		_replay_pose(officials.people[n], f.r[n], nx.r[n], a, dt)


## The penalty box doors: open for whoever is on their way through, and a sound as they shut.
func _doors() -> void:
	for ac: Actor in actors:
		if ac.visible and ac.last.has("gate"):
			arena.gates[int(ac.last.pos.x > 0.0)].hold()
	for g: BoxGate in arena.gates:
		if g.moved == "shuts":
			sounds.play("board", 0.22)
		elif g.moved == "opens":
			sounds.play("tap", 0.35)
		g.moved = ""


func _replay_pose(ac: Actor, one: Dictionary, two: Dictionary, a: float, dt: float) -> void:
	ac.visible = not one.is_empty()
	ac.ring.visible = false
	if one.is_empty():
		return
	ac.replay(Actor.between(one, two, a), dt)


# ---------------------------------------------------------------- the best plays
## Tests play games all the time, so they only get these if they ask.
func best_on() -> bool:
	return opt.best and mode == "game" and ("--best" in OS.get_cmdline_user_args() or save_settings and DisplayServer.get_name() != "headless")


## Shown on this PC only: online, after the game, both look at their own.
func own_reel() -> bool:
	return _reel_kind in ["game", "one", "kept"]


## The best plays are on, ours or the ones the host is showing us.
func reel_on() -> bool:
	return _reel_kind in ["half", "game", "one", "kept"] or net != null and net.watching and _friends_best


## Any replay is on: the best plays, or one of a goal, a save, a penalty. Only the Skip button (or Esc, Start, back) stops it.
func replay_on() -> bool:
	return _replay >= 0.0 or reel_on() or net != null and net.watching


## Half time, and the best plays are still to come: moving along goes to them, not past them.
func _reel_coming() -> bool:
	return sim.m.why == "half_time" and _reel_done != sim.m.half and best_on() and not best.pick(false).is_empty()


func _half_reel() -> bool:
	if sim.m == null or sim.m.phase != Match.Ph.BREAK or sim.m.why != "half_time" or _reel_done == sim.m.half or not best_on() or sim.dead_t > float(Highlights.num.half_from) or sim.dead_t <= 0.0:
		return false
	_reel_done = sim.m.half
	return play_reel("half", best.pick(false))


## One after the other. False if there's nothing to show.
func play_reel(kind: String, which: Array[Dictionary]) -> bool:
	if which.is_empty():
		return false
	best.hurry()
	_foul = {}
	_save = {}
	_reel.assign(which)
	_reel_kind = kind
	_reel_n = -1
	_reel_t = 0.0
	if kind in ["half", "game"]:
		announcer.best_plays()
	return _next_play()


func _next_play() -> bool:
	if _reel_n + 1 >= _reel.size():
		return false
	_reel_n += 1
	var side := Highlights.side_of(_reel[_reel_n])
	_show_play(_reel[_reel_n], _reel_n, _reel.size(), side)
	if net and not own_reel():
		net.replay_on([9, side, _reel[_reel_n].tick, int(_reel[_reel_n].way) % 100 + 100 * _reel_n + 10000 * _reel.size()])
	return true


func _show_play(c: Dictionary, n: int, of: int, side: float) -> void:
	_tape.assign(Highlights.tape_of(c))
	for p: Runner in sim.runners:                          # whoever was on then
		var f := actors[p.idx].fig
		f.wear(sim.m.teams[p.team], sim.m.teams[p.team].players[c.whos[p.idx]], [f.shirt, f.trim])
	_mark = c.at
	_goal_x = signf(c.x) * Rink.GOAL_X
	_save_keeper = c.keeper
	_foul_at = maxi(int(c.who), 0)
	_foul_on = c.on
	_save_way = int(c.way) % 100
	_start_replay(0.0, {"goal": 0, "save": 8, "hit": 5}[c.kind])
	if c.kind == "goal":
		_angles = Highlights.cameras(c)
		_angle = -1
		_next_angle()
	_replay_side = side
	var w := best.words(c)
	var title: String = text.best.title if _reel_kind == "game" else text.best.half if _reel_kind == "half" else (text.best[c.kind] as String).to_upper()
	hud.play(title if of < 2 else "%s   %d/%d" % [title, n + 1, of], w.name, sim.m.teams[c.team], _shirts_on()[c.team][0], w.line)


## Online, the friend's side: the same one from our own tape. If we don't have it we just wait.
func _friend_reel(tick: int, code: int, side: float) -> void:
	best.hurry()
	var found := {}
	for c: Dictionary in best.clips:
		if absi(int(c.tick) - tick) <= 12 and (found.is_empty() or absi(int(c.tick) - tick) < absi(int(found.tick) - tick)):
			found = c
	if found.is_empty():
		return
	found.way = code % 100
	found.side = side
	_foul = {}
	_save = {}
	_reel_kind = "half"
	_reel.assign([found])
	_reel_n = 0
	_show_play(found, code / 100 % 100, clampi(code / 10000, 1, 9), side)


## Seen them all, or seen enough.
func _reel_over() -> void:
	var kind := _reel_kind
	_reel.clear()
	_reel_kind = ""
	match kind:
		"half":
			_new_numbers()
			_camera(1.0, true)
			if net == null or net.host:
				sim.dead_t = minf(sim.dead_t, 0.5)
		"game":
			_reel_kind = "sheet"                               # so the sheet comes now
			_show_sheet()
			_reel_kind = ""
		"one":
			hud.back_to_end()
		"kept":
			if Filming.filming() != "":
				get_tree().quit()
				return
			if film.on_phone():
				film.over_on_phone(not _cut_short)
			_cut_short = false
			show_menu()
			menu.open("kept")


var _cut_short := false                # a highlight that was being filmed didn't get to its end

func skip_reel() -> void:
	_cut_short = true
	_stop_replay()


func skip_replay() -> void:
	if film.on_phone():
		skip_reel()
		return
	drop_presses()                                             # that one was for the button, not for the game
	if _reel_kind != "" and _reel_t < 0.35:                    # the press that started it doesn't count
		return
	if net and not net.host and not own_reel():
		net.ask_skip()                                         # the host stops it for both
	elif _replay >= 0.0:
		_stop_replay()


## A play you kept, from the menu: the two teams on the ice, and the tape.
func watch_kept(nm: String, angle := 0) -> void:
	var d := best.load_kept(nm)
	if d.is_empty():
		return
	menu.close()
	mode = "kept"
	others = []
	var r := _my_rules()
	r.place = d.get("place", "arena") if rules.places.has(d.get("place", "arena")) else "arena"
	r.rink = d.get("rink", "cold") if rules.rinks.has(d.get("rink", "cold")) else "cold"
	_night = "game"
	if not Silly.find(d.get("silly", "")).is_empty():
		Silly.rules_for(r, d.silly)
	_go_to(r.place, r.rink, r.get("silly", {}))
	sim = Match.create(balance, r, d.home, d.away, 1)
	sim.human_team = []
	sim.ctrl = []
	brain = null
	_people_on()
	sim.m.score = d.final
	flip = 1.0
	var c: Dictionary = d.clip
	c.angle = angle if c.kind == "goal" else 0
	if not play_reel("kept", [c]):
		show_menu()


# ---------------------------------------------------------------- practice: who's shooting
func next_style() -> void:
	opt.golf_swing = not opt.golf_swing
	_apply_choices(true)


## How good the goalie in practice is: the same as in your games, until you pick another one there (playtest, R48).
func drill_level() -> String:
	return opt.goalie if opt.goalie in LEVELS else opt.skill


func next_goalie() -> void:
	opt.goalie = LEVELS[(LEVELS.find(drill_level()) + 1) % LEVELS.size()]
	_apply_choices(true)


func next_shooter() -> void:
	opt.shooter = ids[(ids.find(opt.shooter) + 1) % ids.size()]
	_apply_choices(true)


func _apply_choices(changed: bool) -> void:
	sim.golf_style = opt.golf_swing
	sim.shooter = people[opt.shooter]
	if mode == "practice":
		sim.drill = skills[drill_level()]
	hud.show_choices(opt.golf_swing, people[opt.shooter].name, changed)
	if changed:
		save_options()


# ---------------------------------------------------------------- settings and sliders
static func folder() -> String:
	var base := OS.get_environment("LOCALAPPDATA")
	if base == "":
		base = OS.get_user_data_dir()
	return base.replace("\\", "/") + "/BroomballGame"


func save_options() -> void:
	if save_settings:
		_write("settings.json", opt)


func _load_options() -> void:
	_use_options(_read("settings.json"))


func _use_options(raw: Variant) -> void:
	var start: String = opt.quality
	if raw is Dictionary:
		for k: String in opt:
			if k != "clubs" and raw.has(k) and typeof(raw[k]) in [typeof(opt[k]), TYPE_FLOAT]:
				opt[k] = int(raw[k]) if opt[k] is int else raw[k]
		var had := int(raw.clubs) if raw.get("clubs") is float else 8
		for k: String in ["team", "foe"]:               # there are more clubs than last time: your own teams come after them
			if int(opt[k]) >= had:
				opt[k] = int(opt[k]) + built_in - had
	opt.clubs = built_in
	opt.shooter = Teams.shooter_id(opt.shooter)
	if not skills.has(opt.skill): opt.skill = "medium"
	if not opt.quality in ["high", "medium", "low"] and not (opt.quality == "ultra" and can_ultra()): opt.quality = "high"
	if opt.auto and not opt.fair:                    # up to 0.19.1 one hitch was enough to turn it down for good: find out again, once
		opt.quality = start
	opt.fair = true
	if phone and opt.auto and not opt.again:         # up to 0.52.0 phones could get stuck at 40 pictures a second and went to Low for good (D321): find out again, once
		opt.quality = start
	opt.again = true
	Controls.use(opt.own_keys, false)
	Controls.use(opt.own_pad, true)
	opt.bright = clampi(opt.bright, 60, 150)
	for k: String in SIDES:
		opt[k] = clampi(opt[k], 0, 1)
	if not opt.announcer in ["all", "big", "off"]: opt.announcer = "all"
	if not Figure.looks().balls.has(opt.ball): opt.ball = "orange"
	if not opt.league in Teams.KINDS: opt.league = "men"
	if not opt.contact in ["big", "book", "none"]: opt.contact = "big"
	if not opt.defence in Match.DEFENCES: opt.defence = "mixed"
	if opt.ice != "mix" and not rules.rinks.has(opt.ice): opt.ice = "mix"
	if opt.place != "mix" and not rules.places.has(opt.place): opt.place = "mix"
	opt.team = clampi(opt.team, 0, teams.size() - 1)
	opt.foe = clampi(opt.foe, 0, teams.size() - 1)


## Your own players and teams. The file can be edited or broken by hand, so everything is checked on the way in.
func _load_made() -> void:
	var raw: Variant = _read("created.json")
	made = clean_made(raw, 99, 99)
	list_teams()


static func clean_made(raw: Variant, players_most: int, teams_most: int) -> Dictionary:
	var rule := Creator.load_rules()
	var out := {"players": [], "teams": []}
	if not raw is Dictionary:
		return out
	for p: Variant in raw.players if raw.get("players") is Array else []:
		if p is Dictionary and out.players.size() < mini(players_most, int(rule.most_players)):
			var one := Teams.clean_player(p)
			Teams.fair(one, rule.budget)
			out.players.append(one)
	for t: Variant in raw.teams if raw.get("teams") is Array else []:
		if t is Dictionary and out.teams.size() < mini(teams_most, int(rule.most_teams)):
			var one := Teams.clean_team(t)
			for p: Dictionary in one.players:
				Teams.fair(p, rule.budget)
			out.teams.append(one)
	return out


## The teams you can pick: the made-up ones, yours, then your friends'. The ones you've picked stay picked when somebody comes or goes.
func list_teams() -> void:
	var was := teams
	teams = teams.slice(0, built_in) + made.teams + guests.teams
	for k: String in ["team", "foe"]:
		if int(opt[k]) < was.size():
			for n in teams.size():
				if is_same(teams[n], was[opt[k]]):
					opt[k] = n
	opt.team = clampi(opt.team, 0, teams.size() - 1)
	opt.foe = clampi(opt.foe, 0, teams.size() - 1)


func save_made() -> void:
	for t: Dictionary in made.teams:
		Teams.finish(t)
	for p: Dictionary in made.players:
		Teams.finish_player(p)
	list_teams()
	if save_settings:
		_write("created.json", {"_about": "Your own players and teams. Made in the game under Create.", "players": made.players.map(_plain), "teams": made.teams.map(Wardrobe.full)})


## Online the friend's PC sends the teams, without anybody's photo. Your own people get theirs back here, where they were made.
func put_photos_back(t: Dictionary) -> void:
	var mine: Array = made.players.duplicate()
	for x: Dictionary in made.teams:
		mine.append_array(x.players + [x.goalie])
	for p: Variant in (t.players if t.get("players") is Array else []) + [t.get("goalie")]:
		if p is Dictionary:
			p.erase("photo")
			var same := mine.filter(func(q: Dictionary) -> bool: return q.name == p.get("name"))
			var exact := same.filter(func(q: Dictionary) -> bool: return int(q.number) == int(p.get("number", -1)))
			if exact.is_empty() and same.size() == 1:      # somebody gets another number when your own player already has theirs (R48)
				exact = same
			for q: Dictionary in exact:
				if q.has("photo"):
					p.photo = q.photo.duplicate()


static func _plain(p: Dictionary) -> Dictionary:
	var out := p.duplicate(true)
	out.erase("miss")
	out.erase("does")
	return out


func _load_tuning() -> void:
	var raw: Variant = _read("tuning.json")
	if raw is Dictionary:
		for k: String in raw:
			if balance.has(k):
				balance[k] = float(raw[k])


func _save_tuning() -> void:
	if not save_settings:
		return
	var out := {"_about": "Sliders moved away from normal in the feel test. Delete this file to go back to normal."}
	for k: String in balance:
		if not is_equal_approx(balance[k], defaults[k]):
			out[k] = snappedf(balance[k], 0.0001)
	_write("tuning.json", out)


func _read(nm: String) -> Variant:
	var path := folder() + "/" + nm
	if save_settings and FileAccess.file_exists(path):
		return JSON.parse_string(FileAccess.get_file_as_string(path))
	return null


func _write(nm: String, what: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(folder())
	var f := FileAccess.open(folder() + "/" + nm, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(what, "  "))
