extends RefCounted
## Shows what a machine did in the last minute: in words when a player aims at it, and with a dial that
## stands on the machine itself. Its signal arm is in art/signal_arm.gd. The numbers come from World.report().

const Models := preload("res://art/models.gd")
const World := preload("res://world.gd")

## Machines that get a dial. It stands on a back corner, clear of belts and hands.
const MAKERS := ["miner", "crusher", "cam_hammer", "crushing_rollers", "smelter", "blast_furnace", "kiln", "sawmill", "trip_hammer"]
const LATE := ["starved", "blocked", "unpowered", "broken"]
const WHY := {"starved": "waiting for supplies", "blocked": "with nowhere to put it", "unpowered": "without the right power", "broken": "broken down"}
const SEEN_TO := 40.0  # Metres.


## One or two lines for the crosshair. Empty for parts that have nothing to count.
static func lines(report: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if report.is_empty() or report.seconds < 1.0:
		return out
	var span := "Last minute" if report.seconds >= 59.0 else "Last %d s" % roundi(report.seconds)
	if not report.makes:
		out.append("%s: %d arrived" % [span, report.made])
		return out
	var best := "" if report.best <= 0.0 else ". At this speed it can make %s a minute" % str(snappedf(report.best, 0.1)).trim_suffix(".0")
	out.append("%s: %d made%s" % [span, report.made, best])
	var held: Array[String] = []
	for why: String in LATE:
		if report[why] >= 1.0:
			held.append("%d s %s" % [roundi(report[why]), WHY[why]])
	if not held.is_empty():
		out.append("Spent " + ", ".join(held))
	return out


## How much of what it could make it did make, 0 to 1.
static func share(report: Dictionary) -> float:
	if report.is_empty() or report.best <= 0.0 or report.seconds < 1.0:
		return 0.0
	# Until a job has had time to finish, go by the time it spent working.
	if report.seconds < 20.0:
		return report.working / report.seconds
	return clampf(report.made * 60.0 / report.seconds / report.best, 0.0, 1.0)


static func add(body: Node3D, kind: String, size: Vector3) -> void:
	if not kind in MAKERS:
		return
	var post := MeshInstance3D.new()
	post.name = "Meter"
	post.mesh = Models.fitting("meter_post")
	post.position = Vector3(-size.x * 0.5 + 0.06, size.y * 0.5 - 0.1, -size.z * 0.5 + 0.06)
	body.add_child(post)
	for side: float in [0.0, 180.0]:
		var dial := MeshInstance3D.new()
		dial.name = "Dial%d" % int(side)
		dial.mesh = Models.fitting("gauge_dial")
		dial.rotation_degrees.y = side
		dial.position = Vector3(0, 0.34, 0.03 if side == 0.0 else -0.03)
		post.add_child(dial)
		var needle := MeshInstance3D.new()
		needle.name = "Needle"
		needle.mesh = Models.fitting("gauge_needle")
		needle.rotation_degrees.z = 110.0
		dial.add_child(needle)
	for part: Node in post.find_children("*", "MeshInstance3D", true, false) + [post]:
		(part as MeshInstance3D).visibility_range_end = SEEN_TO


## Turns the needles to match.
static func show(body: Node3D, report: Dictionary, delta: float) -> void:
	var post := body.get_node_or_null("Meter") as Node3D
	if post == null or report.is_empty():
		return
	var ease_in := 1.0 - exp(-4.0 * delta)
	var turn := lerpf(110.0, -110.0, share(report))
	for dial: String in ["Dial0", "Dial180"]:
		var needle := post.get_node(dial + "/Needle") as Node3D
		needle.rotation_degrees.z = lerpf(needle.rotation_degrees.z, turn, ease_in)
