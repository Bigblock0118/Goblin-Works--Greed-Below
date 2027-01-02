extends "res://tests/run_tests.gd"
## godot --headless --fixed-fps 60 --path game --script res://tests/run_hauling_tests.gd
## Building by hand, rails and haulers, and saving and loading while machines run.


func checks() -> void:
	await load("res://tests/building.gd").run_all(self)
	await Rails.run_all(self)
	await Haulers.run_all(self)
	await load("res://tests/riding.gd").run_all(self)
	await load("res://tests/heavy.gd").run_all(self)
	await SaveSafety.run_all(self)
