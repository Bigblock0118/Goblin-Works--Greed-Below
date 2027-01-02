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
static var ARMFUL: int = GoblinFactory.rules().armful  # The most mined ore that fits in a goblin's arms, in a campaign.

## The whole state, copied out of the rules each time. For a few totals, use stock().
var data: Dictionary:
	get:
		return read_all()
	set(value):
		if not restore(value):
			push_error("The factory was given a state it cannot read.")
## Goes up when all digging is replaced at once, so that guests get the new land.
var land_epoch := 0
## Whose arms my_ore() looks in: this player, by peer id. The host is 1.
var who := 1
var save_path := "user://goblinworks.json"
var session: Dictionary = {}
const IN_THE_WAY := "The old works stand there."

var write_session: Callable
var apply_session: Callable


func _init() -> void:
	var sites: Array[Dictionary] = []
	var land: Array[Dictionary] = []
	for site: String in Geo.SITES:
		land.append_array(Geo.land(site))
		sites.append({"name": site, "origin": Geo.origin(site), "boxes": Geo.static_boxes(site)})
	set_up({"spacing": Geo.SITE_SPACING, "sites": sites, "land": land, "carves": Geo.carves(), "trails": Geo.trails(), "footprints": Geo.footprints(), "valley": true, "ore_site": "quarry", "ore_zone": Geo.ORE_ZONE, "seams": Geo.seams(), "webs": Geo.WEBS})


static func _kinds() -> Dictionary:
	var out := {}
	var sizes: Dictionary = GoblinFactory.rules().sizes
	for kind: String in sizes:
		out[kind] = {"size": sizes[kind]}
	return out


## What players call a kind of part.
static func title(kind: String) -> String:
	return TITLES.get(kind, kind)


## The mined ore that this player carries. Everybody else's is in stock().raw_ore too.
func my_ore() -> int:
	return carried(who)


## Why a part can't go there, or "" if it can.
func why_not(place: Dictionary) -> String:
	return IN_THE_WAY if _taken(place) else place_problem(place)


func _taken(place: Dictionary) -> bool:
	return GreatWorks.fills(place.get("p", Vector3.INF)) and GreatWorks.stands(self)


## Applies one player command. Returns "" on success, otherwise the reason it was refused.
func execute(c: Dictionary, actor := 1) -> String:
	match c.get("c", ""):
		"save": return "" if save_game() else "Save failed."
		"load": return "" if load_game() else "No usable save found."
		"place":
			if _taken(c):
				return IN_THE_WAY
	var err: String = run_command_as(c, actor)
	if take_land_rewound():
		land_epoch += 1
	return err


func save_game() -> bool:
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	var save := data.duplicate()
	if write_session.is_valid():
		var captured: Variant = write_session.call()
		if captured is Dictionary:
			session = (captured as Dictionary).duplicate(true)
	if not session.is_empty():
		save.session = session.duplicate(true)
	var land := pack_land()
	if not land.is_empty():
		save.land = Marshalls.raw_to_base64(land)
	var written := file.store_string(JSON.stringify(save, "\t", false, true))
	file.close()
	if not written:
		return false  # The disk is full, say. The last save stays as it was.
	if FileAccess.file_exists(save_path):
		var prev_bytes: PackedByteArray = FileAccess.get_file_as_bytes(save_path)
		# A damaged file must not take the place of a good backup.
		if _is_save(prev_bytes.get_string_from_utf8()):
			var bak := FileAccess.open(save_path + ".bak", FileAccess.WRITE)
			if bak != null:
				bak.store_buffer(prev_bytes)
				bak.close()
	return DirAccess.rename_absolute(save_path + ".tmp", save_path) == OK


static func _is_save(text: String) -> bool:
	var json := JSON.new()
	return json.parse(text) == OK and json.data is Dictionary and json.data.has("parts") and json.data.has("state")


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
		var raw_b64 := str(json.data.land)
		if not _valid_base64(raw_b64):
			return false
		land = Marshalls.base64_to_raw(raw_b64)
		if land.is_empty():
			return false
	var before := land_save()
	if not unpack_land(land):
		return false
	if json.data.get("session") is Dictionary and TutorialLand.is_old(json.data.session):
		land_restore(TutorialLand.without_old(land_save()))
	if not restore(json.data):
		land_restore(before)
		return false
	session = (json.data.get("session", {}) as Dictionary).duplicate(true) if json.data.get("session") is Dictionary else {}
	if apply_session.is_valid():
		apply_session.call(session)
	land_epoch += 1
	forget_history()
	return true


## Pre-validates Base64 before calling Marshalls so damaged saves don't emit C++ errors.
static func _valid_base64(text: String) -> bool:
	var n: int = text.length()
	if n == 0 or n % 4 != 0:
		return false
	var pad: int = 0
	if text.ends_with("=="):
		pad = 2
	elif text.ends_with("="):
		pad = 1
	for i: int in n - pad:
		var ch: int = text.unicode_at(i)
		var ok: bool = (ch >= 65 and ch <= 90) or (ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57) or ch == 43 or ch == 47
		if not ok:
			return false
	if pad > 0:
		var prev: int = _b64_val(text.unicode_at(n - pad - 1))
		if prev < 0:
			return false
		if pad == 2 and (prev & 0x0f) != 0:
			return false
		if pad == 1 and (prev & 0x03) != 0:
			return false
	return true


static func _b64_val(ch: int) -> int:
	if ch >= 65 and ch <= 90: return ch - 65
	if ch >= 97 and ch <= 122: return ch - 71
	if ch >= 48 and ch <= 57: return ch + 4
	if ch == 43: return 62
	if ch == 47: return 63
	return -1


## Pre-validates gzip header and Land::save() trailer size (multiple of 4108 bytes).
static func _valid_gzip_land(packed: PackedByteArray) -> bool:
	if packed.size() < 18:
		return false
	if packed[0] != 0x1f or packed[1] != 0x8b or packed[2] != 0x08:
		return false
	var isize: int = packed.decode_u32(packed.size() - 4)
	if isize <= 0 or isize > LAND_LIMIT or (isize % 4108) != 0:
		return false
	return true


## Everything that was dug, small enough to save and send. Empty if nothing was.
func pack_land() -> PackedByteArray:
	var all := land_save()
	return all if all.is_empty() else all.compress(FileAccess.COMPRESSION_GZIP)


## False, with nothing changed, if it is damaged.
func unpack_land(packed: PackedByteArray) -> bool:
	if packed.is_empty():
		return land_restore(packed)
	if not _valid_gzip_land(packed):
		return false
	var all := packed.decompress_dynamic(LAND_LIMIT, FileAccess.COMPRESSION_GZIP)
	return not all.is_empty() and land_restore(all)
