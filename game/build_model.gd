extends RefCounted
## What has been built, kept apart from how it is drawn or controlled.
## Save/load, undo and (later) co-op all go through here.

signal part_added(id: int, part: Dictionary)
signal part_removed(id: int)

# Placeholder sizes and costs, to be tuned by playtesting.
const KINDS := {
	"beam": {"size": Vector3(3.0, 0.2, 0.2), "cost": 1},
	"deck": {"size": Vector3(2.0, 0.15, 2.0), "cost": 2},
}
const START_TIMBER := 60

## id -> {kind: String, position: Vector3, yaw: int (degrees), upright: bool}
var parts: Dictionary = {}
var _next_id := 1
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []


static func part_basis(yaw: int, upright: bool) -> Basis:
	var tilt := Basis(Vector3.BACK, PI / 2.0) if upright else Basis.IDENTITY
	return Basis(Vector3.UP, deg_to_rad(yaw)) * tilt


## Derived from the parts, so the stock can never drift out of step with the build.
func timber_left() -> int:
	var used := 0
	for part: Dictionary in parts.values():
		used += int(KINDS[part.kind].cost)
	return START_TIMBER - used


## Returns the new part's id, or 0 if there is not enough timber.
func place(part: Dictionary) -> int:
	if timber_left() < int(KINDS[part.kind].cost):
		return 0
	var id := _next_id
	_next_id += 1
	_record({"added": true, "id": id, "part": part.duplicate()})
	return id


func remove(id: int) -> bool:
	if not parts.has(id):
		return false
	_record({"added": false, "id": id, "part": parts[id]})
	return true


func undo() -> bool:
	if _undo.is_empty():
		return false
	var action: Dictionary = _undo.pop_back()
	_apply(action, false)
	_redo.append(action)
	return true


func redo() -> bool:
	if _redo.is_empty():
		return false
	var action: Dictionary = _redo.pop_back()
	_apply(action, true)
	_undo.append(action)
	return true


func save_to(path: String) -> bool:
	var saved: Array = []
	for part: Dictionary in parts.values():
		var at: Vector3 = part.position
		saved.append({"kind": part.kind, "position": [at.x, at.y, at.z], "yaw": part.yaw, "upright": part.upright})
	# Write beside the real file first, so a failed write cannot destroy the old save.
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": 1, "parts": saved}, "\t", true, true))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


## Replaces the build with the saved one. A missing or damaged file changes nothing.
func load_from(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return false
	var data: Variant = json.data
	if not data is Dictionary or data.get("version") != 1.0 or not data.get("parts") is Array:
		return false
	var loaded: Array[Dictionary] = []
	var cost := 0
	for entry: Variant in data.parts:
		if not _is_valid(entry):
			return false
		var at: Array = entry.position
		loaded.append({"kind": entry.kind, "position": Vector3(at[0], at[1], at[2]), "yaw": int(entry.yaw), "upright": entry.upright})
		cost += int(KINDS[entry.kind].cost)
	if cost > START_TIMBER:
		return false
	for id: int in parts.keys():
		parts.erase(id)
		part_removed.emit(id)
	for part in loaded:
		_apply({"added": true, "id": _next_id, "part": part}, true)
		_next_id += 1
	_undo.clear()
	_redo.clear()
	return true


func _is_valid(entry: Variant) -> bool:
	if not entry is Dictionary or not entry.get("kind") is String or not KINDS.has(entry.kind):
		return false
	var at: Variant = entry.get("position")
	if not at is Array or at.size() != 3 or not at.all(func(v: Variant) -> bool: return v is float):
		return false
	return entry.get("yaw") is float and entry.get("upright") is bool


func _record(action: Dictionary) -> void:
	_apply(action, true)
	_undo.append(action)
	_redo.clear()


func _apply(action: Dictionary, forward: bool) -> void:
	var id: int = action.id
	if action.added == forward:
		parts[id] = action.part
		part_added.emit(id, action.part)
	else:
		parts.erase(id)
		part_removed.emit(id)
