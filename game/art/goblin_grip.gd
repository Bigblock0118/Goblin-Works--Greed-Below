class_name GoblinGrip
## Puts a goblin's hands on things. Every body has its own shoulders and arms, so no fixed bend
## fits them all: each arm is worked out from where its palm has to be.

const PALM := 0.075  # From the wrist to the middle of the palm.
const THICK := 0.012  # From the wrist's middle to the skin of the palm.
const THICKER := {"goblin_tinker": 0.04}
const DEEP := 0.18  # From the middle of a held basket to the side against the belly.
const BELOW := 0.33  # From the shoulders down to the bottom of a held basket.

static var _held: Dictionary = {}  # For each body, where the bottom of a basket goes.


## Where a goblin of this kind holds a basket: against its belly, with its elbows bent.
static func basket_place(goblin: Goblin) -> Vector3:
	if not _held.has(goblin.kind):
		var bones := goblin.skeleton
		var low := bones.get_bone_global_rest(bones.find_bone("left_arm")).origin.y - BELOW
		var front := 0.0
		for point: Vector3 in goblin.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if absf(point.x) < 0.14 and point.y > low and point.y < low + 0.2:
				front = minf(front, point.z)
		_held[goblin.kind] = Vector3(0, low, front - DEEP)
	return _held[goblin.kind]


## Bends an arm so that the palm lies on `at`. `fingers` is the way they point and `inward` the way
## the palm faces, all as the goblin sees it. `elbow` is the way the elbow sticks out.
static func reach(goblin: Goblin, side: String, at: Vector3, fingers: Vector3, inward: Vector3, elbow: Vector3) -> void:
	var bones := goblin.skeleton
	var arm := bones.find_bone(side + "_arm")
	var forearm := bones.find_bone(side + "_forearm")
	var hand := bones.find_bone(side + "_hand")
	var shoulder := bones.get_bone_global_pose(arm).origin
	var upper := bones.get_bone_rest(forearm).origin
	var lower := bones.get_bone_rest(hand).origin
	var thick: float = THICKER.get(goblin.kind, THICK)
	fingers = fingers.normalized()
	inward = (inward - fingers * inward.dot(fingers)).normalized()
	var wrist := at - fingers * PALM - inward * thick
	var a := upper.length()
	var b := lower.length()
	var way := (wrist - shoulder).normalized()
	var far := clampf(shoulder.distance_to(wrist), absf(a - b) + 0.01, a + b - 0.002)
	var along := (a * a + far * far - b * b) / (2.0 * far)
	var out := (elbow - way * elbow.dot(way)).normalized()
	var bend := shoulder + way * along + out * sqrt(maxf(0.0, a * a - along * along))
	wrist = shoulder + way * far
	var held := bones.get_bone_global_pose(bones.get_bone_parent(arm)).basis
	held = _swing(held, upper, bend - shoulder)
	_aim(bones, arm, held)
	# The hand's own way at rest: fingers down, the palm to the goblin's side.
	var sign := -1.0 if side == "left" else 1.0
	var palm := _frame(fingers, inward) * _frame(Vector3(0.1 * sign, -1, -0.05), Vector3(-sign, -0.2, 0.1)).inverse()
	held = _swing(held, lower, wrist - bend)
	# The forearm takes half of the hand's twist, as real ones do.
	var twist := (held.inverse() * palm).get_rotation_quaternion()
	var axis := lower.normalized()
	var angle := 2.0 * atan2(Vector3(twist.x, twist.y, twist.z).dot(axis), twist.w)
	held = held * Basis(axis, wrapf(angle, -PI, PI) * 0.5)
	_aim(bones, forearm, held)
	_aim(bones, hand, palm)


## `from` turned the shortest way that points `bone` along `to`.
static func _swing(from: Basis, bone: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion((from * bone).normalized(), to.normalized())) * from


static func _frame(fingers: Vector3, inward: Vector3) -> Basis:
	var x := fingers.normalized()
	var y := (inward - x * inward.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


static func _aim(bones: Skeleton3D, bone: int, way: Basis) -> void:
	var parent := bones.get_bone_global_pose(bones.get_bone_parent(bone)).basis
	bones.set_bone_pose_rotation(bone, (parent.inverse() * way).get_rotation_quaternion())
