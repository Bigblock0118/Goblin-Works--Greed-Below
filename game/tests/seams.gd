extends RefCounted
## Iron seams on the real map: where they are, what a miner gets, and what a save keeps.
## Call run_all() with the test runner, which has check() and new_world().

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Hud := preload("res://hud.gd")
const TICK := 1.0 / 60.0


static func run_all(t: SceneTree) -> void:
	var w: World = t.new_world()
	var o := Geo.origin("quarry")
	var pit: Dictionary = w.seam_at(o)
	t.check(not pit.endless and pit.left == 60 and pit.pace == 1.0, "the scored pit holds 60 ore, at its usual pace")
	var scored := true
	for x in range(-27, 28, 3):
		for y in range(-17, 2, 3):
			for z in range(-27, 28, 3):
				scored = scored and not w.seam_at(o + Vector3(x, y, z)).get("endless", false)
	t.check(scored, "no endless ore lies in the scored area")
	t.check(Hud.seam_line(w.seam_at(o + Vector3(0, -20, 0))) == "Deep Iron Roots: never runs out, 18 ore a minute", "the deep seam says what it gives")
	t.check(w.seam_at(o + Vector3(0, -70, 0)).pace == 2.0, "the deepest seam is the richest")
	t.check(Hud.seam_line(w.seam_at(o + Vector3(14, 0, 14))) == "No ore here.", "bare ground has none")

	# A wheel in the creek drives a miner on the lean seam, after the pit is dug out.
	while w.stock().ore > 0:
		w.execute({"c": "mine_vein", "p": o})
	t.check(w.execute({"c": "place", "k": "miner", "p": o + Vector3(-10, 0.5, 30)}) == "", "a miner goes on the lean seam")
	var miner: int = w.get_last_id()
	t.check(w.execute({"c": "place", "k": "wheel", "p": o + Vector3(-15.5, 0.75, 30)}) == "", "a wheel fits by the creek")
	var wheel: int = w.get_last_id()
	if w.part(miner).from == 0:
		w.execute({"c": "link", "from": wheel, "to": miner})
	for i in int(41.0 / TICK):
		w.step(TICK)
	t.check(w.state(miner).out == 4 and w.stock().drawn == 4, "it digs 6 a minute with the pit empty (%s)" % w.state(miner).status)
	t.check(w.iron_total() == 60, "the count still comes to 60")

	t.check(w.save_game(), "the game saves")
	var again: World = t.new_world()
	t.check(again.load_game() and again.stock().drawn == 4 and again.iron_total() == 60, "a save keeps what was drawn")
	var old: Dictionary = t.new_world().data
	old.erase("drawn")
	t.check(again.restore(old) and again.stock().drawn == 0 and again.iron_total() == 60, "a save from before the seams loads")
