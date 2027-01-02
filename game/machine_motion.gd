class_name MachineMotion
extends RefCounted
## Turns, drops and rocks the moving pieces of the later machines while they work, and lets them come
## to rest when they stop. What moves, and where its pivot is, is in LaterModels.MOVING.

## Turns a second for each, or strokes for what goes up and down.
const PACE := {"sawmill": 2.2, "trip_hammer": 0.3, "steam_engine": 0.9, "cam_hammer": 0.35, "crushing_rollers": 0.3, "pump": 0.55, "bellows": 0.45, "miner": 0.8}


static func add(body: Node3D, kind: String) -> void:
	for each: Array in LaterModels.MOVING[kind]:
		var piece := MeshInstance3D.new()
		piece.name = "Moving_" + str(each[0])
		piece.mesh = Models.piece(kind + "_" + str(each[0]))
		piece.position = each[1]
		body.add_child(piece)


static func step(body: Node3D, kind: String, working: bool, delta: float) -> void:
	# It runs up to speed and down again, as heavy things do.
	var speed: float = move_toward(body.get_meta("pace", 0.0), 1.0 if working else 0.0, delta * 0.7)
	if speed <= 0.0:
		return
	var turn: float = fposmod(body.get_meta("turn", 0.0) + delta * speed * float(PACE[kind]), 1.0)
	body.set_meta("pace", speed)
	body.set_meta("turn", turn)
	pose(body, kind, turn)


## Puts the pieces where they are `turn` of the way round, from 0 to 1.
static func pose(body: Node3D, kind: String, turn: float) -> void:
	var angle := turn * TAU
	match kind:
		"sawmill": _piece(body, "blade").rotation.z = -angle
		"steam_engine": _piece(body, "flywheel").rotation.z = -angle
		"miner": _piece(body, "drill").basis = Basis(LaterModels.DRILL.normalized(), angle)
		"crushing_rollers":
			_piece(body, "front").rotation.x = -angle
			_piece(body, "back").rotation.x = angle
		"trip_hammer":
			# Four cams push the tail down in one turn, and the head drops after each.
			_piece(body, "drum").rotation.z = -angle
			_piece(body, "helve").rotation.z = -lifted(turn * 4.0) * 0.2
		"cam_hammer":
			_piece(body, "camshaft").rotation.x = angle
			_piece(body, "stamps").position.y = lifted(turn * 2.0) * 0.11
		"pump": _piece(body, "beam").rotation.z = sin(angle) * 0.13
		"bellows":
			var pressed := 0.5 - 0.5 * cos(angle)
			_piece(body, "leaf").rotation.z = pressed * 0.13
			_piece(body, "folds").scale.y = 1.0 - pressed * 0.37


## How high a hammer is held through one stroke: a slow lift, a quick fall, and a rest on the anvil.
static func lifted(stroke: float) -> float:
	var f := fposmod(stroke, 1.0)
	return smoothstep(0.1, 0.75, f) if f < 0.78 else maxf(0.0, 1.0 - pow((f - 0.78) / 0.12, 2.0))


static func _piece(body: Node3D, title: String) -> Node3D:
	return body.get_node("Moving_" + title)
