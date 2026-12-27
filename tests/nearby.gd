extends SceneTree
## Finding a game on the same network. Two copies: -s tests/nearby.gd -- --no-settings --no-helper --near=24931 --port=24930 host   (and the same with join)
## With only "tidy": junk from the network can't do any harm. With "full": a third one who knocks is told so, or gets in when the friend has gone.
var main: Node3D
var bad := 0


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more])
	bad += int(not ok)


func until(what: Callable, most := 900) -> bool:
	for k in most:
		if what.call(): return true
		await process_frame
		await physics_frame
	return false


func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for k in 20: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/near_%s.png" % nm)


## Somebody knocking on this PC's game. Gives back [connection, the other end].
func knock() -> Array:
	var e := ENetConnection.new()
	e.create_host(1, 2)
	return [e, e.connect_to_host("127.0.0.1", int(main.net.cfg.port), 2)]


func say_hello(who: Array) -> void:
	who[1].send(0, PackedByteArray([Net.Msg.HELLO]) + var_to_bytes({"v": Net.version(), "players": [], "teams": []}), ENetPacketPeer.FLAG_RELIABLE)


## Everything they've been sent, by kind.
func hears(who: Array, into: Array) -> void:
	for k in 20:
		var ev: Array = who[0].service()
		if ev[0] == ENetConnection.EVENT_RECEIVE:
			var raw := (ev[1] as ENetPacketPeer).get_packet()
			into.append([raw[0], bytes_to_var(raw.slice(1))])
		elif ev[0] == ENetConnection.EVENT_CONNECT:
			say_hello(who)


func _full() -> void:
	main.menu.open("host")
	main.net.cfg.most = 2
	var a := knock(); var from_a := []
	check("the first one gets in", await until(func() -> bool: hears(a, from_a); return main.net._friend and not from_a.is_empty(), 300))
	var b := knock(); var from_b := []
	await until(func() -> bool: hears(a, from_a); hears(b, from_b); return main.net._waiting.size() == 1 and not main.net._waiting[0][1].is_empty(), 300)
	check("the second one waits", main.net._waiting.size() == 1 and from_b.is_empty() and main.net._friend)
	a[1].peer_disconnect(); a[0].flush()
	check("and gets in when the first one leaves", await until(func() -> bool: hears(b, from_b); return main.net._friend and from_b.any(func(x: Array) -> bool: return x[0] == Net.Msg.WELCOME), 300))
	main.net.start_match()
	var c := knock(); var from_c := []
	check("during a game they're told it has started", await until(func() -> bool: hears(b, from_b); hears(c, from_c); return [Net.Msg.REFUSE, "started"] in from_c, 300), str(from_c))
	check("and the game isn't disturbed", main.net and main.net.playing and main.net._friend and main.mode == "game")
	for x: Array in [a, b, c]: x[0].destroy()


func _go() -> void:
	var how := OS.get_cmdline_user_args()[-1]
	await process_frame
	if how == "host":
		main.menu.open("host")
		check("host: calls out", await until(func() -> bool: return main.net and main.net.near != null))
		await snap("host")
		check("host: the other one came", await until(func() -> bool: return main.net and main.net._friend, 1800))
		for k in 60: await process_frame
		check("host: stays in the list, there's room for more", main.net.near != null and main.net.near._me.n == 2)
		await snap("host_two")
		main.net.start_match()
		check("host: playing", await until(func() -> bool: return main.mode == "game", 200))
		await until(func() -> bool: return main.net == null or main.net.near == null, 60)
		check("host: not in the list during a game", main.net and main.net.near == null)
		for k in 300: await physics_frame
	elif how == "join":
		main.menu.open("online")
		var saw := await until(func() -> bool: return main.menu._near and not main.menu._near.games.is_empty(), 1500)
		check("join: sees a game", saw)
		if saw:
			await snap("join")
			check("join: only once, however many networks", main.menu._near.games.size() == 1, str(main.menu._near.games.values()))
			var b: Button = main.menu._near_box.get_child(0)
			check("join: it can be picked", not b.disabled, b.text)
			b.pressed.emit()
			check("join: in the lobby, and sees who else is", await until(func() -> bool: return main.menu.page == "lobby" and main.net.people().size() == 2, 600))
			await snap("lobby")
			check("join: playing", await until(func() -> bool: return main.mode == "game", 1200))
			check("join: stopped looking", main.menu._near == null)
			check("join: didn't write over the code you typed", not ":" in str(main.opt.code), main.opt.code)
			for k in 120: await physics_frame
	elif how == "full":
		await _full()
	else:
		var nets := [{"friendly": "Wi-Fi", "addresses": ["fe80::1", "192.168.1.20"]}, {"friendly": "vEthernet (WSL)", "addresses": ["172.21.64.1"]}, {"friendly": "ProtonVPN", "addresses": ["10.2.0.2"]},
			{"friendly": "Tailscale", "addresses": ["100.101.1.2"]}, {"name": "wlan0", "addresses": ["172.20.10.3", "169.254.1.1", "8.8.8.8", "100.5.0.1"]}]
		check("only addresses a friend can use", Net.handy(nets) == (["192.168.1.20", "100.101.1.2", "172.20.10.3"] as Array[String]), str(Net.handy(nets)))
		var n := Nearby.new()
		n._version = "x"
		for junk: String in ["", "{", "[]", "5", "{}", '{"id":1}', '{"id":"a","who":"b","v":"x","port":0}', '{"id":"a","who":"b","v":"x","port":99999}', '{"id":"a","who":[],"v":"x","port":5}', '{"id":"a","who":"b","v":"x","port":"5"}']:
			n._found(junk, "1.2.3.4")
		check("junk is thrown away", n.games.is_empty())
		n._found('{"id":"a","who":"  Bad\\n\\tname %s","v":"x","port":5}' % "y".repeat(80), "1.2.3.4")
		check("long and odd names are cleaned", n.games.a.who.length() <= 24 and not "\n" in n.games.a.who, n.games.a.who)
		n._found('{"id":"b","who":"","v":"old","port":5}', "1.2.3.4")
		check("an older game shows, but not as the same", not n.games.b.same and n.games.b.who == "?")
		for k in 40: n._found('{"id":"m%d","who":"m","v":"x","port":5}' % k, "1.2.3.4")
		check("the list can't be flooded", n.games.size() == Nearby.MOST)
		n.poll(4.0)
		check("games that go quiet leave the list", n.games.is_empty())
		check("wide networks are called too", "192.168.71.255" in Nearby.places("192.168.1.20"))
		n.close()
	if main.net: main.net.close(); main.net = null
	print("NEARBY %s: %s" % [how, "ALL PASSED" if bad == 0 else "%d FAILED" % bad])
	quit(mini(bad, 1))
