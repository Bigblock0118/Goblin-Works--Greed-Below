extends RefCounted
## Says what a machine did in the last minute, for the panel about whatever a player aims at.
## The numbers come from World.report().

const LATE := ["starved", "blocked", "unpowered", "broken"]
const WHY := {"starved": "waiting for supplies", "blocked": "with nowhere to put it", "unpowered": "without the right power", "broken": "broken down"}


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
