class_name VirtualJoystick
extends Control
## A floating virtual joystick: press anywhere in this zone and drag to steer.
## The direction is pushed straight to the player (camera-relative).

var direction := Vector2.ZERO  # x: right, y: screen-down (so -y is forward)
var _base := Vector2.ZERO
var _touch_id := -1
var _radius := 95.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_base = _default_base()


func _default_base() -> Vector2:
	if size.y > 0:
		return Vector2(120, size.y - 130)
	return Vector2(120, 150)


func _draw() -> void:
	var b := _base
	draw_circle(b, _radius + 12, Color(1, 1, 1, 0.10))
	draw_circle(b, _radius + 4, Color(1, 1, 1, 0.16))
	var knob := b + direction * _radius
	draw_circle(knob, 42, Color(1, 1, 1, 0.35))
	draw_circle(knob, 34, Color(1, 1, 1, 0.55))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _touch_id == -1:
			_touch_id = t.index
			_base = _clamp_base(t.position)
			_update_from(t.position)
		elif not t.pressed and t.index == _touch_id:
			_touch_id = -1
			direction = Vector2.ZERO
			_push()
			queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_id:
			_update_from(d.position)


func _clamp_base(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 40, size.x - 40), clampf(p.y, 40, size.y - 40))


func _update_from(p: Vector2) -> void:
	var v := (p - _base) / _radius
	if v.length() > 1.0:
		v = v.normalized()
	# Small dead zone so a resting thumb doesn't drift.
	direction = v if v.length() > 0.12 else Vector2.ZERO
	_push()
	queue_redraw()


func _push() -> void:
	get_tree().call_group("player", "set_touch_input", direction)