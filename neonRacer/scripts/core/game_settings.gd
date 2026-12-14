extends RefCounted
# Shared game settings and input setup, used by the start screen and the level:
#   const GameSettings = preload("res://scripts/core/game_settings.gd")
# Static vars (not an autoload) so it also works from the command-line
# screenshot tool, and the value survives scene changes.

# Mobile mode: on-screen touch controls instead of keyboard hints. Defaults to
# on for phone/tablet builds (e.g. Android) and can be toggled on the start
# screen. (DisplayServer.is_touchscreen_available() isn't used: it also reports
# true on desktop because the project emulates touch from the mouse.)
static var mobile_mode: bool = OS.has_feature("mobile")

# Level picked on the level select screen; the race scene consumes it once.
static var selected_level: String = ""

# Every gameplay input is a named action, so the keyboard and the touch
# controls drive the exact same code paths.
const ACTIONS := {
	"accelerate": [KEY_W, KEY_UP],
	"brake": [KEY_S, KEY_DOWN],
	"steer_left": [KEY_A, KEY_LEFT],
	"steer_right": [KEY_D, KEY_RIGHT],
	"drift": [KEY_SPACE, KEY_SHIFT],
	"nitro": [KEY_E, KEY_ENTER],
	"menu": [KEY_ESCAPE],
}


static func ensure_input_actions() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
