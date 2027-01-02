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
		"view": 60.0,  # Degrees from the bottom of the picture to the top. 60 is 91 across on a wide screen.
		"lift_comfort": true,
		"dev_shortcuts": true
	},
	"video": {
		"quality": "medium",
		"hud_size": 1.0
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
		settings.input.view = view_in(config, settings.input.view)
	settings_changed.emit()

## Older games saved the view as "fov" and started it at 75. That is kept only if somebody chose another.
static func view_in(config: ConfigFile, otherwise: float) -> float:
	var old: float = config.get_value("input", "fov", 75.0)
	return config.get_value("input", "view", otherwise if old == 75.0 else old)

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
