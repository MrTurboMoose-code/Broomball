class_name Helper
extends RefCounted
## Talks to the noray helper: gets a code for the host, and introduces the two PCs to each other.
## Protocol: https://github.com/foxssake/noray (lines of text over TCP, plus one UDP packet so it learns our outside address).

signal got_code(code: String)
signal meet(address: String, port: int, relayed: bool)
signal failed

var ip := ""
var _tcp := StreamPeerTCP.new()
var _udp := PacketPeerUDP.new()
var _cfg: Dictionary
var _buf := ""
var _oid := ""
var _pid := ""
var _state := "off"                    # off, tcp, ids, udp, ready, broken
var _t := 0.0
var _next := 0.0
var _resolve := -1


## `port` is the local port the game itself will use: the helper has to see traffic from that same port.
func start(cfg: Dictionary, port: int) -> Error:
	_cfg = cfg
	var e := _udp.bind(port)
	if e != OK:
		return e
	_resolve = IP.resolve_hostname_queue_item(cfg.helper, IP.TYPE_IPV4)
	_state = "name"
	return OK


func ready() -> bool:
	return _state == "ready"


func local_port() -> int:
	return _udp.get_local_port()


## Let go of the port so the game can use it.
func free_port() -> void:
	_udp.close()


func ask(code: String, relay: bool) -> void:
	_send(("connect-relay " if relay else "connect ") + code)


func close() -> void:
	_udp.close()
	_tcp.disconnect_from_host()
	_state = "off"


func _send(line: String) -> void:
	_tcp.put_data((line + "\n").to_utf8_buffer())


func _fail() -> void:
	if _state != "broken":
		_state = "broken"
		failed.emit()


func poll(dt: float) -> void:
	if _state == "off" or _state == "broken":
		return
	_t += dt
	if _state != "ready" and _t > 10.0:
		_fail()
		return
	if _state == "name":
		var s := IP.get_resolve_item_status(_resolve)
		if s == IP.RESOLVER_STATUS_DONE:
			ip = IP.get_resolve_item_address(_resolve)
			IP.erase_resolve_item(_resolve)
			_tcp.connect_to_host(ip, int(_cfg.helper_port))
			_state = "tcp"
		elif s == IP.RESOLVER_STATUS_ERROR:
			_fail()
		return
	_tcp.poll()
	var st := _tcp.get_status()
	if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
		_fail()
		return
	if st != StreamPeerTCP.STATUS_CONNECTED:
		return
	if _state == "tcp":
		_tcp.set_no_delay(true)
		_send("register-host")
		_state = "ids"
	var n := _tcp.get_available_bytes()
	if n > 0:
		_buf += (_tcp.get_data(n)[1] as PackedByteArray).get_string_from_utf8()
		while "\n" in _buf:
			var cut := _buf.find("\n")
			_line(_buf.substr(0, cut).strip_edges())
			_buf = _buf.substr(cut + 1)
	if _state == "udp":
		_next -= dt
		if _next <= 0.0:
			_next = 0.1
			_udp.set_dest_address(ip, int(_cfg.helper_udp))
			_udp.put_packet(_pid.to_utf8_buffer())
		while _udp.get_available_packet_count() > 0:
			if _udp.get_packet().get_string_from_utf8() == "OK" and _state == "udp":
				_state = "ready"
				got_code.emit(_oid)


func _line(line: String) -> void:
	var cut := line.find(" ")
	var word := line if cut < 0 else line.substr(0, cut)
	var rest := "" if cut < 0 else line.substr(cut + 1).strip_edges()
	match word:
		"set-oid": _oid = rest
		"set-pid":
			_pid = rest
			_state = "udp"
		"connect":
			var bits := rest.rsplit(":", true, 1)
			if bits.size() == 2 and bits[1].is_valid_int():
				meet.emit(bits[0], bits[1].to_int(), false)
			else:
				failed.emit()
		"connect-relay":
			if rest.is_valid_int():
				meet.emit(ip, rest.to_int(), true)
			else:
				failed.emit()
