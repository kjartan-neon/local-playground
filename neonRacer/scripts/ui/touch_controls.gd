extends Control
# On-screen multitouch controls for mobile mode. Each finger is tracked by its
# touch index, so one thumb can steer while the other holds GAS or fires NITRO,
# and sliding a finger from one button to another switches between them (handy
# for rocking between steer left/right). Buttons press the same input actions as
# the keyboard (see core/game_settings.gd), so the level code doesn't care which is used.
# On desktop, mouse clicks are turned into touches (project setting
# emulate_touch_from_mouse) so the overlay can be tried without a phone.

# corner: which screen corner the button hangs off (0..1 per axis)
# pos / r: offset from that corner and radius, in units of the screen's short side
const BUTTONS := [
	{"action": "steer_left", "label": "", "corner": Vector2(0, 1), "pos": Vector2(0.17, -0.2), "r": 0.13},
	{"action": "steer_right", "label": "", "corner": Vector2(0, 1), "pos": Vector2(0.46, -0.2), "r": 0.13},
	{"action": "accelerate", "label": "GAS", "corner": Vector2(1, 1), "pos": Vector2(-0.17, -0.22), "r": 0.14},
	{"action": "brake", "label": "BRAKE", "corner": Vector2(1, 1), "pos": Vector2(-0.45, -0.13), "r": 0.09},
	{"action": "drift", "label": "DRIFT", "corner": Vector2(1, 1), "pos": Vector2(-0.44, -0.37), "r": 0.09},
	{"action": "nitro", "label": "NITRO", "corner": Vector2(1, 1), "pos": Vector2(-0.17, -0.52), "r": 0.1},
	{"action": "menu", "label": "", "corner": Vector2(1, 0), "pos": Vector2(-0.07, 0.08), "r": 0.05},
]
const COLORS := {
	"steer_left": Color(0.0, 0.9, 1.0),
	"steer_right": Color(0.0, 0.9, 1.0),
	"accelerate": Color(0.25, 1.0, 0.45),
	"brake": Color(1.0, 0.2, 0.3),
	"drift": Color(0.7, 0.3, 1.0),
	"nitro": Color(1.0, 0.75, 0.1),
	"menu": Color(0.85, 0.9, 1.0),
}

var badges := {}   # action -> small text drawn on the button (e.g. nitro charges)
var _fingers := {}  # touch index -> action held by that finger


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_badge(action: String, text: String) -> void:
	if badges.get(action, "") != text:
		badges[action] = text
		queue_redraw()


func _unit() -> float:
	return minf(size.x, size.y)


func _center(b: Dictionary) -> Vector2:
	var corner: Vector2 = b["corner"]
	var pos: Vector2 = b["pos"]
	return corner * size + pos * _unit()


func _hit(pos: Vector2) -> String:
	# Slightly generous hit circles so thumbs don't have to be precise
	for b in BUTTONS:
		if pos.distance_to(_center(b)) < float(b["r"]) * _unit() * 1.2:
			return b["action"]
	return ""


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos: Vector2 = make_input_local(event).position
		_set_finger(event.index, _hit(pos) if event.pressed else "")
	elif event is InputEventScreenDrag:
		var pos: Vector2 = make_input_local(event).position
		_set_finger(event.index, _hit(pos))


func _set_finger(index: int, action: String) -> void:
	var old: String = _fingers.get(index, "")
	if old == action:
		return
	if action == "":
		_fingers.erase(index)
	else:
		_fingers[index] = action
	# Only release an action once no finger is holding it any more
	if old != "" and not _fingers.values().has(old):
		Input.action_release(old)
	if action != "" and _fingers.values().count(action) == 1:
		Input.action_press(action)
	queue_redraw()


func _exit_tree() -> void:
	for action in _fingers.values():
		Input.action_release(action)
	_fingers.clear()


func _draw() -> void:
	var u := _unit()
	if u < 10.0:
		return  # not laid out yet
	var font := get_theme_default_font()
	var held: Array = _fingers.values()
	for b in BUTTONS:
		var action: String = b["action"]
		var c := _center(b)
		var r: float = float(b["r"]) * u
		var col: Color = COLORS[action]
		var down := held.has(action)
		draw_circle(c, r, Color(col, 0.35 if down else 0.12))
		draw_arc(c, r, 0.0, TAU, 48, Color(col, 1.0 if down else 0.7), maxf(2.0, u * 0.006), true)
		match action:
			"steer_left", "steer_right":
				var d := -1.0 if action == "steer_left" else 1.0
				var s := r * 0.42
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(d * s, 0.0), c + Vector2(-d * s * 0.6, -s), c + Vector2(-d * s * 0.6, s)]),
					Color(col, 0.9))
			"menu":
				var h := r * 0.45
				draw_rect(Rect2(c + Vector2(-h * 0.6, -h), Vector2(h * 0.4, h * 2.0)), Color(col, 0.9))
				draw_rect(Rect2(c + Vector2(h * 0.2, -h), Vector2(h * 0.4, h * 2.0)), Color(col, 0.9))
			_:
				var fs := int(r * 0.34)
				draw_string(font, c + Vector2(-r, fs * 0.35), b["label"],
						HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(col, 0.95))
		var badge: String = badges.get(action, "")
		if badge != "":
			var bs := int(r * 0.3)
			draw_string(font, c + Vector2(-r, r * 0.62), badge,
					HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, bs, Color(col, 0.95))
