extends RefCounted
# Car body shapes for car_builder.gd. Each shape is a set of side-profile
# control points (z, y) from nose (-Z) to tail (+Z) plus a few dimensions:
#   top / belt / bottom: centre-line roof+hood, shoulder/window line, underside
#   width: half-width along the car
#   cabin_h: greenhouse height that counts as "fully raised" (for glass)
#   roof_w: roof width relative to the body; glass_slope: top slope that is glass
#   wheel_z / thruster_x: where the thruster discs go
#   head / nose_y / stripe / pillars / cross / tail: neon detail placement
# Add a new car by adding a new const here and passing it to make_car().

# Player: Chevy Bolt EV / VW Golf hot hatch. Tall greenhouse, short nose,
# near-vertical hatch, straight window line.
const HATCH := {
	"top": [  # centre-line top: nose, hood, steep windshield, roof, hatch
		Vector2(-2.25, 0.02), Vector2(-2.15, 0.2), Vector2(-1.9, 0.34), Vector2(-1.5, 0.42),
		Vector2(-1.12, 0.48), Vector2(-0.75, 0.84), Vector2(-0.4, 1.1), Vector2(-0.1, 1.2),
		Vector2(0.6, 1.22), Vector2(1.5, 1.17), Vector2(1.88, 1.13), Vector2(2.0, 0.95),
		Vector2(2.1, 0.65), Vector2(2.18, 0.35), Vector2(2.23, 0.0), Vector2(2.25, -0.22)],
	"belt": [  # shoulder / window line: one straight, gently rising line
		Vector2(-2.25, 0.0), Vector2(-2.15, 0.16), Vector2(-1.9, 0.3), Vector2(-1.5, 0.38),
		Vector2(-1.12, 0.43), Vector2(1.9, 0.56), Vector2(2.1, 0.5), Vector2(2.2, 0.2),
		Vector2(2.25, -0.22)],
	"bottom": [
		Vector2(-2.25, -0.2), Vector2(-2.05, -0.38), Vector2(-1.7, -0.45), Vector2(1.7, -0.45),
		Vector2(2.1, -0.38), Vector2(2.25, -0.22)],
	"width": [  # half-width
		Vector2(-2.25, 0.72), Vector2(-2.0, 0.95), Vector2(-1.6, 1.03), Vector2(-1.0, 1.06),
		Vector2(1.2, 1.06), Vector2(1.8, 1.03), Vector2(2.1, 0.97), Vector2(2.25, 0.9)],
	"z0": -2.25, "z1": 2.25,
	"cabin_h": 0.45,       # greenhouse height that counts as "fully raised"
	"roof_w": 0.7,         # roof width relative to the body
	"glass_slope": 0.35,   # top slope above which the top surface is glass
	"wheel_z": 1.38, "thruster_x": 0.85,
	"head": Vector2(-2.2, -1.8), "nose_y": -0.04, "stripe": true,
	"pillars": [0.25], "cross": [-1.1, -0.35, 1.88, 2.12],
	"tail": [Vector3(0.3, 0.4, 2.2), Vector3(0.8, 0.43, 2.18),
		Vector3(0.88, 0.62, 2.11), Vector3(0.84, 0.85, 2.04)],
}

# AI cars: Tesla Model S-style long, low fastback sedan. Smooth grille-less
# nose, long sloping rear glass running into a short trunk lip.
const SEDAN := {
	"top": [
		Vector2(-2.6, -0.05), Vector2(-2.5, 0.12), Vector2(-2.2, 0.27), Vector2(-1.6, 0.36),
		Vector2(-1.0, 0.42), Vector2(-0.55, 0.74), Vector2(-0.2, 0.94), Vector2(0.3, 1.0),
		Vector2(0.9, 0.96), Vector2(1.5, 0.8), Vector2(2.0, 0.6), Vector2(2.3, 0.52),
		Vector2(2.5, 0.4), Vector2(2.58, 0.1), Vector2(2.6, -0.2)],
	"belt": [
		Vector2(-2.6, -0.05), Vector2(-2.5, 0.1), Vector2(-2.2, 0.24), Vector2(-1.6, 0.33),
		Vector2(-1.0, 0.38), Vector2(2.1, 0.48), Vector2(2.35, 0.45), Vector2(2.5, 0.33),
		Vector2(2.58, 0.08), Vector2(2.6, -0.2)],
	"bottom": [
		Vector2(-2.6, -0.22), Vector2(-2.35, -0.4), Vector2(-2.0, -0.45), Vector2(2.0, -0.45),
		Vector2(2.4, -0.38), Vector2(2.6, -0.22)],
	"width": [
		Vector2(-2.6, 0.7), Vector2(-2.35, 0.98), Vector2(-1.8, 1.07), Vector2(-1.0, 1.1),
		Vector2(1.2, 1.1), Vector2(2.0, 1.06), Vector2(2.4, 0.98), Vector2(2.6, 0.88)],
	"z0": -2.6, "z1": 2.6,
	"cabin_h": 0.38,
	"roof_w": 0.66,
	"glass_slope": 0.22,
	"wheel_z": 1.55, "thruster_x": 0.9,
	"head": Vector2(-2.55, -2.1), "nose_y": -0.1, "stripe": false,
	"pillars": [0.2], "cross": [-0.98, -0.3, 2.05, 2.32],
	"tail": [Vector3(0.35, 0.36, 2.58), Vector3(0.85, 0.39, 2.5),
		Vector3(0.97, 0.4, 2.36)],
}
