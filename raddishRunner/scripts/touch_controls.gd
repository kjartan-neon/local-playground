class_name TouchControls
extends CanvasLayer
## Mobile touch controls: a floating virtual joystick on the left and a big
## JUMP button on the right. Shown only on touch devices (and revealed on the
## first tap if the device doesn't report a touchscreen).

var jump_button: Button


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	# Joystick zone: the whole left side of the screen, top to bottom — press
	# anywhere with a thumb and drag to steer. Works while the JUMP button is
	# held with the other thumb, so moving and hopping happen at the same time.
	var zone := VirtualJoystick.new()
	zone.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	zone.offset_left = 0
	zone.offset_top = 0
	zone.offset_right = 520
	zone.offset_bottom = 0
	add_child(zone)

	# Jump button: bottom-right corner, big enough for a thumb even on phones.
	jump_button = Button.new()
	jump_button.text = "JUMP"
	jump_button.add_theme_font_size_override("font_size", 34)
	jump_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump_button.offset_left = -260
	jump_button.offset_right = -40
	jump_button.offset_top = -260
	jump_button.offset_bottom = -40
	jump_button.button_down.connect(_on_jump)
	jump_button.button_up.connect(_on_jump_up)
	add_child(jump_button)


func _on_jump() -> void:
	get_tree().call_group("player", "request_jump")
	get_tree().call_group("player", "set_glide", true)


func _on_jump_up() -> void:
	get_tree().call_group("player", "set_glide", false)