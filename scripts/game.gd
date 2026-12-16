extends Node2D

const PORT := 24567
const MAX_PLAYERS := 6
const ROAD := Rect2(45, 120, 630, 1030)
const COLORS := [Color("#ff5252"), Color("#42a5f5"), Color("#ffca28"), Color("#66bb6a"), Color("#ab47bc"), Color("#ff8a65")]

var peer: ENetMultiplayerPeer
var hosting := false
var local_id := 0
var players: Dictionary = {}
var hazards: Array[Dictionary] = []
var started := false
var race_time := 0.0
var direction := Vector2.ZERO
var status_text := "Create a room or join the host's Wi-Fi"
var broadcast_clock := 0.0
var status_label: Label

func _ready() -> void:
	randomize()
	_make_hazards()
	_make_ui()
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := VBoxContainer.new()
	panel.position = Vector2(18, 18)
	panel.add_theme_constant_override("separation", 8)
	layer.add_child(panel)
	var title := Label.new()
	title.text = "HOTSPOT RACER"
	title.add_theme_font_size_override("font_size", 28)
	panel.add_child(title)
	var hint := Label.new()
	hint.text = "Same Wi-Fi / hotspot • Up to 6 players"
	panel.add_child(hint)
	var row := HBoxContainer.new()
	panel.add_child(row)
	var host_button := Button.new()
	host_button.text = "CREATE ROOM"
	host_button.custom_minimum_size = Vector2(150, 54)
	host_button.pressed.connect(_host_game)
	row.add_child(host_button)
	var ip := LineEdit.new()
	ip.placeholder_text = "Host IP address"
	ip.custom_minimum_size = Vector2(250, 54)
	row.add_child(ip)
	var join_button := Button.new()
	join_button.text = "JOIN"
	join_button.custom_minimum_size = Vector2(90, 54)
	join_button.pressed.connect(func(): _join_game(ip.text.strip_edges()))
	row.add_child(join_button)
	status_label = Label.new()
	status_label.text = status_text
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(660, 44)
	panel.add_child(status_label)

	var controls := HBoxContainer.new()
	controls.position = Vector2(25, 1080)
	controls.add_theme_constant_override("separation", 14)
	layer.add_child(controls)
	_add_control(controls, "◀", Vector2.LEFT)
	_add_control(controls, "▲", Vector2.UP)
	_add_control(controls, "▼", Vector2.DOWN)
	_add_control(controls, "▶", Vector2.RIGHT)
	var start_button := Button.new()
	start_button.text = "START RACE"
	start_button.position = Vector2(490, 1080)
	start_button.custom_minimum_size = Vector2(190, 64)
	start_button.pressed.connect(_start_game)
	layer.add_child(start_button)

func _add_control(parent: HBoxContainer, caption: String, dir: Vector2) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(72, 72)
	button.button_down.connect(func(): direction = dir)
	button.button_up.connect(func(): direction = Vector2.ZERO)
	parent.add_child(button)

func _host_game() -> void:
	peer = ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, MAX_PLAYERS - 1)
	if error != OK:
		_set_status("Could not create room. Check network permissions.")
		return
	multiplayer.multiplayer_peer = peer
	hosting = true
	local_id = 1
	_add_player(1)
	_set_status("Room ready. Share your hotspot/Wi-Fi IP with other players.")

func _join_game(ip: String) -> void:
	if ip.is_empty():
		_set_status("Enter the host phone's local IP address.")
		return
	peer = ENetMultiplayerPeer.new()
	var error := peer.create_client(ip, PORT)
	if error != OK:
		_set_status("Could not connect. Check the IP address.")
		return
	multiplayer.multiplayer_peer = peer
	_set_status("Connecting to " + ip + "...")

func _connected() -> void:
	local_id = multiplayer.get_unique_id()
	_add_player(local_id)
	_request_join.rpc_id(1, local_id)
	_set_status("Connected. Waiting for host to start.")

@rpc("any_peer", "reliable")
func _request_join(id: int) -> void:
	if not hosting or players.size() >= MAX_PLAYERS:
		return
	_add_player(id)
	_sync_roster.rpc(players)

@rpc("authority", "call_remote", "reliable")
func _sync_roster(roster: Dictionary) -> void:
	players = roster
	queue_redraw()

func _peer_connected(id: int) -> void:
	if hosting:
		_add_player(id)
		_sync_roster.rpc(players)
		_set_status("Player connected. Players: " + str(players.size()))

func _peer_disconnected(id: int) -> void:
	players.erase(id)
	if hosting:
		_sync_roster.rpc(players)
	_set_status("A player disconnected.")

func _connection_failed() -> void:
	_set_status("Connection failed. Ensure all phones are on the same network.")

func _server_disconnected() -> void:
	_set_status("Host disconnected.")

func _add_player(id: int) -> void:
	if players.has(id) or players.size() >= MAX_PLAYERS:
		return
	var slot := players.size()
	var x := ROAD.position.x + 105 + (slot % 3) * 210
	players[id] = {"pos": Vector2(x, ROAD.position.y + 820), "alive": true, "color": COLORS[slot], "progress": 0.0}
	queue_redraw()

func _start_game() -> void:
	if not hosting:
		_set_status("Only the host can start the race.")
		return
	started = true
	race_time = 0.0
	_begin_race.rpc()
	_set_status("GO! Avoid the obstacles.")

@rpc("authority", "call_local", "reliable")
func _begin_race() -> void:
	started = true
	race_time = 0.0

func _process(delta: float) -> void:
	if not started:
		return
	race_time += delta
	if players.has(local_id):
		var player: Dictionary = players[local_id]
		if player["alive"]:
			var pos: Vector2 = player["pos"]
			pos += direction * 230.0 * delta
			pos.x = clamp(pos.x, ROAD.position.x + 42, ROAD.end.x - 42)
			pos.y = clamp(pos.y, ROAD.position.y + 50, ROAD.end.y - 50)
			player["pos"] = pos
			player["progress"] = max(float(player["progress"]), ROAD.end.y - pos.y)
			for hazard in hazards:
				if pos.distance_to(hazard["pos"]) < 43.0:
					player["alive"] = false
					_set_status("You hit an obstacle!")
					break
			players[local_id] = player
	broadcast_clock += delta
	if broadcast_clock >= 0.05:
		broadcast_clock = 0.0
		if hosting:
			_sync_state.rpc(players, race_time)
		elif multiplayer.has_multiplayer_peer():
			_send_state.rpc_id(1, local_id, players.get(local_id, {}))
	queue_redraw()

@rpc("any_peer", "unreliable")
func _send_state(id: int, state: Dictionary) -> void:
	if hosting and players.has(id) and state.has("pos"):
		players[id] = state

@rpc("authority", "call_remote", "unreliable")
func _sync_state(state: Dictionary, time_value: float) -> void:
	if not hosting:
		players = state
		race_time = time_value

func _make_hazards() -> void:
	for i in range(18):
		var y := ROAD.position.y + 110 + i * 48
		var x := ROAD.position.x + 85 + fmod(float(i * 137), ROAD.size.x - 170.0)
		hazards.append({"pos": Vector2(x, y), "kind": i % 3})

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(720, 1280)), Color("#14251d"))
	draw_rect(ROAD, Color("#454b50"))
	draw_rect(Rect2(ROAD.position.x + 18, ROAD.position.y, 5, ROAD.size.y), Color.WHITE)
	draw_rect(Rect2(ROAD.end.x - 23, ROAD.position.y, 5, ROAD.size.y), Color.WHITE)
	for y in range(int(ROAD.position.y) + 20, int(ROAD.end.y), 90):
		draw_line(Vector2(255, y), Vector2(255, y + 42), Color("#d6d6d6"), 5)
		draw_line(Vector2(465, y), Vector2(465, y + 42), Color("#d6d6d6"), 5)
	for hazard in hazards:
		var color: Color = [Color("#ffca28"), Color("#ef5350"), Color("#9e9e9e")][hazard["kind"]]
		draw_circle(hazard["pos"], 20, color)
		draw_circle(hazard["pos"], 8, Color("#333333"))
	for id in players:
		var p: Dictionary = players[id]
		var pos: Vector2 = p["pos"]
		var color: Color = p["color"] if p["alive"] else Color("#777777")
		draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -30), pos + Vector2(23, 24), pos + Vector2(0, 15), pos + Vector2(-23, 24)]), color)
		draw_string(ThemeDB.fallback_font, pos + Vector2(-28, -38), str(id) + (" YOU" if id == local_id else ""), HORIZONTAL_ALIGNMENT_CENTER, 90, 15, Color.WHITE)
	if started:
		draw_string(ThemeDB.fallback_font, Vector2(550, 90), "TIME " + str(snapped(race_time, 0.1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

func _set_status(value: String) -> void:
	status_text = value
	if is_instance_valid(status_label):
		status_label.text = value
