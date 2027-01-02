class_name TutorialYard
extends Node3D
## What the canyon between the collapsed chamber and the camp is fitted out with: two stake gates that
## sink when the job before them is done, ladders so that nobody is stuck in a hole, and the flume that
## feeds the camp's first waterwheel. Positions are from the yard's middle.

const GATES := {
	"ditch": {"at": Vector3(19.7, 0, 0.12), "wide": 6.3},
	"gap": {"at": Vector3(18.5, 0, -5.95), "wide": 9.7},
}
const TALL := 2.7  # More than anyone can jump or mantle from the ground beside it.
const SINK := 3.1
const LADDERS := [Vector3(22.2, -1.25, 3.5), Vector3(22.0, -1.25, -3.42)]
const LADDER := Vector3(0.75, 3.1, 0.22)
## What the crews left, as [scene, where, yaw]: see leftovers.gd. The open ground for building stays clear.
const LEFT := [
	# In the cave: the last supper of whoever was shut in here, a game to pass the time, and the tools they gave up with.
	[["fire", Vector3(18.7, 0.06, 26.3), 75.0], ["cards", Vector3(28.2, 0.07, 28.0), -150.0], ["tools", Vector3(27.5, 0.07, 24.5), -50.0]],
	# In the glade: a hat on a heap of stones, and a cart that got no farther.
	[["cairn", Vector3(23.4, -0.01, 9.3), -40.0], ["breakdown", Vector3(17.5, -0.02, 12.8), 155.0]],
	# Beside Clank, who would rather nobody looked.
	[["copyist", Vector3(16.4, 0.0, -2.75), 80.0]],
	# In the camp, which is lived in.
	[["wash", Vector3(23.3, -0.01, -15.8), -55.0], ["watch", Vector3(25.4, 0.0, -10.2), -60.0]],
]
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
	for i in LEFT.size():
		Leftovers.dress(self, LEFT[i], 31 + i)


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
	var pool := Sources.pool()
	pool.position = Vector3(20.4, 0.05, -16.3)
	add_child(pool)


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
