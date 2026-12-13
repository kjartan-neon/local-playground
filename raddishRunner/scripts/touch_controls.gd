class_name TouchControls
extends CanvasLayer
## Mobile touch controls: a floating virtual joystick on the left and a big
## round JUMP button on the right. Both track independent touch pointer IDs
## via _input(), so steering and jumping work reliably at the same time.

var joystick: VirtualJoystick
var jump_button: Control


class RoundJumpButton extends Control:
	signal pressed_down
	signal released_up

	var _touch_id := -1
	var _pressed := false
	var _label: Label

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label = Label.new()
		_label.text = "JUMP"
		_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.add_theme_font_size_override("font_size", 36)
		_label.add_theme_color_override("font_color", Color.WHITE)
		_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
		_label.add_theme_constant_override("outline_size", 6)
		add_child(_label)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
			reset()

	func reset() -> void:
		if _touch_id != -1 or _pressed:
			_touch_id = -1
			_pressed = false
			queue_redraw()
			released_up.emit()

	func _draw() -> void:
		var center := size * 0.5
		var base_r := minf(size.x, size.y) * 0.5 - 6.0
		var r := base_r - (5.0 if _pressed else 0.0)
		var halo_col := Color(1.0, 0.95, 0.75, 0.28) if _pressed else Color(1, 1, 1, 0.12)
		var fill_col := Color(1.0, 0.90, 0.55, 0.45) if _pressed else Color(1, 1, 1, 0.22)
		var rim_col := Color(1, 1, 1, 0.95) if _pressed else Color(1, 1, 1, 0.65)
		draw_circle(center, r + 6.0, halo_col)
		draw_circle(center, r, fill_col)
		draw_arc(center, r, 0.0, TAU, 64, rim_col, 3.5, true)

	func _is_active() -> bool:
		if not is_visible_in_tree() or get_tree().paused:
			return false
		var cl := get_parent() as CanvasLayer
		return cl == null or cl.visible

	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var t := event as InputEventScreenTouch
			if t.pressed:
				if _touch_id != -1 or not _is_active():
					return
				var local_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * t.position
				var hit_r := minf(size.x, size.y) * 0.5 + 16.0
				if local_pos.distance_to(size * 0.5) <= hit_r:
					_touch_id = t.index
					_pressed = true
					queue_redraw()
					pressed_down.emit()
			elif t.index == _touch_id:
				_touch_id = -1
				_pressed = false
				queue_redraw()
				released_up.emit()


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	visibility_changed.connect(_on_visibility_changed)
	_build()


func _on_visibility_changed() -> void:
	if not visible:
		if joystick:
			joystick.reset()
		if jump_button:
			jump_button.reset()


func _build() -> void:
	# Joystick zone: the whole left side of the screen, top to bottom — press
	# anywhere with a thumb and drag to steer.
	joystick = VirtualJoystick.new()
	joystick.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	joystick.offset_left = 0
	joystick.offset_top = 0
	joystick.offset_right = 520
	joystick.offset_bottom = 0
	add_child(joystick)

	# Round jump button: bottom-right corner, big enough for a thumb even on phones.
	var jb := RoundJumpButton.new()
	jb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jb.offset_left = -260
	jb.offset_right = -40
	jb.offset_top = -260
	jb.offset_bottom = -40
	jb.pressed_down.connect(_on_jump)
	jb.released_up.connect(_on_jump_up)
	jump_button = jb
	add_child(jump_button)


func _on_jump() -> void:
	var tree := get_tree()
	if tree:
		tree.call_group("player", "request_jump")
		tree.call_group("player", "set_glide", true)


func _on_jump_up() -> void:
	var tree := get_tree()
	if tree:
		tree.call_group("player", "set_glide", false)
