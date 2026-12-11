extends Node

# Multiplayer screens: host a room, find rooms on the Wi-Fi, join by code, and the lobby.
# Taps are read by position, like the rest of the game. main.gd opens this and starts a run when
# the host presses START. Racing over the network comes in the next phase.

signal race_requested

const PLAYER_NAME := "Runner"
const MAX_PLAYERS := 8
const MENU := 0
const HOST := 1
const JOIN := 2

const HOST_RECT := Rect2(210, 430, 300, 120)
const JOIN_RECT := Rect2(210, 580, 300, 120)
const BACK_RECT := Rect2(210, 1100, 300, 100)
const START_RECT := Rect2(210, 960, 300, 110)
const LEAVE_RECT := Rect2(210, 1100, 300, 100)
const JOIN_CODE_RECT := Rect2(210, 950, 300, 110)
const CODE_BOX := Rect2(110, 800, 500, 100)
const ROW_X := 60.0
const ROW_Y := 340.0
const ROW_STEP := 100.0
const MAX_ROWS := 5

var stage := MENU
var open_now := false
var layer: CanvasLayer
var stage_nodes := {}
var code_label: Label
var players_label: Label
var info: Label
var no_rooms: Label
var start_pill: Panel
var code_edit: LineEdit
var row_pills := []
var rooms_shown := []
var wanted_code := ""
var list_timer := 0.0


func _ready() -> void:
	layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	layer.visible = false
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.12, 0.94)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	stage_nodes = {MENU: [], HOST: [], JOIN: []}

	# menu
	_add(MENU, _label(0, 110, 720, 70, "MULTIPLAYER", 52))
	_add(MENU, _label(40, 240, 640, 60, "Same Wi-Fi or hotspot. No internet needed.", 26))
	_add(MENU, _pill(HOST_RECT, "HOST ROOM", 40))
	_add(MENU, _pill(JOIN_RECT, "JOIN ROOM", 40))
	_add(MENU, _pill(BACK_RECT, "BACK", 40))

	# host
	_add(HOST, _label(0, 110, 720, 70, "YOUR ROOM", 52))
	code_label = _label(0, 210, 720, 140, "----", 110)
	_add(HOST, code_label)
	_add(HOST, _label(40, 370, 640, 70, "Friends on the same Wi-Fi: tap JOIN ROOM and type this code.", 26))
	players_label = _label(40, 480, 640, 420, "", 36)
	_add(HOST, players_label)
	start_pill = _pill(START_RECT, "START", 44)
	_add(HOST, start_pill)
	_add(HOST, _pill(LEAVE_RECT, "LEAVE", 40))

	# join
	_add(JOIN, _label(0, 110, 720, 70, "JOIN ROOM", 52))
	_add(JOIN, _label(40, 240, 640, 50, "Rooms on this Wi-Fi", 30))
	for i in MAX_ROWS:
		var p := _pill(_row_rect(i), "", 28)
		row_pills.append(p)
		_add(JOIN, p)
	no_rooms = _label(40, 340, 640, 80, "No rooms yet. Ask your friend to make one.", 26)
	_add(JOIN, no_rooms)
	_add(JOIN, _label(40, 730, 640, 50, "Or type the room code", 30))
	code_edit = LineEdit.new()
	code_edit.position = CODE_BOX.position
	code_edit.size = CODE_BOX.size
	code_edit.placeholder_text = "CODE"
	code_edit.max_length = 4
	code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_edit.add_theme_font_size_override("font_size", 48)
	_add(JOIN, code_edit)
	_add(JOIN, _pill(JOIN_CODE_RECT, "JOIN", 44))
	_add(JOIN, _pill(BACK_RECT, "BACK", 40))

	info = _label(40, 1210, 640, 50, "", 26)
	layer.add_child(info)

	Net.roster_changed.connect(_on_roster)
	Net.match_started.connect(_on_match)
	Net.failed.connect(_on_failed)


func is_open() -> bool:
	return open_now


func open() -> void:
	open_now = true
	layer.visible = true
	info.text = ""
	_show(MENU)


func close() -> void:
	stage = MENU
	open_now = false
	layer.visible = false
	if Net.peer != null:
		Net.close_room()


func _input(e: InputEvent) -> void:
	if not open_now:
		return
	if not (e is InputEventScreenTouch and e.pressed):
		return
	var p: Vector2 = e.position
	match stage:
		MENU:
			if _hit(HOST_RECT, p):
				_go_host()
			elif _hit(JOIN_RECT, p):
				_go_join()
			elif _hit(BACK_RECT, p):
				close()
		HOST:
			if _hit(START_RECT, p) and Net.is_host:
				_start()
			elif _hit(LEAVE_RECT, p):
				_leave()
		JOIN:
			for i in rooms_shown.size():
				if _hit(_row_rect(i), p):
					_join(str(rooms_shown[i]["code"]))
					return
			if _hit(JOIN_CODE_RECT, p):
				_join(code_edit.text)
			elif _hit(BACK_RECT, p):
				_leave()


func _process(delta: float) -> void:
	if not open_now or stage != JOIN:
		return
	list_timer -= delta
	if list_timer <= 0.0:
		list_timer = 0.5
		_refresh_rows()


func _go_host() -> void:
	var c := Net.host_room(PLAYER_NAME)
	if c == "":
		return
	code_label.text = c
	_show(HOST)
	_on_roster(Net.roster)


func _go_join() -> void:
	code_edit.text = ""
	info.text = "Looking for rooms..."
	_show(JOIN)
	Net.start_listening()


func _join(c: String) -> void:
	var cc := c.strip_edges().to_upper()
	if cc.length() != 4:
		info.text = "Type the 4-letter code, or tap a room."
		return
	wanted_code = cc
	info.text = "Joining " + cc + "..."
	Net.join_by_code(cc, PLAYER_NAME)


func _start() -> void:
	if Net.roster.size() < 2:
		info.text = "Waiting for a friend to join."
		return
	Net.start_match()


func _leave() -> void:
	_show(MENU)
	Net.close_room()
	info.text = ""


func _on_roster(r: Dictionary) -> void:
	if stage == JOIN and not r.is_empty() and not Net.is_host:
		code_label.text = wanted_code
		_show(HOST)
		info.text = ""
	if stage == HOST:
		var ids := r.keys()
		ids.sort()
		var lines := PackedStringArray()
		for id in ids:
			lines.append(str(r[id]) + ("   (host)" if id == 1 else ""))
		players_label.text = "Players  %d / %d\n\n%s" % [r.size(), MAX_PLAYERS, "\n".join(lines)]


func _on_match() -> void:
	stage = MENU
	open_now = false
	layer.visible = false
	race_requested.emit()


func _on_failed(reason: String) -> void:
	info.text = reason
	if stage == HOST:
		_show(MENU)


func _refresh_rows() -> void:
	rooms_shown = Net.open_rooms()
	for i in MAX_ROWS:
		var p: Panel = row_pills[i]
		var show_it := stage == JOIN and i < rooms_shown.size()
		p.visible = show_it
		if show_it:
			var r: Dictionary = rooms_shown[i]
			(p.get_child(0) as Label).text = "%s    %s    %d/%d" % [r["code"], r["name"], r["count"], MAX_PLAYERS]
	no_rooms.visible = stage == JOIN and rooms_shown.is_empty()


func _show(st: int) -> void:
	stage = st
	for k in stage_nodes.keys():
		for n in stage_nodes[k]:
			n.visible = (k == st)
	if st == HOST:
		start_pill.visible = Net.is_host
	if st == JOIN:
		_refresh_rows()


func _row_rect(i: int) -> Rect2:
	return Rect2(ROW_X, ROW_Y + i * ROW_STEP, 600, 86)


func _hit(r: Rect2, p: Vector2) -> bool:
	return r.grow(20.0).has_point(p)


func _add(st: int, n: Node) -> void:
	layer.add_child(n)
	stage_nodes[st].append(n)


func _label(x: float, y: float, w: float, h: float, s: String, fs: int) -> Label:
	var l := Label.new()
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Color("f4f1e8"))
	return l


func _pill(r: Rect2, s: String, fs: int) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ff9f1c")
	sb.set_corner_radius_all(28)
	p.add_theme_stylebox_override("panel", sb)
	var l := _label(0, 0, r.size.x, r.size.y, s, fs)
	l.add_theme_color_override("font_color", Color("1d2233"))
	p.add_child(l)
	return p
