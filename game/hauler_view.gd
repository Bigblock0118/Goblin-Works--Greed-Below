extends RefCounted
## Draws what moves on a hauler: its wheels, and the front axle with the handlebar that steers it.

const World := preload("res://world.gd")
const WHEEL := 0.28
const AXLES := 1.0
const TRACK := 0.6


static func add_wheels(body: Node3D) -> void:
	for x: float in [AXLES, -AXLES]:
		var axle := Node3D.new()
		axle.name = "Front" if x > 0.0 else "Back"
		axle.position = Vector3(x, WHEEL - 0.35, 0)
		var beam := MeshInstance3D.new()
		beam.mesh = Models.fitting("hauler_steering" if x > 0.0 else "hauler_axle")
		axle.add_child(beam)
		for side: float in [-TRACK, TRACK]:
			var wheel := MeshInstance3D.new()
			wheel.mesh = Models.fitting("hauler_wheel")
			wheel.position.z = side
			axle.add_child(wheel)
		body.add_child(axle)


static func roll(id: int, body: Node3D, world: World, delta: float) -> void:
	var ride: Vector2 = world.hauler_ride(id)
	for title: String in ["Front", "Back"]:
		var axle := body.get_node(title) as Node3D
		for i in [1, 2]:
			axle.get_child(i).rotation.z = fmod(axle.get_child(i).rotation.z - ride.x * delta / WHEEL, TAU)
	var front := body.get_node("Front") as Node3D
	front.rotation.y = move_toward(front.rotation.y, -ride.y, delta * 2.5)
