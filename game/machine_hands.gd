class_name MachineHands
extends RefCounted
## The goblins who belong to machines. Nothing in the valley thinks for itself: where another world would
## have a clever machine, this one has a goblin at it. They come and go with their machine, take no place
## in the crew, and are only drawn while somebody is near enough to see them.

## kind -> its goblins: where each stands, which way it faces, and its job from GoblinJobs when there is
## work. The job brings its own tool (GoblinJobs.TOOLS).
const POSTS := {
	"joining_bench": [{"at": Vector3(0.0, -0.49, -0.34), "yaw": PI, "work": "hammer", "outfit": "splinter"}],
	# sorter_view.gd moves this one round the table, and says when it sorts.
	"flap_gate": [{"at": Vector3(0.0, -0.4, -0.64), "yaw": PI, "work": "sort", "outfit": "clank"}],
	# A smith turns the hot iron under the hammer.
	"trip_hammer": [{"at": Vector3(-1.1, -0.65, 0.0), "yaw": -PI / 2, "work": "smith", "outfit": "grizzle", "holds": "tongs"}],
}
const SEEN := 32.0  # Metres.
const BORED := 45.0  # Seconds without work before it sits down for a nap.


## Call it every frame for each machine in POSTS.
static func step(body: Node3D, id: int, kind: String, state: String, eye: Vector3, delta: float, world: Object = null) -> void:
	var near := body.global_position.distance_squared_to(eye) < SEEN * SEEN
	var idle: float = 0.0 if state == "Powered" else float(body.get_meta("idle", 0.0)) + delta
	body.set_meta("idle", idle)
	for i: int in POSTS[kind].size():
		var post: Dictionary = POSTS[kind][i]
		var hand: Goblin = body.get_node_or_null("Hand%d" % i)
		if hand == null:
			if not near:
				continue
			hand = _hire(id + i * 7, post)
			hand.name = "Hand%d" % i
			body.add_child(hand)
			if post.has("holds"):
				var held := MeshInstance3D.new()
				held.name = "Holds"
				held.mesh = Models.piece(post.holds)
				hand.add_child(held)
			_footing(body, hand, i, world)
		elif hand.visible != near:
			hand.visible = near
			hand.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
		hand.job = job(post, state, idle)
		var held := hand.get_node_or_null("Holds") as MeshInstance3D
		if held != null:
			held.visible = hand.job == post.work
			held.transform = GoblinJobs.iron(hand)


## A goblin whose machine stands over a drop gets a few boards to stand on, braced against the machine.
static func _footing(body: Node3D, hand: Goblin, i: int, world: Object) -> void:
	if world == null or not body.is_inside_tree():
		return
	var feet: Vector3 = body.global_transform * hand.position
	if world.land_distance(feet + Vector3.UP * 0.1) < 0.3:
		return
	var boards := MeshInstance3D.new()
	boards.name = "Stand%d" % i
	boards.mesh = Models.piece("goblin_stand")
	boards.transform = hand.transform
	body.add_child(boards)


## What a goblin does about what its machine is doing.
static func job(post: Dictionary, state: String, idle: float) -> String:
	if state == "Powered":
		return post.work
	if idle > BORED:
		return "doze"
	return "shrug" if state in ["Blocked", "Stalled"] else "wait"


static func _hire(id: int, post: Dictionary) -> Goblin:
	var hand := Goblin.new()
	var kinds: Array = GoblinBody.KINDS.keys()
	# The same goblin is there every time, for everybody who plays.
	GoblinLook.dress(hand, GoblinLook.plain().merged({"body": kinds[posmod(id, kinds.size())], "skin": posmod(id / 2, 3), "shirt": posmod(id / 3, 5)}, true))
	GoblinOutfit.dress(hand, post.outfit)
	hand.go(post.at, post.yaw)
	return hand
