extends RefCounted
## How the crew are: who is hungry, who is worn out, and who gets on with whom. crew_mind.gd acts on it.
## The host keeps it, it is saved with the game, and guests are told (net.gd).

const WHO: Array[String] = ["clank", "grizzle", "splinter"]  # In order, as in the names of pairs.
const HUNGRY := 0.7
const TIRED := 0.75
const FRIENDS := 0.4
const FOES := -0.35
const EMPTY_IN := 1000.0  # Seconds from full to starving. A day is 1500.
const WORN_IN := 1250.0
const FED_IN := 45.0
const SLEPT_IN := 400.0
## How each pair gets on when nothing has happened lately. Splinter is easy to like.
const USUAL := {"clank|grizzle": -0.1, "clank|splinter": 0.3, "grizzle|splinter": 0.15}
const FORGETS_IN := 3000.0  # Seconds for a whole point of liking or grudge to wear off.

var hunger: Dictionary = {}  # Npc id -> 0 to 1
var tired: Dictionary = {}
var bonds: Dictionary = {}  # "a|b" -> -1 (not speaking) to 1


func _init() -> void:
	reset()


func reset() -> void:
	for who in WHO:
		hunger[who] = 0.2
		tired[who] = 0.15
	bonds = USUAL.duplicate()


static func pair(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


func bond(a: String, b: String) -> float:
	return bonds.get(pair(a, b), 0.0)


func warm(a: String, b: String, by: float) -> void:
	if bonds.has(pair(a, b)):
		bonds[pair(a, b)] = clampf(bonds[pair(a, b)] + by, -1.0, 1.0)


func is_hungry(who: String) -> bool:
	return hunger.get(who, 0.0) >= HUNGRY


func is_tired(who: String) -> bool:
	return tired.get(who, 0.0) >= TIRED


func is_cross(who: String) -> bool:
	return is_hungry(who) or is_tired(who)


func rest(who: String, by: float) -> void:
	tired[who] = maxf(0.0, tired.get(who, 0.0) - by)


## Time passes. `fed` are those at the pot with a spoon.
func pass_time(delta: float, routine: String, fed: Array) -> void:
	for who in WHO:
		hunger[who] = clampf(hunger[who] + (-delta / FED_IN if who in fed else delta / EMPTY_IN), 0.0, 1.0)
		tired[who] = clampf(tired[who] + (-delta / SLEPT_IN if routine == "sleep" else delta / WORN_IN), 0.0, 1.0)
	for two: String in bonds:
		bonds[two] = move_toward(bonds[two], USUAL[two], delta / FORGETS_IN)
	# Soup mends a lot.
	for i in fed.size():
		for j in range(i + 1, fed.size()):
			warm(fed[i], fed[j], delta * 0.004)


## For whoever looks at one of them, such as "Hungry. Not speaking to Clank."
func words(who: String) -> String:
	var out: Array[String] = []
	if is_hungry(who):
		out.append("Hungry.")
	if is_tired(who):
		out.append("Worn out.")
	for other in WHO:
		if other != who and bond(who, other) <= FOES:
			out.append("Not speaking to %s." % other.capitalize())
		elif other != who and bond(who, other) >= FRIENDS:
			out.append("Thick as thieves with %s." % other.capitalize())
	return " ".join(out)


func save() -> Dictionary:
	return {"hunger": hunger.duplicate(), "tired": tired.duplicate(), "bonds": bonds.duplicate()}


## Anything missing or damaged is as it is at the start.
func restore(saved: Variant) -> void:
	reset()
	if not saved is Dictionary:
		return
	for part: Array in [["hunger", hunger, 0.0], ["tired", tired, 0.0], ["bonds", bonds, -1.0]]:
		var from: Variant = saved.get(part[0])
		if from is Dictionary:
			for key: String in part[1]:
				var value: Variant = from.get(key)
				if (value is float or value is int) and is_finite(value):
					part[1][key] = clampf(value, part[2], 1.0)
