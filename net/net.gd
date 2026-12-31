class_name Net
extends RefCounted
## An online game for up to ten people. The host runs the real game. Each guest runs the same game a little ahead with their own presses,
## and every few ticks takes the host's version and replays the presses the host hadn't seen yet. Guests only talk to the host.
## Pausing and replays stop it for everybody: the host decides, and says when it goes on.

enum Msg { HELLO, WELCOME, REFUSE, START, AGAIN, EVENTS, INPUT, STATE, REPLAY, REPLAY_OVER, SKIP, PAUSE, LOBBY, SIDE, GONE, PICK }
const TOLD := ["goal", "lineup", "game_over", "buzzer", "whistle", "no_goal_kick", "no_goal_crease", "out", "high_broom", "offside", "icing", "frozen",
	"hand_pass", "tripping", "interference", "from_behind", "boarding", "roughing", "goalie_hit", "ref_hit", "fight", "punch", "punch_miss", "knockout", "fight_over", "fighting", "half_time", "overtime", "penalty_over", "delayed_penalty", "too_early", "ball_broke", "hurt",
	"sub", "change", "goalie_off", "penalty_shot", "foul_seen", "hurt_seen", "offside_seen", "hand_seen", "roof", "big_save", "delay_out", "delay_ice", "delay_hold", "net_off", "net_loose"]

## Host: one of the people who've joined.
class Guest extends RefCounted:
	var peer: ENetPacketPeer
	var id := ""                       # which device, so somebody coming back doesn't end up in there twice
	var name := ""
	var side := 1                      # 0 is the host's team
	var made := {"players": [], "teams": []}
	var slot := 0                      # their place in the list of people in this game. 0 = not in it (that's the host's)
	var inputs := {}                   # tick -> SimInput: what they pressed
	var last := SimInput.new()
	var early := 0.0
	var asked := false                 # wants to play again

const SIDE_MOST := 5

var main: Node3D
var cfg: Dictionary
var host := false
var playing := false
var ping_ms := 0
var enet: ENetConnection
var peer: ENetPacketPeer               # guest: the host
var guests: Array[Guest] = []          # host: everybody who's in
var names: Array[String] = []          # everybody in this game, the host first
var lobby := {}                        # guest: {home, away, people: [[name, side]], you, pick: may I pick the other team, teams: [[name, colour]], foe, team}
var helper: Helper
var near: Nearby                       # host: tells the same Wi-Fi we're here, as long as there's room
var code := ""
# made-up bad internet, for testing: --lag=100 (ms, there and back) --loss=3 (percent)
var lag := 0.0
var loss := 0.0
# numbers the tests look at
var fixes := 0
var fix_sum := 0.0
var fix_max := 0.0
var late := 0
var bytes_out := 0
var resim_us := 0

var _friend: bool:                     # host: is anybody in yet?
	get: return not guests.is_empty()
var _waiting: Array = []               # host: [who, hello, seconds] for everybody knocking who isn't in yet
var _lobby_news := false
var _lobby_t := 0.0
var _time := 0.0
var _queue: Array = []
var _inputs := {}                      # guest: tick -> SimInput: our presses
var _held: Array[SimInput] = []        # guest: what everyone else was last seen holding
var _newest := {}
var _played := {}
var _told: Array = []
var _skip := 0
var _got_state := false
var _state_tick := -1                  # guest: the newest tick we've had the truth for
var stopped := false                   # somebody pressed pause
var watching := false                  # guest: the host has stopped the game for a replay
var _punch: Array = []                 # [address, port, seconds left]
var _try_t := 0.0
var _joining := ""                     # direct, code, relay
var _next_punch := 0.0


static func load_cfg() -> Dictionary:
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/online.json"))
	var a := OS.get_cmdline_user_args()
	if "--no-helper" in a:                    # tests stay off the network, unless they say which port
		c.near_port = 0
	for k in a:
		if k.begins_with("--near="): c.near_port = k.get_slice("=", 1).to_int()
	return c


func _init() -> void:
	cfg = load_cfg()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lag="): lag = a.get_slice("=", 1).to_float()
		if a.begins_with("--loss="): loss = a.get_slice("=", 1).to_float()
		if a.begins_with("--helper="):            # tests: a stand-in helper on this PC
			cfg.helper = "127.0.0.1"
			cfg.helper_port = a.get_slice("=", 1).to_int()
			cfg.helper_udp = cfg.helper_port + 1
		if a.begins_with("--port="): cfg.port = a.get_slice("=", 1).to_int()


## Both PCs must have the same numbers and rules or they'd disagree about everything.
static func version() -> String:
	var all := ""
	for f in ["balance", "rules", "teams", "shooters", "ai", "gear"]:
		all += FileAccess.get_file_as_string("res://data/%s.json" % f)
	return "%s-%s" % [ProjectSettings.get_setting("application/config/version"), all.md5_text().left(8)]


# ---------------------------------------------------------------- getting connected
func start_host(m: Node3D) -> void:
	main = m
	host = true
	helper = Helper.new()
	helper.got_code.connect(func(c: String) -> void:
		code = c
		_open_door(int(cfg.port))
		main.menu.host_info(c, addresses(), false))
	helper.failed.connect(func() -> void:
		_open_door(int(cfg.port))
		if code == "":
			main.menu.host_info("", addresses(), true))
	helper.meet.connect(func(a: String, p: int, _r: bool) -> void: _punch.append([a, p, 8.0]))
	if "--no-helper" in OS.get_cmdline_user_args() or helper.start(cfg, int(cfg.port)) != OK:
		_open_door(int(cfg.port))
		main.menu.host_info("", addresses(), true)


## Tell the same Wi-Fi there's a game here, as long as there's room in it.
func _call_out(dt: float) -> void:
	var room := host and is_open() and enet != null and int(cfg.near_port) > 0
	if room and near == null:
		near = Nearby.new()
		near.announce(int(cfg.near_port), version(), enet.get_local_port(), main.my_name())
	elif not room and near:
		near.close()
		near = null
	if near:
		near.people(guests.size() + 1, int(cfg.most))
		near.poll(dt)


## Can somebody come in? Before a game, and again once it's over.
func is_open() -> bool:
	return guests.size() + 1 < int(cfg.most) and not in_game()


func in_game() -> bool:
	return playing and not main.hud.over()


func _open_door(port: int) -> void:
	if enet:
		return
	helper.free_port()
	enet = ENetConnection.new()
	if enet.create_host_bound("*", port, int(cfg.most) + 4, 2) != OK:
		enet = null
		main.menu.note("fail_port")


static func addresses() -> Array[String]:
	return handy(IP.get_local_interfaces())


## The addresses a friend could use: home networks, phone hotspots and Tailscale. Not the made-up networks inside this PC, or a VPN's.
static func handy(all: Array) -> Array[String]:
	var out: Array[String] = []
	for i: Dictionary in all:
		var nm := (str(i.get("friendly", "")) + " " + str(i.get("name", ""))).to_lower()
		if ["vethernet", "wsl", "docker", "virtualbox", "vmware", "proton"].any(func(w: String) -> bool: return w in nm):
			continue
		for a: String in i.addresses:
			var n := a.split(".")
			if n.size() != 4 or a == "10.2.0.2":              # ProtonVPN always has that one
				continue
			var b := n[1].to_int()
			if (a.begins_with("192.168.") or n[0] == "10" or n[0] == "172" and b >= 16 and b < 32 or n[0] == "100" and b >= 64 and b < 128) and a not in out:
				out.append(a)
	return out


func start_join(m: Node3D, what: String) -> void:
	main = m
	host = false
	main.menu.note("joining")
	if "." in what or ":" in what or what == "localhost":      # an address, not a code
		_joining = "direct"
		var bits := what.split(":")
		_dial(bits[0], bits[1].to_int() if bits.size() == 2 else int(cfg.port), 0)
		return
	_joining = "code"
	code = what
	helper = Helper.new()
	helper.got_code.connect(func(_mine: String) -> void: helper.ask(code, false))
	helper.failed.connect(func() -> void: _give_up("fail_code"))
	helper.meet.connect(func(a: String, p: int, _r: bool) -> void:
		var mine := helper.local_port() if enet == null else enet.get_local_port()
		helper.free_port()
		_dial(a, p, mine))
	if helper.start(cfg, 0) != OK:
		_give_up("fail_connect")


func _dial(a: String, p: int, from_port: int) -> void:
	if enet:
		enet.destroy()
	enet = ENetConnection.new()
	var e := enet.create_host_bound("*", from_port, 1, 2) if from_port > 0 else enet.create_host(1, 2)
	if e == OK:
		peer = enet.connect_to_host(a, p, 2)
	if e != OK or peer == null:
		_give_up("fail_connect")
	_try_t = 6.0


func _give_up(why: String) -> void:
	if playing:
		return
	close()
	main.net = null
	main.menu.note(why)


func close() -> void:
	_unhook()
	watching = false
	if main and not main.guests.teams.is_empty() or main and not main.guests.players.is_empty():
		main.guests = {"players": [], "teams": []}
		main.list_teams()
	for p: ENetPacketPeer in [peer] + guests.map(func(g: Guest) -> ENetPacketPeer: return g.peer) + _waiting.map(func(w: Array) -> ENetPacketPeer: return w[0]):
		if p and p.get_state() == ENetPacketPeer.STATE_CONNECTED:
			p.peer_disconnect_now()
	if enet:
		enet.flush()
		enet.destroy()
		enet = null
	if helper:
		helper.close()
		helper = null
	if near:
		near.close()
		near = null
	peer = null
	guests.clear()
	_waiting.clear()
	playing = false


## Guest: the host has gone.
func _lost() -> void:
	var why := "lost" if playing else ("fail_connect" if lobby.is_empty() else "host_left")
	var was := playing
	close()
	main.net = null
	if was:
		main.show_menu()
	if was or main.menu.page == "lobby":
		main.menu.open("online")
	main.menu.note(why)


## Host: one of the others has gone. The game goes on: the computer takes over their player.
func _left(g: Guest) -> void:
	guests.erase(g)
	_guests_changed()
	if not playing or g.slot == 0:
		return
	var gone: String = (main.text.menu.friend_left as String).format({"who": g.name})
	main.hud.tag(gone, 5.0)
	main.sim.drop_person(g.slot)
	if not guests.is_empty():
		_tell(Msg.GONE, g.name)
		return
	playing = false                    # nobody left: it's a game against the computer from here on
	main.sim.human_team.assign([0])
	main.sim.ctrl.resize(1)
	close()
	main.net = null


## Host: somebody came or went, so their own players and teams did too.
func _guests_changed() -> void:
	main.guests = {"players": [], "teams": []}
	for g in guests:
		main.guests.players.append_array(g.made.players)
		main.guests.teams.append_array(g.made.teams)
	main.list_teams()
	main.menu.friend_teams()
	main.menu.can_start(_friend)
	main.menu.note("friend_here" if _friend else "waiting")
	lobby_changed()


# ---------------------------------------------------------------- who's on which team
## Everybody in the lobby: [name, side, may be moved from here].
func people() -> Array:
	var out := []
	if host:
		out.append([main.my_name(), 0, false])
		for g in guests:
			out.append([g.name, g.side, true])
	else:
		for k in (lobby.get("people", []) as Array).size():
			out.append([lobby.people[k][0], lobby.people[k][1], k == int(lobby.you)])
	return out


func _count(side: int) -> int:
	return int(side == 0) + guests.filter(func(g: Guest) -> bool: return g.side == side).size()


## Where a new one goes: on the host's team, or wherever there are fewer.
func _side_for_new() -> int:
	var want := 0 if main.opt.side == "together" else (1 if _count(1) <= _count(0) else 0)
	return want if _count(want) < SIDE_MOST else 1 - want


## The ways everybody can be shared out: how many on the host's team, most first. The host is always one of them.
func splits() -> Array:
	var n := guests.size() + 1
	return range(mini(n, SIDE_MOST), maxi(n - SIDE_MOST, 1) - 1, -1)


## The host wants this many on their own team. As few as possible move, the last ones in first.
func split(mine: int) -> void:
	for k in range(guests.size() - 1, -1, -1):
		var g := guests[k]
		if g.side == 0 and _count(0) > mine or g.side == 1 and _count(0) < mine:
			g.side = 1 - g.side
	main.opt.side = "together" if mine == guests.size() + 1 else "against"
	main.save_options()
	lobby_changed()


## To the other team, if there's room. k: their place in the list. Guests can only move themselves, and ask the host.
func change_side(k: int) -> void:
	if not host:
		_tell(Msg.SIDE, 1)
	elif k > 0 and k <= guests.size():
		_move(guests[k - 1])


func _move(g: Guest) -> void:
	if _count(1 - g.side) < SIDE_MOST:
		g.side = 1 - g.side
		main.opt.side = "together" if _count(1) == 0 else "against"      # and that's where new ones go
		lobby_changed()


## Who picks the other team: the first one in who plays on it. Everybody on the host's team? Then the first one in.
func picker() -> Guest:
	for g in guests:
		if g.side == 1:
			return g
	return guests[0] if _friend else null


## Guest: play as this one, from the host's list.
func pick_team(k: int) -> void:
	_tell(Msg.PICK, [k, lobby.teams[k][0]])


## Host: one of them has picked. The list may have changed on the way here, so the name has to be right too.
func _picked(d: Variant, from: Guest) -> void:
	if in_game() or from != picker() or not d is Array or d.size() != 2 or not d[0] is int or d[0] < 0 or d[0] >= main.teams.size():
		return
	if d[0] != main.opt.team and main.plays(d[0]) and Teams.called(main.teams[d[0]]) == d[1]:
		main.opt.foe = d[0]
		main.menu.friend_teams()
	lobby_changed()


## The players the guests made. Those signed to a team play for it, and the rest go where whoever made them is.
func _own(side: int) -> Array:
	var t: Dictionary = main.teams[main.opt.team if side == 0 else main.opt.foe]
	var out := []
	for g in guests:
		for p: Dictionary in g.made.players:
			var on: String = p.get("team", "any")
			if on == "any" and g.side == side or on == t.name and t.get("from", g.name) == g.name:
				out.append(p)
	return out


func lobby_changed() -> void:
	_lobby_news = true
	if host:
		main.menu.show_people()


## A few times a second at most, however fast the host clicks through the teams.
func _send_lobby(dt: float) -> void:
	_lobby_t -= dt
	if not _lobby_news or _lobby_t > 0.0 or in_game():
		return
	_lobby_news = false
	_lobby_t = 0.25
	var o: Dictionary = main.opt
	var all := people().map(func(p: Array) -> Array: return [p[0], p[1]])
	var say := {"home": Teams.without_photos(Wardrobe.full(main.side(o.team, true, _own(0)))), "away": Teams.without_photos(Wardrobe.full(main.side(o.foe, false, _own(1)))), "people": all,
		"team": o.team, "foe": o.foe, "teams": range(main.teams.size()).map(func(k: int) -> Array: return [Teams.called(main.teams[k]) if main.plays(k) else "", main.teams[k].shirt])}
	for k in guests.size():
		say.you = k + 1
		say.pick = guests[k] == picker()
		_tell(Msg.LOBBY, say, guests[k])


## Guest: never trust what comes in.
func _hear_lobby(d: Variant) -> void:
	if not d is Dictionary or not d.get("people") is Array or not d.get("you") is int or d.people.size() > 20:
		return
	var all := []
	for p: Variant in d.people:
		if p is Array and p.size() == 2 and p[0] is String and p[1] in [0, 1]:
			all.append([Nearby.tidy(p[0]), int(p[1])])
	if d.you < 1 or d.you >= all.size():
		return
	var list := []
	for x: Variant in d.teams if d.get("teams") is Array else []:
		if not (x is Array and x.size() == 2 and x[0] is String and x[1] is String) or list.size() >= 400:
			return
		list.append([x[0].left(60), x[1] if Color.html_is_valid(x[1]) else "#1f5fbf"])
	var can: bool = d.get("pick") == true and d.get("team") is int and d.get("foe") is int and d.foe >= 0 and d.foe < list.size()
	lobby = {"home": Teams.clean_team(d.get("home")), "away": Teams.clean_team(d.get("away")), "people": all, "you": d.you, "pick": can, "teams": list, "team": d.team if can else -1, "foe": d.foe if can else -1}
	main.menu.show_lobby()


# ---------------------------------------------------------------- sending and receiving
## To one of the guests, or to everybody in the game. A guest only ever talks to the host.
func _send(kind: int, body: PackedByteArray, sure: bool, to: Guest = null) -> void:
	var out := PackedByteArray([kind])
	out.append_array(body)
	if not host:
		_post(out, sure, peer)
	elif to:
		_post(out, sure, to.peer)
	else:
		for g in guests:
			if g.slot > 0:
				_post(out, sure, g.peer)


func _post(out: PackedByteArray, sure: bool, to: ENetPacketPeer) -> void:
	if to == null:
		return
	bytes_out += out.size()
	if lag > 0.0 or loss > 0.0:
		if not sure and randf() * 100.0 < loss:
			return
		_queue.append([_time + lag * 0.0005 * randf_range(0.8, 1.3), out, sure, to])
	else:
		_really(out, sure, to)


func _really(out: PackedByteArray, sure: bool, to: ENetPacketPeer) -> void:
	if to.get_state() == ENetPacketPeer.STATE_CONNECTED:
		to.send(0 if sure else 1, out, ENetPacketPeer.FLAG_RELIABLE if sure else ENetPacketPeer.FLAG_UNSEQUENCED)


## The first thing a guest says: their own people and teams, without faces from photos.
func hello() -> Dictionary:
	var few: Dictionary = Creator.load_rules()
	return {"v": version(), "id": device(), "who": main.my_name(), "players": main.made.players.slice(0, int(few.send_players)).map(func(p: Dictionary) -> Dictionary: return Teams.without_photos(main._plain(p))),
		"teams": main.made.teams.slice(0, int(few.send_teams)).map(func(x: Dictionary) -> Dictionary: return Teams.without_photos(Wardrobe.full(x)))}


func _tell(kind: int, what: Variant, to: Guest = null) -> void:
	_send(kind, var_to_bytes(what), true, to)


static var _device := ""

## The same as long as the game is open.
static func device() -> String:
	if _device == "":
		_device = "%08x%08x" % [randi(), randi()]
	return _device


func _poll(dt: float) -> void:
	_time += dt
	if helper:
		helper.poll(dt)
	_call_out(dt)
	if enet == null:
		return
	if host:
		_send_lobby(dt)
	_next_punch -= dt
	if _next_punch <= 0.0:                 # knock on a guest's door so our router lets their answer in
		_next_punch = 0.1
		for p: Array in _punch:
			p[2] -= 0.1
			enet.socket_send(p[0], p[1], "$rwx".to_ascii_buffer())
		_punch = _punch.filter(func(p: Array) -> bool: return p[2] > 0.0)
	while not _queue.is_empty() and _queue[0][0] <= _time:
		var q: Array = _queue.pop_front()
		_really(q[1], q[2], q[3])
	for k in 64:
		if enet == null:
			return
		var ev := enet.service()
		match ev[0]:
			ENetConnection.EVENT_NONE, ENetConnection.EVENT_ERROR:
				break
			ENetConnection.EVENT_CONNECT:
				_try_t = 0.0
				(ev[1] as ENetPacketPeer).set_timeout(0, 4000, 8000)
				if host:
					_waiting.append([ev[1], PackedByteArray(), 25.0])      # a lot of teams with picture logos can take a while
				else:
					peer = ev[1]
					_tell(Msg.HELLO, hello())
			ENetConnection.EVENT_DISCONNECT:
				if not host:
					_lost()
					return
				_waiting = _waiting.filter(func(w: Array) -> bool: return w[0] != ev[1])
				var g := _guest_at(ev[1])
				if g:
					_left(g)
					if main.net != self:
						return
			ENetConnection.EVENT_RECEIVE:
				var got := (ev[1] as ENetPacketPeer).get_packet()
				var g := _guest_at(ev[1]) if host else null
				if g or not host:
					_hear(got, g)
				else:
					for w: Array in _waiting:
						if w[0] == ev[1] and w[1].is_empty(): w[1] = got
	if host:
		_let_in(dt)
		ping_ms = 0
		for g in guests:                   # the slowest one
			if g.peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
				ping_ms = maxi(ping_ms, int(g.peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) + lag))
	elif peer and peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
		ping_ms = int(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) + lag)
	if _try_t > 0.0:                       # still knocking
		_try_t -= dt
		if _try_t <= 0.0:
			if _joining == "code":
				_joining = "relay"
				main.menu.note("joining_relay")
				helper.ask(code, true)
				_try_t = 10.0
			else:
				_give_up("fail_connect")


func _guest_at(p: ENetPacketPeer) -> Guest:
	for g in guests:
		if g.peer == p:
			return g
	return null


## Everybody who has said hello comes in if there's room. When it's full they wait a moment, in case somebody is just leaving.
func _let_in(dt: float) -> void:
	for w: Array in _waiting:
		w[2] -= dt
		var hi: PackedByteArray = w[1]
		if hi.is_empty():
			if w[2] <= 0.0:
				w[0].peer_disconnect_later()
			continue
		w[2] = _welcome(w[0], hi, w[2])
	_waiting = _waiting.filter(func(w: Array) -> bool: return w[2] > 0.0)


## Gives back how much longer they wait: 0 = they're in, or they've been told no.
func _welcome(who: ENetPacketPeer, raw: PackedByteArray, left: float) -> float:
	var hi: Variant = bytes_to_var(raw.slice(1)) if raw[0] == Msg.HELLO and raw.size() < 1500000 else null
	if not hi is Dictionary or str(hi.get("v", "")) != version():
		return _refuse(who, "fail_version")
	if in_game():
		return _refuse(who, "started")
	var id := str(hi.get("id", "")).left(20)
	for g in guests:                       # the same phone again: its old line just hasn't gone dead yet
		if id != "" and g.id == id:
			g.peer.peer_disconnect_now()
			g.peer = who
			g.slot = 0
			_tell(Msg.WELCOME, 1, g)
			_guests_changed()
			return 0.0
	if not is_open():
		return left if left > 0.0 else _refuse(who, "full")
	var few: Dictionary = Creator.load_rules()
	var g := Guest.new()
	g.peer = who
	g.id = id
	g.name = _own_name(Nearby.tidy(str(hi.get("who", ""))))
	g.made = main.clean_made(hi, int(few.send_players), int(few.send_teams))      # never trust what comes in
	for k: String in g.made:
		g.made[k] = g.made[k].map(Teams.without_photos)
	for x: Dictionary in g.made.teams:
		x.from = g.name                    # only for the list, so you can tell whose it is
	g.side = _side_for_new()
	guests.append(g)
	_tell(Msg.WELCOME, 1, g)
	_guests_changed()
	if playing:                            # the last game's result is still up: they're in the next one
		main.hud.again_note((main.text.joined_late as String).format({"who": g.name}))
	return 0.0


func _refuse(who: ENetPacketPeer, why: String) -> float:
	var no := PackedByteArray([Msg.REFUSE])
	no.append_array(var_to_bytes(why))
	who.send(0, no, ENetPacketPeer.FLAG_RELIABLE)
	who.peer_disconnect_later()
	return 0.0


## Two people with the same name: the second one gets a 2.
func _own_name(want: String) -> String:
	var had := people().map(func(p: Array) -> String: return p[0])
	var out := want
	var n := 2
	while out in had:
		out = "%s %d" % [want, n]
		n += 1
	return out


## from: which guest said it, or null for the host.
func _hear(raw: PackedByteArray, from: Guest = null) -> void:
	if raw.size() < 1:
		return
	var body := raw.slice(1)
	match raw[0]:
		Msg.WELCOME:
			if not host:
				main.menu.open("lobby")
		Msg.LOBBY:
			if not host:
				_hear_lobby(bytes_to_var(body))
		Msg.SIDE:
			if host and not in_game():
				_move(from)
		Msg.PICK:
			if host:
				_picked(bytes_to_var(body), from)
		Msg.GONE:
			var who: Variant = bytes_to_var(body)
			if not host and playing and who is String:
				main.hud.tag((main.text.menu.friend_left as String).format({"who": Nearby.tidy(who)}), 5.0)
		Msg.REFUSE:
			if not host:
				_give_up(str(bytes_to_var(body)))
		Msg.START:
			var s: Variant = bytes_to_var(body)
			if not host and s is Dictionary:
				for k: String in ["home", "away"]:
					if s.get(k) is Dictionary:
						main.put_photos_back(s[k])
				_begin(s)
		Msg.AGAIN:
			if host and playing and not from.asked:
				from.asked = true
				main.hud.again_note((main.text.rematch_asked as String).format({"who": from.name}))
		Msg.EVENTS:
			if not host and playing:
				var told: Variant = bytes_to_var(body)
				if told is Array and told.size() == 4:
					told.append(_time)
					_told.append(told)
		Msg.REPLAY:
			var d: Variant = bytes_to_var(body)
			if not host and playing and d is Array and d.size() == 4:
				_tell_events(true)
				watching = true
				main.friend_replay(d)
		Msg.REPLAY_OVER:
			if not host and playing and watching:
				watching = false
				_catch_up()
				if main.scene:
					main.end_scene()
				if main._replay >= 0.0:
					main._stop_replay()
		Msg.SKIP:
			if host and from.slot == 0:
				return
			if host and playing and main._replay >= 0.0:
				main._stop_replay()
			elif host and playing and main.scene and main.scene.kind != "end":
				main.end_scene()
		Msg.PAUSE:
			var on: Variant = bytes_to_var(body)
			if not playing:
				return
			if host and from.slot > 0:
				_stop(on == true, from.name)
				_tell(Msg.PAUSE, [stopped, from.slot])      # say it back, in case two of you pressed at once
			elif not host and on is Array and on.size() == 2 and on[1] is int:
				_stop(on[0] == true, "" if on[1] == main.me else name_of(on[1]))
		Msg.INPUT:
			if host and playing and from.slot > 0:
				_hear_input(body, from)
		Msg.STATE:
			if not host and playing:
				_newest = {"raw": body}


# ---------------------------------------------------------------- starting
func start_match() -> void:
	if not host or not _friend:
		return
	var o: Dictionary = main.opt
	var r: Dictionary = main.rules.duplicate()
	r.real_minutes_per_half = o.minutes
	r.hit_others = o.hit_others
	r.fights = o.fights
	main.where_to(r)
	if o.team == o.foe:
		o.foe = (o.foe + 1) % main.teams.size()
	r.contact = main.contact_now()
	var humans := [0]
	var called := [main.my_name()]
	for g in guests:
		g.slot = humans.size()
		g.asked = false
		g.inputs = {}
		g.last = SimInput.new()
		humans.append(g.side)
		called.append(g.name)
	var s := {"rules": r, "home": Wardrobe.full(main.side(o.team, true, _own(0))), "away": Wardrobe.full(main.side(o.foe, false, _own(1))), "humans": humans, "names": called, "skill": o.skill, "scene": main.scenes_on(), "seed": randi() % 1000000}
	var told := s.duplicate()
	for k: String in ["home", "away"]:
		told[k] = Teams.without_photos(s[k])     # faces from photos never leave this device
	for g in guests:
		told.you = g.slot
		_tell(Msg.START, told, g)
	_begin(s)


func ask_rematch() -> void:
	if host:
		start_match()
	else:
		_tell(Msg.AGAIN, 1)
		main.hud.again_note(main.text.rematch_wait)


func _begin(s: Dictionary) -> void:
	var humans := _clean_humans(s.get("humans"))
	names.clear()
	for k in humans.size():
		names.append(Nearby.tidy(str(s.names[k])) if s.get("names") is Array and k < s.names.size() else "?")
	playing = true
	main.me = 0 if host else (clampi(s.you, 1, humans.size() - 1) if s.get("you") is int else 1)
	_inputs.clear()
	_held.clear()
	_told.clear()
	_unhook()
	watching = false
	_state_tick = -1
	_newest = {}
	_played.clear()
	_got_state = false
	# the friend's PC only takes the choices it knows about, and checks the teams like anything else from outside
	var r: Dictionary = main.rules.duplicate()
	var asked: Dictionary = s.rules if s.get("rules") is Dictionary else {}
	r.real_minutes_per_half = clampf(float(asked.real_minutes_per_half), 0.05, 20.0) if typeof(asked.get("real_minutes_per_half")) in [TYPE_INT, TYPE_FLOAT] else 5.0
	r.contact = asked.get("contact") if asked.get("contact") in ["big", "book", "none"] else "big"
	r.hit_others = asked.get("hit_others") == true
	r.fights = asked.get("fights") == true
	r.rink = asked.get("rink") if asked.get("rink") is String and r.rinks.has(asked.rink) else "cold"
	r.place = asked.get("place") if asked.get("place") is String and r.places.has(asked.place) else "arena"
	var skill: String = s.skill if s.get("skill") is String and main.skills.has(s.skill) else "medium"
	main.begin(r, Teams.clean_team(s.get("home")), Teams.clean_team(s.get("away")), humans, skill, int(s.seed) if s.get("seed") is int else 1)
	if not host:
		main.brain = null
		main.sim.m.quiet = true
	if s.get("scene") == true:             # the host says when it's over, or you both press
		watching = not host
		main.open_scene("start")


## Which team each person is on. The host is first, on their own team, and nobody has more people than places.
func _clean_humans(raw: Variant) -> Array:
	var out := [0]
	var on := [1, 0]
	for v: Variant in (raw as Array).slice(1) if raw is Array else []:
		if not v in [0, 1] or on[int(v)] >= SIDE_MOST:
			return [0, 1]
		on[int(v)] += 1
		out.append(int(v))
	return out if out.size() > 1 else [0, 1]


func name_of(h: int) -> String:
	return names[h] if h >= 0 and h < names.size() else "?"


# ---------------------------------------------------------------- playing
func tick(dt: float) -> void:
	_poll(dt)
	if main.net != self:
		return
	if not playing:                        # in the lobby: the computer game behind the menu keeps going
		var sm: Sim = main.sim
		if main.mode == "demo" and main.brain:
			sm.step([], main.brain.think(sm))
			main.after_step(sm.events)
		return
	if host:
		_host_tick()
	else:
		_guest_tick()


## The game is standing still for a replay: keep the line open.
func idle(dt: float) -> void:
	_poll(dt)


func replay_on(d: Array) -> void:
	if host and playing:
		_tell(Msg.REPLAY, d)


func replay_over() -> void:
	if host and playing:
		_tell(Msg.REPLAY_OVER, 1)


func ask_skip() -> void:
	_tell(Msg.SKIP, 1)


func ask_pause(on: bool) -> void:
	_stop(on, "")
	_tell(Msg.PAUSE, [on, 0] if host else on)


## who: whoever did it, or nothing if it was you.
func _stop(on: bool, who: String) -> void:
	if on == stopped:
		return
	if on:
		stopped = true
		main.get_tree().physics_frame.connect(_while_stopped)
	else:
		_unhook()
		_catch_up()
	main.hud.set_pause(on, who)


func _unhook() -> void:
	if stopped:
		main.get_tree().physics_frame.disconnect(_while_stopped)
	stopped = false


func _while_stopped() -> void:
	_poll(Sim.DT)


## The guest starts from the next thing the host says, as at the beginning.
func _catch_up() -> void:
	if not host:
		_got_state = false
		_newest = {}
		_inputs.clear()
		_skip = 0


func _hear_input(raw: PackedByteArray, from: Guest) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = raw
	var newest := b.get_u32()
	for k in b.get_u8():
		var i := Pack.take_input(b)
		var at := newest - k
		if at > main.sim.tick and not from.inputs.has(at) and at < main.sim.tick + 600:
			from.inputs[at] = i
	from.early = newest - main.sim.tick


func _host_tick() -> void:
	var w: Sim = main.sim
	var mine: SimInput = main.my_input(Sim.DT)
	var at := w.tick + 1
	var hands: Array = [mine]
	for h in range(1, w.human_team.size()):
		hands.append(SimInput.new())
	for g in guests:
		if g.slot == 0:
			continue
		var theirs: SimInput = g.inputs.get(at)
		if theirs == null:
			theirs = g.last.held_only()
			late += 1
		else:
			g.last = theirs
		g.inputs.erase(at)
		g.early -= 1.0
		hands[g.slot] = theirs
	var ai: Array[SimInput] = main.brain.think(w)
	w.step(hands, ai)
	main._aim(mine)
	for i: SimInput in hands:
		main.skip_ahead(i)
	main.after_step(w.events)
	var tell := []
	for e: Dictionary in w.events:
		if e.type in TOLD:
			tell.append([e.type, e.power, e.who])
	if not tell.is_empty() or not main.tally.news.is_empty():
		_tell(Msg.EVENTS, [w.tick, tell, main.tally.news, main.tally.last_help])
		main.tally.news = []
	if w.tick % int(cfg.state_every) == 0:
		var b := StreamPeerBuffer.new()
		b.put_8(0)                             # how early their presses come: different for each of them
		Pack.put_game(b, w)
		# what everyone is holding, so the guest can guess the next few ticks
		for p: Runner in w.runners:
			var i := ai[p.idx]
			var h := w.ctrl.find(p.idx)
			if h >= 0 and h < hands.size():
				i = hands[h]
			b.put_8(roundi(clampf(i.move.x, -1.0, 1.0) * 100.0))
			b.put_8(roundi(clampf(i.move.y, -1.0, 1.0) * 100.0))
			b.put_u8(int(i.sprint) | int(i.shield) << 1 | int(i.windup) << 2 | int(i.knee) << 3 | (4 << 4 if i.side < 0.0 else 0))
		for g in guests:
			if g.slot > 0:
				b.seek(0)
				b.put_8(clampi(int(g.early), -120, 120))
				_send(Msg.STATE, b.data_array, false, g)


func _guest_tick() -> void:
	var w: Sim = main.sim
	if not _newest.is_empty():
		_correct(_newest.raw)
		_newest = {}
	_tell_events()
	if not _got_state:
		return
	var steps := 1
	if _skip > 0:                          # we're too far ahead of the host: wait one
		_skip -= 1
		if _skip == 0:
			steps = 0
	elif _skip < 0:                        # falling behind: do an extra one
		_skip += 1
		if _skip == 0:
			steps = 2
	var i := Pack.same(main.my_input(Sim.DT))
	for k in steps:
		if k > 0:
			i = i.held_only()
		var at := w.tick + 1
		_inputs[at] = i
		_send_inputs(at)
		_guess(w, i)
		_play_new(w.events, w.tick)
	if steps == 0 and (i.wrist or i.release_shot or i.pass_power >= 0.0 or i.flip_power >= 0.0 or i.kick or i.dive or i.poke or i.swap):
		_skip = 0                          # never swallow a press
		var at := w.tick + 1
		_inputs[at] = i
		_send_inputs(at)
		_guess(w, i)
		_play_new(w.events, w.tick)
	main._aim(i)


func _guess(w: Sim, mine: SimInput) -> void:
	var hands: Array = []
	for h in w.human_team.size():
		var at := w.ctrl_of(h)
		hands.append(mine if h == main.me else (_held[at] if at >= 0 and at < _held.size() else SimInput.new()))
	w.step(hands, _held)


func _send_inputs(at: int) -> void:
	var b := StreamPeerBuffer.new()
	var n := 0
	while n < 9 and _inputs.has(at - n):
		n += 1
	b.put_u32(at)
	b.put_u8(n)
	for k in n:                            # the last few again, in case one got lost
		Pack.put_input(b, _inputs[at - k])
	_send(Msg.INPUT, b.data_array, false)


## The host's version has come in: go back to it, then replay our presses since.
func _correct(raw: PackedByteArray) -> void:
	var t0 := Time.get_ticks_usec()
	var w: Sim = main.sim
	var now := w.tick
	var old_pos := []
	var old_face := []
	for p: Runner in w.runners:
		old_pos.append(p.pos)
		old_face.append(p.face)
	var old_ball := w.bpos
	var b := StreamPeerBuffer.new()
	b.data_array = raw
	var early := b.get_8()
	var first := not _got_state
	Pack.take_game(b, w)
	_held.clear()
	for p: Runner in w.runners:
		var i := SimInput.new()
		i.move = Vector2(b.get_8(), b.get_8()) / 100.0
		var f := b.get_u8()
		i.sprint = f & 1 != 0
		i.shield = f & 2 != 0
		i.windup = f & 4 != 0
		i.knee = f & 8 != 0
		i.side = -1.0 if f & 64 else 1.0
		i.aim = i.move
		_held.append(i)
	var from := w.tick
	_state_tick = from
	if first:
		_got_state = true
		now = from + int(ping_ms * 0.06) + int(cfg.early) + 2
		w.seen.clear()
		w.seen_v.clear()
	else:
		for k in mini(maxi(now - from, 0), w.seen.size() - 1):       # the goalies' memory goes back too
			w.seen.pop_front()
			w.seen_v.pop_front()
	now = clampi(now, from, from + 40)
	while w.tick < now:
		var i: SimInput = _inputs.get(w.tick + 1)
		if i == null:
			i = SimInput.new()
			_inputs[w.tick + 1] = i
		_guess(w, i)
		_play_new(w.events, w.tick, false)
	for k: int in _inputs.keys():
		if k <= from:
			_inputs.erase(k)
	if first:
		main._remember()
		return
	main.keep_picture(old_pos, old_face, old_ball)
	var mine: int = w.ctrl_of(main.me)
	if mine >= 0 and w.m.live():
		var d: float = (old_pos[mine] as Vector2).distance_to(w.runners[mine].pos)
		fixes += 1
		fix_sum += d
		fix_max = maxf(fix_max, d)
	# keep our presses arriving just ahead of when the host needs them
	if _skip == 0:
		if early > int(cfg.early) + 2:
			_skip = 12
		elif early < int(cfg.early) - 1:
			_skip = -3 if early > 0 else -1
	resim_us = maxi(resim_us, Time.get_ticks_usec() - t0)


## Sounds and puffs, once each, even though ticks get replayed.
func _play_new(events: Array[Dictionary], at: int, live := true) -> void:
	var go := []
	for e: Dictionary in events:
		if e.type in TOLD:
			continue                       # the host says when these really happen
		var key := "%s%d" % [e.type, e.who]
		if at - int(_played.get(key, -999)) > 14:
			_played[key] = at
			go.append(e)
	if live:
		main.after_step(go)
	else:
		for e: Dictionary in go:
			main._react(e.type, e.power, e.who)


## What the host says happened, once we have the game as it was then (or soon after, if that got lost).
func _tell_events(now := false) -> void:
	while not _told.is_empty() and (now or _state_tick >= int(_told[0][0]) or _time - float(_told[0][4]) > 0.25):
		var t: Array = _told.pop_front()
		main.tally.take(t[2], t[3])
		main._ago = clampi(main.sim.tick - int(t[0]), 0, 60)
		for e: Array in t[1]:
			main._react(e[0], e[1], e[2])
		main._ago = 0
