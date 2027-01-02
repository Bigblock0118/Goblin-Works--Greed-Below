class_name CraftShow
extends Node3D
## What crafting looks like. At a workbench or an anvil the bag folds away, the player leans over the work
## and their own hands hammer it into shape, with a sound for every blow. What was made is theirs from
## the first moment (the rules have run by then), so this only ever shows it: a click makes another at
## once, and any key goes straight back to the bag.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const ArmsModels := preload("res://creatures/arms_models.gd")

const SURFACE := {"workbench": 0.58, "anvil": 0.583}  # How high the top of each is off its foot.
const REACH := 3.2  # Metres from which a goblin steps up to a bench. Further off, it is only heard.
const LEAN := 0.22  # Seconds to lean over the work, and to fold the bag away.
const BLOWS: Array[float] = [0.44, 0.72, 1.0]
const MADE := 1.06  # When the finished piece is picked up, how long it is looked at, and the way back.
const END := 1.72
const BACK := 0.2
const EYE := Vector3(0.0, 0.66, 0.44)  # From the work, with the player's side as +z.
const PIECE := 0.2  # How long a raw piece is on the bench, in metres.
const SHORT := {"hammer": 0.76, "mallet": 0.66}  # Tools for the bench are smaller than those for the field.
const HEAD := 0.26  # Where a tool's head is on its handle, and where the hand is.
const GRIP := -0.13
## What a job is like: the tool, its sounds with their pitch, and what flies off.
const WAYS := {
	"wood": {"tool": "mallet", "sound": "thwack", "pitch": 1.0, "flies": "oak_end"},
	"metal": {"tool": "hammer", "sound": "plate_clank", "pitch": 0.86, "flies": "sparks"},
	"stone": {"tool": "hammer", "sound": "thwack", "pitch": 1.45, "flies": "cut_stone"},
	"cloth": {"tool": "", "sound": "wood_creaking", "pitch": 1.7, "flies": ""},
}
const METALS := ["iron", "iron_ingot", "copper", "copper_ore", "silver", "silver_ore", "steel", "brass", "fittings", "iron_fittings", "mechanisms"]
const STONES := ["stone", "flint", "limestone", "clay", "raw_crystal", "crystal"]
const WOODS := ["timber", "planks", "sticks"]
## Stock that goes by another name among the goods.
const LOOKS := {"iron": "iron_ingot", "copper": "copper_ingot", "silver": "silver_ingot", "steel": "steel_ingot", "braided_cable": "cable"}

var builder
var world
var sounds
var again: Callable  # Makes another of the same. True if that worked.
var on_turn: Callable  # Called with true as it starts, and false as it ends.
var on_made: Callable  # The moment the piece is finished.

var _on := false
var _time := 0.0
var _count := 1
var _way := "wood"
var _struck := 0
var _made := false
var _from := Transform3D.IDENTITY  # Where the camera was, in its parent.
var _spot := Transform3D.IDENTITY  # The middle of the work, with +z towards the player and +x to their right.
var _raw: Array[MeshInstance3D] = []
var _piece := MeshInstance3D.new()
var _piece_size := 1.0
var _is_tool := false
var _hot := false  # Iron from the fire, on an anvil. It glows, and cools as it is worked.
var _heat := StandardMaterial3D.new()
var _later: Array[Dictionary] = []  # Blows still to be heard from other goblins.
var _screen := CanvasLayer.new()
var _says := UiKit.label("", 17)


func _ready() -> void:
	_piece.visible = false
	_heat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_heat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_heat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(_piece)
	_screen.layer = 9
	_screen.visible = false
	add_child(_screen)
	var catcher := Control.new()
	catcher.theme = UiKit.theme()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(_clicked)
	_screen.add_child(catcher)
	var tag := UiKit.boxed(_says)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tag.offset_bottom = -28
	catcher.add_child(tag)


func is_on() -> bool:
	return _on


## What kind of work a recipe is, from what goes into it.
static func way_of(rec: Dictionary, needs: Array) -> String:
	if needs.any(func(id: String) -> bool: return id in METALS):
		return "metal"
	if str(rec.get("tool_key", "")) in ["pick", "axe"] or needs.any(func(id: String) -> bool: return id in STONES) and not needs.any(func(id: String) -> bool: return id in WOODS):
		return "stone"
	return "wood" if needs.any(func(id: String) -> bool: return id in WOODS) else "cloth"


## What a recipe's picture in the bag is made from.
static func mesh_of(picture: String) -> Mesh:
	if picture.begins_with("gear_"):
		return GoblinGear.model(picture.trim_prefix("gear_"))
	if picture.begins_with("tool_"):
		var kind := picture.trim_prefix("tool_")
		return ArmsModels.mesh(kind) if ArmsModels.has(kind) else Models.tool("torch_item" if kind == "torch" else kind)
	return Items.mesh(picture) if picture in Items.ALL else null


## The top of the bench to work at: the nearest one in reach, or an anvil if the job needs one.
## {at, kind, long: which way it runs}, or nothing.
static func bench_near(in_world: World, at: Vector3, needs_anvil: bool) -> Dictionary:
	var best := {}
	var nearest := REACH
	var tops: Array[Dictionary] = []
	if not needs_anvil:
		for camp: String in Geo.BENCHES:
			tops.append({"at": Geo.origin(camp) + Geo.BENCHES[camp] + Vector3.UP * (SURFACE.workbench - 0.5), "kind": "workbench", "long": Vector3.BACK})
	for id: int in in_world.ids():
		var kind: String = in_world.part(id).get("k", "")
		if kind == "anvil" or kind == "workbench" and not needs_anvil:
			var pose: Transform3D = in_world.pose(id)
			tops.append({"at": pose * Vector3(0, SURFACE[kind] - World.KINDS[kind].size.y / 2.0, 0), "kind": kind, "long": pose.basis.x})
	for top in tops:
		var away: float = at.distance_to(top.at)
		if away < nearest:
			nearest = away
			best = top
	return best


## Starts on a recipe that has just been made. `picture` is its picture in the bag and `needs` what went
## into it. False if there is no bench to do it at; then it is only heard.
func begin(rec: Dictionary, picture: String, needs: Array) -> bool:
	_way = way_of(rec, needs)
	var mesh := mesh_of(picture)
	var bench := bench_near(world, builder.player.global_position, rec.get("station", "") == "anvil")
	if bench.is_empty() or mesh == null or builder.player.riding:
		if not _on:
			_hear(builder.player.global_position)
			return false
	if _on:
		_count += 1
		_time = LEAN  # The bag is out of the way already.
	else:
		_on = true
		_count = 1
		_time = 0.0
		var camera: Camera3D = builder.player.camera
		_from = camera.transform
		var side: Vector3 = (camera.global_position - bench.at) * Vector3(1, 0, 1)
		var across := ((bench.long as Vector3) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
		side = across if across.dot(side) >= 0.0 else -across  # The long side nearest to them.
		_spot = Transform3D(Basis(Vector3.UP.cross(side), Vector3.UP, side), bench.at)
		if on_turn.is_valid():
			on_turn.call(true)
	_struck = 0
	_made = false
	_hot = bench.kind == "anvil" and _way == "metal"
	_lay_out(mesh, needs, picture.begins_with("tool_") and not ArmsModels.has(picture.trim_prefix("tool_")))
	_say()
	_screen.visible = true
	return true


func stop() -> void:
	if not _on:
		return
	if not _made:
		_finish()
	_on = false
	_screen.visible = false
	_piece.visible = false
	for raw in _raw:
		raw.queue_free()
	_raw.clear()
	builder.player.camera.transform = _from
	builder._hand_kind = ""  # So that it takes up its own tool again.
	if on_turn.is_valid():
		on_turn.call(false)


## Another goblin is at work over there. Their blows are heard as they fall.
func hear(at: Vector3, way: String) -> void:
	if not WAYS.has(way) or _later.size() > 24:
		return
	for blow in BLOWS:
		_later.append({"at": at, "way": way, "in": blow})


func _clicked(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_LEFT and _time < END:
		if not again.is_valid() or not again.call():
			stop()
	elif click.button_index == MOUSE_BUTTON_RIGHT:
		stop()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _on and key != null and key.pressed and not key.echo:
		get_viewport().set_input_as_handled()
		stop()


func _process(delta: float) -> void:
	for blow in _later:
		blow.in -= delta
		if blow.in <= 0.0:
			_sound(blow.way, blow.at)
	_later = _later.filter(func(blow: Dictionary) -> bool: return blow.in > 0.0)
	if not _on:
		return
	_time += delta
	while _struck < BLOWS.size() and _time >= BLOWS[_struck]:
		_struck += 1
		_strike()
	if _time >= MADE and not _made:
		_finish()
	if _time >= END + BACK:
		stop()
		return
	_show_work()
	_pose_hands()


# ------------------------------------------------------------ The piece

func _lay_out(mesh: Mesh, needs: Array, is_tool: bool) -> void:
	for raw in _raw:
		raw.queue_free()
	_raw.clear()
	for id: String in needs:
		var item: String = LOOKS.get(id, id)
		if not item in Items.ALL or _raw.size() == 3:
			continue
		var raw := MeshInstance3D.new()
		raw.mesh = Items.mesh(item)
		raw.material_overlay = _heat if _hot and id in METALS else null
		add_child(raw)
		_raw.append(raw)
	_piece.mesh = mesh
	_is_tool = is_tool
	var size := mesh.get_aabb().size
	_piece_size = (0.46 if is_tool else 0.27) / maxf(size.x, maxf(size.y, size.z))
	_show_work()


func _strike() -> void:
	_sound(_way, _spot.origin)
	var flies: String = WAYS[_way].flies
	if flies != "":
		_chips(_spot.origin + Vector3.UP * 0.04, flies)


func _finish() -> void:
	_made = true
	if on_made.is_valid():
		on_made.call()


func _show_work() -> void:
	# Each blow flattens the raw pieces a little and drives them together. After the second one the
	# thing itself is there, still flat, and the third brings it up.
	var squash := 0.0
	for blow in BLOWS:
		if _time >= blow:
			squash = maxf(squash, exp(-(_time - blow) * 16.0))
	_heat.albedo_color = Color(1.0, 0.3, 0.06, 0.75 * clampf(1.0 - _time / (MADE + 0.3), 0.0, 1.0))
	_piece.material_overlay = _heat if _hot and _time < MADE + 0.3 else null
	var drawn_in := 1.0 - 0.3 * _struck
	var places: Array[Vector3] = [Vector3(0.0, 0, 0.0), Vector3(0.15, 0, -0.1), Vector3(-0.1, 0, -0.16)]
	for i in _raw.size():
		var raw := _raw[i]
		raw.visible = _struck < 2
		var box := raw.mesh.get_aabb()
		var size := PIECE / maxf(box.size.x, maxf(box.size.y, box.size.z))
		var flat := Vector3(1.0 + squash * 0.15, (1.0 - 0.18 * _struck) * (1.0 - squash * 0.25), 1.0 + squash * 0.15) * size
		var middle := box.get_center()
		raw.global_transform = _spot * Transform3D(Basis(Vector3.UP, 0.5 + i * 1.9) * Basis.from_scale(flat),
				places[i] * drawn_in) * Transform3D(Basis.IDENTITY, Vector3(-middle.x, -box.position.y, -middle.z))
	_piece.visible = _struck >= 2
	if not _piece.visible:
		return
	var up := smoothstep(MADE, MADE + 0.2, _time)
	var away := smoothstep(END, END + BACK, _time)
	var shape := 0.55 if _struck < 3 else 1.0
	var hop := 1.0 + 0.1 * sin(clampf((_time - MADE) / 0.24, 0.0, 1.0) * PI)
	var grown := Vector3(1.0 + squash * 0.1, shape * (1.0 - squash * 0.25), 1.0 + squash * 0.1) * _piece_size * hop * (1.0 - away * 0.5)
	# A tool lies on its side along the bench, head to the left, and is then held up to be looked at.
	var lying := Basis(Vector3.UP, Vector3.LEFT, Vector3.BACK) if _is_tool else Basis(Vector3.UP, 0.4)
	var turned := Basis(Vector3.RIGHT, 0.75 * up) * Basis(Vector3.UP, (0.35 if _is_tool else 0.9) * up) * lying
	var middle := _piece.mesh.get_aabb().get_center()
	var box := Transform3D(lying, Vector3.ZERO) * _piece.mesh.get_aabb()
	var rest := Vector3(0, box.size.y * 0.5 * _piece_size * shape, 0)
	var at := rest.lerp(Vector3(0.0, 0.24, 0.1), up) + Vector3(0, -0.25, 0.2) * away
	_piece.global_transform = _spot * Transform3D(Basis.from_scale(grown) * turned if up == 0.0 else turned * Basis.from_scale(Vector3.ONE * grown.x), at) * Transform3D(Basis.IDENTITY, -middle)


# ------------------------------------------------------------ The eyes and the hands

## builder.gd leaves the hands alone while the work is on.
func _pose_hands() -> void:
	var camera: Camera3D = builder.player.camera
	var at_work := _spot * Transform3D(Basis.looking_at(Vector3(0, 0.04, 0.02) - EYE), EYE)
	var lean := smoothstep(0.0, LEAN, _time) - smoothstep(END, END + BACK, _time)
	var home: Transform3D = (camera.get_parent() as Node3D).global_transform * _from
	camera.global_transform = home.interpolate_with(at_work, lean)
	builder._arms.visible = true
	builder._arms.scale = Vector3.ONE
	builder._hold_both = 0.0
	builder._fp_goblin.position = Vector3(0, -0.96, -0.1)
	builder._fp_goblin.rotation.z = 0.0
	# Hands come up into the picture with the lean, and drop out of it at the end.
	var low := Vector3(0, -0.35, 0.3) * (1.0 - lean)
	var into := at_work.affine_inverse() * _spot  # Posed for the eye over the work, so that they arrive with it.
	var tool: String = WAYS[_way].tool
	var done := smoothstep(MADE, MADE + 0.2, _time)
	builder._hand_tool.visible = tool != ""
	if tool == "":
		_twist(into, low, done)
		return
	if builder._hand_kind != "craft_" + tool:
		builder._hand_kind = "craft_" + tool
		builder._hand_tool.mesh = Models.tool(tool)
	var short: float = SHORT[tool]
	var raised := _raised()
	var face := 0.15 if tool == "mallet" else 0.098  # From the handle to the striking face.
	var along := Vector3(-0.8, 0.0, -0.6)  # From the hand to the head, as it lands.
	var head := Vector3(0.0, 0.05 + face * short, 0.0)
	var hand := head - along * (HEAD - GRIP) * short
	var turn := Basis(along.cross(Vector3.UP), raised * 0.9)
	hand += Vector3(0.03, 0.1, 0.05) * raised + Vector3(0.2, -0.05, 0.1) * done
	var held := turn * Basis(along.cross(Vector3.UP), along, Vector3.UP)
	builder._hand_tool.transform = into * Transform3D(held, hand + low - held.y * GRIP * short).scaled_local(Vector3.ONE * short)
	builder._hold_with("right", into * (hand + low), into.basis * held.y, into.basis * -held.z)
	# The other hand steadies the work, and lifts it when it is done.
	var jolt := 0.0
	for blow in BLOWS:
		if _time >= blow:
			jolt = exp(-(_time - blow) * 18.0)
	var steady := Vector3(-0.17, 0.05 + jolt * 0.012, 0.05).lerp(Vector3(-0.12, 0.17, 0.14), done)
	builder._hold_with("left", into * (steady + low), into.basis * Vector3(0.94, 0.1, -0.3).normalized(), into.basis * Vector3(0.1, -0.45, -0.9))


## Two hands wring and pull a cord or a cloth tight.
func _twist(into: Transform3D, low: Vector3, done: float) -> void:
	var pull := 0.0
	for blow in BLOWS:
		pull = maxf(pull, smoothstep(blow - 0.16, blow, _time) - smoothstep(blow, blow + 0.14, _time))
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		var at := Vector3(out * (0.11 + pull * 0.06), 0.05 + pull * 0.06, 0.05).lerp(Vector3(out * 0.13, 0.2, 0.13), done)
		var thumb := Vector3(-out, 0.25 * pull, -0.15 * out * pull).normalized()
		var wring := Basis(Vector3.RIGHT, out * (0.5 - pull) * 0.8 * (1.0 - done))
		builder._hold_with(side, into * (at + low), into.basis * thumb, into.basis * (wring * Vector3(0, -0.45, -0.9)))


## How far the hammer is up, from 0 on the work to 1: a quick lift, a faster drop, and a bounce.
func _raised() -> float:
	var before := 0.25
	for blow in BLOWS:
		if _time < blow:
			var lift := smoothstep(blow - 0.24, blow - 0.08, _time)
			var drop := clampf((_time - blow + 0.08) / 0.08, 0.0, 1.0)
			return lerpf(before, 1.0, lift) * (1.0 - drop * drop)
		before = 0.22 * smoothstep(blow, blow + 0.04, _time)
	return before


# ------------------------------------------------------------ Sounds, chips and words

## A few quick blows for what is made by hand, away from a bench.
func _hear(at: Vector3) -> void:
	for i in 2:
		_later.append({"at": at + Vector3.UP * 0.8, "way": _way, "in": 0.16 * i})


func _sound(way: String, at: Vector3) -> void:
	if sounds != null:
		sounds._play_at(WAYS[way].sound, at, float(WAYS[way].pitch) * randf_range(0.94, 1.06))


func _chips(at: Vector3, look: String) -> void:
	var chips := chips_of(look)
	chips.position = at
	add_child(chips)
	chips.emitting = true
	chips.finished.connect(chips.queue_free)


## What flies off at a blow: sparks, or splinters and crumbs of what is being worked.
static func chips_of(look: String) -> CPUParticles3D:
	var chips := CPUParticles3D.new()
	var bit := BoxMesh.new()
	var hot := look == "sparks"
	bit.size = Vector3(0.004, 0.024, 0.004) if hot else Vector3(0.009, 0.014, 0.004)
	chips.mesh = bit
	chips.material_override = Art.material("embers" if hot else look)
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chips.one_shot = true
	chips.emitting = false
	chips.explosiveness = 1.0
	chips.amount = 20 if hot else 9
	chips.lifetime = 0.4
	chips.direction = Vector3.UP
	chips.spread = 75.0
	chips.gravity = Vector3(0, -7.0, 0)
	chips.initial_velocity_min = 0.7
	chips.initial_velocity_max = 1.9
	chips.particle_flag_align_y = true
	chips.scale_amount_min = 0.5
	chips.scale_amount_max = 1.2
	return chips


func _say() -> void:
	_says.text = ("x %d    " % _count if _count > 1 else "") + "Click: make another    Any key: back to the bag"
