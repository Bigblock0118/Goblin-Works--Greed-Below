# game/menus/settings_demo_scene.gd
extends Node

func _ready():
	var scene = load("res://game/menus/settings_demo.tscn").instantiate()
	get_tree().root.add_child(scene)
	
	# Setup the manager and connect signals for the demo
	var manager = scene.get_node("SettingsManager")
	var menu = scene.get_node("PauseMenu")
	
	# We need to link the UI elements from the scene to the script functions
	# Since we are in a demo, we'll use the signals from the HSliders and Buttons
	
	var v_box = menu.get_node("VBoxContainer")
	
	v_box.get_node("VolumeSlider").value_changed.connect(func(v): menu.get_node("PauseMenu")._on_volume_changed(v))
	v_box.get_node("MouseSlider").value_changed.connect(func(v): menu.get_node("PauseMenu")._on_mouse_changed(v))
	v_box.get_node("FovSlider").value_changed.connect(func(v): menu.get_node("PauseMenu")._on_fov_changed(v))
	v_box.get_node("QualityButton").pressed.connect(func(): menu.get_node("PauseMenu")._on_quality_pressed())
	v_box.get_node("ResumeButton").pressed.connect(func(): menu.get_node("PauseMenu")._on_resume_pressed())
	v_box.get_node("QuitButton").pressed.connect(func(): menu.get_node("PauseMenu")._on_quit_pressed())
	
	# Wait for a bit then close the demo if it's running in headless mode
	# (but we expect the user to run it)
	print("Demo Scene Loaded. Press Escape to pause/unpause (if implemented) or just use UI.")
