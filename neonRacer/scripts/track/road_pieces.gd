extends RefCounted
# Standard road pieces: the building blocks every track is made of.
#   const RoadPieces = preload("res://scripts/track/road_pieces.gd")
#
# A level's track is a list of piece entries, laid end to end from the start:
#   {"piece": "sharp_left"}
#   {"piece": "straight", "length": 120}        <- any field can be overridden
#
# Every piece has:
#   length  world units along the road (1 unit ~ 1 m; the road is 24 wide)
#   turn    degrees, + = right, - = left, spread evenly over the piece
#   rise    height change; eased in and out so crests and dips are smooth
# Pieces can combine turn and rise (e.g. a climbing curve via overrides).
# Turns: keep radius = length / radians(turn) above ~30 so the 24-wide road
# doesn't fold over itself on the inside of the bend.

const PIECES := {
	"straight":     {"length": 60.0, "turn": 0.0, "rise": 0.0},
	"light_left":   {"length": 70.0, "turn": -35.0, "rise": 0.0},
	"light_right":  {"length": 70.0, "turn": 35.0, "rise": 0.0},
	"sharp_left":   {"length": 55.0, "turn": -90.0, "rise": 0.0},
	"sharp_right":  {"length": 55.0, "turn": 90.0, "rise": 0.0},
	"hill_up":      {"length": 60.0, "turn": 0.0, "rise": 5.0},
	"hill_down":    {"length": 60.0, "turn": 0.0, "rise": -5.0},
}

# Short labels for a future track editor palette
const LABELS := {
	"straight": "Straight",
	"light_left": "Light turn left",
	"light_right": "Light turn right",
	"sharp_left": "Sharp turn left",
	"sharp_right": "Sharp turn right",
	"hill_up": "Hill up",
	"hill_down": "Hill down",
}


static func names() -> Array:
	return PIECES.keys()


static func resolve(entry: Dictionary) -> Dictionary:
	# Piece defaults merged with the entry's overrides. Unknown pieces fall back
	# to a straight (with a warning) so a typo never breaks the whole level.
	var name: String = entry.get("piece", "straight")
	if not PIECES.has(name):
		push_warning("Unknown road piece '%s', using a straight" % name)
		name = "straight"
	var piece: Dictionary = PIECES[name].duplicate()
	for key in ["length", "turn", "rise"]:
		if entry.has(key):
			piece[key] = float(entry[key])
	piece["piece"] = name
	return piece
