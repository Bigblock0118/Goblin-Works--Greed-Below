extends Node
## Automated ride test: 20 full cycles with a standing player and three crates.

const CYCLES := 20
const SETTLE_FRAMES := 60
const TIMEOUT_FRAMES := 60 * 900

var yard: Node3D
var frame := 0
var wait := SETTLE_FRAMES
var trips := 0
var airborne_frames := 0
var max_player_gap := 0.0
var max_crate_gap := 0.0
var max_crate_drift := 0.0
var highest_top := 0.0
var starts: Array[Vector3] = []


func _physics_process(_delta: float) -> void:
	frame += 1
	var elevator = yard.elevator
	if frame == SETTLE_FRAMES:
		for crate: RigidBody3D in yard.crates:
			starts.append(crate.position)
	if frame > SETTLE_FRAMES:
		_measure(elevator)
	if frame > TIMEOUT_FRAMES:
		_finish(false)
	elif elevator.is_idle():
		wait -= 1
		if wait <= 0:
			if trips == CYCLES * 2:
				_finish(true)
				return
			elevator.toggle()
			trips += 1
			wait = SETTLE_FRAMES


func _measure(elevator) -> void:
	# The deck body can lag the commanded height by one tick, so read the body itself.
	var top: float = elevator.global_position.y + 0.1
	highest_top = maxf(highest_top, top)
	max_player_gap = maxf(max_player_gap, absf(yard.player.global_position.y - top))
	if not yard.player.is_on_floor():
		airborne_frames += 1
	for i in yard.crates.size():
		var at: Vector3 = yard.crates[i].global_position
		max_crate_gap = maxf(max_crate_gap, absf(at.y - 0.3 - top))
		max_crate_drift = maxf(max_crate_drift, Vector2(at.x - starts[i].x, at.z - starts[i].z).length())


func _finish(completed: bool) -> void:
	print("trips completed: %d of %d" % [trips, CYCLES * 2])
	print("player airborne frames: %d of %d" % [airborne_frames, frame - SETTLE_FRAMES])
	print("max player-to-deck gap (m): %.4f" % max_player_gap)
	print("max crate-to-deck gap (m): %.4f" % max_crate_gap)
	print("max crate sideways drift (m): %.4f" % max_crate_drift)
	print("highest deck top reached (m): %.4f" % highest_top)
	var passed := completed and highest_top > 12.19 and max_player_gap < 0.15 and max_crate_gap < 0.15 and max_crate_drift < 0.25
	print("RESULT: %s" % ("PASS" if passed else "FAIL"))
	set_physics_process(false)
	get_tree().quit(0 if passed else 1)
