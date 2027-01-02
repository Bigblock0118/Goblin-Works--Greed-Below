class_name SignalArm
extends Node3D
## The semaphore on top of a machine. It says what the machine is doing by where its arm is and how it
## moves, so the state reads from across the quarry without any words: hanging is idle, raised is
## working, level and trembling is stalled, swinging up and down is blocked. The lamp repeats it in color.

## Machine state -> [angle of the arm in degrees, lamp color, how brightly it burns]
const STATES := {
	"Idle": [-78.0, Color(0.62, 0.55, 0.42), 0.05],
	"Powered": [52.0, Color(0.42, 0.85, 0.40), 0.45],
	"Stalled": [0.0, Color(1.0, 0.66, 0.16), 0.6],
	"Blocked": [0.0, Color(1.0, 0.22, 0.12), 0.9],
}
## The kinds that carry one.
const KINDS := ["wheel", "windmill", "steam_engine", "winch", "ram", "crusher", "smelter", "miner", "tipper", "slat_belt", "kiln", "sawmill",
	"trip_hammer", "joining_bench", "pump", "cam_hammer", "crushing_rollers", "bellows", "blast_furnace", "runic_relay", "dock"]

const SIZE := 1.5  # Big enough to read from across the quarry. view.gd scales it.

static var _lamps: Dictionary = {}

var state := ""
var _arm := MeshInstance3D.new()
var _lamp := MeshInstance3D.new()
var _angle := -78.0
var _time := 0.0


func _init() -> void:
	name = "Signal"
	var post := MeshInstance3D.new()
	post.mesh = Models.fitting("signal_post")
	add_child(post)
	_arm.mesh = Models.fitting("signal_arm")
	_arm.position = Vector3(0, 0.34, 0.035)
	add_child(_arm)
	_lamp.mesh = Models.fitting("signal_lamp")
	_lamp.position = Vector3(0, 0.45, 0)
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lamp)
	_time = randf() * TAU
	show_state("Idle", 0.0)


func show_state(now: String, delta: float) -> void:
	if not STATES.has(now):
		now = "Idle"
	if now != state:
		state = now
		_lamp.material_override = _glass(now)
	_time += delta
	_angle = lerpf(_angle, STATES[now][0], 1.0 - exp(-7.0 * delta))
	var shake := 0.0
	if now == "Stalled":
		shake = sin(_time * 34.0) * 4.0
	elif now == "Blocked":
		shake = sin(_time * 7.0) * 34.0
		_lamp.visible = fposmod(_time, 0.7) < 0.45
	if now != "Blocked":
		_lamp.visible = true
	_arm.rotation_degrees.z = _angle + shake


static func _glass(now: String) -> StandardMaterial3D:
	if not _lamps.has(now):
		var glass := StandardMaterial3D.new()
		glass.albedo_color = (STATES[now][1] as Color).darkened(0.3)
		glass.emission_enabled = true
		glass.emission = STATES[now][1]
		glass.emission_energy_multiplier = STATES[now][2]
		glass.roughness = 0.35
		_lamps[now] = glass
	return _lamps[now]
