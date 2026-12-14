extends CanvasLayer
# Race HUD: status line (time, checkpoints, position, speed, nitro), a big
# centre message (countdown, checkpoint splits, finish), the keyboard hint and,
# in mobile mode, the on-screen touch controls.

const PlayerCar = preload("res://scripts/race/player_car.gd")
const TouchControls = preload("res://scripts/ui/touch_controls.gd")

var touch: Control             # touch controls in mobile mode, else null
var _status: Label
var _hint: Label
var _centre: Label
var _flash_timer := 0.0


func setup(mobile: bool) -> void:
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 28)
	_status.add_theme_color_override("font_color", Color(0.8, 0.95, 1.0))
	_status.position = Vector2(24.0, 16.0)
	add_child(_status)

	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(0.7, 0.75, 0.9))
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 24.0
	_hint.offset_top = -40.0
	_hint.text = "W/S throttle & brake  ·  A/D steer  ·  SPACE+steer drift  ·  E nitro (grab gold stars)  ·  ESC menu"
	add_child(_hint)

	_centre = Label.new()
	_centre.add_theme_font_size_override("font_size", 44)
	_centre.add_theme_color_override("font_color", Color(0.0, 0.9, 1.0))
	_centre.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	_centre.add_theme_constant_override("outline_size", 8)
	_centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_centre)

	# Mobile mode: on-screen touch buttons replace the keyboard hint
	if mobile:
		_hint.visible = false
		touch = TouchControls.new()
		add_child(touch)


func update(delta: float, player: PlayerCar, info: Dictionary) -> void:
	# info: time, cp, cp_total, pos, cars
	var stars := "★".repeat(player.nitro_count) \
			+ "☆".repeat(PlayerCar.NITRO_MAX - player.nitro_count)
	var extra := "   NITRO %s" % stars
	if player.nitro_timer > 0.0:
		extra += "   NITRO!!"
	elif player.boost_timer > 0.0:
		extra += "   BOOST!"
	elif player.drifting:
		extra += "   DRIFT %s" % ("READY" if player.drift_charge >= PlayerCar.DRIFT_CHARGE_MIN else "...")
	_status.text = "TIME %s   CP %d/%d   POS %d/%d   %3d KM/H%s" % [
		format_time(info["time"]), info["cp"], info["cp_total"], info["pos"], info["cars"],
		int(player.speed * 5.4), extra]
	if touch:
		touch.set_badge("nitro", "x%d" % player.nitro_count)
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_centre.text = ""


func show_message(text: String, color: Color, seconds: float = 0.0) -> void:
	# Big centre text; seconds = 0 keeps it until replaced
	_centre.text = text
	_centre.add_theme_color_override("font_color", color)
	_flash_timer = seconds


func menu_hint() -> String:
	return "Tap II" if touch else "Press ESC"


static func format_time(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]
