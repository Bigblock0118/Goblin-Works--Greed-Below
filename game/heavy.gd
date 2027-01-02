extends Node3D
## Heavy finds: old things too big for a pocket. One goblin can drag one along, slowly. Two carry it
## at a walk, over steps and up onto a cart. It rides on carts, decks and haulers, and pays once it is
## put down by the scales on the quarry rim. Nothing ever takes one away: it stays where it was let go.
##
## The host moves them. Everybody else is told what lies where, and how the carried ones move.
## Its node needs the same name in every player's game, because it has its own messages.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")

## size, weight on what it lies on, and how loud dragging it is, a metre.
const KINDS := {
	"gear": {"title": "Dwarf gearwheel", "size": Vector3(1.15, 0.28, 1.15), "weight": 8, "loud": 0.5},
}
## The finds that lie in the valley from the start. The id is saved, so never use one again.
const LYING: Array[Dictionary] = [
	{"id": 1, "kind": "gear", "at": Vector3(212.4, 0, 9.6)},  # By the broken machine on the quarry floor.
	{"id": 2, "kind": "gear", "at": Vector3(87.5, 0, -214)},  # Outside the caved-in dig.
	{"id": 3, "kind": "gear", "at": Vector3(478, 0, -166)},  # Below the dwarf hall.
	{"id": 4, "kind": "gear", "at": Vector3(663.5, 0, 309)},  # On the edge of the scrapyard.
]
const SCALES := Vector3(-7.9, 12.0, -13.6)  # From the middle of the quarry: on the rim, by the order board.
const PAID_WITHIN := 2.6
const REACH := 2.6  # From a goblin to the middle of a find it takes hold of.
const SLIPS := 3.4  # Further apart than this, it slips out of their hands.
const ROPE := 1.15  # How far behind one goblin it drags.
const ARMS := 1.3  # How far from it somebody who helps carry can get.
const DRAGGED := 1.5  # m/s, alone.
const CARRIED := 3.6  # And with two.
const LIFT_ALONE := 0.45  # How high one goblin can heave it up, and two.
const LIFT_TOGETHER := 1.35
const LOADS := ["cart", "deck", "hauler"]  # What it can be put down on.
const SEND_EVERY := 3  # Physics ticks.

var game: Node
var finds: Dictionary = {}  # id -> {kind, at, yaw, on, rest, by, fall}
var paid: Array[int] = []

var _bodies: Dictionary = {}  # id -> AnimatableBody3D
var _wait := 0.0  # Until the next look at whether the ground is still there.
var _ticks := 0
var _holding := 0
var _moving := false
var _weights: Dictionary = {}


func _ready() -> void:
	var before: Callable = game.builder.interact
	game.builder.interact = func() -> bool: return _use() or (before.is_valid() and before.call())
	game.builder.find_lines = lines
	restore(null)
	multiplayer.peer_connected.connect(_tell_newcomer)


func _tell_newcomer(peer: int) -> void:
	if not game.net.is_guest:
		_all.rpc_id(peer, finds, paid)


# ---------------------------------------------------------------- Saves

func save() -> Dictionary:
	var out: Array = []
	for id: int in finds:
		var find: Dictionary = finds[id]
		var at := where(id)
		out.append({"id": id, "kind": find.kind, "at": [at.x, at.y, at.z], "yaw": find.yaw, "on": find.on, "rest": [find.rest.x, find.rest.y, find.rest.z]})
	return {"finds": out, "paid": paid.duplicate()}


## Saves from before there were any get all of them. Whatever can't be read lies where it first lay.
func restore(saved: Variant) -> void:
	if game.net.is_guest or not is_inside_tree():
		return
	finds.clear()
	paid.clear()
	var data: Dictionary = saved if saved is Dictionary else {}
	for id: Variant in data.get("paid", []):
		paid.append(int(id))
	for one: Dictionary in LYING:
		if one.id not in paid:
			finds[one.id] = _new(one.kind, _on_ground(one.at))
	for one: Variant in data.get("finds", []):
		if not one is Dictionary or not KINDS.has(one.get("kind")) or int(one.get("id", 0)) in paid:
			continue
		var at: Array = one.get("at", [])
		var rest: Array = one.get("rest", [])
		if at.size() != 3 or rest.size() != 3:
			continue
		var find := _new(one.kind, Vector3(at[0], at[1], at[2]))
		find.yaw = float(one.get("yaw", 0.0))
		find.on = int(one.get("on", 0))
		find.rest = Vector3(rest[0], rest[1], rest[2])
		finds[int(one.id)] = find
	_changed()


func _new(kind: String, at: Vector3) -> Dictionary:
	return {"kind": kind, "at": at, "yaw": fposmod(at.x * 1.7 + at.z, TAU), "on": 0, "rest": Vector3.ZERO, "by": [], "fall": -1.0}


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, game.world.land_top(at.x, at.z) - 0.04, at.z)


# ---------------------------------------------------------------- Where things are

## The middle of its underside.
func where(id: int) -> Vector3:
	var find: Dictionary = finds[id]
	return game.world.pose(find.on) * find.rest if find.on != 0 else find.at


func _facing(id: int) -> float:
	var find: Dictionary = finds[id]
	return find.yaw + (game.world.pose(find.on).basis.get_euler().y if find.on != 0 else 0.0)


## The find that this player has hold of, or 0.
func held_by(who: int) -> int:
	for id: int in finds:
		if who in finds[id].by:
			return id
	return 0


## The highest top of anything lying on this part over one place on it, or the height given.
func top_on(part: int, at: Vector2, height: float) -> float:
	for id: int in finds:
		var find: Dictionary = finds[id]
		var half: Vector3 = KINDS[find.kind].size * 0.5
		if find.on == part and absf(find.rest.x - at.x) < half.x and absf(find.rest.z - at.y) < half.z:
			height = maxf(height, find.rest.y + half.y * 2.0)
	return height


## What is under a place, no further down than `reach`: [height, part id or 0]. -INF if nothing is.
func _floor(from: Vector3, reach: float) -> Array:
	var world: World = game.world
	var best := -INF
	var on := 0
	if world.land_distance(from) > 0.0:
		var low := 0.0
		while low < reach and world.land_distance(from + Vector3.DOWN * low) > 0.0:
			low += 0.15
		if low < reach:
			var high := maxf(0.0, low - 0.15)
			for i in 5:
				var middle := (low + high) * 0.5
				if world.land_distance(from + Vector3.DOWN * middle) > 0.0:
					high = middle
				else:
					low = middle
			best = from.y - low
	for id: int in world.ids():
		var pose := world.pose(id)
		if absf(pose.origin.x - from.x) > 4.5 or absf(pose.origin.z - from.z) > 4.5 or pose.basis.y.y < 0.9:
			continue
		var half: Vector3 = World.size_of(world.part(id)) * 0.5
		var local := pose.affine_inverse() * from
		var top := pose.origin.y + half.y
		if absf(local.x) < half.x and absf(local.z) < half.z and top <= from.y and top > maxf(best, from.y - reach):
			best = top
			on = id
	return [best, on]


func _place_of(who: int) -> Vector3:
	return game.player.position if who == _me() else game.net._peer_pos.get(who, Vector3.INF)


func _me() -> int:
	return multiplayer.get_unique_id() if game.net.online else 1


# ---------------------------------------------------------------- Taking hold and letting go

## E: take hold of a find, or put it down. True if it was about one.
func _use() -> bool:
	var problem := ""
	if _holding != 0:
		problem = game.send({"c": "drop_find", "onto": game.builder.aimed_id, "p": game.builder.hit_point})
	elif game.builder.aimed_tag.begins_with("find:"):
		problem = game.send({"c": "hold_find", "find": int(game.builder.aimed_tag.get_slice(":", 1))})
	else:
		return false
	if problem != "":
		game.builder.message = problem
	return true


## Answers the players' commands that are about finds. Null if it is about something else.
func handle(command: Dictionary, actor: int) -> Variant:
	match command.get("c"):
		"hold_find":
			return _hold(int(command.find), actor) if command.get("find") is int else "Unknown command."
		"drop_find":
			if command.get("onto") is int and command.get("p") is Vector3 and command.p.is_finite():
				return _drop(held_by(actor), actor, command.onto, command.p)
			return "Unknown command."
	return null


func _hold(id: int, who: int) -> String:
	if not finds.has(id):
		return "That is gone."
	if held_by(who) != 0:
		return "Put the other one down first."
	if _place_of(who).distance_to(where(id)) > REACH:
		return "Move closer first."
	var find: Dictionary = finds[id]
	if find.by.size() >= 4:
		return "There is no room for more hands."
	if find.by.is_empty():
		find.yaw = _facing(id)
		find.at = where(id)
		find.on = 0
		find.fall = -1.0
	find.by.append(who)
	_changed()
	return ""


## Lets go of it. The last one to let go puts it down, on what they aim at if it goes there.
func _drop(id: int, who: int, onto: int, at: Vector3) -> String:
	if id == 0:
		return ""
	var find: Dictionary = finds[id]
	var world: World = game.world
	if world.part(onto).get("k") in LOADS:
		var problem := _load(id, who, onto, at)
		if problem != "":
			return problem
	else:
		find.by.erase(who)
		if find.by.is_empty():
			_settle(id, _place_of(who).y)
	_changed()
	return ""


## Puts it up on a cart, a deck or a hauler.
func _load(id: int, who: int, onto: int, at: Vector3) -> String:
	var find: Dictionary = finds[id]
	var world: World = game.world
	var pose := world.pose(onto)
	var half: Vector3 = World.size_of(world.part(onto)) * 0.5
	var size: Vector3 = KINDS[find.kind].size
	var feet := _place_of(who)
	if find.at.distance_to(pose * (pose.affine_inverse() * find.at).clamp(-half, half)) > 2.0:
		return "Bring it closer first."
	var local := pose.affine_inverse() * at
	var room := (Vector2(half.x, half.z) - Vector2(size.x, size.z) * 0.45).max(Vector2.ZERO)
	var spot := Vector3(clampf(local.x, -room.x, room.x), half.y, clampf(local.z, -room.y, room.y))
	var high := (pose * spot).y - feet.y
	var able := LIFT_ALONE if find.by.size() == 1 else LIFT_TOGETHER
	if high > able:
		return "Too high to lift alone. Get a friend to take the other side, or drag it over from a ramp." if high <= LIFT_TOGETHER else "Too high to lift. Build a ramp or a lift up to it."
	if top_on(onto, Vector2(spot.x, spot.z), half.y) > half.y:
		return "Something is lying there already."
	var over := pose * (spot + Vector3.UP * size.y)
	for other: int in world.ids():
		if other == onto or world.part(other).k in ["beam", "rail"]:
			continue
		var inside := (world.pose(other).affine_inverse() * over).abs()
		var box: Vector3 = World.size_of(world.part(other)) * 0.5 + Vector3(0.25, 0.1, 0.25)
		if inside.x < box.x and inside.y < box.y and inside.z < box.z:
			return "Something is standing there already."
	find.by.clear()
	find.on = onto
	find.rest = spot
	find.yaw = find.yaw - pose.basis.get_euler().y
	return ""


## Lays it on what is below, or lets it fall. Ruins and rocks are only known by who stands on them.
func _settle(id: int, feet: float) -> void:
	var find: Dictionary = finds[id]
	var under := _floor(find.at + Vector3.UP * 0.5, 1.4)
	if under[0] == -INF or absf(feet - find.at.y) < 0.5 and feet > under[0] + 0.25:
		if absf(feet - find.at.y) < 1.0:
			find.at.y = feet
			find.fall = -2.0  # Held up by scenery, so leave it be.
		else:
			find.fall = 0.0
		return
	_land_on(find, under)


func _land_on(find: Dictionary, under: Array) -> void:
	find.at.y = under[0]
	find.fall = -1.0
	if under[1] != 0:
		var pose: Transform3D = game.world.pose(under[1])
		find.on = under[1]
		find.rest = pose.affine_inverse() * find.at
		find.yaw -= pose.basis.get_euler().y


# ---------------------------------------------------------------- Every tick

func _physics_process(delta: float) -> void:
	_ticks += 1
	if _ticks % 30 == 0:
		_weigh()  # A world that was just loaded or joined doesn't know yet.
	if not game.net.is_guest and not game._menu_active:
		_step(delta)
	_show(delta)
	_hold_back()


func _step(delta: float) -> void:
	_wait -= delta
	var look := _wait <= 0.0
	if look:
		_wait = 0.5
	var moved := false
	for id: int in finds.keys():
		var find: Dictionary = finds[id]
		if not find.by.is_empty():
			moved = true
			_carry(id, find, delta)
		elif find.fall >= 0.0:
			moved = true
			_fall(find, delta)
		elif find.on != 0:
			if game.world.part(find.on).is_empty():
				find.on = 0
				find.fall = 0.0
				_changed()
		elif look and find.fall > -2.0 and game.world.land_distance(find.at + Vector3.DOWN * 0.35) > 0.1:
			find.fall = 0.0  # Dug away.
		if look and find.by.is_empty() and find.fall < 0.0 and where(id).distance_to(scales()) < PAID_WITHIN:
			_pay(id)
	if moved and _ticks % SEND_EVERY == 0 and _friends():
		var news := {}
		for id: int in finds:
			if not finds[id].by.is_empty() or finds[id].fall >= 0.0:
				news[id] = [finds[id].at, finds[id].yaw]
		_moves.rpc(news)
	if _moving and not moved:
		_changed()  # The last word on where they came to lie.
	_moving = moved


func _carry(id: int, find: Dictionary, delta: float) -> void:
	for who: int in find.by.duplicate():
		if _place_of(who).distance_to(find.at) > SLIPS or game.creatures.den.is_down(who):
			find.by.erase(who)
			if find.by.is_empty():
				_settle(id, _place_of(who).y if _place_of(who).is_finite() else find.at.y)
			_changed()
	if find.by.is_empty():
		return
	var was: Vector3 = find.at
	var middle := Vector3.ZERO
	for who: int in find.by:
		middle += _place_of(who) / find.by.size()
	if find.by.size() == 1:
		var away: Vector3 = find.at - middle
		away.y = 0.0
		if away.length() > ROPE:
			find.at.x = middle.x + away.normalized().x * ROPE
			find.at.z = middle.z + away.normalized().z * ROPE
			find.yaw = lerp_angle(find.yaw, atan2(away.x, away.z), 1.0 - exp(-3.0 * delta))
		if Vector2(find.at.x - was.x, find.at.z - was.z).length() > 0.0005 or absf(find.at.y - middle.y) > 0.6:
			var under := _floor(Vector3(find.at.x, middle.y + 0.9, find.at.z), 2.4)
			var height: float = under[0] if under[0] != -INF else middle.y
			find.at.y = lerpf(find.at.y, height, 1.0 - exp(-14.0 * delta))
	else:
		var side := _place_of(find.by[1]) - _place_of(find.by[0])
		find.at = find.at.lerp(middle + Vector3.UP * 0.5, 1.0 - exp(-14.0 * delta))
		if Vector2(side.x, side.z).length() > 0.4:
			find.yaw = lerp_angle(find.yaw, atan2(side.x, side.z), 1.0 - exp(-8.0 * delta))
	game.creatures.den.hear(find.at, KINDS[find.kind].loud * was.distance_to(find.at) * (1.0 if find.by.size() == 1 else 0.4))


func _fall(find: Dictionary, delta: float) -> void:
	find.fall += 9.8 * delta
	var drop: float = find.fall * delta
	var under := _floor(find.at + Vector3.UP * 0.3, drop + 0.3)
	if under[0] != -INF:
		_land_on(find, under)
		_changed()
	else:
		find.at.y = maxf(find.at.y - drop, Geo.BEDROCK)
		if find.at.y == Geo.BEDROCK:
			find.fall = -2.0


func scales() -> Vector3:
	return Geo.origin("quarry") + SCALES


func _pay(id: int) -> void:
	var kind: String = finds[id].kind
	if not game.world.pay_for_find(kind):
		return
	finds.erase(id)
	paid.append(id)
	_changed()
	var told := "The buyer takes the %s! The crew gets %s." % [KINDS[kind].title.to_lower(), pay_text(kind)]
	_paid(told)
	if _friends():
		_paid.rpc(told)


func pay_text(kind: String) -> String:
	var pay: Dictionary = game.world.pay_of(kind)
	var out: Array[String] = []
	for what: String in pay:
		out.append("%d %s" % [pay[what], what])
	return " and ".join(out)


# ---------------------------------------------------------------- Telling the others

func _friends() -> bool:
	return game.net.connected() and not multiplayer.get_peers().is_empty()


## Something was picked up, put down, paid for or landed.
func _changed() -> void:
	_weigh()
	if not game.net.is_guest and _friends():
		_all.rpc(finds, paid)


func _weigh() -> void:
	var weights := {}
	for id: int in finds:
		var find: Dictionary = finds[id]
		if find.on != 0:
			weights[find.on] = int(weights.get(find.on, 0)) + int(KINDS[find.kind].weight)
	_weights = weights
	game.world.set_burdens(weights)


@rpc("authority", "call_remote", "reliable")
func _all(now: Dictionary, done: Array[int]) -> void:
	if game.net.is_guest:
		finds = now
		paid = done
		_weigh()


@rpc("authority", "call_remote", "unreliable_ordered")
func _moves(news: Dictionary) -> void:
	if not game.net.is_guest:
		return
	for id: int in news:
		if finds.has(id):
			finds[id].at = news[id][0]
			finds[id].yaw = news[id][1]


@rpc("authority", "call_remote", "reliable")
func _paid(told: String) -> void:
	game.builder.message = told
	game.music_cues.play_cue("milestone")


# ---------------------------------------------------------------- What the player here sees and feels

## Both hands full: slower, no running or climbing, and no further from it than an arm's length.
func _hold_back() -> void:
	var mine := held_by(_me())
	if mine != _holding:
		_holding = mine
		game.builder.hands_full = mine != 0
		if mine != 0:
			game.builder.build_mode = false
	var player: CharacterBody3D = game.player
	player.load_pace = 0.0
	player.tether = Vector3.INF
	if mine == 0:
		return
	var hands: int = finds[mine].by.size()
	player.load_pace = DRAGGED if hands == 1 else CARRIED
	if hands > 1:
		player.tether = finds[mine].at
		player.tether_length = ARMS
	if player.riding:
		game.send({"c": "drop_find", "onto": 0, "p": player.position})


func _show(delta: float) -> void:
	for id: int in _bodies.keys():
		if not finds.has(id):
			_bodies[id].queue_free()
			_bodies.erase(id)
	for id: int in finds:
		var find: Dictionary = finds[id]
		if not _bodies.has(id):
			_bodies[id] = _body(id, find.kind)
		var body: AnimatableBody3D = _bodies[id]
		var free: bool = find.by.is_empty()
		# In somebody's hands it must not push them about.
		body.collision_layer = 1 if free else 0
		var to := Transform3D(Basis(Vector3.UP, _facing(id)), where(id))
		var eased: bool = not free or find.fall >= 0.0
		if eased and body.position.distance_to(to.origin) < 3.0:
			to = body.transform.interpolate_with(to, 1.0 - exp(-18.0 * delta))
		if not body.transform.is_equal_approx(to):
			body.transform = to
	for peer: int in game._avatars:
		var hauling := held_by(peer) != 0
		if hauling != (game._avatars[peer].job == "haul"):
			game._avatars[peer].job = "haul" if hauling else ""
		game._avatars[peer].lifting = _bodies[held_by(peer)] if hauling else null


func _body(id: int, kind: String) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.set_meta("tag", "find:%d" % id)
	var mesh := MeshInstance3D.new()
	mesh.mesh = Models.prop("find_" + kind)
	mesh.visibility_range_end = 140.0
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = KINDS[kind].size
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	body.add_child(shape)
	body.position = where(id)
	add_child(body)
	return body


## For the HUD, about the find under the crosshair.
func lines(tag: String) -> Array[String]:
	if _holding != 0:
		return [hint()]
	var id := int(tag.get_slice(":", 1))
	if not finds.has(id):
		return []
	var kind: String = finds[id].kind
	return [KINDS[kind].title, "Two can carry it, and one can drag it. Worth %s at the scales on the quarry rim." % pay_text(kind), "E   take hold"]


## What to do with the one in this player's hands. "" if there is none.
func hint() -> String:
	var onto: String = game.world.part(game.builder.aimed_id).get("k", "")
	var goal: Vector3 = scales() - game.player.position
	return "E   %s\n%s" % ["put it on the %s" % game.builder._name(game.builder.aimed_id) if onto in LOADS else "let go",
			"Put it down on the scales" if goal.length() < 8.0 else "To the scales on the quarry rim: %d m" % roundi(goal.length())]
