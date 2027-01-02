# game/menus/settings_manager.gd
extends Node

const SETTINGS_PATH = "user://settings.cfg"

signal settings_changed

var settings = {
	"audio": {
		"volume": 0.8,
		"effects_volume": 0.9,
		"machines_volume": 0.85,
		"voices_volume": 0.95,
		"music_volume": 0.5
	},
	"input": {
		"mouse_sensitivity": 1.0,
		"fov": 75.0,
		"lift_comfort": true,
		"dev_shortcuts": true
	},
	"video": {
		"quality": "medium"
	}
}

func _ready():
	load_settings()

func load_settings():
	var config = ConfigFile.new()
	var err = config.load(SETTINGS_PATH)
	if err == OK:
		for section in settings.keys():
			for key in settings[section].keys():
				settings[section][key] = config.get_value(section, key, settings[section][key])
	settings_changed.emit()

func save_settings():
	var config = ConfigFile.new()
	for section in settings.keys():
		for key in settings[section].keys():
			config.set_value(section, key, settings[section][key])
	config.save(SETTINGS_PATH)
	settings_changed.emit()

func update_setting(section, key, value):
	if settings.has(section) and settings[section].has(key):
		settings[section][key] = value
		save_settings()
