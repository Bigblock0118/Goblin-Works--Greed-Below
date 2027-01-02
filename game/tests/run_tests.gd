extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://tests/run_tests.gd
## Without --headless, add "-- --shots=<folder>" to also capture pictures.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Examples := preload("res://examples.gd")
const ReviewGates := preload("res://tests/review_gates.gd")
const ValleyWalk := preload("res://tests/valley_walk.gd")
const CreatureGates := preload("res://tests/creature_gates.gd")
const Rails := preload("res://tests/rails.gd")
const Meters := preload("res://tests/meters.gd")
const OrderTests := preload("res://tests/orders.gd")
const CheapShadows := preload("res://tests/cheap_shadows.gd")
const Goods := preload("res://tests/goods.gd")
const Seams := preload("res://tests/seams.gd")
const Miners := preload("res://tests/miners.gd")
const Haulers := preload("res://tests/haulers.gd")
const Slapstick := preload("res://tests/slapstick.gd")
const Tutorial := preload("res://tests/tutorial.gd")
const Walking := preload("res://tests/walking.gd")
const Jumping := preload("res://tests/jumping.gd")
const Talking := preload("res://tests/talking.gd")
const Blinking := preload("res://tests/blinking.gd")
const Breathers := preload("res://tests/breathers.gd")
const Outfits := preload("res://tests/outfits.gd")
const Arms := preload("res://tests/arms.gd")
const Lighting := preload("res://tests/lighting.gd")
const CaveLook := preload("res://tests/cave.gd")
const GrimeLook := preload("res://tests/grime.gd")
const WadingTests := preload("res://tests/wading.gd")
const WaterLook := preload("res://tests/water.gd")
const Wildlife := preload("res://tests/wildlife.gd")
const CoopSync := preload("res://tests/coop_sync.gd")
const CreatorSaves := preload("res://tests/creator_saves.gd")
const GoblinSaves := preload("res://goblin_saves.gd")
const UiLook := preload("res://tests/ui_look.gd")
const Guidance := preload("res://tests/guidance.gd")
const FreeBuild := preload("res://tests/free_build.gd")
const SaveSafety := preload("res://tests/save_safety.gd")
const PATH := "user://test_save.json"
const LOOK_PATH := "user://test_goblin.json"  # Never the player's own goblin.
const TICK := 1.0 / 60.0

var failures := 0


## A script error skips the rest of its function, checks included, so it must fail the run.
class ScriptErrors extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _why: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			count += 1


var script_errors := ScriptErrors.new()


func _initialize() -> void:
	OS.add_logger(script_errors)
	# In a visible window, real input would turn the camera in the middle of a test.
	root.gui_disable_input = true
	root.unfocusable = true
	# Closing that window must not look like a pass.
	auto_accept_quit = false
	root.close_requested.connect(func() -> void:
		print("RESULT: FAIL (window closed before the tests finished)")
		quit(1))
	_run()


func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func new_world() -> World:
	var w := World.new()
	w.save_path = PATH
	return w


func sim(w: World, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		w.step(TICK)


func snapshot(w: World) -> String:
	return JSON.stringify(w.data, "", true, true)


func frames(count: int) -> void:
	for i in count:
		await physics_frame
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # Each player captures the mouse as it starts.


## Stands the player at one point and points the camera at another.
func aim_from(player: CharacterBody3D, feet: Vector3, target: Vector3) -> void:
	player.position = feet
	player.velocity = Vector3.ZERO
	await frames(10)
	var way: Vector3 = target - player.camera.global_position
	player.rotation.y = atan2(-way.x, -way.z)
	player.camera.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())
	await frames(3)


func _run() -> void:
	await checks()
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".bak")
	DirAccess.remove_absolute(LOOK_PATH)
	for extra: String in ["_before_saves.json", "_coop.json"]:
		DirAccess.remove_absolute(LOOK_PATH.get_basename() + extra)
	check(script_errors.count == 0, "no script errors")
	print("RESULT: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)


## What this suite checks. run_valley_tests.gd and run_hauling_tests.gd have the slow rest, so
## that all three can run at the same time.
func checks() -> void:
	art()
	goblin_looks()
	m1_building()
	m2_machines()
	gears_and_logic()
	m3_quarry()
	m4_terrain()
	m5_blueprints_and_unlock()
	await scene_checks()
	await coop()
	await CoopSync.run_all(self)
	await ReviewGates.run_all(self)
	Seams.run_all(self)
	Miners.run_all(self)
	Meters.run_all(self)
	await OrderTests.run_all(self)
	CheapShadows.run_all(self)
	Goods.run_all(self)
	await Slapstick.run_all(self)
	await Walking.run_all(self)
	await Jumping.run_all(self)
	Talking.run_all(self)
	Blinking.run_all(self)
	Breathers.run_all(self)
	Outfits.run_all(self)
	Arms.run(self)
	Lighting.run_all(self)
	WaterLook.run_all(self)
	await WadingTests.run_all(self)
	GrimeLook.run_all(self)
	CaveLook.run_all(self)
	await CreatorSaves.run_all(self)
	await UiLook.run_all(self)
	Guidance.run_all(self)
	await FreeBuild.run(self)
	Guidance.menu(self)


## Nothing may reach the game as a plain box or without a texture.
func art() -> void:
	print("-- Art")
	var boxes: Array = World.KINDS.keys().filter(func(kind: String) -> bool: return not Models.has(kind))
	check(boxes.is_empty(), "every part has a model %s" % [boxes])
	var big: Array = []
	var bare: Array = []
	var look_over := func(name: String, mesh: Mesh, size: Vector3, slack: float) -> void:
		var bounds := mesh.get_aabb()
		if not AABB(-size / 2, size).grow(slack).encloses(bounds):
			big.append("%s %s" % [name, bounds])
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i) == null or not mesh.surface_get_material(i).resource_path.begins_with("res://"):
				bare.append(name)
	for kind: String in World.KINDS:
		look_over.call(kind, Models.part(kind, World.KINDS[kind].size), World.KINDS[kind].size, 0.06)
	for kind: String in GoblinBody.KINDS:
		var goblin := Models.goblin(kind).get_aabb() if Models.goblin(kind) != null else AABB()
		check(absf(goblin.position.y) < 0.02 and absf(goblin.size.y - 1.3) < 0.05, "the %s stands on the ground at goblin height" % kind)
		var walker := Goblin.new()
		root.add_child(walker)
		GoblinLook.dress(walker, GoblinLook.plain().merged({"body": kind}, true))
		walker.go(Vector3.ZERO, 0.0)
		var knee := walker.skeleton.find_bone("left_shin")
		var bends := 0.0
		var gap := 0.0
		for i in 60:
			walker.go(Vector3(0, 0, -i / 15.0), 0.0)
			walker._process(1.0 / 60.0)
			bends = maxf(bends, walker.skeleton.get_bone_pose_rotation(knee).get_angle())
			gap = maxf(gap, absf(walker.sole()))
		check(bends > 0.6 and gap < 0.01, "a moving %s walks with its boots on the ground" % kind)
		walker.free()
	look_over.call("long beam", Models.part("beam", Vector3(6, 0.2, 0.2)), Vector3(6, 0.2, 0.2), 0.06)
	for site: String in Geo.SITES:
		for box in Geo.static_boxes(site):
			var mesh := Models.place(box.tag, box.half * 2.0)
			if mesh == null:
				bare.append(box.tag)
			elif box.tag not in ["ramp", "steps"]:  # Trestles and treads reach below their slope.
				look_over.call(box.tag, mesh, box.half * 2.0, 0.15)
	# The baked parts must be what models.gd would make now.
	var old: Array = []
	Worn.unshaded = true
	var baker := preload("res://art/bake_models.gd")
	var list := baker.all()
	for title: String in list:
		if not ResourceLoader.exists(Models.BAKED % title):
			old.append(title)
			continue
		var saved: Array = load(Models.BAKED % title).get_meta("print")
		var made := baker.print_of(list[title].call())
		var same := saved.size() == made.size()
		for i in mini(saved.size(), made.size()):
			same = same and saved[i][0] == made[i][0] and (saved[i][1] as Vector3).distance_to(made[i][1]) < 0.001 and saved[i][2] == made[i][2]
		if not same:
			old.append(title)
	Worn.unshaded = false
	check(old.is_empty(), "no baked part is out of date. If one is, run art/bake_models.gd %s" % [old])
	# The later machines move while they work, and only then.
	var stuck: Array = []
	for kind: String in LaterModels.MOVING:
		var body := Node3D.new()
		MachineMotion.add(body, kind)
		var rest := body.get_children().map(func(n: Node3D) -> Transform3D: return n.transform)
		MachineMotion.step(body, kind, false, 1.0)
		if body.get_children().map(func(n: Node3D) -> Transform3D: return n.transform) != rest:
			stuck.append(kind + " moves while idle")
		var moved: Dictionary = {}
		for i in 40:
			MachineMotion.step(body, kind, true, 0.05)
			for j in rest.size():
				if not (body.get_child(j) as Node3D).transform.is_equal_approx(rest[j]):
					moved[j] = true
		if moved.size() < rest.size():
			stuck.append("part of the %s stands still" % kind)
		body.free()
	check(stuck.is_empty(), "the later machines move while they work, and only then %s" % [stuck])
	check(big.is_empty(), "models fit the boxes they collide as %s" % [big])
	check(bare.is_empty(), "everything has a real material %s" % [bare])


func goblin_looks() -> void:
	print("-- Goblin looks")
	var odd := GoblinLook.checked({"skin": 999, "hair": "red", "shirt": NAN, "ears": INF, "nose": 50.0, "hat": "crown", "body": "dragon", "extra": 1})
	check(odd == GoblinLook.plain().merged({"nose": 1.0}, true) and GoblinLook.checked("nonsense") == GoblinLook.plain(), "a broken look becomes a plain goblin")
	var fancy := GoblinLook.random()
	check(GoblinLook.save(fancy, LOOK_PATH) and GoblinLook.load_saved(LOOK_PATH) == fancy, "a saved goblin comes back the same")
	DirAccess.remove_absolute(LOOK_PATH)
	var bad: Array = []
	for slot: String in GoblinGear.SLOTS:
		for kind: String in GoblinGear.SLOTS[slot]:
			if kind == "none":
				continue
			var mesh := GoblinGear.model(kind)
			if mesh.get_surface_count() == 0 or not AABB(Vector3(-0.35, 0.65, -0.35), Vector3(0.7, 1.15, 0.85)).encloses(mesh.get_aabb()):
				bad.append("%s %s" % [kind, mesh.get_aabb()])
	check(bad.is_empty(), "every hat, eyewear and beard fits the head %s" % [bad])
	var goblin := Goblin.new()
	root.add_child(goblin)
	var still := true
	var bones := goblin.skeleton
	for kind: String in GoblinBody.KINDS:
		for amount: float in [-1.0, 1.0]:
			var look := GoblinLook.plain()
			look.body = kind
			for shape in GoblinLook.SHAPES:
				look[shape] = amount
			GoblinLook.dress(goblin, look)
			goblin.pose(0, 0, 0, 0)
			still = still and absf(goblin.sole()) < 0.01 and is_equal_approx(goblin.body.get_blend_shape_value(0), amount)
	check(still, "the smallest and biggest goblins stand on the ground")
	check(goblin.kind == GoblinBody.KINDS.keys()[-1] and goblin.skeleton == bones and goblin.body.skin.get_bind_count() == bones.get_bone_count(), "a goblin changes body and keeps its skeleton")
	GoblinLook.dress(goblin, GoblinLook.plain())
	check(goblin.kind == GoblinBody.PLAIN and goblin.body.mesh.get_aabb().is_equal_approx(GoblinLook._shaped(GoblinBody.PLAIN).get_aabb()), "a goblin changes back")
	goblin.free()


func m1_building() -> void:
	print("-- M1 building")
	var w := new_world()
	check(w.execute({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3)}) == "" and w.timber_left() == World.TIMBER, "place a deck, free in Free-Build")
	var deck := w.last_id
	check(w.execute({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3)}) != "", "overlapping parts are refused")
	w.execute({"c": "place", "k": "beam", "p": Vector3(0, 1.65, -3), "up": true, "yaw": 45, "on": deck})
	var post := w.last_id
	check(w.execute({"c": "adjust", "id": deck, "dir": 1}) == "" and w.part(deck).len == 2.5, "lengthen a placed deck")
	w.execute({"c": "group", "ids": [deck, post]})
	check(w.assembly(post).size() == 2, "group two parts")
	w.execute({"c": "ungroup", "ids": [deck, post]})
	var before := snapshot(w)
	check(w.execute({"c": "remove", "ids": [deck]}) == "" and w.execute({"c": "undo"}) == "" and snapshot(w) == before, "remove then undo restores exactly")
	check(w.execute({"c": "redo"}) == "" and w.part(deck).is_empty() and w.execute({"c": "undo"}) == "", "redo")
	check(w.save_game(), "save")
	check(w.save_game(), "rolling backup .bak written on second save")
	check(w.unanchored_if_removed([deck]) == 1, "pre-commit warning spots unanchored post")
	w.execute({"c": "remove", "ids": [deck, post]})
	check(w.load_game() and snapshot(w) == before, "reload gives identical parts, groups and material counts")
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{\"version\": 2, \"parts\": {\"1\": {\"k\": \"gold\"}}}")
	file.close()
	check(not w.load_game() and snapshot(w) == before, "damaged save is refused")
	w.execute({"c": "remove", "ids": [deck, post]})
	check(w.load_backup() and snapshot(w) == before, "rolling .bak backup restores undamaged state")


func m2_machines() -> void:
	print("-- M2 moving machines")
	var w := new_world()
	var b := Examples.drawbridge(w)
	check(is_equal_approx(snappedf(rad_to_deg(w.swing_angle(b.hinge)), 1.0), 60.0), "0.88 m ram stroke gives 60 degrees")
	for i in 20:
		w.execute({"c": "toggle", "id": b.hinge})
		sim(w, 4)
		w.execute({"c": "toggle", "id": b.hinge})
		sim(w, 4)
	check(w.state(b.hinge).cycles == 20 and w.state(b.hinge).prog == 0.0, "drawbridge finishes 20 cycles")
	w.execute({"c": "place", "k": "beam", "p": Vector3(-1.5, 4.5, -8), "yaw": 90})
	var obstacle := w.last_id
	check(obstacle != 0 and w.state(b.hinge).prog == 0.0, "put a beam in the bridge's path")
	w.execute({"c": "toggle", "id": b.hinge})
	sim(w, 6)
	check(w.state(b.hinge).status == "jammed by beam" and w.state(b.hinge).prog < 1.0, "bridge stops and says what jammed it")
	check(w.execute({"c": "adjust", "id": b.deck, "dir": -1}) != "", "cannot edit a machine part-way through its travel")
	var held: float = w.state(b.hinge).prog
	check(w.save_game() and w.load_game() and w.state(b.hinge).prog == held, "reload keeps the jammed position")
	w.data.parts.erase(str(obstacle))
	w.data.state.erase(str(obstacle))
	w.revision += 1
	sim(w, 4)
	check(w.state(b.hinge).prog == 1.0, "bridge finishes once the obstruction is gone")
	w.execute({"c": "power"})
	w.execute({"c": "toggle", "id": b.hinge})
	sim(w, 2)
	check(w.state(b.hinge).status == "no power" and w.state(b.hinge).prog == 1.0, "no power: holds position")

	w = new_world()
	var lift := Examples.lift(w)
	w.data.ore = 0
	w.state(lift.bin).in = 4
	for i in 20:
		sim(w, 30)
		if w.state(lift.winch).cycles > i:
			w.state(lift.bin).in = 4
			w.state(lift.crusher).in = 0
	check(w.state(lift.winch).cycles >= 20, "loaded lift finishes 20 cycles (%d)" % w.state(lift.winch).cycles)


func gears_and_logic() -> void:
	print("-- Gears and mechanical logic")
	var w := new_world()
	var b := Examples.gearbox(w)
	check(not b.values().has(0), "every part of the example gearbox fits")
	sim(w, 0.1)
	check(is_equal_approx(w.speed(b.winch), 1.0) and w.capacity_of(b.winch) == 12, "first gear: full speed")
	var turns := 0
	var last: int = w.state(b.winch).goal
	for i in 60 * 40:
		w.step(TICK)
		turns += int(w.state(b.winch).goal != last)
		last = w.state(b.winch).goal
	check(turns >= 4, "trip plates send the lift back by themselves (%d times)" % turns)
	w.execute({"c": "toggle", "id": b.lever})
	sim(w, 0.1)
	check(absf(w.speed(b.winch) - 1.0 / 3.0) < 0.001 and w.capacity_of(b.winch) == 36, "the lever shifts it to a third of the speed and three times the strength")
	var before := snapshot(w)
	check(w.save_game() and w.load_game() and snapshot(w) == before and absf(w.speed(b.winch) - 1.0 / 3.0) < 0.001, "gears, rods and the lever survive reload")
	w.save_game()
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for id: String in save.parts:
		save.parts[id].erase("rods")
	check(w.restore(save), "a save from before rods still loads")


func m3_quarry() -> void:
	print("-- M3 quarry")
	for entry: Array in [["lift", 20], ["ramp", 20]]:
		var w := new_world()
		var built: Dictionary = Examples.lift(w) if entry[0] == "lift" else Examples.ramp(w)
		sim(w, 300)
		var made: int = w.state(built.chest).in
		check(made >= entry[1], "%s delivers %d ingots in 5 minutes (target 20)" % [entry[0], made])
		check(w.iron_total() == World.ORE, "%s: all 60 iron accounted for" % entry[0])

		# Fault run: full chest, power cut with a load in the air, save and reload.
		w = new_world()
		built = Examples.lift(w) if entry[0] == "lift" else Examples.ramp(w)
		w.execute({"c": "adjust", "id": built.chest, "dir": -1})
		for i in 25:
			w.execute({"c": "adjust", "id": built.chest, "dir": -1})
		sim(w, 150)
		check(w.state(built.chest).in == 5, "%s: output chest fills" % entry[0])
		if entry[0] == "lift":
			for i in 60 * 90:
				w.step(TICK)
				if w.state(built.winch).prog > 0.4 and w.state(built.bin).in > 0:
					break
		w.execute({"c": "power"})
		var frozen := snapshot(w)
		sim(w, 5)
		if entry[0] == "lift":
			check(w.state(built.winch).status == "no power" and w.state(built.bin).in > 0, "lift: load hangs in place without power")
		check(w.save_game() and w.load_game() and w.iron_total() == World.ORE, "%s: reload conserves iron" % entry[0])
		w.execute({"c": "power"})
		w.execute({"c": "collect", "id": built.chest})
		sim(w, 90)
		check(w.state(built.chest).in > 0 and w.iron_total() == World.ORE, "%s: recovers when power and outlet return" % entry[0])

	var rw := new_world()
	var relay := Examples.chute_relay(rw)
	check(not relay.values().has(0), "chute_relay: all logistics parts fit and mount cleanly")
	sim(rw, 300)
	var relay_made: int = rw.state(relay.chest).in
	check(relay_made >= 20, "chute_relay delivers %d ingots in 5 minutes (target 20)" % relay_made)
	check(rw.iron_total() == World.ORE, "chute_relay: all 60 iron accounted for across multi-cargo logistics")
	var rep: Dictionary = rw.quarry_report()
	check(str(rep.get("bottleneck", "")) != "", "quarry_report identifies live bottleneck (%s)" % str(rep.get("bottleneck", "")))
	rw.state(relay.winch).prog = 0.65
	check(rw.execute({"c": "safe_reset", "id": relay.winch}) == "" and is_equal_approx(float(rw.state(relay.winch).prog), 0.0) and rw.iron_total() == World.ORE, "safe_reset parks winch without losing cargo")


func m4_terrain() -> void:
	print("-- M4 terrain")
	var w := new_world()
	var quarry := Geo.origin("quarry")
	var wall := quarry + Vector3(-9, 1, -10)
	var untouched := w.land_checksum()
	check(w.execute({"c": "fill", "p": quarry, "size": 1.0}) != "", "no stone, nothing to fill with")
	for deep in 5:  # A tunnel into the cliff.
		w.execute({"c": "dig", "p": wall + Vector3.FORWARD * deep, "size": 1.25})
	check(w.land_distance(wall + Vector3.FORWARD * 4) > 0.5 and w.data.stone > 10000, "dig a tunnel and keep the stone (%d litres)" % w.data.stone)
	check(w.land_distance(wall + Vector3(0, 4, -4)) < -0.5, "the cliff above it stays")
	var stone: int = w.data.stone
	check(w.execute({"c": "fill", "p": quarry + Vector3(0, 0.5, 12), "size": 1.0}) == "" and w.data.stone < stone, "build a heap elsewhere")
	check(w.execute({"c": "level", "p": quarry + Vector3(-12.5, 0, 0), "size": 3.0}) == "" and absf(w.land_distance(quarry + Vector3(-12.5, 0, 0))) < 0.1, "level the earth heap")
	check(w.execute({"c": "grade", "from": quarry + Vector3(8, 0, 14), "to": quarry + Vector3(18, -4, 14), "size": 2.0}) == "" and absf(w.land_distance(quarry + Vector3(13, -2, 14))) < 0.15, "cut a ramp down into the ground")
	var before := snapshot(w)
	var dug := w.land_checksum()
	check(w.save_game() and dug != untouched, "save the land")
	w = new_world()
	check(w.land_checksum() == untouched and w.load_game() and snapshot(w) == before and w.land_checksum() == dug, "the land survives reload")
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var file: FileAccess
	for broken: String in [save.land.left(save.land.length() / 8 * 4), "not land"]:
		save.land = broken
		file = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(save))
		file.close()
		check(not w.load_game() and w.land_checksum() == dug, "damaged land is refused")
	save.erase("land")
	save.dug = {"quarry": ["4,2,0"]}
	save.filled = {}
	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(save))
	file.close()
	check(w.load_game() and w.land_checksum() == untouched, "a save from before the new land still loads")


func m5_blueprints_and_unlock() -> void:
	print("-- M5 blueprints and progression")
	var w := new_world()
	var b := Examples.drawbridge(w)
	check(w.execute({"c": "blueprint", "name": "bridge", "ids": [b.deck, b.hinge, b.ram, b.wheel]}) == "", "save a machine as a blueprint")
	var count: int = w.data.parts.size()
	check(w.execute({"c": "stamp", "name": "bridge", "p": Vector3(0, 0.075, 12), "yaw": 0}) == "" and w.data.parts.size() == count + 4, "stamp a working copy")
	var copy := w.last_id
	var hinge := copy + 1
	check(w.part(hinge).to == copy and w.motor_of(hinge) == copy + 2, "copy keeps its own links")
	check(w.execute({"c": "adjust", "id": copy, "dir": -1}) == "", "copy is editable")
	w.execute({"c": "lock", "id": hinge})
	w.execute({"c": "toggle", "id": hinge})
	sim(w, 4)
	check(w.state(hinge).prog == 1.0 and w.part(copy + 2).from == copy + 3 and w.state(b.hinge).prog == 0.0, "copy runs independently")

	w = new_world()
	var line := Examples.lift(w)
	check(w.execute({"c": "silk", "id": line.winch}) != "" and w.execute({"c": "unlock"}) != "", "silk cable starts locked")
	sim(w, 120)
	w.execute({"c": "collect", "id": line.chest})
	for i in World.SILK_COST:
		w.execute({"c": "harvest", "web": i})
	check(w.execute({"c": "unlock"}) == "" and w.data.unlocked, "earn it with quarry iron and grove silk")
	for i in 60 * 60:
		if w.state(line.winch).prog == 0.0:
			break
		w.step(TICK)
	check(w.execute({"c": "silk", "id": line.winch}) == "" and w.capacity_of(line.winch) == 18, "retrofit the working lift")
	var cycles: int = w.state(line.winch).cycles
	sim(w, 90)
	check(w.state(line.winch).cycles > cycles and w.iron_total() == World.ORE, "retrofitted line keeps working, iron conserved")


func scene_checks() -> void:
	print("-- In the 3D scene")
	var yard: Node3D = load("res://main.tscn").instantiate()
	yard.world.save_path = PATH
	yard.look_path = LOOK_PATH
	root.add_child(yard)
	var player: CharacterBody3D = yard.player
	var builder = yard.builder
	await frames(30)
	player.camera.rotation.x = -0.4
	await frames(3)
	builder.try_place()
	await frames(3)
	check(yard.world.data.parts.size() == 1 and yard.view.nodes.size() == 1, "aim and click places a deck")
	builder.try_place()
	check(yard.world.data.parts.size() == 2, "a second one stacks on it")
	builder.press(KEY_Z, true)
	builder.press(KEY_Z, true)
	check(yard.world.data.parts.is_empty(), "Ctrl+Z from the keyboard handler")

	# Build a drawbridge from the ledge: place a hinge, place a deck on it, press T.
	builder.press(KEY_3)
	await aim_from(player, Vector3(-6.5, 2.05, -7.5), Vector3(-4.08, 2, -8))
	builder.try_place()
	var hinge: int = yard.world.last_id
	builder.press(KEY_2)
	builder.length = 3.0  # Short of the far ledge, or it would rest on that.
	await aim_from(player, Vector3(-6.0, 2.05, -7.5), Vector3(-4.0, 2.15, -8))
	builder.try_place()
	var bridge: int = yard.world.last_id
	check(yard.world.driver_of(bridge) == hinge, "a deck placed on a hinge is connected to it")
	await aim_from(player, Vector3(-6.0, 2.05, -7.5), Vector3(-2.5, 2.15, -8))
	builder.press(KEY_T)
	check(builder.message.contains("locked"), "a new hinge is locked and says so")
	builder.press(KEY_E)
	await frames(600)
	check(yard.world.pose(bridge).origin.y < 1.4, "E unlocks it and the bridge falls (%.2f m)" % yard.world.pose(bridge).origin.y)
	yard.world.execute({"c": "toggle", "id": hinge})
	for i in 40:
		yard.world.execute({"c": "work", "id": hinge})
		await frames(6)
	yard.world.execute({"c": "lock", "id": hinge})
	await frames(30)
	check(absf(yard.world.pose(bridge).origin.y - 2.0) < 0.1 and yard.world.state(hinge).prog == 0.0, "pushing it level and locking it holds it there")
	await aim_from(player, Vector3(-6.0, 2.05, -7.5), Vector3(-2.5, 2.15, -8))

	# Connect by hand instead, from the deck to the hinge, with a press that misses.
	yard.world.execute({"c": "unlink", "id": hinge})
	builder.press(KEY_F)
	player.camera.rotation.x = 1.5
	await frames(3)
	builder.press(KEY_F)
	check(builder.link_from == bridge and hinge in builder._find_partners(), "a link survives a miss, and the hinge is marked")
	await aim_from(player, Vector3(-6.0, 2.05, -7.5), Vector3(-4.0, 2.15, -8))
	builder.press(KEY_F)
	check(yard.world.driver_of(bridge) == hinge and builder.link_from == 0, "either part can be picked first")
	check(builder.aim_text().contains("Moves the deck"), "the screen says what the hinge does")
	while not yard.world.data.parts.is_empty():
		builder.press(KEY_Z, true)

	# Gears: a waterwheel, a driveshaft out of it, a gear on that, and another beside it.
	yard.world.execute({"c": "place", "k": "wheel", "p": Vector3(0, 1.5, 4)})
	var mill_wheel: int = yard.world.last_id
	builder.hold("shaft")
	await aim_from(player, Vector3(0.6, 0.05, 7.5), Vector3(0, 1.5, 4.25))
	builder.try_place()
	var shaft: int = yard.world.last_id
	check(yard.world.part(shaft).k == "shaft" and yard.world.speed(shaft) == 1.0, "a driveshaft placed on a waterwheel turns with it")
	builder.hold("gear")
	await aim_from(player, Vector3(2.5, 0.05, 5.2), Vector3(0, 1.5, 5.25))
	builder.try_place()
	var gear: int = yard.world.last_id
	builder.length = 1.5
	await aim_from(player, Vector3(3.0, 0.05, 5.2), Vector3(0.45, 1.5, 5.25))
	builder.message = ""
	check(builder.hint_text().contains("turn each other"), "the screen says that two gears will mesh")
	builder.try_place()
	check(yard.world.part(gear).k == "gear" and is_equal_approx(yard.world.speed(yard.world.last_id), -2.0 / 3.0), "a bigger gear placed at its rim turns slower and backwards")
	check(builder.message.contains("backwards at 13.3 rpm"), "and the screen says so")
	yard.world.execute({"c": "place", "k": "crusher", "p": Vector3(-4, 0.5, 6)})
	yard.world.execute({"c": "link", "from": yard.world.last_id, "to": mill_wheel})
	await aim_from(player, Vector3(-4, 0.05, 9), Vector3(-4, 0.5, 6))
	var told: String = builder.aim_text()
	check(told.contains("Takes 20 power at 20 rpm.   Runs at 10 to 40 rpm, for 10 to 40 power.") and told.contains("Waterwheel power used: 20 of 100"), "the screen does the sums for a machine's power")
	yard.world.execute({"c": "place", "k": "lever", "p": Vector3(-3, 0.4, 6)})
	var lever: int = yard.world.last_id
	await aim_from(player, Vector3(-3, 0.05, 8), Vector3(-3, 0.3, 6))
	builder.press(KEY_T)
	check(yard.world.state(lever).goal == 1 and builder._pushing == 0, "T pulls a lever")
	while not yard.world.data.parts.is_empty():
		builder.press(KEY_Z, true)

	# The hotbar and inventory.
	var hud: CanvasLayer = builder.hud
	builder.press(KEY_TAB)
	check(hud.is_open() and player.frozen, "Tab opens the inventory and the goblin stands still")
	hud.pointed = "miner"
	builder.press(KEY_1)
	check(hud.slots[0] == "miner" and hud.slots[9] == "beam", "a part moves to the slot pressed and swaps with what was there")
	builder.press(KEY_T)
	hud.part_picked.emit("chest")
	check(builder.kind == "chest" and not hud.is_open() and not player.frozen, "clicking a part holds it and closes the inventory")
	builder.press(KEY_1)
	check(builder.kind == "miner", "the slot's key picks the part moved there")
	hud.assign("beam", 0)
	await bag(yard)
	yard.world.execute({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3)})
	yard.world.execute({"c": "blueprint", "name": "design 1", "ids": [yard.world.last_id]})
	builder.press(KEY_TAB)
	hud.copy_picked.emit("design 1")
	check(builder.blueprint == "design 1", "a copy can be picked from the inventory")
	builder.press(KEY_Z, true)

	# Ride the quarry lift with the ore cycle switched off.
	var lift := Examples.lift(yard.world)
	yard.world.data.ore = 0
	player.position = Geo.origin("quarry") + Vector3(-3.4, 0.3, -8.9)
	await frames(60)
	check(yard.view.site == "quarry" and yard.view.nodes.size() == yard.world.data.parts.size(), "quarry streams in")
	yard.world.execute({"c": "toggle", "id": lift.winch})
	var worst := 0.0
	var top := 0.0
	for i in 60 * 10:
		await physics_frame
		var deck_top: float = yard.view.nodes[lift.deck].global_position.y + 0.075
		worst = maxf(worst, absf(player.global_position.y - deck_top))
		top = maxf(top, deck_top)
	check(top > 12.0 and worst < 0.2, "player rides the built lift 12 m (worst gap %.3f m)" % worst)
	var cycles: int = yard.world.state(lift.winch).cycles
	yard.world.data.ore = 30
	player.position = Geo.SPAWNS[0]
	await frames(60 * 40)
	check(yard.view.site == "yard" and yard.view.nodes.is_empty(), "quarry streams out when you leave")
	check(yard.world.state(lift.winch).cycles > cycles, "lift keeps working while you are away")
	player.position = Geo.SPAWNS[1]
	await frames(30)
	check(yard.view.nodes.size() == yard.world.data.parts.size() and yard.world.iron_total() == 30, "machines and cargo intact on return")

	# Make a goblin. Leveling the ground is on M, so the creator must not be.
	for code: Key in [KEY_M, KEY_F7]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = true
		yard._unhandled_input(key)
		check((yard._creator != null) == (code == KEY_F7), "%s %s the goblin creator" % [OS.get_keycode_string(code), "opens" if code == KEY_F7 else "does not open"])
	await frames(3)
	check(player.frozen and not builder.is_processing_unhandled_input(), "the goblin creator takes over the controls")
	yard._creator._set_one("hat", "pot")
	yard._creator._set_one("ears", 1.0)
	yard._creator.closed.emit(yard._creator.look)
	await frames(3)
	check(not player.frozen and yard._creator == null and GoblinLook.load_saved(LOOK_PATH).hat == "pot", "Done saves the goblin and gives the controls back")
	yard.open_creator()
	yard._creator._set_one("hat", "helmet")
	yard._creator.closed.emit(yard._creator._before)
	check(GoblinLook.load_saved(LOOK_PATH).hat == "pot" and yard.net.look.ears == 1.0, "Cancel keeps the goblin as it was")
	# Dig down where you stand, then bury yourself.
	var quarry := Geo.origin("quarry")
	yard.world.data.stone = 0
	await aim_from(player, quarry + Vector3(3, 0.1, 15), quarry + Vector3(3, 0, 13.5))
	check(builder.aimed_tag == "land" and player.is_on_floor(), "stand on the land and aim at it")
	builder.dig_size = 1.5
	builder.tool = "dig"
	builder._dig()
	await frames(5)
	builder._dig()
	await frames(5)
	player.position = quarry + Vector3(3, 0.1, 13.5)
	await frames(60)
	check(player.position.y < -1.5 and player.is_on_floor(), "stand at the bottom of the hole (%.2f m)" % player.position.y)
	yard.world.execute({"c": "fill", "p": player.position, "size": 1.5})
	await frames(60)
	check(yard.world.land_distance(player.position + Vector3.UP * 0.3) > 0.0 and player.is_on_floor(), "filling it lifts you out (%.2f m)" % player.position.y)
	# Walk into a tunnel, across the seams between chunks.
	for deep in 9:
		yard.world.execute({"c": "dig", "p": quarry + Vector3(-9, 1, -10 - deep), "size": 1.5})
	yard.world.execute({"c": "grade", "from": quarry + Vector3(-9, 0, -8), "to": quarry + Vector3(-9, 0, -18), "size": 2.0})
	player.position = quarry + Vector3(-9, 0.3, -17)
	await frames(60)
	check(player.is_on_floor() and absf(player.position.y) < 0.3, "stand in a tunnel in the cliff (%.2f m)" % player.position.y)

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			await shots(yard, arg.get_slice("=", 1))
	root.remove_child(yard)
	yard.queue_free()


func shots(yard: Node3D, folder: String) -> void:
	var views := [["quarry", Vector3(212, 9, 14), 0.75, -0.2], ["yard", Vector3(-1, 4.5, 4), 0.2, -0.15]]
	yard.world.data = World.fresh()
	yard.world.revision += 1
	Examples.lift(yard.world)
	Examples.ramp(yard.world)
	var bridge := Examples.drawbridge(yard.world)
	yard.world.execute({"c": "toggle", "id": bridge.hinge})
	sim(yard.world, 45)
	yard.player.set_physics_process(false)
	for view: Array in views:
		yard.player.position = view[1]
		yard.player.rotation.y = view[2]
		yard.player.camera.rotation.x = view[3]
		await frames(120)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(view[0] + ".png"))
	yard.builder.press(KEY_TAB)
	for page: String in ["pack", "build"]:
		yard.builder.hud._inventory.turned.emit(page)
		await frames(3)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("inventory_%s.png" % page))
	yard.builder.press(KEY_TAB)


## The pages of the bag, which two menus draw between them.
func bag(yard: Node3D) -> void:
	var builder: Node3D = yard.builder
	var hud: CanvasLayer = builder.hud
	var asked: Array = []
	var before: Callable = builder.open_crafting
	builder.open_crafting = func(mode: String) -> void: asked.append(mode)
	builder.build_mode = false
	builder.press(KEY_TAB)
	check(hud._inventory.page == "pack", "with tools in hand, Tab opens on what you carry")
	hud._inventory.flip(KEY_Q)
	hud._inventory.flip(KEY_Q)
	check(hud._inventory.page == "book", "Q leafs back, round to the last pages")
	hud._inventory.flip(KEY_E)
	hud._inventory.flip(KEY_E)
	check(hud._inventory.page == "pack", "and E leafs on")
	hud._inventory.flip(KEY_E)
	check(asked == ["pocket"] and not hud.is_open(), "the Craft tab hands over to the crafting menu")
	builder.open_crafting = before
	builder.build_mode = true
	builder.press(KEY_TAB)
	check(hud._inventory.page == "build", "while building, Tab opens on the parts")
	hud._inventory._search.text = "governor"
	hud._inventory._choose_group(0)
	check(hud._inventory._parts.governor.visible and not hud._inventory._parts.beam.visible, "search finds a part in any group")
	var w := new_world()
	w.execute({"c": "place", "k": "crusher", "p": Vector3(0, 0.6, -3)})
	w.execute({"c": "place", "k": "wheel", "p": Vector3(0, 1.5, -12)})
	var nearby: Callable = hud.bill_nearby
	hud.bill_nearby = func() -> Dictionary: return w.bill_near(Vector3.ZERO, Bill.NEAR)
	hud._inventory._nearby.pressed.emit()
	var sheet: Satchel.Sheet = hud._inventory._part_sheet
	check(hud._inventory._nearby.visible and sheet.under.text == "2 parts within 40 m" and sheet.rows.get_child_count() == 5 and sheet.text.text.contains("Kits to unlock once"), "a free build's Build page adds up what stands nearby")
	hud.bill_nearby = nearby
	var kept: Array = hud.slots.duplicate()
	hud.assign("governor", 2)
	check(hud.slots[2] == "governor" and hud._inventory._hotbar[2].caption.text == "Governor", "a part dropped on the hotbar shows there at once")
	hud.slots.assign(kept)
	hud.refresh_slots()
	builder.press(KEY_TAB)
	check(not hud.is_open() and not yard.player.frozen, "and Tab closes it again")
	await frames(1)


## A real host and guest over the local network, each with its own game scene.
func coop() -> void:
	print("-- M4 co-op")
	var games: Array[Node] = []
	for title: String in ["HostGame", "GuestGame"]:
		var holder := Node.new()
		holder.name = title
		root.add_child(holder)
		set_multiplayer(SceneMultiplayer.new(), holder.get_path())
		var game: Node3D = load("res://main.tscn").instantiate()
		game.world.save_path = PATH
		game.look_path = LOOK_PATH
		holder.add_child(game)
		games.append(game)
	var host = games[0]
	var guest = games[1]
	var lift := Examples.lift(host.world)
	# A friend who has played this game before. creator_saves.gd covers a new one.
	GoblinSaves.keep_coop_look(host.game_id, GoblinLook.plain(), LOOK_PATH)
	check(host.net.host(24599) == OK and guest.net.join("127.0.0.1", 24599) == OK, "host and guest start")
	await frames(60)
	check(guest.net.connected() and guest.world.data.parts.size() == host.world.data.parts.size(), "guest receives the world")
	var guest_id: int = guest.multiplayer.get_unique_id()
	check(guest._looks.has(1) and host._looks.has(guest_id), "each player gets the other's goblin on joining")
	guest.net.wear(GoblinLook.plain().merged({"skin": 4, "hat": "top_hat", "height": 1.0}, true))
	await frames(10)
	var seen: Goblin = host._avatars[guest_id]
	check(host._looks[guest_id].skin == 4 and seen.scale.y > 1.1 and seen.skeleton.get_node("Gear/Rack/hat").mesh != null, "a change of goblin shows on a friend's screen")
	guest.send({"c": "dig", "p": Geo.origin("quarry") + Vector3(-12, 1, 2.3), "size": 1.25})
	guest.send({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3)})
	await frames(30)
	check(host.world.data.parts.size() == guest.world.data.parts.size() and host.world.data.stone > 0 and host.world.land_checksum() == guest.world.land_checksum(), "guest's build and digging reach the host")
	host.send({"c": "toggle", "id": lift.winch})
	await frames(600)
	check(absf(host.world.state(lift.winch).prog - guest.world.state(lift.winch).prog) < 0.05, "both see the same lift position")
	guest.net.leave()
	await frames(60 * 20)
	host.send({"c": "save"})
	host.send({"c": "load"})
	var holder: Node = guest.get_parent()
	holder.remove_child(guest)
	guest.queue_free()
	set_multiplayer(SceneMultiplayer.new(), holder.get_path())
	guest = load("res://main.tscn").instantiate()
	guest.look_path = LOOK_PATH
	holder.add_child(guest)
	check(guest.net.join("127.0.0.1", 24599) == OK, "guest reconnects after save and reload")
	await frames(90)
	# Freeze both simulations so the comparison is of one moment.
	host.set_physics_process(false)
	await frames(30)
	guest.set_physics_process(false)
	host.net._sent = 0
	await frames(30)
	check(snapshot(host.world) == snapshot(guest.world) and host.world.land_checksum() == guest.world.land_checksum(), "same terrain, machines and inventory on both")
	check(host.world.iron_total() == World.ORE, "iron conserved across the co-op session")
	host.net.send_ping(Vector3(1.0, 2.0, 3.0), "Iron Seam")
	await frames(10)
	check(guest.view._pings.size() == 1 and host.view._pings.size() == 1, "3D ping appears on both host and guest")
	guest.net.leave()
	host.net.leave()
