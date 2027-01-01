extends GoblinFactory
## The whole game state and every rule that changes it. `data` is what gets saved
## and sent to co-op players; every player action is a command passed to execute().
##
## The rules themselves are in Rust, in ../factory. This adds the map, the colours and
## saving to disk. Read a machine with part(), state() and pose().

const Geo := preload("res://geo.gd")

const COLORS := {
	"beam": Color(0.42, 0.26, 0.12), "deck": Color(0.55, 0.36, 0.17), "hinge": Color(0.2, 0.2, 0.22),
	"ram": Color(0.75, 0.45, 0.2), "winch": Color(0.25, 0.25, 0.3), "wheel": Color(0.2, 0.4, 0.6),
	"miner": Color(0.6, 0.2, 0.15), "crusher": Color(0.35, 0.35, 0.35), "smelter": Color(0.8, 0.35, 0.05),
	"chest": Color(0.7, 0.6, 0.15), "bin": Color(0.35, 0.22, 0.1),
}
static var KINDS := _kinds()  # Size and color of each kind.
static var FEEDS: Dictionary = GoblinFactory.rules().feeds
static var SETTINGS: Dictionary = GoblinFactory.rules().settings  # Default, minimum, maximum, step.

## The whole state, copied out of the rules each time. For a few totals, use stock().
var data: Dictionary:
	get:
		return read_all()
	set(value):
		if not restore(value):
			push_error("The factory was given a state it cannot read.")
var save_path := "user://goblinworks.json"


func _init() -> void:
	var sites: Array[Dictionary] = []
	for site: String in Geo.SITES:
		sites.append({"name": site, "origin": Geo.origin(site), "boxes": Geo.static_boxes(site), "patch": Geo.PATCHES.get(site)})
	set_up({"spacing": Geo.SITE_SPACING, "sites": sites, "ore_site": "quarry", "ore_zone": Geo.ORE_ZONE, "webs": Geo.WEBS})


static func _kinds() -> Dictionary:
	var out := {}
	var sizes: Dictionary = GoblinFactory.rules().sizes
	for kind: String in sizes:
		out[kind] = {"size": sizes[kind], "color": COLORS[kind]}
	return out


func terrain_boxes(site: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cell in solid_cells(site):
		var at: Vector3 = Geo.origin(site) + Geo.PATCHES[site].origin + Vector3(cell) + Vector3.ONE * 0.5
		out.append({"xf": Transform3D(Basis.IDENTITY, at), "half": Vector3.ONE * 0.5,
				"color": Color(0.4, 0.28, 0.16), "tag": "cell:%d,%d,%d" % [cell.x, cell.y, cell.z]})
	return out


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
	file.store_string(JSON.stringify(data, "\t", false, true))
	file.close()
	return DirAccess.rename_absolute(save_path + ".tmp", save_path) == OK


## A missing or damaged save changes nothing.
func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK:
		return false
	if not json.data is Dictionary or not restore(json.data):
		return false
	forget_history()
	return true
