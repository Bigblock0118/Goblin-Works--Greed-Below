extends Node
## What the debug and test menu does (menus/debug_menu.gd draws it). Nothing here happens by itself.
## A campaign that is changed from here is marked as a test save for good, and a copy of how it was
## is kept first, so that testing can't spoil a real game by accident.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Biomes := preload("res://biomes.gd")
const Den := preload("res://creatures/den.gd")
const Benchmark := preload("res://benchmark.gd")
const PackMenu := preload("res://menus/pack_menu.gd")

const WEATHER := "res://weather.gd"
const FLY_SPEED := 14.0
const FLY_FAST := 60.0
const SPEEDS := [0.25, 1.0, 3.0, 10.0]
## Tools and gear that can be handed out: stock name, what players call it, and how good.
const GEAR := [
	["pick_tier", "Iron pickaxe", 2], ["axe_tier", "Iron axe", 2], ["shovel_tier", "Iron shovel and rake", 2],
	["mallet_tier", "Mallet", 2], ["wrench_tier", "Wrench", 2], ["candle_cap_tier", "Candle cap", 1],
	["goggles_tier", "Goggles", 1], ["pot_hat_tier", "Pot helmet", 1], ["rag_chute_tier", "Rag chute", 1],
	["skillet_tier", "Skillet", 1], ["boot_tier", "Spring boot", 1], ["kettle_tier", "Kettle", 1],
	["slime_jars", "5 slime jars", 5], ["kegs", "5 blasting kegs", 5], ["torches", "20 torches", 20],
]

var game: Node  # main.gd
var tested := false  # This world was changed from here. Saved with it.
var held_time := -1.0  # The time of day that is kept, or -1.
var flying := false
var unharmed := false
var hide_hud := false
var show_rate := false
var came_from := Vector3.INF  # Where the last jump started.


func _ready() -> void:
	process_physics_priority = -10  # Before the game moves its clock on.


## Everything switched on here goes off, for another world.
func reset() -> void:
	tested = false
	held_time = -1.0
	came_from = Vector3.INF
	unharmed = false
	set_flying(false)
	set_speed(1.0)
	set_hud_hidden(false)
	if ResourceLoader.exists(WEATHER) and not game.net.is_guest:
		load(WEATHER).choose("")


# ------------------------------------------------------------ Keeping a campaign safe

## Why nothing may be changed here, or "".
func refusal() -> String:
	return "Only the host can change the world." if game.net.is_guest else ""


func in_campaign() -> bool:
	return bool(game.world.stock().get("gated", false))


## True before the first change to a campaign, which is worth asking about.
func needs_warning() -> bool:
	return in_campaign() and not tested


## Call before a change. Keeps a copy of a campaign the first time. "" when the change may go ahead.
func mark() -> String:
	var why := refusal()
	if why != "" or tested:
		return why
	if in_campaign() and not _write_to(backup_path()):
		return "Could not keep a copy of the campaign, so nothing was changed."
	tested = true
	return ""


func backup_path() -> String:
	return game.world.save_path.get_basename() + "_before_testing.json"


func has_backup() -> bool:
	return FileAccess.file_exists(backup_path())


## Puts the campaign back as it was before the first change. Saving afterwards keeps it that way.
func restore_backup() -> String:
	var why := refusal()
	if why != "":
		return why
	var usual: String = game.world.save_path
	game.world.save_path = backup_path()
	var loaded: bool = game.world.load_game()  # This resets what is switched on here.
	game.world.save_path = usual
	return "" if loaded else "The copy could not be loaded."


func _write_to(path: String) -> bool:
	var usual: String = game.world.save_path
	game.world.save_path = path
	var saved: bool = game.world.save_game()
	game.world.save_path = usual
	return saved


# ------------------------------------------------------------ Parts, goods and gear

## Takes a part in hand. In a campaign it also unlocks the kits and hands over what one costs.
func pull_part(kind: String) -> String:
	var why := mark()
	if why != "":
		return why
	var builder: Node = game.builder
	builder.unlock_sandbox_tools()
	if in_campaign():
		_unlock_kits()
		var cost: Dictionary = game.world.part_cost_of({"k": kind}, true)
		var data: Dictionary = game.world.data
		for item: String in cost:
			var stock: String = "wood" if item == "timber" else item
			# What is built already counts against these, so ask for enough on top of that.
			data[stock] = int(data.get(stock, 0)) + maxi(0, int(cost[item]))
		game.world.stock()  # Takes the change in at once.
	builder.hold(kind)
	return ""


## `id` is one of the bag's goods. Stone is counted in thousandths of a cubic metre.
func give(id: String, amount: int) -> String:
	var why := mark()
	if why != "":
		return why
	_add("wood" if id == "timber" else id, amount * (1000 if id == "stone" else 1))
	return ""


func give_everything(amount: int) -> String:
	var why := mark()
	if why != "":
		return why
	for group: Array in PackMenu.GOODS:
		for good: Array in group[1]:
			give(good[0], amount)
	return ""


func give_gear(stock: String) -> String:
	var why := mark()
	if why != "":
		return why
	for gear: Array in GEAR:
		if gear[0] == stock:
			var data: Dictionary = game.world.data
			if stock in ["slime_jars", "kegs", "torches"]:
				_add(stock, gear[2])
			else:
				data[stock] = maxi(int(data.get(stock, 0)), int(gear[2]))
				game.world.stock()
	return ""


## Every tool, every kit and every piece of gear, and the tutorial out of the way.
func unlock_everything() -> String:
	var why := mark()
	if why != "":
		return why
	_unlock_kits()
	for gear: Array in GEAR:
		give_gear(gear[0])
	game.builder.unlock_sandbox_tools()
	return ""


func _add(stock: String, amount: int) -> void:
	var data: Dictionary = game.world.data  # Changes count from the next look at the stock.
	data[stock] = int(data.get(stock, 0)) + amount
	game.world.stock()  # Takes the change in at once.


func _unlock_kits() -> void:
	var data: Dictionary = game.world.data.duplicate(true)
	var kits: Dictionary = data.get("kits", {})
	for group: Dictionary in game.world.unlocks():
		kits[str(group.kit)] = true
	data.kits = kits
	if not game.world.restore(data):
		push_warning("The debug menu could not unlock the kits.")
	game.world.revision += 1  # So that guests are told too.


# ------------------------------------------------------------ Time and weather

static func clock(time: float) -> String:
	var minutes := roundi(fposmod(time, 1.0) * 1440.0) % 1440
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func set_time(time: float) -> String:
	var why := mark()
	if why != "":
		return why
	game.time_of_day = fposmod(time, 1.0)
	game._last_tod = game.time_of_day
	if held_time >= 0.0:
		held_time = game.time_of_day
	game.net.send_time(game.time_of_day)
	return ""


func hold_time(held: bool) -> String:
	var why := mark()
	if why != "":
		return why
	held_time = game.time_of_day if held else -1.0
	return ""


func set_speed(speed: float) -> void:
	Engine.time_scale = speed


func change_speed(speed: float) -> String:
	var why := mark()
	if why == "":
		set_speed(speed)
	return why


## The names of the weathers, or none in a build without weather.
static func weathers() -> Array:
	if not ResourceLoader.exists(WEATHER):
		return []
	return load(WEATHER).Kind.keys().map(func(kind: String) -> String: return kind.to_lower())


## "" lets the weather go on by itself.
func set_weather(kind: String) -> String:
	if not ResourceLoader.exists(WEATHER):
		return "This build has no weather yet."
	var why := mark()
	if why == "":
		load(WEATHER).choose(kind)
	return why


# ------------------------------------------------------------ Getting about

## Where one can jump to: groups of [name, feet].
func places() -> Array:
	var sites: Array = []
	for i in Geo.SITES.size():
		sites.append([str(Geo.SITES[i]).capitalize(), Geo.SPAWNS[i]])
	sites.append(["Tutorial start", TutorialLand.START])
	sites.append(["Camp", TutorialLand.CAMP])
	var views: Array = []
	for place: Dictionary in Benchmark.PLACES + Benchmark.CLOSE_UPS:
		if str(place.name) in ["Forest", "River crossing", "Gorge and water", "Boulder field", "Coldrush above the ford", "Waterfall into the gorge", "Far crag woods"]:
			views.append([place.name, place.path[0][0] if place.has("path") else place.at[0]])
	var biomes: Array = []
	var seen: Array[int] = []
	for spot: Array in Biomes.PLACES:
		if not spot[3] in seen:
			seen.append(spot[3])
			biomes.append([Biomes.NAMES[spot[3]], _on_ground(spot[0], spot[1])])
	var seams: Array = []
	for seam: Dictionary in Geo.SEAMS:
		if seam.site == "":
			seams.append([seam.name, _on_ground(seam.to.x + 1.0, (seam.from.z + seam.to.z) / 2.0)])
	return [["Places", sites], ["Sights", views], ["Biomes", biomes], ["Ore seams", seams]]


func _on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, game.world.land_top(x, z) + 0.3, z)


func teleport(to: Vector3) -> String:
	var why := mark()
	if why != "":
		return why
	came_from = game.player.position
	_put(to)
	return ""


func go_back() -> String:
	return "You haven't jumped anywhere yet." if came_from == Vector3.INF else teleport(came_from)


func _put(at: Vector3) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	game.view.refresh()  # The ground has to be there before the player can fall.


func set_flying(on: bool) -> void:
	flying = on
	if game.player != null:
		game.player.set_physics_process(not on)
		game.player.velocity = Vector3.ZERO


func toggle_flying() -> String:
	if not flying:
		var why := mark()
		if why != "":
			return why
	set_flying(not flying)
	return ""


# ------------------------------------------------------------ Creatures

func toggle_unharmed() -> String:
	var why := mark()
	if why == "":
		unharmed = not unharmed
	return why


## A creature a few steps in front of the player.
func spawn(kind: String) -> String:
	var why := mark()
	if why != "":
		return why
	var player: Node3D = game.player
	var ahead := -player.global_basis.z
	game.creatures.den.put_beast(kind, player.global_position + Vector3(ahead.x, 0.0, ahead.z).normalized() * 5.0)
	return ""


func clear_creatures() -> String:
	var why := mark()
	if why == "":
		game.creatures.den.beasts.clear()
		game.creatures.den.pressure = 0.0
	return why


# ------------------------------------------------------------ Pictures and measuring

func set_hud_hidden(hidden: bool) -> void:
	if hide_hud and not hidden and game.builder.hud != null:
		game.builder.hud.visible = true
	hide_hud = hidden


static func results_folder(name: String) -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join(name)
	return ProjectSettings.globalize_path("user://" + name)


## Saves what is on the screen as it is now. Returns the file, or "".
func screenshot() -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var folder := results_folder("screenshots")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		folder = ProjectSettings.globalize_path("user://screenshots")  # The game's own folder is read-only.
		DirAccess.make_dir_recursive_absolute(folder)
	var file := folder.path_join("shot_%s.png" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"))
	return file if game.get_viewport().get_texture().get_image().save_png(file) == OK else ""


## What to start the game with for a measuring run, as the .bat files in tools/playtest do.
static func measuring_args(flags: PackedStringArray) -> PackedStringArray:
	var args := PackedStringArray()
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append("--")
	args.append_array(flags)
	return args


## A measuring run needs the computer to itself, so this game closes and another starts.
func measure(flags: PackedStringArray) -> String:
	if OS.create_process(OS.get_executable_path(), measuring_args(flags)) < 0:
		return "Could not start the run."
	game.get_tree().quit()
	return ""


# ------------------------------------------------------------ While the game runs

func _physics_process(_delta: float) -> void:
	if held_time >= 0.0 and not game.net.is_guest:
		game.time_of_day = held_time
	if unharmed and game.creatures.den.goblins.has(1):
		var me: Dictionary = game.creatures.den.goblins[1]
		me.hp = Den.HEARTS
		me.down = -1.0


func _process(delta: float) -> void:
	if hide_hud:
		game.builder.hud.visible = false
	if flying and not game.player.frozen:
		_fly(delta / maxf(Engine.time_scale, 0.01))


func _fly(delta: float) -> void:
	var camera: Camera3D = game.player.camera
	var way := Vector3.ZERO
	var forward := -camera.global_basis.z
	var side := camera.global_basis.x
	if Input.is_physical_key_pressed(KEY_W):
		way += forward
	if Input.is_physical_key_pressed(KEY_S):
		way -= forward
	if Input.is_physical_key_pressed(KEY_D):
		way += side
	if Input.is_physical_key_pressed(KEY_A):
		way -= side
	if Input.is_physical_key_pressed(KEY_SPACE):
		way += Vector3.UP
	if Input.is_physical_key_pressed(KEY_CTRL):
		way -= Vector3.UP
	var speed := FLY_FAST if Input.is_physical_key_pressed(KEY_SHIFT) else FLY_SPEED
	game.player.position += way.limit_length(1.0) * speed * delta
