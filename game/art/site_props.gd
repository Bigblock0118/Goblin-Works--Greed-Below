class_name SiteProps
## Scanned props for camps, work sites and ruins: barrels, crates, buckets and hand lanterns.
## Each piece stands with its feet at its origin. Sources are in art/site/SOURCES.txt.

const FILE := "res://art/site/%s.glb"

## Per piece: how much to scale it, to sit with the game's own barrels and crates.
const SCALE := {
	"barrel": Vector3(0.85, 0.85, 0.85), "barrel_2": Vector3(0.85, 0.85, 0.85),
	"crate": Vector3(1.1, 1.1, 0.6), "bucket": Vector3.ONE, "lantern": Vector3.ONE,
}

## Per cluster: [piece, where, yaw in degrees, lying on its side].
const CLUSTERS := {
	"stores": [["barrel", Vector3(-0.35, 0, -0.2), 15.0, false], ["barrel_2", Vector3(0.35, 0, -0.3), 100.0, false],
			["crate", Vector3(0.05, 0, 0.45), 80.0, false]],
	"abandoned_camp": [["crate", Vector3(-0.5, 0, 0.1), 25.0, false], ["barrel_2", Vector3(0.6, 0, -0.35), 0.0, false],
			["bucket", Vector3(0.25, 0, 0.55), 40.0, false], ["lantern", Vector3(-0.5, 0.52, 0.1), 60.0, false]],
	"spilled_barrels": [["barrel", Vector3(-0.5, 0, -0.1), 0.0, false], ["barrel_2", Vector3(0.45, 0, 0.3), 30.0, true],
			["bucket", Vector3(0.1, 0, -0.65), 120.0, false]],
}


## One piece with its collision, not lit and silent.
static func piece(piece_name: String) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "SiteProp"
	body.set_meta("tag", "prop")
	var look := model(piece_name)
	body.add_child(look)
	var box := bounds(look)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = box.size
	shape.position = box.get_center()
	body.add_child(shape)
	return body


## The look alone, for a body that already has its own collision.
static func model(piece_name: String) -> Node3D:
	var look: Node3D = (load(FILE % piece_name) as PackedScene).instantiate()
	look.scale = SCALE[piece_name]
	for mesh: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		Undergrowth.softly(mesh, 90.0, 6.0)
	return look


## A small group standing on flat ground. The seed turns the whole group.
static func cluster(cluster_name: String, turn_seed: int) -> Node3D:
	var group := Node3D.new()
	group.name = "SiteCluster"
	var rng := RandomNumberGenerator.new()
	rng.seed = turn_seed
	group.rotation.y = rng.randf() * TAU
	for entry: Array in CLUSTERS[cluster_name]:
		var node := piece(entry[0])
		node.position = entry[1]
		node.rotation_degrees.y = entry[2]
		if entry[3]:
			# On its side, resting on its widest hoop.
			node.rotation_degrees.x = 90.0
			node.position.y = 0.31
		group.add_child(node)
	return group


static func bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var at: Node = mesh
		while at != root:
			xf = (at as Node3D).transform * xf
			at = at.get_parent()
		var box: AABB = Transform3D(root.transform.basis, Vector3.ZERO) * (xf * mesh.get_aabb())
		out = box if first else out.merge(box)
		first = false
	return out
