extends Node3D
## Birds for atmosphere. Some circle high overhead and some peck about on the ground, taking off
## when a goblin comes close or digs. Decoration only: nothing here touches the world, the counts
## or a save, and each computer in co-op has its own birds.

const Geo := preload("res://geo.gd")
const BirdMesh := preload("res://wildlife/bird_mesh.gd")
const Calls := preload("res://wildlife/calls.gd")
const Land := preload("res://art/land.gd")

const MAX_GROUND := 10  # Birds on the ground at once.
const MAX_SKY := 8  # Birds circling at once.
const NEAR := 2.8  # A goblin this close puts them up.
const NOISE := 30.0  # How far digging and building carry.

## For each site: ground bird and how many, then sky bird, how many and how high over the site.
## The quarry gets birds overhead only.
const AREAS := {
	"yard": ["sparrow", 8, "crow", 3, 20.0],
	"quarry": ["", 0, "crow", 5, 24.0],
	"grove": ["finch", 8, "swallow", 4, 14.0],
	"marsh": ["wagtail", 6, "swallow", 8, 9.0],
	"mountain": ["chough", 5, "hawk", 1, 34.0],
	"cavern": ["", 0, "", 0, 0.0],
	"workshop": ["chough", 6, "crow", 4, 20.0],
}

enum { PECK, HOP, FLY }

var game: Node3D
var ground: Array[Dictionary] = []
var sky: Array[Dictionary] = []
var site := ""
var scares := 0  # How often a flock has been put up. Tests read it.

var _luck := RandomNumberGenerator.new()
var _away := 2.0  # Seconds before a new flock may settle.
var _look_wait := 0.0
var _call_wait := 4.0
var _land := ""
var _parts := -1
var _voices: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	_luck.randomize()
	for i in 4:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 8.0
		voice.max_distance = 90.0
		add_child(voice)
		_voices.append(voice)


func _exit_tree() -> void:
	for voice in _voices:
		voice.stop()


## Daylight is from a little after dawn to a little after dusk.
static func awake(time_of_day: float) -> bool:
	return time_of_day > 0.19 and time_of_day < 0.82


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or game == null:
		return
	var eye := camera.global_position
	var here := Geo.site_at(eye)
	var day := awake(game.time_of_day)
	if here != site:
		site = here
		_clear(ground)
		_clear(sky)
		_away = 0.5
	var spec: Array = AREAS.get(site, AREAS.cavern)
	_keep_sky(spec, day)
	_away -= delta
	if day and ground.is_empty() and _away <= 0.0 and spec[1] > 0:
		_settle(spec[0], mini(spec[1], MAX_GROUND), eye)
	elif not day and not ground.is_empty():
		_scare(eye, 1e9)
	_listen()
	_move_ground(delta, eye)
	_move_sky(delta)
	_call_wait -= delta
	if _call_wait <= 0.0:
		_call(eye, day)


## Puts a flock down on open, level ground some way from the viewer. Tries again soon if the
## land there is not made or not fit to stand on.
func _settle(kind: String, count: int, eye: Vector3) -> void:
	_away = 2.0
	var forward := -get_viewport().get_camera_3d().global_basis.z
	# A bare patch between the grass tufts, where small birds can be seen, if one turns up.
	var spot: Variant = null
	for attempt in 12:
		var turn := atan2(forward.z, forward.x) + _luck.randf_range(-1.1, 1.1)
		var far := _luck.randf_range(7.0, 16.0)
		var found: Variant = floor_at(eye + Vector3(cos(turn), 0, sin(turn)) * far, eye.y)
		if found != null:
			spot = found
			if Land.noise_at(found) < -0.25:
				break
	if spot == null:
		return
	for i in count:
		var at: Variant = floor_at(spot + Vector3(_luck.randf_range(-1.5, 1.5), 0, _luck.randf_range(-1.5, 1.5)), eye.y)
		if at == null or absf(at.y - spot.y) > 1.0:
			continue
		var body := BirdMesh.make(kind)
		add_child(body)
		body.position = at
		# A little larger than life, or the small ones are lost in the grass.
		body.scale = Vector3.ONE * (1.6 if BirdMesh.KINDS[kind][0] < 0.3 else 1.15)
		body.rotation.y = _luck.randf() * TAU
		BirdMesh.pose(body, 0.0, 0.0)
		ground.append({"node": body, "state": PECK, "wait": _luck.randf_range(0.2, 2.5), "clock": _luck.randf() * 9.0, "to": at, "from": at, "go": Vector3.ZERO})


## The top of the land under open sky near a height, or null where a bird could not stand.
func floor_at(at: Vector3, near_y: float) -> Variant:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, near_y + 12.0, at.z), Vector3(at.x, near_y - 14.0, at.z))
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.8 or str(hit.collider.get_meta("tag", "")) != "land":
		return null
	return hit.position


## Digging and building are loud.
func _listen() -> void:
	_look_wait -= get_process_delta_time()
	if _look_wait > 0.0:
		return
	_look_wait = 0.25
	var land: String = game.world.land_checksum()
	var parts: int = game.world.ids().size()
	var loud := (_land != "" and land != _land) or (_parts >= 0 and parts > _parts)
	_land = land
	_parts = parts
	if loud:
		_scare(game.player.global_position, NOISE)


## Everything within `reach` of a point takes off away from it.
func _scare(from: Vector3, reach: float) -> void:
	var first := true
	for bird in ground:
		var node: Node3D = bird.node
		if bird.state == FLY or node.position.distance_to(from) > reach:
			continue
		var away := node.position - from
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
		away = away.rotated(Vector3.UP, _luck.randf_range(-0.7, 0.7))
		bird.state = FLY
		bird.go = away * _luck.randf_range(4.0, 6.5) + Vector3.UP * _luck.randf_range(2.5, 4.0)
		bird.wait = _luck.randf_range(4.0, 6.0)
		if first:
			first = false
			scares += 1
			_play("flutter", 0, node.position, -4.0)


func _move_ground(delta: float, eye: Vector3) -> void:
	var goblin: Vector3 = game.player.global_position
	for bird in ground:
		if bird.state != FLY and (bird.node as Node3D).position.distance_to(goblin) < NEAR:
			_scare(goblin, NEAR * 3.0)
			break
	for bird: Dictionary in ground.duplicate():
		var node: Node3D = bird.node
		bird.clock += delta
		bird.wait -= delta
		match int(bird.state):
			PECK:
				# Head down for a moment now and then.
				var bob := maxf(sin(bird.clock * 5.0) * sin(bird.clock * 1.3), 0.0)
				node.rotation.x = -bob * 0.7
				if bird.wait <= 0.0:
					var to: Variant = floor_at(node.position + Vector3(_luck.randf_range(-0.5, 0.5), 0, _luck.randf_range(-0.5, 0.5)), node.position.y)
					bird.wait = _luck.randf_range(0.4, 2.5)
					if to != null and absf(to.y - node.position.y) < 0.35:
						bird.state = HOP
						bird.from = node.position
						bird.to = to
						bird.wait = 0.22
						var way: Vector3 = to - node.position
						node.rotation = Vector3(0, atan2(-way.x, -way.z), 0)
			HOP:
				var u := clampf(1.0 - bird.wait / 0.22, 0.0, 1.0)
				node.position = bird.from.lerp(bird.to, u) + Vector3.UP * sin(u * PI) * 0.09
				if bird.wait <= 0.0:
					bird.state = PECK
					bird.wait = _luck.randf_range(0.3, 2.2)
			FLY:
				bird.go.y = lerpf(bird.go.y, 1.5, delta * 0.4)
				node.position += bird.go * delta
				node.rotation = Vector3(0.25, atan2(-bird.go.x, -bird.go.z), 0)
				BirdMesh.pose(node, 1.0, sin(bird.clock * 38.0) * 0.9)
				if bird.wait <= 0.0:
					node.queue_free()
					ground.erase(bird)
					if ground.is_empty():
						_away = _luck.randf_range(18.0, 40.0)
	if not ground.is_empty() and (ground[0].node as Node3D).position.distance_to(eye) > 55.0:
		_clear(ground)


func _keep_sky(spec: Array, day: bool) -> void:
	var want: int = mini(spec[3], MAX_SKY) if day else 0
	if sky.size() == want:
		return
	_clear(sky)
	if want == 0:
		return
	var kind: String = spec[2]
	var over := Geo.origin(site)
	over.y = maxf(over.y, 0.0) + spec[4]
	var soars := kind != "swallow"
	var lead := _luck.randf() * TAU
	var wide := _luck.randf_range(13.0, 24.0)
	for i in want:
		var body := BirdMesh.make(kind)
		add_child(body)
		# Big birds read as specks from below, so they are a little larger than life.
		body.scale = Vector3.ONE * (1.6 if soars else 1.2)
		var speed := _luck.randf_range(5.0, 7.0) if soars else _luck.randf_range(8.0, 12.0)
		var ring := wide + _luck.randf_range(-5.0, 5.0) if soars else _luck.randf_range(6.0, 22.0)
		sky.append({
			"node": body, "kind": kind, "middle": over + Vector3(_luck.randf_range(-4, 4), _luck.randf_range(-2.5, 2.5), _luck.randf_range(-4, 4)),
			"ring": ring, "angle": lead + (_luck.randf_range(-0.8, 0.8) if soars else _luck.randf() * TAU),
			"speed": speed, "way": 1.0 if soars or i % 2 == 0 else -1.0, "clock": _luck.randf() * 20.0,
		})


func _move_sky(delta: float) -> void:
	for bird in sky:
		var node: Node3D = bird.node
		bird.clock += delta
		bird.angle += bird.way * bird.speed / bird.ring * delta
		var dip := sin(bird.clock * 0.7) * (0.8 if bird.kind != "swallow" else 2.5)
		var at: Vector3 = bird.middle + Vector3(cos(bird.angle) * bird.ring, dip, sin(bird.angle) * bird.ring)
		node.position = at
		var ahead: Vector3 = Vector3(-sin(bird.angle), 0, cos(bird.angle)) * bird.way
		node.rotation = Vector3(0, atan2(-ahead.x, -ahead.z), bird.way * 0.25)
		# A few strong beats, then a long glide.
		var beating := smoothstep(0.35, 0.75, sin(bird.clock * (0.9 if bird.kind != "swallow" else 2.3)))
		if bird.kind == "hawk":
			beating *= 0.25
		var rate := 9.0 if bird.kind == "crow" else 22.0
		BirdMesh.pose(node, 1.0, lerpf(0.12, sin(bird.clock * rate) * 0.75, beating))


func _call(eye: Vector3, day: bool) -> void:
	_call_wait = _luck.randf_range(1.5, 6.0)
	# Nothing is heard under rock.
	if site == "cavern" or game.world.land_distance(eye + Vector3.UP * 3.0) < 0.0:
		return
	var around := Vector3(_luck.randf_range(-22, 22), _luck.randf_range(3, 9), _luck.randf_range(-22, 22))
	if not day:
		_call_wait = _luck.randf_range(9.0, 22.0)
		_play("hoot", 0, eye + around, 0.0)
		return
	if game.time_of_day < 0.32:
		_call_wait *= 0.4  # The dawn chorus.
	var singers: Array = ground.filter(func(bird: Dictionary) -> bool: return bird.state != FLY)
	var big: Array = sky.filter(func(bird: Dictionary) -> bool: return bird.kind == "crow" or bird.kind == "hawk")
	if not big.is_empty() and _luck.randf() < 0.3:
		var bird: Dictionary = big[_luck.randi() % big.size()]
		_play("cry" if bird.kind == "hawk" else "caw", _luck.randi() % 2, (bird.node as Node3D).position, 2.0)
	elif not singers.is_empty() and _luck.randf() < 0.6:
		var bird: Dictionary = singers[_luck.randi() % singers.size()]
		if bird.node.get_child(0).mesh.get_aabb().size.z < 0.3:
			_play("chirp", _luck.randi() % 3, (bird.node as Node3D).position, -6.0)
	elif site != "mountain":
		# One out of sight in the trees or rocks.
		_play("chirp", _luck.randi() % 3, eye + around, -8.0)


func _play(sound: String, variant: int, at: Vector3, gain: float) -> void:
	var loud: float = game.sounds.volume("master") * game.sounds.volume("effects")
	if loud <= 0.001:
		return
	for voice in _voices:
		if not voice.playing:
			voice.stream = Calls.stream(sound, variant)
			voice.position = at
			voice.volume_db = linear_to_db(loud) + gain
			voice.pitch_scale = _luck.randf_range(0.94, 1.06)
			voice.play()
			return


func _clear(flock: Array[Dictionary]) -> void:
	for bird in flock:
		(bird.node as Node3D).queue_free()
	flock.clear()
