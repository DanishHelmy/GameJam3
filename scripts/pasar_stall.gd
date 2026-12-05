extends Node3D
## One pasar malam stall, built tall like a Subway Surfers train carriage.
## The roof is walkable at TOP. You can only reach it from a ramp (RAMP, built by
## main.gd in front of a train) or by jumping with the boots power-up.
## main.gd reads the metas below for its own height/collision checks.

const Characters = preload("res://scripts/characters.gd")

const TOP := 2.6
const HALF_LEN := 2.4
const HALF_W := 1.3

@onready var stall_mesh: MeshInstance3D = $StallMesh
@onready var roof_collectibles: Node3D = $RoofCollectibles

var awning: Color = Color(0.85, 0.3, 0.45)


func _ready() -> void:
	set_meta("kind", "stall")
	set_meta("depth", HALF_LEN)
	var palette := [Color(0.85, 0.3, 0.45), Color(0.25, 0.6, 0.55), Color(0.9, 0.65, 0.2), Color(0.35, 0.45, 0.8)]
	awning = palette[randi() % palette.size()]
	var wood := Color(0.5, 0.33, 0.18)
	var dark := Color(0.36, 0.23, 0.12)

	# solid body: the whole carriage is a block you cannot run through
	stall_mesh.mesh = Characters.box(HALF_W * 2.0, TOP - 0.15, HALF_LEN * 2.0)
	stall_mesh.material_override = Characters.mat(wood)
	stall_mesh.position = Vector3(0, (TOP - 0.15) * 0.5, 0)

	# vertical plank lines and a shuttered serving hatch on both long sides
	for side in [-1.0, 1.0]:
		var x: float = side * (HALF_W + 0.01)
		for i in 9:
			Characters.mk(Characters.box(0.04, TOP - 0.3, 0.05), dark, self,
				Vector3(x, (TOP - 0.15) * 0.5, -HALF_LEN + 0.3 + i * (HALF_LEN * 2.0 - 0.6) / 8.0))
		var hatch := Characters.mk(Characters.box(0.05, 0.9, HALF_LEN * 1.2), Color(0.18, 0.12, 0.08), self,
			Vector3(x, 1.25, 0.0))
		hatch.name = "Hatch"
		# striped awning over the hatch
		for i in 6:
			var c := awning if i % 2 == 0 else Color(0.98, 0.95, 0.88)
			Characters.mk(Characters.box(0.5, 0.05, (HALF_LEN * 1.4) / 6.0), c, self,
				Vector3(x + side * 0.22, 1.9, -HALF_LEN * 0.7 + (i + 0.5) * (HALF_LEN * 1.4) / 6.0),
				Vector3(0, 0, -side * 18.0))
	# glowing lanterns on the front corners
	for sx in [-1.0, 1.0]:
		var lantern := Characters.mk(Characters.box(0.24, 0.32, 0.24), Color(0.95, 0.4, 0.2), self,
			Vector3(sx * (HALF_W - 0.05), 2.1, HALF_LEN + 0.02))
		lantern.material_override = Characters.mat(Color(0.95, 0.4, 0.2), true)

	# flat tabletop roof: planks with a striped cloth runner
	Characters.mk(Characters.box(HALF_W * 2.0 + 0.15, 0.16, HALF_LEN * 2.0 + 0.1), Color(0.62, 0.44, 0.24), self,
		Vector3(0, TOP - 0.08, 0))
	var n := 8
	for i in n:
		var c2 := awning if i % 2 == 0 else Color(0.98, 0.95, 0.88)
		Characters.mk(Characters.box(HALF_W * 2.0 + 0.18, 0.03, (HALF_LEN * 2.0) / n), c2, self,
			Vector3(0, TOP + 0.005, -HALF_LEN + (i + 0.5) * (HALF_LEN * 2.0) / n))
	# (roof fruit is spawned as real pickups by main.gd so it can be collected)
