class_name Nearby
extends RefCounted
## Finds games on the same Wi-Fi, so nobody has to type an address. Whoever is looking calls out every second, and hosts answer.
## Hosts also call out by themselves, because some phones and routers only let one of the two directions through.

const CALL := "BROOM?1"
const HERE := "BROOM!1"
const EVERY := 1.0
const FORGET := 3.6                      # seconds without hearing from a game before it leaves the list
const MOST := 8

signal changed

var games := {}                          # id -> {who, address, port, same, left, people, most}
var _port := 0
var _me := {}                            # hosts: what we say about ourselves
var _ear := PacketPeerUDP.new()          # hears people calling out
var _lines: Array = []                   # [socket, [places to call]] for every network we're on
var _t := 0.0
var _new_lines := 0.0
var _version := ""
var _lock: Object                        # Android throws these messages away unless you ask for them


## Look for games.
func look(port: int, version: String) -> void:
	_version = version
	_begin(port)


## Say there's a game here.
func announce(port: int, version: String, game_port: int, who: String) -> void:
	_me = {"id": "%08x" % (randi() & 0xffffffff), "who": who, "v": version, "port": game_port}
	_begin(port)


## How many are in, so the others can see there's still room.
func people(n: int, most: int) -> void:
	_me.n = n
	_me.most = most


func _begin(port: int) -> void:
	_port = port
	if _ear.bind(port) != OK:            # another copy on this PC has it: calling out still works
		_ear.close()
	if OS.has_feature("android"):
		_wake_wifi()
	_open_lines()


func close() -> void:
	_ear.close()
	for l: Array in _lines:
		(l[0] as PacketPeerUDP).close()
	_lines.clear()
	games.clear()
	if _lock:
		_lock.release()
		_lock = null


## One socket for each network, or everything goes out over whichever one the system likes best.
func _open_lines() -> void:
	_new_lines = 10.0
	var have := []
	for l: Array in _lines:
		have.append(l[2])
	var want := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			want.append(a)
	if have == want:
		return
	for l: Array in _lines:
		(l[0] as PacketPeerUDP).close()
	_lines.clear()
	for a: String in want:
		var s := PacketPeerUDP.new()
		if s.bind(0, a) != OK:
			continue
		s.set_broadcast_enabled(true)
		_lines.append([s, places(a), a])


## Where to call from an address: everyone, and everyone on the two usual sizes of home network.
static func places(a: String) -> Array[String]:
	var n := a.split(".")
	return ["255.255.255.255", "%s.%s.%s.255" % [n[0], n[1], n[2]], "%s.%s.%d.255" % [n[0], n[1], n[2].to_int() | 3]]


func poll(dt: float) -> void:
	_new_lines -= dt
	if _new_lines <= 0.0:                # Wi-Fi came on, or changed
		_open_lines()
	_t -= dt
	if _t <= 0.0:
		_t = EVERY
		var say := CALL if _me.is_empty() else _about()
		for l: Array in _lines:
			var seen := {}
			for to: String in l[1]:
				if not seen.has(to):
					seen[to] = true
					(l[0] as PacketPeerUDP).set_dest_address(to, _port)
					(l[0] as PacketPeerUDP).put_packet(say.to_utf8_buffer())
	if _ear.is_bound():
		_listen(_ear)
	for l: Array in _lines:
		_listen(l[0])
	var gone := []
	for id: String in games:
		games[id].left -= dt
		if games[id].left <= 0.0:
			gone.append(id)
	for id: String in gone:
		games.erase(id)
	if not gone.is_empty():
		changed.emit()


func _about() -> String:
	return HERE + JSON.stringify(_me)


func _listen(s: PacketPeerUDP) -> void:
	for k in 32:
		if s.get_available_packet_count() < 1:
			return
		var raw := s.get_packet()
		var from := s.get_packet_ip()
		var port := s.get_packet_port()
		if raw.size() > 400 or s.get_packet_error() != OK:
			continue
		var what := raw.get_string_from_utf8()
		if what == CALL and not _me.is_empty():
			s.set_dest_address(from, port)
			s.put_packet(_about().to_utf8_buffer())
		elif what.begins_with(HERE) and _me.is_empty():
			_found(what.substr(HERE.length()), from)


## Never trust what comes in: anyone on the network can send these.
func _found(what: String, from: String) -> void:
	var j := JSON.new()
	if j.parse(what) != OK or not j.data is Dictionary:
		return
	var d: Dictionary = j.data
	if not (d.get("id") is String and d.get("who") is String and d.get("v") is String and typeof(d.get("port")) in [TYPE_INT, TYPE_FLOAT]):
		return
	var id: String = d.id.left(16)
	var port := int(d.port)
	if port < 1 or port > 65535 or not games.has(id) and games.size() >= MOST:
		return
	var n := clampi(int(d.n), 1, 99) if typeof(d.get("n")) in [TYPE_INT, TYPE_FLOAT] else 1
	var most := clampi(int(d.most), 2, 99) if typeof(d.get("most")) in [TYPE_INT, TYPE_FLOAT] else 2
	if games.has(id):                    # heard on two networks: stay with the first
		games[id].left = FORGET
		if games[id].people != n:
			games[id].people = n
			changed.emit()
		return
	games[id] = {"who": tidy(d.who), "address": from.trim_prefix("::ffff:"), "port": port, "same": d.v == _version, "left": FORGET, "people": n, "most": most}
	changed.emit()


static func tidy(name: String) -> String:
	var out := ""
	for c in name.left(60):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	out = out.strip_edges().left(24)
	return out if out != "" else "?"


static func device_name() -> String:
	var n := ""
	if OS.has_feature("android"):
		n = _android_name()
		if n == "":
			n = OS.get_model_name()
	else:
		n = OS.get_environment("COMPUTERNAME")
	return tidy(n)


# ---------------------------------------------------------------- Android
static func _app() -> Object:
	var run: Object = Engine.get_singleton("AndroidRuntime") if Engine.has_singleton("AndroidRuntime") else null
	return run.getApplicationContext() if run else null


## The name people gave their phone, like "Ann's phone".
static func _android_name() -> String:
	var app := _app()
	var all: Object = JavaClassWrapper.wrap("android.provider.Settings$Global")
	if app == null or all == null:
		return ""
	var n: Variant = all.getString(app.getContentResolver(), "device_name")
	return n if n is String else ""


func _wake_wifi() -> void:
	var app := _app()
	var wifi: Object = app.getSystemService("wifi") if app else null
	if wifi:
		_lock = wifi.createMulticastLock("broomball")
		if _lock:
			_lock.setReferenceCounted(false)
			_lock.acquire()
