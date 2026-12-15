extends Control
# On-screen multitouch controls for mobile mode. Each finger is tracked by its
# touch index, so one thumb steers while the other holds GAS or fires NITRO.
# Steering is a neon slider bar (bottom left): put a thumb on it and slide; how
# far from the centre sets how hard the car turns. The finger keeps steering
# even if it drifts off the bar, until it lifts. Sliding a finger from one
# button to another switches between them. Everything presses the same input
# actions as the keyboard (see core/game_settings.gd; steering with an analog
# strength), so the level code doesn't care which is used.
# On desktop, mouse clicks are turned into touches (project setting
# emulate_touch_from_mouse) so the overlay can be tried without a phone.

# corner: which screen corner the button hangs off (0..1 per axis)
# pos / r: offset from that corner and radius, in units of the screen's short side
const BUTTONS := [
	{"action": "accelerate", "label": "GAS", "corner": Vector2(1, 1), "pos": Vector2(-0.17, -0.22), "r": 0.14},
	{"action": "brake", "label": "BRAKE", "corner": Vector2(1, 1), "pos": Vector2(-0.45, -0.13), "r": 0.09},
	{"action": "drift", "label": "DRIFT", "corner": Vector2(1, 1), "pos": Vector2(-0.44, -0.37), "r": 0.09},
	{"action": "nitro", "label": "NITRO", "corner": Vector2(1, 1), "pos": Vector2(-0.17, -0.52), "r": 0.1},
	{"action": "menu", "label": "", "corner": Vector2(1, 0), "pos": Vector2(-0.07, 0.08), "r": 0.05},
]
# Steering bar: centre offset from the bottom-left corner, half width and
# height, in short-side units. DEADZONE is the fraction of the half width
# around the centre that counts as straight.
const STEER_BAR := {"pos": Vector2(0.38, -0.19), "half_w": 0.31, "h": 0.1}
const STEER_DEADZONE := 0.08
const STEER_FINGER := "steer"
const STEER_COLOR := Color(0.0, 0.9, 1.0)
const COLORS := {
	"accelerate": Color(0.25, 1.0, 0.45),
	"brake": Color(1.0, 0.2, 0.3),
	"drift": Color(0.7, 0.3, 1.0),
	"nitro": Color(1.0, 0.75, 0.1),
	"menu": Color(0.85, 0.9, 1.0),
}

var badges := {}   # action -> small text drawn on the button (e.g. nitro charges)
var _fingers := {}  # touch index -> action held by that finger ("steer" = the bar)
var _steer := 0.0   # current bar value, -1..1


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


func _bar_center() -> Vector2:
	return Vector2(0.0, size.y) + STEER_BAR["pos"] * _unit()


func _bar_value(pos: Vector2) -> float:
	var half := float(STEER_BAR["half_w"]) * _unit()
	var v := clampf((pos.x - _bar_center().x) / half, -1.0, 1.0)
	if absf(v) < STEER_DEADZONE:
		return 0.0
	return signf(v) * (absf(v) - STEER_DEADZONE) / (1.0 - STEER_DEADZONE)


func _on_bar(pos: Vector2) -> bool:
	# Generous hit area: a bit wider and much taller than the drawn bar
	var d := (pos - _bar_center()).abs()
	var u := _unit()
	return d.x < (float(STEER_BAR["half_w"]) + 0.05) * u and d.y < float(STEER_BAR["h"]) * u * 1.4


func _hit(pos: Vector2) -> String:
	# Slightly generous hit circles so thumbs don't have to be precise
	if _on_bar(pos):
		return STEER_FINGER
	for b in BUTTONS:
		if pos.distance_to(_center(b)) < float(b["r"]) * _unit() * 1.2:
			return b["action"]
	return ""


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos: Vector2 = make_input_local(event).position
		_set_finger(event.index, _hit(pos) if event.pressed else "")
		if event.pressed and _fingers.get(event.index, "") == STEER_FINGER:
			_set_steer(_bar_value(pos))
	elif event is InputEventScreenDrag:
		var pos: Vector2 = make_input_local(event).position
		if _fingers.get(event.index, "") == STEER_FINGER:
			_set_steer(_bar_value(pos))  # a steering thumb stays on the bar
		else:
			_set_finger(event.index, _hit(pos))


func _set_finger(index: int, action: String) -> void:
	var old: String = _fingers.get(index, "")
	if old == action:
		return
	if action == "":
		_fingers.erase(index)
	else:
		_fingers[index] = action
	if old == STEER_FINGER:
		_set_steer(0.0)  # thumb lifted: wheel back to centre
		old = ""
	if action == STEER_FINGER:
		action = ""
	# Only release an action once no finger is holding it any more
	if old != "" and not _fingers.values().has(old):
		Input.action_release(old)
	if action != "" and _fingers.values().count(action) == 1:
		Input.action_press(action)
	queue_redraw()


func _set_steer(value: float) -> void:
	_steer = value
	# Analog strength on the same actions the keys use
	if value > 0.0:
		Input.action_release("steer_left")
		Input.action_press("steer_right", value)
	elif value < 0.0:
		Input.action_release("steer_right")
		Input.action_press("steer_left", -value)
	else:
		Input.action_release("steer_left")
		Input.action_release("steer_right")
	queue_redraw()


func _exit_tree() -> void:
	for action in _fingers.values():
		if action != STEER_FINGER:
			Input.action_release(action)
	_fingers.clear()
	_set_steer(0.0)


func _draw_steer_bar(u: float) -> void:
	var c := _bar_center()
	var half := float(STEER_BAR["half_w"]) * u
	var h := float(STEER_BAR["h"]) * u
	var held := _fingers.values().has(STEER_FINGER)
	var line := maxf(2.0, u * 0.006)
	var rect := Rect2(c - Vector2(half, h * 0.5), Vector2(half * 2.0, h))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(STEER_COLOR, 0.14 if held else 0.08)
	box.border_color = Color(STEER_COLOR, 1.0 if held else 0.7)
	box.set_border_width_all(int(line))
	box.set_corner_radius_all(int(h * 0.5))
	box.anti_aliasing = true
	draw_style_box(box, rect)
	# fill from the centre out to the thumb, brighter the harder you turn
	var knob_x := c.x + _steer * (half - h * 0.5)
	if absf(_steer) > 0.0:
		var x0 := minf(c.x, knob_x)
		draw_rect(Rect2(x0, c.y - h * 0.22, absf(knob_x - c.x), h * 0.44),
				Color(STEER_COLOR, 0.35 + 0.45 * absf(_steer)))
	# centre notch and end chevrons
	draw_line(c + Vector2(0.0, -h * 0.32), c + Vector2(0.0, h * 0.32), Color(STEER_COLOR, 0.5), line)
	for d in [-1.0, 1.0]:
		var tip := c + Vector2(d * (half - h * 0.3), 0.0)
		var a := h * 0.18
		draw_polyline(PackedVector2Array([tip + Vector2(-d * a, -a), tip, tip + Vector2(-d * a, a)]),
				Color(STEER_COLOR, 0.6), line, true)
	# knob
	var kr := h * 0.42
	draw_circle(Vector2(knob_x, c.y), kr * 1.5, Color(STEER_COLOR, 0.12 if held else 0.0))
	draw_circle(Vector2(knob_x, c.y), kr, Color(0.02, 0.02, 0.06, 0.9))
	draw_arc(Vector2(knob_x, c.y), kr, 0.0, TAU, 40, Color(STEER_COLOR, 1.0), line * 1.3, true)


func _draw() -> void:
	var u := _unit()
	if u < 10.0:
		return  # not laid out yet
	var font := get_theme_default_font()
	var held: Array = _fingers.values()
	_draw_steer_bar(u)
	for b in BUTTONS:
		var action: String = b["action"]
		var c := _center(b)
		var r: float = float(b["r"]) * u
		var col: Color = COLORS[action]
		var down := held.has(action)
		draw_circle(c, r, Color(col, 0.35 if down else 0.12))
		draw_arc(c, r, 0.0, TAU, 48, Color(col, 1.0 if down else 0.7), maxf(2.0, u * 0.006), true)
		match action:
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
