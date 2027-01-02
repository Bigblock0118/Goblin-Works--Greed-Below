extends GoblinFactory
## The whole game state and every rule that changes it. `data` is what gets saved
## and sent to co-op players; every player action is a command passed to execute().
##
## The rules themselves are in Rust, in ../factory. This adds the map and
## saving to disk. Read a machine with part(), state() and pose().

const Geo := preload("res://geo.gd")

const LAND_LIMIT := 32 * 1024 * 1024  # Bytes. More than every site dug through.

static var KINDS := _kinds()  # Size of each kind.
static var FEEDS: Dictionary = GoblinFactory.rules().feeds
static var SETTINGS: Dictionary = GoblinFactory.rules().settings  # Default, minimum, maximum, step.

static var LENGTHS: Dictionary = GoblinFactory.rules().lengths  # Shortest and longest it can be cut.

static var NEEDS: Dictionary = GoblinFactory.rules().needs  # Least rpm, most rpm, power for each rpm.

static var TITLES: Dictionary = GoblinFactory.rules().titles

## The whole state, copied out of the rules each time. For a few totals, use stock().
var data: Dictionary:
	get:
		return read_all()
	set(value):
		if not restore(value):
			push_error("The factory was given a state it cannot read.")
## Goes up when all digging is replaced at once, so that guests get the new land.
var land_epoch := 0
var save_path := "user://goblinworks.json"


func _init() -> void:
	var sites: Array[Dictionary] = []
	var land: Array[Dictionary] = []
	for site: String in Geo.SITES:
		land.append_array(Geo.land(site))
		sites.append({"name": site, "origin": Geo.origin(site), "boxes": Geo.static_boxes(site)})
	set_up({"spacing": Geo.SITE_SPACING, "sites": sites, "land": land, "ore_site": "quarry", "ore_zone": Geo.ORE_ZONE, "webs": Geo.WEBS})


static func _kinds() -> Dictionary:
	var out := {}
	var sizes: Dictionary = GoblinFactory.rules().sizes
	for kind: String in sizes:
		out[kind] = {"size": sizes[kind]}
	return out


## What players call a kind of part.
static func title(kind: String) -> String:
	return TITLES.get(kind, kind)


## Applies one player command. Returns "" on success, otherwise the reason it was refused.
func execute(c: Dictionary) -> String:
	match c.get("c", ""):
		"save": return "" if save_game() else "Save failed."
		"load": return "" if load_game() else "No usable save found."
	return run_command(c)


func save_game() -> bool:
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	var save := data.duplicate()
	var land := pack_land()
	if not land.is_empty():
		save.land = Marshalls.raw_to_base64(land)
	file.store_string(JSON.stringify(save, "\t", false, true))
	file.close()
	if FileAccess.file_exists(save_path):
		var prev_bytes: PackedByteArray = FileAccess.get_file_as_bytes(save_path)
		if not prev_bytes.is_empty():
			var bak := FileAccess.open(save_path + ".bak", FileAccess.WRITE)
			if bak != null:
				bak.store_buffer(prev_bytes)
				bak.close()
	return DirAccess.rename_absolute(save_path + ".tmp", save_path) == OK


## A missing or damaged save changes nothing.
func load_game() -> bool:
	return _load_from(save_path)


## Restores the previous rolling save backup (.bak) when requested.
func load_backup() -> bool:
	return _load_from(save_path + ".bak")


func _load_from(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return false
	if not json.data is Dictionary:
		return false
	var land := PackedByteArray()
	if json.data.has("land"):
		land = Marshalls.base64_to_raw(str(json.data.land))
		if land.is_empty():
			return false
	var before := land_save()
	if not unpack_land(land):
		return false
	if not restore(json.data):
		land_restore(before)
		return false
	land_epoch += 1
	forget_history()
	return true


## Everything that was dug, small enough to save and send. Empty if nothing was.
func pack_land() -> PackedByteArray:
	var all := land_save()
	return all if all.is_empty() else all.compress(FileAccess.COMPRESSION_GZIP)


## False, with nothing changed, if it is damaged.
func unpack_land(packed: PackedByteArray) -> bool:
	if packed.is_empty():
		return land_restore(packed)
	var all := packed.decompress_dynamic(LAND_LIMIT, FileAccess.COMPRESSION_GZIP)
	return not all.is_empty() and land_restore(all)
