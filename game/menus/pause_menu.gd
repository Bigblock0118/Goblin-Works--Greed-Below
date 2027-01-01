# game/menus/pause_menu.gd
extends Control

@onready var volume_slider = $VBoxContainer/VolumeSlider
@onready var mouse_slider = $VBoxContainer/MouseSlider
@onready var fov_slider = $VBoxContainer/FovSlider
@onready var quality_button = $VBoxContainer/QualityButton

var settings_manager

func _ready():
	# In a real game, we'd get this from an autload/singleton
	# For the demo, we'll assume it's available or we'll find it
	var manager = get_tree().get_first_node_in_group("settings_manager")
	if manager:
		settings_manager = manager
		setup_ui()
		settings_manager.settings_changed.connect(_on_settings_changed)
	else:
		push_error("SettingsManager not found in group 'settings_manager'")

func setup_ui():
	if not settings_manager: return
	
	volume_slider.value = settings_manager.settings.audio.volume
	mouse_slider.value = settings_manager.settings.input.mouse_sensitivity
	fov_slider.value = settings_manager.settings.input.fov
	quality_button.text = "Quality: " + str(settings_manager.settings.video.quality).capitalize()

func _on_settings_changed():
	setup_ui()

func _on_volume_changed(value):
	if settings_manager:
		settings_manager.update_setting("audio", "volume", value)

func _on_mouse_changed(value):
	if settings_manager:
		settings_manager.update_setting("input", "mouse_sensitivity", value)

func _on_fov_changed(value):
	if settings_manager:
		settings_manager.update_setting("input", "fov", value)

func _on_quality_pressed():
	if not settings_manager: return
	var qualities = ["low", "medium", "high"]
	var current = settings_manager.settings.video.quality
	var idx = qualities.find(current)
	idx = (idx + 1) % qualities.size()
	settings_manager.update_setting("video", "quality", qualities[idx])

func _on_resume_pressed():
	self.visible = false
	# Note: To handle co-op pause, we should trigger a signal 
	# that game/net.gd or world.gd listens to, rather than tree_paused = true
	# which would stop network processing.
	get_tree().call_group("game_world", "set_pause_state", false)

func _on_quit_pressed():
	get_tree().quit()
