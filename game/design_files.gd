extends RefCounted
## Designs as files, to send to a friend. Each is one .json file in the player's designs folder.
## A file may come from anyone, so nothing in it is used as it is: `read` builds every part anew
## from the few fields a part has. The rules check the rest (bring_blueprint in stamps.rs).

const World := preload("res://world.gd")
const FOLDER := "user://designs"
const MARK := "goblinworks_design"
const BIGGEST := 400_000  # Bytes.
const MOST := 400  # Parts, as in stamps.rs.
const NUMBERS := ["len", "wid", "set"]
const WHOLE := ["yaw", "group", "on", "to", "from", "alt"]


## Writes a design, and gives back the path, or nothing if it could not be written.
static func write(title: String, parts: Array, folder := FOLDER) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join(named(title) + ".json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify({MARK: 1, "parts": parts}, "", true, true)):
		return ""
	return path


## The parts in a file, or the reason it can't be used: {"parts": []} or {"problem": ""}.
static func read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"problem": "That file can't be opened."}
	if file.get_length() > BIGGEST:
		return {"problem": "That file is too big to be a design."}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary or not (json.data as Dictionary).has(MARK):
		return {"problem": "That file is not a Goblinworks design."}
	var damaged := {"problem": "That design is damaged."}
	var raw: Variant = json.data.get("parts")
	if not raw is Array or raw.is_empty() or raw.size() > MOST:
		return damaged
	var parts: Array = []
	for one: Variant in raw:
		var part := _part(one, raw.size())
		if part.is_empty():
			return damaged
		parts.append(part)
	return {"parts": parts}


static func _part(raw: Variant, count: int) -> Dictionary:
	if not raw is Dictionary or not raw.get("k") is String or not World.KINDS.has(raw.k):
		return {}
	var part := {"k": raw.k, "up": raw.get("up") == true, "silk": false, "tier": 0}
	var at: Variant = raw.get("p")
	if not at is Array or at.size() != 3 or not at.all(_sound):
		return {}
	part["p"] = [float(at[0]), float(at[1]), float(at[2])]
	for key: String in NUMBERS:
		if not _sound(raw.get(key, 0.0)):
			return {}
		part[key] = float(raw.get(key, 0.0))
	for key: String in WHOLE:
		if not _sound(raw.get(key, 0)):
			return {}
		part[key] = int(raw.get(key, 0))
	var rods: Variant = raw.get("rods", [])
	if not rods is Array or rods.size() > count or not rods.all(_sound):
		return {}
	part["rods"] = rods.map(func(id: Variant) -> int: return int(id))
	return part


static func _sound(number: Variant) -> bool:
	return (number is float or number is int) and is_finite(number) and absf(number) < 1000.0


## A name made from a file's, or fit to be one.
static func named(title: String) -> String:
	var out := ""
	for letter: String in title.strip_edges().left(40):
		out += letter if letter.is_valid_identifier() or letter.is_valid_int() or letter in " -" else ""
	out = out.strip_edges()
	return out if out != "" else "design"
