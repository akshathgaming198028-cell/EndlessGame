extends SceneTree

# Two copies of the game on one machine: "host" makes a room, "client" joins it over 127.0.0.1.
# Passes when both see 2 players and the client gets the start.
var role := "host"
var net: Node
var t := 0.0
var roster := {}
var started := false
var finished := false
var stage := 0
var frames := 0
var begun := false
var asked := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0] if args.size() > 0 else "host"
	net = load("res://net.gd").new()
	net.name = "Net"
	root.add_child(net)
	net.roster_changed.connect(_on_roster)
	net.match_started.connect(_on_started)
	net.failed.connect(_on_failed)

# the multiplayer system is only ready a few frames after start, so act from _process
func _begin() -> void:
	if role == "host":
		net.beacon_target = "127.0.0.1"   # this machine stands in for the Wi-Fi broadcast
		print("NET host room " + net.host_room("Ann"))
	elif role == "discover":
		net.join_by_code("", "Bob")       # listens for rooms; joins the first one it hears
		print("NET client listening for rooms")
	else:
		net.connect_direct("127.0.0.1", "Bob")
		print("NET client connecting")

func _on_roster(r: Dictionary) -> void:
	roster = r

func _on_started() -> void:
	started = true
	print("NET " + role + " got start")

func _on_failed(reason: String) -> void:
	_finish(1, "NET FAIL " + reason)

func _finish(code: int, msg: String) -> void:
	if finished:
		return
	finished = true
	print(msg)
	quit(code)

func _process(delta: float) -> bool:
	if finished:
		return true
	frames += 1
	if not begun and frames >= 5:
		begun = true
		_begin()
	if not begun:
		return false
	t += delta
	if t > 40.0:
		_finish(1, "NET FAIL timeout at stage %d, roster %s" % [stage, str(roster)])
		return true
	if role == "host":
		if stage == 0 and roster.size() == 2:
			print("NET host sees 2 players")
			stage = 1
			t = 0.0
		elif stage == 1 and t > 2.0:
			net.start_match()
			print("NET host started")
			stage = 2
			t = 0.0
		elif stage == 2 and t > 2.0:
			_finish(0, "NET HOST OK")
			return true
	else:
		if role == "discover" and not asked and not net.open_rooms().is_empty():
			asked = true
			var room: Dictionary = net.open_rooms()[0]
			print("NET client found room " + room["code"])
			net.join_by_code(room["code"], "Bob")
		if stage == 0 and roster.size() == 2:
			print("NET client sees 2 players")
			stage = 1
		elif stage == 1 and started:
			_finish(0, "NET CLIENT OK")
			return true
	return false
