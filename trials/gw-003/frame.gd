extends Node3D
## A lift frame on four legs. Each leg reaches down to the ground by itself.

const LEGS := [Vector3(-1.5, 0, -1.5), Vector3(1.5, 0, -1.5), Vector3(-1.5, 0, 1.5), Vector3(1.5, 0, 1.5)]
const LONGEST := 2.5  # How far a leg can reach down.
const SINK := 0.2  # How far its foot goes into the rock.

var land: TrialLand
var state: StringName = &"idle"
var cargo := 3
var feet: Array[float] = []  # Length of each leg, or -1 without ground in reach.


## Sets the legs down. False if one can't reach.
func place(at: Vector3) -> bool:
	position = at
	feet.clear()
	for leg: Vector3 in LEGS:
		feet.append(land.ground_below(at + leg, LONGEST))
	check()
	return not feet.has(-1.0)


## Call after digging nearby. A leg holds while its foot still has rock under it.
func check() -> void:
	var held := 0
	for i in LEGS.size():
		if feet[i] >= 0.0 and land.distance(position + LEGS[i] + Vector3.DOWN * (feet[i] + SINK)) < 0.0:
			held += 1
	state = &"idle" if held == 4 else &"braced_warning" if held > 0 else &"unanchored_paused"
