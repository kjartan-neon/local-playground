class_name DecoAnim
extends Node3D
## Gentle idle animation for living decorations (butterflies, fireflies,
## birds, swaying grass, drifting petals). Purely visual — no physics, never
## blocks anything; it just makes the islands feel alive. The drift is anchored
## to the node's LOCAL position, so a decoration parented to a drifting island
## rides along with it, while one parented to the world (birds, or the
## handcrafted levels) simply hovers in place.

var kind := "butterfly"
var anchor := Vector3.ZERO
var phase := 0.0
var radius := 1.2
var _t := 0.0
var _wing_l: Node3D
var _wing_r: Node3D


func _ready() -> void:
	phase = randf() * TAU
	anchor = position
	_wing_l = get_node_or_null("WingL")
	_wing_r = get_node_or_null("WingR")


func _process(delta: float) -> void:
	_t += delta
	match kind:
		"butterfly":
			var t := _t * 1.2 + phase
			position = anchor + Vector3(
				sin(t) * radius,
				0.35 + sin(t * 2.3) * 0.3,
				cos(t * 0.8) * radius)
			rotation.y = atan2(cos(t) * radius, -sin(t * 0.8) * radius * 0.8) + PI
			if _wing_l:
				_wing_l.rotation.z = 0.4 + abs(sin(_t * 12.0 + phase)) * 0.9
			if _wing_r:
				_wing_r.rotation.z = -0.4 - abs(sin(_t * 12.0 + phase)) * 0.9
		"sway":
			rotation.z = sin(_t * 1.8 + phase) * 0.12
			rotation.x = sin(_t * 1.3 + phase * 1.7) * 0.05
		"firefly":
			var t := _t * 0.7 + phase
			position = anchor + Vector3(
				sin(t) * radius,
				sin(t * 1.7) * 0.4,
				cos(t * 0.9) * radius)
			var glow := 0.75 + sin(_t * 3.0 + phase) * 0.25
			scale = Vector3.ONE * glow
		"bird":
			var t := _t * 0.45 + phase
			position = anchor + Vector3(sin(t) * radius, sin(t * 3.0) * 0.5, cos(t) * radius)
			rotation.y = -t + PI / 2
			if _wing_l:
				_wing_l.rotation.z = sin(_t * 6.0 + phase) * 0.5
			if _wing_r:
				_wing_r.rotation.z = -sin(_t * 6.0 + phase) * 0.5
		"petal":
			var fall := fmod(_t * 0.55 + phase, 5.0)
			position = anchor + Vector3(
				sin(_t * 1.1 + phase) * 0.8,
				2.5 - fall,
				cos(_t * 0.9 + phase * 1.3) * 0.8)
			rotation.y = _t * 2.0
			rotation.z = sin(_t * 3.0) * 0.6