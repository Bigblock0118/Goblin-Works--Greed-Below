class_name TutorialYard
extends Node3D
## What the canyon between the collapsed chamber and the camp is fitted out with: two stake gates that
## sink when the job before them is done, ladders so that nobody is stuck in a hole, and the flume that
## feeds the camp's first waterwheel. Positions are from the yard's middle.

const GATES := {
	"ditch": {"at": Vector3(16.25, 0, 0.12), "wide": 5.9},
	"gap": {"at": Vector3(16.85, 0, -5.95), "wide": 7.0},
}
const TALL := 2.7  # More than anyone can jump or mantle from the ground beside it.
const SINK := 3.1
const LADDERS := [Vector3(18.3, -1.25, 3.5), Vector3(14.1, -1.25, -3.42), Vector3(18.7, -1.25, -3.42)]
const LADDER := Vector3(0.75, 3.1, 0.22)
const FLUME := Vector3(20.4, 2.55, -17.4)  # The middle of the trough.

var is_open: Callable  # (gate) -> true when its job is done.
var sounds: Node
var _gates := {}  # Name -> {"body", "sunk": 0..1}


func _init(open_when: Callable) -> void:
	name = "TutorialYard"
	is_open = open_when
	for which: String in GATES:
		var gate := _gate(GATES[which].wide)
		gate.name = which.capitalize() + "Gate"
		gate.position = GATES[which].at
		add_child(gate)
		_gates[which] = {"body": gate, "sunk": 1.0 if open_when.call(which) else 0.0}
		_place(which)
	for at: Vector3 in LADDERS:
		var ladder := MeshInstance3D.new()
		ladder.mesh = Models.part("ladder", LADDER)
		ladder.position = at
		ladder.set_meta("part_size", LADDER)
		ladder.add_to_group("ladders")
		add_child(ladder)
	_flume()


func _gate(wide: float) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, TALL, 0.3)
	shape.shape = box
	shape.position.y = TALL / 2.0
	body.add_child(shape)
	var kit := Shapes.new(hash("gate") + int(wide * 10.0))
	var count := ceili(wide / 0.27)
	for i in count:
		var x := lerpf(-wide / 2.0 + 0.12, wide / 2.0 - 0.12, float(i) / (count - 1))
		var top := TALL + 0.16 * sin(i * 2.4)
		var log: Array[Vector2] = [Vector2(0, 0.115), Vector2(top - 0.34, 0.105), Vector2(top, 0.012)]
		kit.turned(Vector3(x, 0, 0), Vector3.UP, log, "oak_board", 8, 0.008)
	for y: float in [0.6, 1.85]:
		kit.bar(Vector3(-wide / 2.0, y, 0.14), Vector3(wide / 2.0, y, 0.14), 0.16, 0.1, Vector3.BACK, "oak_beam", 0.01, "oak_end")
		for side: float in [-0.3, 0.3]:
			kit.bar(Vector3(wide * side - 0.3, y, 0.2), Vector3(wide * side + 0.3, y, 0.2), 0.07, 0.02, Vector3.BACK, "iron_bar", 0.0)
	var mesh := MeshInstance3D.new()
	mesh.mesh = kit.build()
	body.add_child(mesh)
	return body


## A trough on trestles that carries the mill stream off the cliff and drops it where a wheel can use it.
func _flume() -> void:
	var kit := Shapes.new(hash("flume"))
	var near := FLUME + Vector3(0, -0.12, 1.1)
	var far := FLUME + Vector3(0, 0.3, -1.6)
	kit.bar(far, near, 1.1, 0.08, Vector3.UP, "oak_planks", 0.004, "oak_end")
	for side: float in [-0.55, 0.55]:
		kit.bar(far + Vector3(side, 0.16, 0), near + Vector3(side, 0.16, 0), 0.07, 0.36, Vector3.UP, "oak_planks", 0.006, "oak_end")
	for z: float in [0.75, -0.55]:
		for side: float in [-0.62, 0.62]:
			kit.bar(FLUME + Vector3(side * 1.3, -FLUME.y - 0.1, z), FLUME + Vector3(side, 0.2, z), 0.13, 0.13, Vector3.BACK, "oak_beam", 0.01, "oak_end")
		kit.bar(FLUME + Vector3(-0.85, -0.18, z), FLUME + Vector3(0.85, -0.18, z), 0.12, 0.12, Vector3.UP, "oak_beam", 0.01, "oak_end")
	var mesh := MeshInstance3D.new()
	mesh.mesh = kit.build()
	add_child(mesh)
	Solid.mesh(self, mesh.mesh)
	# Down the cliff into the trough, along it, over the end, and away in a shallow pool.
	# The rows are [middle, width, how white it is].
	var rows: Array = [[far + Vector3(0, 2.6, -0.3), 0.84, 0.5]]
	for i in 7:
		var gone := i / 6.0
		rows.append([(far + Vector3(0, 2.5, -0.1)).lerp(far + Vector3(0, 0.3, 0.2), gone), 0.84 + gone * 0.1, 0.92])
	rows.append_array([[far + Vector3(0, 0.22, 0.4), 1.0, 0.6], [far.lerp(near, 0.4) + Vector3(0, 0.17, 0), 1.0, 0.36], [near + Vector3(0, 0.14, -0.1), 1.0, 0.45]])
	for i in 7:
		var gone := i / 6.0
		rows.append([near + Vector3(0, 0.1 - 2.45 * gone * gone - 0.05 * gone, 0.06 + 0.34 * gone), 1.0 + gone * 0.16, lerpf(0.8, 1.0, gone)])
	add_child(Water.node(Water.strip(rows, 6), Water.look()))
	_pool(Vector3(20.4, 0.05, -16.3))


## A round, uneven pool with stones about its rim.
func _pool(middle: Vector3) -> void:
	const AROUND := 28
	var rim: Array[Vector3] = []
	for i in AROUND:
		var turn := TAU * i / AROUND
		var wide := 1.45 + 0.14 * sin(turn * 3.0 + 0.6) + 0.08 * sin(turn * 5.0 + 2.0)
		rim.append(Vector3(cos(turn) * wide, 0, sin(turn) * wide * 0.95))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 3:
		for i in AROUND:
			for corner: Array in [[i, 0], [i + 1, 1], [i, 1], [i, 0], [i + 1, 0], [i + 1, 1]]:
				var out := (ring + int(corner[1])) / 3.0
				var at := rim[int(corner[0]) % AROUND] * out
				st.set_normal(Vector3.UP)
				st.set_color(Color(lerpf(0.6, 0.15, out), 0, 0))
				st.set_uv(Vector2(at.x, at.z))
				st.set_uv2(Vector2(0.5, 3.0))
				st.add_vertex(at)
	st.generate_tangents()
	# It is only a few centimetres deep, so it has to be murky to show at all.
	var look: ShaderMaterial = Water.look().duplicate()
	look.set_shader_parameter("murk", 9.0)
	look.set_shader_parameter("speed", 0.5)
	var mesh := Water.node(st.commit(), look)
	mesh.position = middle
	add_child(mesh)
	var kit := Shapes.new(hash("pool"))
	for i in AROUND:
		if i % 7 == 3:
			continue
		var size := 0.12 + 0.13 * absf(sin(i * 2.7))
		var at := rim[i] * (1.0 + 0.06 * sin(i * 1.9)) + Vector3.UP * (size * 0.15 - 0.05)
		kit.stone(at, Vector3(size * 1.3, size * 0.7, size), "loose_rock", 0.3, 0.22, Basis(Vector3.UP, i * 1.7), 3)
	var stones := MeshInstance3D.new()
	stones.mesh = kit.build()
	stones.position = middle
	add_child(stones)


func _physics_process(delta: float) -> void:
	for which: String in _gates:
		var goal := 1.0 if is_open.call(which) else 0.0
		if _gates[which].sunk == goal:
			continue
		if _gates[which].sunk == 0.0 and sounds != null:
			sounds.play_named("placing_part")
		_gates[which].sunk = move_toward(_gates[which].sunk, goal, delta / 2.2)
		_place(which)


func _place(which: String) -> void:
	var sunk: float = _gates[which].sunk
	var body: AnimatableBody3D = _gates[which].body
	var shake := sin(sunk * 90.0) * 0.02 if sunk > 0.0 and sunk < 1.0 else 0.0
	body.position = GATES[which].at + Vector3(shake, -SINK * sunk, 0)
	body.visible = sunk < 1.0
	(body.get_child(0) as CollisionShape3D).disabled = sunk >= 1.0
