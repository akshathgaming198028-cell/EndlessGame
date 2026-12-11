extends Node

# Offline multiplayer over the same Wi-Fi or hotspot. No internet and no server.
# The host's phone runs the room. Other phones find it by a small broadcast, or join by its code.
# Add this as an autoload named "Net" once the room screens are wired in.

signal roster_changed(roster: Dictionary)   # peer id -> name, the same on every phone
signal match_started
signal failed(reason: String)

const GAME_PORT := 7777        # the room itself (ENet)
const BEACON_PORT := 7778      # room announcements on the local network (UDP)
const MAX_PLAYERS := 8
const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # no 0/O/1/I

var peer: ENetMultiplayerPeer
var is_host := false
var code := ""
var my_name := "runner"
var roster := {}
var beacon: PacketPeerUDP      # host: sends announcements; joining phone: listens for them
var found := {}                # code -> {ip, name, count, seen}
var want_code := ""            # set while joining by code
var want_timer := 0.0
var beacon_timer := 0.0
var beacon_target := "255.255.255.255"  # where room announcements go; the test points this at 127.0.0.1


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connect_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)


# ---- hosting ----

func host_room(player_name: String) -> String:
	close_room()
	my_name = _clean(player_name)
	code = _new_code()
	peer = ENetMultiplayerPeer.new()
	if peer.create_server(GAME_PORT, MAX_PLAYERS) != OK:
		peer = null
		failed.emit("Could not open the game port. Check the Wi-Fi.")
		return ""
	multiplayer.multiplayer_peer = peer
	is_host = true
	roster = {1: my_name}
	beacon = PacketPeerUDP.new()
	beacon.set_broadcast_enabled(true)
	beacon.connect_to_host(beacon_target, BEACON_PORT)
	roster_changed.emit(roster)
	return code


func start_match() -> void:
	if is_host:
		_start_match.rpc()


# ---- joining ----

# Find the room with this code on the local network, then connect to it.
func join_by_code(room_code: String, player_name: String) -> void:
	my_name = _clean(player_name)
	want_code = room_code.to_upper().strip_edges()
	want_timer = 10.0
	start_listening()


# Lobby list: the rooms heard on the network right now.
func open_rooms() -> Array:
	var out: Array = []
	for c in found.keys():
		var r: Dictionary = found[c]
		out.append({"code": c, "name": r["name"], "count": r["count"], "ip": r["ip"]})
	return out


func start_listening() -> void:
	if beacon != null or is_host:
		return
	beacon = PacketPeerUDP.new()
	if beacon.bind(BEACON_PORT, "*") != OK:
		beacon = null
		failed.emit("Could not listen on the Wi-Fi.")


func stop_listening() -> void:
	if beacon != null and not is_host:
		beacon.close()
		beacon = null


# Connect straight to an address (used by the join button, and by the test).
func connect_direct(ip: String, player_name: String) -> void:
	stop_listening()
	my_name = _clean(player_name)
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(ip, GAME_PORT) != OK:
		peer = null
		failed.emit("Could not start the connection.")
		return
	multiplayer.multiplayer_peer = peer
	is_host = false


func close_room() -> void:
	if peer != null:
		peer.close()
	peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if beacon != null:
		beacon.close()
	beacon = null
	is_host = false
	code = ""
	roster = {}
	found = {}
	want_code = ""
	roster_changed.emit(roster)


func _process(delta: float) -> void:
	if beacon == null:
		return
	if is_host:
		beacon_timer -= delta
		if beacon_timer <= 0.0:
			beacon_timer = 1.0
			var msg := JSON.stringify({"c": code, "n": my_name, "k": roster.size()})
			beacon.put_packet(msg.to_utf8_buffer())
		return
	# joining phone: read announcements, forget rooms not heard for 3 seconds
	while beacon.get_available_packet_count() > 0:
		var text := beacon.get_packet().get_string_from_utf8()
		var info = JSON.parse_string(text)
		if typeof(info) == TYPE_DICTIONARY and info.has("c"):
			found[info["c"]] = {"ip": beacon.get_packet_ip(), "name": str(info.get("n", "?")),
				"count": int(info.get("k", 1)), "seen": Time.get_ticks_msec()}
	var now := Time.get_ticks_msec()
	for c in found.keys():
		if now - int(found[c]["seen"]) > 3000:
			found.erase(c)
	if want_code != "":
		if found.has(want_code):
			var ip: String = found[want_code]["ip"]
			want_code = ""
			connect_direct(ip, my_name)
		else:
			want_timer -= delta
			if want_timer <= 0.0:
				want_code = ""
				failed.emit("No room with that code on this Wi-Fi.")


# ---- connection events ----

func _on_connected() -> void:
	_register.rpc_id(1, my_name)


func _on_connect_failed() -> void:
	failed.emit("Could not reach that room. Same Wi-Fi or hotspot?")
	close_room()


func _on_server_lost() -> void:
	failed.emit("The host left the room.")
	close_room()


func _on_peer_disconnected(id: int) -> void:
	if is_host and roster.has(id):
		roster.erase(id)
		_sync_roster.rpc(roster)


# ---- messages between phones ----

@rpc("any_peer", "reliable")
func _register(player_name: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if roster.size() >= MAX_PLAYERS:
		return
	roster[id] = _clean(player_name)
	_sync_roster.rpc(roster)


@rpc("authority", "reliable", "call_local")
func _sync_roster(new_roster: Dictionary) -> void:
	roster = new_roster
	roster_changed.emit(roster)


@rpc("authority", "reliable", "call_local")
func _start_match() -> void:
	match_started.emit()


# ---- helpers ----

func _new_code() -> String:
	var c := ""
	for i in 4:
		c += CODE_CHARS[randi() % CODE_CHARS.length()]
	return c


func _clean(v: String) -> String:
	var s := v.strip_edges().substr(0, 16)
	return s if s != "" else "runner"
