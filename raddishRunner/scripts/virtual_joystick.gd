class_name VirtualJoystick
extends Control
## A floating virtual joystick: press anywhere in this zone and drag to steer.
## Uses _input() with per-finger touch IDs so it works simultaneously with the
## jump button (true multitouch).

var direction := Vector2.ZERO  # x: right, y: screen-down (so -y is forward)
var _base := Vector2.ZERO
var _touch_id := -1
var _radius := 95.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base = _default_base()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _touch_id == -1:
		_base = _default_base()
		queue_redraw()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		reset()


func reset() -> void:
	if _touch_id != -1 or direction != Vector2.ZERO:
		_touch_id = -1
		direction = Vector2.ZERO
		_base = _default_base()
		_push()
		queue_redraw()


func _default_base() -> Vector2:
	if size.y > 0:
		return Vector2(140, size.y - 150)
	return Vector2(140, 150)


func _draw() -> void:
	var b := _base
	draw_circle(b, _radius + 12, Color(1, 1, 1, 0.10))
	draw_circle(b, _radius + 4, Color(1, 1, 1, 0.16))
	var knob := b + direction * _radius
	draw_circle(knob, 42, Color(1, 1, 1, 0.35))
	draw_circle(knob, 34, Color(1, 1, 1, 0.55))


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
			if Rect2(Vector2.ZERO, size).has_point(local_pos):
				_touch_id = t.index
				_base = _clamp_base(local_pos)
				_update_from(local_pos)
		elif t.index == _touch_id:
			_touch_id = -1
			direction = Vector2.ZERO
			_base = _default_base()
			_push()
			queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_id:
			var local_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * d.position
			_update_from(local_pos)


func _clamp_base(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 40, maxf(40, size.x - 40)), clampf(p.y, 40, maxf(40, size.y - 40)))


func _update_from(p: Vector2) -> void:
	var v := (p - _base) / _radius
	if v.length() > 1.0:
		v = v.normalized()
	# Small dead zone so a resting thumb doesn't drift.
	direction = v if v.length() > 0.12 else Vector2.ZERO
	_push()
	queue_redraw()


func _push() -> void:
	var tree := get_tree()
	if tree:
		tree.call_group("player", "set_touch_input", direction)
