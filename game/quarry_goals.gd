class_name QuarryGoals
extends RefCounted
## Three smaller goals on the way to the quarry's first 20 ingots. Any machine that does the job counts.

const World := preload("res://world.gd")
const Geo := preload("res://geo.gd")
const POWER := ["wheel", "windmill", "steam_engine"]

var steps: Array[Dictionary] = []  # {text, done, now}
var _wait := 0.0


## Looks again twice a second. `delivered` is how many ingots lie in the chest on the rim.
func update(delta: float, world: World, delivered: int) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	var driven := false
	var crushing := false
	if delivered == 0:
		for id: int in world.ids():
			var kind: String = world.part(id).k
			if kind in POWER or kind in ["crusher", "crushing_rollers"]:
				if Geo.site_at(world.pose(id).origin) == "quarry" and world.turning(id):
					driven = true
					crushing = crushing or not kind in POWER
	steps = [
		{"text": "Drive a machine with the waterfall", "done": driven or delivered > 0},
		{"text": "Crush ore with nobody cranking", "done": crushing or delivered > 0},
		{"text": "Get one ingot up to the chest on the rim", "done": delivered > 0},
		{"text": "Fill the order of 20 ingots", "done": delivered >= 20},
	]
	var first := true
	for step: Dictionary in steps:
		step.now = first and not step.done
		first = first and step.done


## The job at hand, or "".
func next() -> String:
	for step: Dictionary in steps:
		if step.now:
			return step.text
	return ""
