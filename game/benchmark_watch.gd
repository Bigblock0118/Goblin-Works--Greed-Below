extends Node
## Says what the game was doing in a long frame, for benchmark.gd. It times the parts of each frame
## and counts what was made or used for the first time in it. It changes nothing in the game.

const MADE := {  # The renderer's counts of shaders it had to prepare.
	"canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	"surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	"background": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
}
const PARTS := {
	"physics_ms": "the rules, creatures and the ground",
	"scripts_ms": "goblins, moving parts and the HUD",
	"drawing_ms": "drawing",
	"other_ms": "the engine or the computer",
}
## Where the time between those parts went, by the part that it came after.
const GAPS := {
	"physics_ms": "collisions",
	"scripts_ms": "timers and freeing",
	"drawing_ms": "sound, Windows and waiting",
}
const PLAIN := ["Node3D", "StaticBody3D", "CollisionShape3D", "MeshInstance3D", "BoneAttachment3D", "Skeleton3D", "PhysicalBoneSimulator3D"]

var _last := Last.new()
var _usec := {"physics_ms": 0, "scripts_ms": 0, "drawing_ms": 0}
var _gaps := {"physics_ms": 0, "scripts_ms": 0, "drawing_ms": 0}
var _from := 0
var _until := 0  # When the last part ended.
var _after := ""  # Which part that was.
var _ticks := 0
var _added: Dictionary = {}  # Script or class name -> how many nodes of it came
var _nodes := 0
var _was: Dictionary = {}


## Runs after everything else in the same step.
class Last:
	extends Node
	var physics: Callable
	var process: Callable

	func _ready() -> void:
		process_priority = 100000
		process_physics_priority = 100000

	func _physics_process(_delta: float) -> void:
		physics.call()

	func _process(_delta: float) -> void:
		process.call()


func _ready() -> void:
	process_priority = -100000
	process_physics_priority = -100000
	_last.physics = _ended.bind("physics_ms")
	_last.process = _ended.bind("scripts_ms")
	add_child(_last)
	get_tree().node_added.connect(_on_added)
	RenderingServer.frame_pre_draw.connect(_began)
	RenderingServer.frame_post_draw.connect(_ended.bind("drawing_ms"))
	_was = _counts()


func _physics_process(_delta: float) -> void:
	_ticks += 1
	_began()


func _process(_delta: float) -> void:
	_began()


func _began() -> void:
	_from = Time.get_ticks_usec()
	if _after != "":
		_gaps[_after] += _from - _until


func _ended(part: String) -> void:
	_until = Time.get_ticks_usec()
	_after = part
	_usec[part] += _until - _from


func _on_added(node: Node) -> void:
	_nodes += 1
	var script := node.get_script() as Script
	var title := script.resource_path.get_file().get_basename() if script != null and script.resource_path != "" else node.get_class()
	_added[title] = int(_added.get(title, 0)) + 1


func _counts() -> Dictionary:
	var out := {"pictures_kb": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1024}
	for kind: String in MADE:
		out[kind] = RenderingServer.get_rendering_info(MADE[kind])
	return out


## What happened since the last call, in a frame that took `ms`.
func take(ms: float) -> Dictionary:
	var now := _counts()
	var out := {"ms": ms, "ticks": _ticks, "nodes": _nodes, "added": _added.duplicate(), "shaders": {}}
	var known := 0.0
	for part: String in _usec:
		out[part] = _usec[part] / 1000.0
		known += out[part]
		_usec[part] = 0
	out.other_ms = maxf(0.0, ms - known)
	out.after = {}
	for part: String in _gaps:
		out.after[part] = _gaps[part] / 1000.0
		_gaps[part] = 0
	for kind: String in MADE:
		if now[kind] != _was[kind]:
			out.shaders[kind] = now[kind] - _was[kind]
	out.pictures_kb = now.pictures_kb - _was.pictures_kb
	_was = now
	_ticks = 0
	_nodes = 0
	_added.clear()
	return out


## One line about a long frame, for the report.
static func text_of(frame: Dictionary) -> String:
	var most := "other_ms"
	for part: String in PARTS:
		if frame[part] > frame[most]:
			most = part
	var what := PackedStringArray()
	if most == "other_ms" and frame.has("after"):
		var longest := "physics_ms"
		for part: String in GAPS:
			if frame.after[part] > frame.after[longest]:
				longest = part
		what.append("mostly %s" % GAPS[longest])
	var shaders := 0
	for kind: String in frame.shaders:
		shaders += int(frame.shaders[kind])
	if shaders > 0:
		what.append("%d shaders prepared" % shaders)
	if frame.pictures_kb > 1024:
		what.append("%d MB of pictures loaded" % (frame.pictures_kb / 1024))
	var fresh: Array = frame.added.keys().filter(func(title: String) -> bool: return not title in PLAIN)
	if not fresh.is_empty():
		what.append("new: " + ", ".join(fresh.slice(0, 4)))
	elif frame.nodes > 0:
		what.append("%d new objects" % frame.nodes)
	return "%5.0f ms, %.0f of it %s%s" % [frame.ms, frame[most], PARTS[most], "" if what.is_empty() else " (%s)" % "; ".join(what)]
