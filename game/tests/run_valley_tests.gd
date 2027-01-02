extends "res://tests/run_tests.gd"
## godot --headless --fixed-fps 60 --path game --script res://tests/run_valley_tests.gd
## The valley on foot: the tutorial, the roads, and what lives there.

const Crew := preload("res://tests/crew.gd")
const CreatureThief := preload("res://tests/creature_thief.gd")
const CreatureWits := preload("res://tests/creature_wits.gd")


func checks() -> void:
	preload("res://tests/wreckage.gd").run_all(self)
	preload("res://tests/far_growth.gd").run_all(self)
	await preload("res://tests/weather.gd").run_all(self)
	await ValleyWalk.run_all(self)
	await Tutorial.run_all(self)
	await CreatureGates.run_all(self)
	await CreatureWits.run_all(self)
	await CreatureThief.run_all(self)
	await Crew.run_all(self)
	await Wildlife.run_all(self)
