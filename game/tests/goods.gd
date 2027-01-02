extends RefCounted
## Fuel and timber on belts: what players read, what is drawn, and what a save and a guest keep.
## Call run_all() with the test runner, which has check() and new_world().

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Cargo := preload("res://cargo.gd")
const TICK := 1.0 / 60.0


static func run_all(t: SceneTree) -> void:
	for cargo: int in Cargo.MODELS:
		var box: AABB = Models.cargo(Cargo.model(cargo)).get_aabb()
		t.check(box.size.x < 0.5 and box.size.z < 0.5 and box.position.y > -0.03 and box.size.y > 0.02, "%s sits on a belt (%s)" % [Cargo.model(cargo), box])

	var w: World = t.new_world()
	var at := Geo.origin("quarry")
	var kiln := _place(w, "kiln", at + Vector3(0, 0.65, 2))
	var smelter := _place(w, "smelter", at + Vector3(4, 0.5, 2))
	t.check(w.part(kiln).to == 0, "a new kiln fills the shared stock")
	t.check(Cargo.lines(w, kiln)[0].begins_with("Puts charcoal in your stock. Press F"), "and says so")
	t.check(w.execute({"c": "link", "from": kiln, "to": smelter}) == "" and Cargo.lines(w, kiln).is_empty(), "a player can send its charcoal to a smelter")
	var wheel := _place(w, "wheel", at + Vector3(0, 0.75, 6))
	if w.part(kiln).from == 0:
		t.check(w.execute({"c": "link", "from": wheel, "to": kiln}) == "", "a wheel turns the kiln's belt")
	t.check(w.execute({"c": "feed", "id": kiln}) == "", "the kiln takes timber")
	t.check(w.out_cargo(kiln) == 8, "its belt carries charcoal")
	var before: int = w.stock().charcoal
	for i in int(20.0 / TICK):
		w.step(TICK)
	t.check(w.stock().charcoal == before and w.state(smelter).hold == [2, 0, 0], "both pieces reach the smelter (%s, %s)" % [w.state(smelter).hold, w.state(kiln).status])
	t.check(Cargo.lines(w, smelter) == ["Beside it: 2 charcoal. It uses this before your stock"], "the smelter says what it has")

	var guest: World = t.new_world()
	guest.restore(w.data)
	t.check(guest.state(smelter).hold == [2, 0, 0], "a guest sees the same fuel")
	t.check(w.save_game(), "the game saves")
	var again: World = t.new_world()
	t.check(again.load_game() and again.state(smelter).hold == [2, 0, 0], "a save keeps the fuel")
	var old: Dictionary = w.data.duplicate(true)
	for id: Variant in old.state:
		old.state[id].erase("hold")
	t.check(again.restore(old) and again.state(smelter).hold == [0, 0, 0], "a save from before this loads")

	var hopper := _place(w, "hopper", at + Vector3(0, 2.0, -4))
	var mill := _place(w, "sawmill", at + Vector3(0, 0.55, -4))
	w.execute({"c": "link", "from": hopper, "to": smelter})
	t.check(w.part(hopper).to == smelter and w.hand_cargo(hopper) == 8, "a hopper over a smelter takes charcoal")
	w.execute({"c": "link", "from": hopper, "to": mill})
	t.check(Cargo.load_key(w, hopper).begins_with("E   load 1 timber (0/"), "one that feeds a sawmill takes timber (%s)" % Cargo.load_key(w, hopper))

	_gate(t)
	_ores(t)
	_porter(t)
	_design(t)


## Each seam on the real map, and a miner that gets the right thing from each.
static func _ores(t: SceneTree) -> void:
	var w: World = t.new_world()
	for seam in Geo.seams():
		var middle: Vector3 = (seam.from + seam.to) / 2.0
		t.check(w.seam_at(middle).get("cargo", -1) == seam.cargo, "%s gives %s" % [seam.name, Cargo.NAMES[seam.cargo]])
		if seam.cargo == 0:
			continue
		var top: float = w.land_top(middle.x, middle.z)
		w.execute({"c": "place", "k": "miner", "p": Vector3(middle.x, top + 0.5, middle.z)})
		t.check(not w.seam_at(w.pose(w.get_last_id()).origin).is_empty(), "a miner can stand on it (the ground is at %.1f m, the seam goes up to %.1f)" % [top, seam.to.y])


## A flap gate that takes coal out of a mixed chute.
static func _gate(t: SceneTree) -> void:
	var w: World = t.new_world()
	var at := Geo.origin("quarry") + Vector3(0, 0, 4)
	var gate := _place(w, "flap_gate", at + Vector3(0, 1.4, 0))
	var left := _place(w, "chest", at + Vector3(-1.5, 0.4, 0))
	var right := _place(w, "chest", at + Vector3(1.5, 0.4, 0))
	t.check(w.part(gate).to == 0, "a gate is connected to nothing by itself")
	for chest: int in [left, right]:
		w.execute({"c": "link", "from": gate, "to": chest})
	t.check(w.part(gate).to == left and w.part(gate).alt == right, "a player gives it two chests")
	var chute := _place(w, "chute", at + Vector3(0, 2.5, 0))
	w.execute({"c": "link", "from": chute, "to": gate})
	var data: Dictionary = w.data.duplicate(true)
	data.state[str(chute) if data.state.has(str(chute)) else chute].merge({"in": 3, "cargo": 2, "line": [2, 9, 2]}, true)
	t.check(w.restore(data) and Array(w.loads(chute)) == [2, 9, 2], "a save keeps what is on a mixed chute")
	for i in 11:
		w.execute({"c": "adjust", "id": gate, "dir": 1})
	var said := "\n".join(Cargo.gate_lines(w, gate, func(id: int) -> String: return "#%d" % id))
	t.check(said == "First outlet: #%d. Second: #%d\nIt sends coal to the first outlet, the rest to the second" % [left, right], "the panel says what it sorts (%s)" % said)
	for i in int(5.0 / TICK):
		w.step(TICK)
	t.check(w.state(left).in == 1 and w.state(left).cargo == 9 and w.state(right).in == 2, "coal goes one way and ingots the other")


static func _place(w: World, kind: String, at: Vector3) -> int:
	w.execute({"c": "place", "k": kind, "p": at})
	return w.get_last_id()


## A porter's basket: what the panel says, what is drawn, and what a save and a guest keep.
static func _porter(t: SceneTree) -> void:
	var w: World = t.new_world()
	var at := Geo.origin("quarry") + Vector3(0, 0, 4)
	var from := _place(w, "chest", at + Vector3(-3, 0.4, 0))
	var to := _place(w, "chest", at + Vector3(3, 0.4, 0))
	var data: Dictionary = w.data.duplicate(true)
	data.state[str(from) if data.state.has(str(from)) else from].merge({"in": 7, "cargo": 5}, true)
	# As a save from before baskets has it.
	data.workers = [{"id": 1, "name": "Tester", "look_seed": 3, "pos": [at.x - 3.0, at.y, at.z + 1.5], "role": 2, "src": from, "dst": to, "cargo": 0, "carried": 0, "nap": 0.0, "status": ""}]
	t.check(w.restore(data) and int(w.workers_list()[0].want) == -1, "a porter from an older save carries whatever fits")
	t.check(Cargo.porter_lines(w, w.workers_list()[0]) == ["T   change what they carry (whatever fits there)"], "the panel says so")
	t.check(w.execute({"c": "porter_load", "worker": 1, "want": 5}) == "" and w.porter_choices(1).has(5), "and a player can choose")
	for i in int(3.0 / TICK):
		w.step(TICK)
	var porter: Dictionary = w.workers_list()[0]
	t.check(Cargo.porter_lines(w, porter)[0] == "In the basket: 5 of 5, %s" % w.porter_says(5), "a full basket of steel (%s)" % [porter])
	var copy: World = t.new_world()
	t.check(copy.restore(w.data) and copy.workers_list()[0].carried == 5 and copy.workers_list()[0].want == 5, "a save and a guest keep the basket and the choice")
	for i in int(25.0 / TICK):
		w.step(TICK)
	t.check(w.state(to).in == 7 and w.state(to).cargo == 5, "all of it arrives (%s)" % w.state(to).in)
	var basket := preload("res://art/basket.gd")
	for cargo: int in Cargo.MODELS:
		var box: AABB = basket.holding(Cargo.model(cargo), 5).get_aabb()
		t.check(box.size.x < 0.55 and box.size.z < 0.55 and box.size.y < 0.5, "five of %s lie in a basket (%s)" % [Cargo.model(cargo), box.size])
	# Whatever its build, a goblin has both hands on the basket.
	for kind: String in GoblinBody.KINDS:
		var goblin := Goblin.new()
		t.root.add_child(goblin)
		goblin.become(kind)
		goblin.carry(basket.holding("charcoal", 5))
		goblin.pose(1.0, 0.5, 0.0, 0.0)
		GoblinJobs.apply(goblin, "haul", 0.0)
		var held := GoblinGrip.basket_place(goblin)
		for side: String in ["left", "right"]:
			var wrist := goblin.skeleton.get_bone_global_pose(goblin.skeleton.find_bone(side + "_hand")).origin
			var beside := absf(wrist.x) - basket.HAND.x
			var ahead := wrist.z - held.z
			t.check(beside > -0.02 and beside < 0.12 and ahead > -0.05 and ahead < 0.14 and absf(wrist.y - held.y - 0.1) < 0.1, "the %s's %s hand is on the basket (%.2f out, %.2f back, %.2f up)" % [kind, side, beside, ahead, wrist.y - held.y])
		goblin.free()


## A copy kept for every game: on the shelf, and into a new world with its own links.
static func _design(t: SceneTree) -> void:
	var w: World = t.new_world()
	var at := Geo.origin("quarry") + Vector3(-4, 0, 4)
	var crusher := _place(w, "crusher", at + Vector3(0, 0.5, 0))
	var smelter := _place(w, "smelter", at + Vector3(3, 0.5, 0))
	t.check(w.part(crusher).to == 0, "a crusher beside a smelter waits for the player's belt")
	w.execute({"c": "link", "from": crusher, "to": smelter})
	var designs := preload("res://designs.gd").new()
	var title: String = designs.new_name(w)
	t.check(w.execute({"c": "blueprint", "name": title, "ids": [crusher, smelter]}) == "", "a pair of machines is copied")
	designs.keep(title)
	designs.update(w, 0.1)

	var other: World = t.new_world()
	var again := preload("res://designs.gd").new()  # As after a restart.
	t.check(not other.data.blueprints.has(title) and again.all(other).has(title), "another game finds the copy on the shelf")
	t.check(again.new_name(other) != title, "and does not write over it")
	t.check(other.execute({"c": "bring_blueprint", "name": title, "parts": again.all(other)[title]}) == "", "it can be brought in")
	_place(other, "wheel", at + Vector3(0, 0.75, 4))
	var chest := _place(other, "chest", at + Vector3(6, 0.4, 0))
	again.aim(other, title, at + Vector3(0, 0.5, 0), 0, false)
	t.check(again.look.problem == "" and again.look.parts.size() == 2, "it shows how it would stand (%s)" % again.look.problem)
	t.check(again.says() == "Connect it to the rest with F", "and that the player connects it (%s)" % again.says())
	t.check(again.lines() == null, "with no lines to what is beside it")
	t.check(other.ids().size() == 2, "nothing is built yet")
	t.check(other.execute({"c": "stamp", "name": title, "p": at + Vector3(0, 0.5, 0), "yaw": 0, "mirror": false}) == "", "it is put down")
	t.check(other.part(other.get_last_id()).to == other.get_last_id() + 1 and other.part(other.get_last_id()).from == 0 and other.part(other.get_last_id() + 1).to == 0 and other.part(chest).from == 0, "with its own belt and none to what is beside it")
	t.check(other.execute({"c": "bring_blueprint", "name": "x", "parts": [{"k": "nonsense"}]}) != "", "a damaged copy is refused")
	var pile := [{"k": "hopper", "p": [0, 0, 0], "yaw": 0, "up": false, "len": 0.0, "wid": 0.0}, {"k": "chest", "p": [1, -2, 0], "yaw": 0, "up": false, "len": 0.0, "wid": 0.0}]
	t.check(designs.foot(pile).k == "chest" and designs.start(pile, Vector3(5, 0.4, 5), 90, false).is_equal_approx(Vector3(5, 2.4, 6)), "a copy rests on its lowest part (%s)" % designs.start(pile, Vector3(5, 0.4, 5), 90, false))
