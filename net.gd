extends Node
## Онлайн: общий остров, видно других игроков, команды строят один корабль вместе.
## Один и тот же скрипт работает и на сервере (headless), и в игре.
## Сервер только пересылает данные - физика у каждого своя.

signal status_changed(text: String)
signal roster_changed

const PORT := 9080
const SEND_DT := 0.1

var is_server: bool = false
var online: bool = false
var my_name: String = "Игрок"
var my_team: String = ""
var status: String = "Не подключено"

# --- сервер
var players: Dictionary = {}   # id -> {"name","team"}
var teams: Dictionary = {}     # team -> Dictionary Vector3i -> Array(7)

# --- клиент
var peer: WebSocketMultiplayerPeer
var world = null               # BuildWorld
var avatar_root: Node3D = null
var local_state_fn: Callable   # -> Array [pos, yaw, speed, mode]
var roster: Dictionary = {}    # id -> [name, team]
var mirror: Dictionary = {}    # Vector3i -> Array(7), что известно команде
var avatars: Dictionary = {}   # id -> {"node","label","pos","yaw","speed","mode","tgt","tyaw"}
var _send_t: float = 0.0
var _applying: bool = false
var _pending_blocks: Array = []
var _char_script: Script = load("res://character.gd")


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _set_status("Не удалось подключиться"); _drop())
	multiplayer.server_disconnected.connect(func() -> void: _set_status("Связь с сервером потеряна"); _drop())


# ------------------------------------------------------------------ сервер

func start_server(port: int) -> void:
	is_server = true
	peer = WebSocketMultiplayerPeer.new()
	var err: int = peer.create_server(port)
	if err != OK:
		push_error("Не удалось открыть порт %d (код %d)" % [port, err])
		return
	multiplayer.multiplayer_peer = peer
	print("Сервер запущен, порт ", port)


func _clean(s: String, n: int) -> String:
	var t: String = s.strip_edges().replace("\n", " ")
	return t.substr(0, n)


@rpc("any_peer", "call_remote", "reliable")
func c_join(pname: String, team: String, blocks: Array) -> void:
	if not is_server:
		return
	var id: int = multiplayer.get_remote_sender_id()
	team = _clean(team, 16).to_lower()
	players[id] = {"name": _clean(pname, 14), "team": team}
	var existing: bool = false
	if team != "":
		for pid in players.keys():
			if pid != id and (players[pid] as Dictionary)["team"] == team:
				existing = true
		if existing:
			var arr: Array = []
			for c in (teams.get(team, {}) as Dictionary).values():
				arr.append(c)
			s_blocks.rpc_id(id, arr, true)
		else:
			var d: Dictionary = {}
			for e in blocks:
				if e is Array and ((e as Array).size() == 7 or (e as Array).size() == 8):
					d[Vector3i(int(e[0]), int(e[1]), int(e[2]))] = e
			teams[team] = d
			s_blocks.rpc_id(id, [], false)
	_broadcast_roster()


@rpc("any_peer", "call_remote", "reliable")
func c_cells(list: Array) -> void:
	if not is_server or list.size() > 3000:
		return
	var id: int = multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	var team: String = (players[id] as Dictionary)["team"]
	if team == "" or not teams.has(team):
		return
	var d: Dictionary = teams[team]
	for e in list:
		if not (e is Array):
			continue
		var a: Array = e
		if a.size() == 3 or a.size() >= 7:
			var c := Vector3i(int(a[0]), int(a[1]), int(a[2]))
			if a.size() == 3:
				d.erase(c)
			elif d.size() < 2600:
				d[c] = a
	for pid in players.keys():
		if pid != id and (players[pid] as Dictionary)["team"] == team:
			s_cells.rpc_id(pid, list)


@rpc("any_peer", "call_remote", "reliable")
func c_state(pos: Vector3, yaw: float, speed: float, mode: int) -> void:
	if not is_server:
		return
	var id: int = multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	for pid in players.keys():
		if pid != id:
			s_state.rpc_id(pid, id, pos, yaw, speed, mode)


func _broadcast_roster() -> void:
	var r: Dictionary = {}
	for pid in players.keys():
		var p: Dictionary = players[pid]
		r[pid] = [p["name"], p["team"]]
	for pid in players.keys():
		s_roster.rpc_id(pid, r)


func _on_peer_gone(id: int) -> void:
	if is_server:
		var team: String = ""
		if players.has(id):
			team = (players[id] as Dictionary)["team"]
		players.erase(id)
		if team != "":
			var any: bool = false
			for pid in players.keys():
				if (players[pid] as Dictionary)["team"] == team:
					any = true
			if not any:
				teams.erase(team)
		_broadcast_roster()


# ------------------------------------------------------------------ клиент

func connect_to(url: String, pname: String, team: String) -> void:
	disconnect_net()
	my_name = _clean(pname, 14)
	if my_name == "":
		my_name = "Игрок"
	my_team = _clean(team, 16).to_lower()
	peer = WebSocketMultiplayerPeer.new()
	peer.handshake_timeout = 8.0
	var u: String = url.strip_edges()
	if not (u.begins_with("ws://") or u.begins_with("wss://")):
		u = "ws://" + u
	if u.count(":") < 2 and u.begins_with("ws://"):
		u += ":%d" % PORT
	var err: int = peer.create_client(u)
	if err != OK:
		_set_status("Неверный адрес сервера")
		return
	multiplayer.multiplayer_peer = peer
	_set_status("Подключаюсь...")


func disconnect_net() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	_drop()
	_set_status("Не подключено")


func _drop() -> void:
	online = false
	roster.clear()
	mirror.clear()
	for id in avatars.keys():
		_remove_avatar(id)
	roster_changed.emit()


func _set_status(t: String) -> void:
	status = t
	status_changed.emit(t)


func _on_connected() -> void:
	online = true
	var arr: Array = []
	if world != null and my_team != "":
		arr = world.to_array()
	c_join.rpc_id(1, my_name, my_team, arr)
	_set_status("Онлайн" + ((", команда «%s»" % my_team) if my_team != "" else ""))


@rpc("authority", "call_remote", "reliable")
func s_blocks(arr: Array, replace: bool) -> void:
	mirror.clear()
	if replace and world != null:
		_applying = true
		world.load_array(arr)
		_applying = false
	if world != null:
		for e in world.to_array():
			mirror[Vector3i(int(e[0]), int(e[1]), int(e[2]))] = e


@rpc("authority", "call_remote", "reliable")
func s_cells(list: Array) -> void:
	if world == null:
		return
	_applying = true
	for e in list:
		if not (e is Array):
			continue
		var a: Array = e
		var c := Vector3i(int(a[0]), int(a[1]), int(a[2]))
		if a.size() == 3:
			mirror.erase(c)
			world.remove(c, false)
		elif a.size() >= 7 and BlockDefs.DEFS.has(str(a[3])) and world.in_bounds(c):
			mirror[c] = a
			if world.blocks.has(c):
				world.remove(c, false)
			var data := BlockData.new(str(a[3]), Color.html(str(a[4])), int(a[5]), int(a[6]), float(a[7]) if a.size() > 7 else 1.0)
			world.blocks[c] = data
			world._make_node(c, data, true)
	world.changed.emit()
	_applying = false


@rpc("authority", "call_remote", "reliable")
func s_roster(r: Dictionary) -> void:
	roster = r
	var me: int = multiplayer.get_unique_id()
	for id in avatars.keys():
		if not roster.has(id):
			_remove_avatar(id)
	for id in roster.keys():
		if id != me and avatars.has(id):
			var lab: Label3D = avatars[id]["label"]
			lab.text = _tag(roster[id])
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func s_state(id: int, pos: Vector3, yaw: float, speed: float, mode: int) -> void:
	if avatar_root == null or not roster.has(id):
		return
	if not avatars.has(id):
		_make_avatar(id)
	var a: Dictionary = avatars[id]
	a["tgt"] = pos
	a["tyaw"] = yaw
	a["speed"] = speed
	a["mode"] = mode


func _tag(r: Array) -> String:
	var t: String = str(r[0])
	if str(r[1]) != "":
		t += "  [" + str(r[1]) + "]"
	return t


func _make_avatar(id: int) -> void:
	var ch: Node3D = _char_script.new()
	avatar_root.add_child(ch)
	var lab := Label3D.new()
	lab.text = _tag(roster[id])
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.pixel_size = 0.0075
	lab.font_size = 56
	lab.outline_size = 14
	lab.no_depth_test = true
	lab.position = Vector3(0, 2.1, 0)
	lab.modulate = Color(1, 1, 1)
	ch.add_child(lab)
	avatars[id] = {"node": ch, "label": lab, "tgt": Vector3.ZERO, "tyaw": 0.0, "speed": 0.0, "mode": 0, "first": true, "m": -1}


func _remove_avatar(id: int) -> void:
	if avatars.has(id):
		var n: Node = avatars[id]["node"]
		if is_instance_valid(n):
			n.queue_free()
		avatars.erase(id)


## Привязать к миру стройки: все изменения уходят команде.
func bind_world(w) -> void:
	world = w
	w.changed.connect(_on_world_changed)


func _on_world_changed() -> void:
	if _applying or not online or my_team == "":
		return
	var out: Array = []
	var cur: Dictionary = {}
	for e in world.to_array():
		var c := Vector3i(int(e[0]), int(e[1]), int(e[2]))
		cur[c] = e
		if not mirror.has(c) or mirror[c] != e:
			out.append(e)
	for c in mirror.keys():
		if not cur.has(c):
			out.append([c.x, c.y, c.z])
	if out.is_empty():
		return
	mirror = cur
	c_cells.rpc_id(1, out)


func _process(delta: float) -> void:
	if is_server or not online:
		return
	_send_t += delta
	if _send_t >= SEND_DT and local_state_fn.is_valid():
		_send_t = 0.0
		var st: Array = local_state_fn.call()
		c_state.rpc_id(1, st[0], st[1], st[2], st[3])
	var k: float = minf(1.0, delta * 10.0)
	for id in avatars.keys():
		var a: Dictionary = avatars[id]
		var n: Node3D = a["node"]
		var mode: int = a["mode"]
		n.visible = mode != 3
		if a["first"]:
			n.position = a["tgt"]
			a["first"] = false
		else:
			n.position = n.position.lerp(a["tgt"], k)
		n.rotation.y = lerp_angle(n.rotation.y, a["tyaw"], k)
		if mode != a["m"]:
			a["m"] = mode
			n.set_mode(["ground", "sit", "sitg", "ground"][mode])
		n.tick(delta, a["speed"] if mode == 0 else 0.0)
